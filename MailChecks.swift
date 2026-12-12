#if QUICKALIAS_TESTS
  import Foundation

  @MainActor private final class SimulatedMailbox {
    static let original = "reader@example.com"
    static let alias = "reader+books@example.com"
    let accounts = [["a", original], ["b", "other@example.com"]]
    var data = [["10", "Existing message", "Books", "12:03", alias]]
    var calls: [MailRequest] = []
    var blockNext = false
    var resume: CheckedContinuation<Void, Never>?
    var error: Int?
    func fetch(_ r: MailRequest) async throws -> [[String]] {
      calls.append(r)
      if let error { throw MailError(error) }
      if blockNext {
        blockNext = false
        await withCheckedContinuation { resume = $0 }
      }
      switch r.action {
      case .accounts: return accounts
      case .list: return Array(data.prefix(r.limit))
      case .ids: return data.prefix(r.limit).map { [$0[0]] }
      case .body: return [["test body " + r.messageID]]
      }
    }
  }

  @MainActor enum MailChecks {
    static func wait(_ note: String, _ predicate: () -> Bool) async throws {
      for _ in 0..<600 {
        if predicate() { return }
        try await Task.sleep(for: .milliseconds(4))
      }
      preconditionFailure(note)
    }
    static func run() async throws {
      for op in [MailRequest.Action.list, .accounts, .body, .ids] {
        let request = MailRequest(op, account: "mail-A", limit: 100, messageID: "1")
        var error: NSDictionary?
        let ok = NSAppleScript(source: request.script)?.compileAndReturnError(&error)
        precondition(ok == true)
      }
      let connected = try await MailboxTransport.fetch(MailRequest(.accounts))
      precondition(
        connected == [["sample", "reader@example.org"], ["second", "other@example.org"]])
      let listed = try await MailboxTransport.fetch(MailRequest(.list, account: "sample"))
      precondition(
        listed.count == 1 && listed[0].count == 5 && listed[0][1] == "示例主题"
          && listed[0][4] == "reader+test@example.org, other@example.org")
      let ids = try await MailboxTransport.fetch(MailRequest(.ids, account: "sample"))
      precondition(ids == [["12345"]])
      let body = try await MailboxTransport.fetch(
        MailRequest(.body, account: "sample", messageID: "12345"))
      precondition(body == [["合成正文"]])
      do {
        _ = try await MailboxTransport.fetch(
          MailRequest(.body, account: "sample", messageID: "invalid"))
        preconditionFailure("invalid ID should not trigger a read")
      } catch let error as MailError { precondition(error.code == -10101) }
      do {
        _ = try await MailboxTransport.fetch(MailRequest(.list, account: "unknown"))
        preconditionFailure("missing account must fail")
      } catch let error as MailError { precondition(error.code == -1728) }
      print("PASS · helper IPC, synthetic AppleScript accounts, IDs, headers, body and errors")
      let mock = SimulatedMailbox()
      let model = MailData(fetch: mock.fetch, secondsPerTick: 0.004)
      let policy = MailSettings(limit: 50, interval: 5, minutes: 3)
      let watch = MailScope(target: SimulatedMailbox.original, recipient: SimulatedMailbox.alias)
      precondition(MailSettings(limit: 500, interval: 1, minutes: 999) == MailSettings())
      model.check(watch, settings: policy, watch: true)
      try await wait("first check") { model.hasRead && !model.busy }
      precondition(model.waiting && model.rows.count == 1 && model.newIDs.isEmpty)
      try await wait("unchanged polls") { mock.calls.filter { $0.action == .ids }.count >= 2 }
      precondition(mock.calls.filter { $0.action == .list }.count == 1)
      mock.data.insert(["11", "unrelated", "A", "12:04", "other@example.com"], at: 0)
      try await wait("ignored unrelated recipient") {
        mock.calls.filter { $0.action == .list }.count == 2 && !model.busy
      }
      precondition(model.waiting && model.rows.count == 1 && model.newIDs.isEmpty)
      mock.data.insert(
        ["12", "Demo", "Books", "12:05", "x@example.com, READER+BOOKS@example.com"], at: 0)
      try await wait("new message") { !model.running }
      precondition(model.rows.first?.first == "12" && model.newIDs == ["12"] && !model.failed)
      precondition(mock.calls.allSatisfy { $0.action != .body })
      precondition(mock.calls.filter { $0.action == .list }.allSatisfy { $0.limit == 50 })
      let total = mock.calls.count
      try await Task.sleep(for: .milliseconds(55))
      precondition(total == mock.calls.count)
      model.open("12")
      try await wait("body on demand") { !model.running }
      precondition(model.selection == "12" && model.message == "test body 12")
      model.check(watch, settings: policy)
      try await wait("manual refresh") { !model.running }
      precondition(model.message == "test body 12" && model.newIDs.isEmpty)
      model.clear()
      precondition(model.message.isEmpty && model.account.isEmpty && model.rows.isEmpty)
      print(
        "PASS · query compilation, delayed delivery, recipient isolation, no idle body reads and stop on arrival"
      )
      model.connect()
      try await wait("connect") { !model.running }
      precondition(model.accounts.count == 2)
      mock.blockNext = true
      model.check(settings: policy, watch: true)
      try await wait("blocked") { mock.resume != nil }
      model.choose("b")
      mock.resume?.resume()
      mock.resume = nil
      try await Task.sleep(for: .milliseconds(40))
      precondition(!model.running && model.account == "b" && model.rows.isEmpty && !model.hasRead)
      model.check(settings: policy, watch: true)
      try await wait("first b load") { model.hasRead }
      model.stop()
      let stopped = mock.calls.count
      try await Task.sleep(for: .milliseconds(50))
      precondition(stopped == mock.calls.count && model.nextCheck == nil)
      mock.blockNext = true
      model.open("12")
      try await wait("blocked body") { mock.resume != nil }
      model.clear()
      mock.resume?.resume()
      mock.resume = nil
      try await Task.sleep(for: .milliseconds(30))
      precondition(model.message.isEmpty && !model.running && model.selection.isEmpty)
      model.check(watch, settings: MailSettings(minutes: 1), watch: true)
      try await wait("expire") { !model.running }
      precondition(model.status.contains("到时") && model.nextCheck == nil && !model.failed)
      model.resetRange()
      precondition(model.rows.isEmpty && model.lastChecked == nil)
      mock.error = -1743
      model.check(watch, settings: policy, watch: true)
      try await wait("denied") { !model.running }
      precondition(model.failed && model.status.contains("自动化"))
      mock.error = nil
      model.connect(gmailOnly: true)
      try await wait("gmail filter") { !model.running }
      precondition(model.failed && model.accounts.isEmpty)
      let test = MailScope(
        target: SimulatedMailbox.original, recipient: SimulatedMailbox.alias, subject: "Test-XYZ")
      var matched = 0
      model.check(test, settings: policy, watch: true) { matched = $0.count }
      try await wait("no false match") { model.hasRead && !model.busy }
      precondition(matched == 0 && model.waiting)
      mock.data.insert(["13", "Test-XYZ", "New", "12:07", SimulatedMailbox.alias], at: 0)
      try await wait("test confirmation") { !model.running }
      precondition(matched == 1)
      model.clear()
      model.check(test, settings: policy, watch: true) { matched += $0.count }
      try await wait("previous delivery found") { !model.running }
      precondition(matched == 2)
      print(
        "PASS · cancellation, stale replies, timeout, denied access, mailbox switch and unique subject matching"
      )
    }
  }
#endif
