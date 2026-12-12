import SwiftUI

struct MailSettings: Sendable, Equatable {
  let limit: Int
  let interval: Int
  let minutes: Int
  init(limit: Int = 25, interval: Int = 10, minutes: Int = 3) {
    self.limit = [25, 50, 100].contains(limit) ? limit : 25
    self.interval = [5, 10, 20, 30].contains(interval) ? interval : 10
    self.minutes = [1, 3, 5, 10].contains(minutes) ? minutes : 3
  }
}

struct MailScope: Sendable, Equatable {
  var target: String? = nil
  var recipient: String? = nil
  var subject: String? = nil
  func includes(_ row: [String]) -> Bool {
    guard row.count == 5 else { return false }
    if let subject, subject != row[1] { return false }
    if let recipient {
      return row[4].split(separator: ",").contains { String($0).cleaned == recipient.cleaned }
    }
    return true
  }
}

@MainActor final class MailData: ObservableObject {
  typealias Fetch = @MainActor (MailRequest) async throws -> [[String]]
  private let fetch: Fetch
  private let tick: Double
  private var job: Task<Void, Never>?
  private var deadline: Task<Void, Never>?
  private var requestID = UUID()
  private var knownIDs: Set<String>?
  private var lastScope: MailScope?
  private var range: Int?
  @Published private(set) var accounts = [[String]]()
  @Published private(set) var rows = [[String]]()
  @Published private(set) var account = ""
  @Published private(set) var message = ""
  @Published private(set) var status = "首次连接时，请允许注册助手访问「邮件」。"
  @Published private(set) var selection = ""
  @Published private(set) var busy = false
  @Published private(set) var failed = false
  @Published private(set) var lastChecked: Date?
  @Published private(set) var nextCheck: Date?
  @Published private(set) var waitingUntil: Date?
  @Published private(set) var newIDs: Set<String> = []
  var waiting: Bool { waitingUntil != nil }
  var hasRead: Bool { lastChecked != nil }
  var running: Bool { busy || waiting }

  init(fetch: Fetch? = nil, secondsPerTick: Double = 1) {
    self.fetch = fetch ?? MailboxTransport.fetch
    self.tick = secondsPerTick
  }
  deinit {
    job?.cancel()
    deadline?.cancel()
  }

  private func resetPreview() {
    rows = []
    message = ""
    selection = ""
    knownIDs = nil
    newIDs = []
    lastScope = nil
    range = nil
    lastChecked = nil
  }
  private func invalidate() {
    requestID = UUID()
    deadline?.cancel()
    deadline = nil
    job?.cancel()
    job = nil
    busy = false
    nextCheck = nil
    waitingUntil = nil
    failed = false
  }
  func filtered(_ query: String) -> [[String]] {
    let term = query.cleaned
    if term.isEmpty { return rows }
    return rows.filter { row in [row[1], row[2], row[4]].contains { $0.cleaned.contains(term) } }
  }
  func clear() {
    invalidate()
    accounts = []
    account = ""
    resetPreview()
    status = "已清空本页预览。Mac 的「邮件」仍保持登录。"
  }
  func choose(_ id: String) {
    guard accounts.contains(where: { $0[0] == id }), id != account else { return }
    invalidate()
    account = id
    resetPreview()
    status = "点「读取收件箱」查看这个账户的邮件。"
  }
  func stop() {
    let wasWaiting = waiting
    invalidate()
    status = wasWaiting ? "已停止等待，仍可手动刷新。" : "已取消读取。"
  }
  func resetRange() {
    invalidate()
    resetPreview()
    status = "查收范围已更新，请重新读取。"
  }

  private func start(_ operation: @escaping @MainActor () async throws -> Void) {
    invalidate()
    let id = requestID
    busy = true
    job = Task { @MainActor [weak self] in
      do {
        try Task.checkCancellation()
        try await operation()
      } catch {
        guard let self, self.requestID == id, !Task.isCancelled else { return }
        self.failed = true
        self.status = (error as? MailError ?? MailError(-1)).explanation
      }
      guard let self, self.requestID == id else { return }
      self.busy = false
      self.nextCheck = nil
      self.waitingUntil = nil
      self.deadline?.cancel()
      self.deadline = nil
      self.job = nil
    }
  }
  private func read(_ request: MailRequest) async throws -> [[String]] {
    try Task.checkCancellation()
    let data = try await fetch(request)
    try Task.checkCancellation()
    guard
      data.allSatisfy({ $0.count == request.columns && (request.action == .body || !$0[0].isEmpty) }
      )
    else { throw MailError(-1700) }
    if request.action == .body && data.count != 1 { throw MailError(-1728) }
    return data
  }
  func connect(gmailOnly: Bool = false, preferred: String = "") {
    clear()
    status = "正在连接 Mac 的「邮件」…"
    start {
      let list = try await self.read(MailRequest(.accounts))
        .filter { !gmailOnly || $0[1].cleaned.gmail }
      guard !list.isEmpty else { throw MailError(gmailOnly ? -10003 : -10002) }
      self.accounts = list
      self.account = list.first(where: { $0[1].cleaned == preferred.cleaned })?[0] ?? list[0][0]
      self.status = "已连接。请确认收件账户，再读取邮件。"
    }
  }
  func open(_ id: String) {
    guard !account.isEmpty, rows.contains(where: { $0[0] == id }) else { return }
    let request = MailRequest(.body, account: account, messageID: id)
    selection = id
    message = ""
    status = "正在读取所选正文…"
    start {
      let data = try await self.read(request)
      self.message = data.first?.first ?? ""
      self.status = self.message.isEmpty ? "未找到纯文本正文，请在 Mac 的「邮件」中查看。" : "已打开所选邮件。"
    }
  }

  func check(
    _ scope: MailScope = MailScope(), settings: MailSettings, watch: Bool = false,
    completion: (([[String]]) -> Void)? = nil
  ) {
    if scope != lastScope || settings.limit != range { resetPreview() }
    range = settings.limit
    lastScope = scope
    status = "正在查收最近 \(settings.limit) 封邮件…"
    newIDs = []
    start {
      if let target = scope.target {
        let list = try await self.read(MailRequest(.accounts))
        guard let account = list.first(where: { $0[1].cleaned == target.cleaned }) else {
          self.resetPreview()
          self.account = ""
          throw MailError(-10002)
        }
        if self.account != account[0] {
          self.resetPreview()
          self.lastScope = scope
          self.range = settings.limit
        }
        self.account = account[0]
      }
      guard !self.account.isEmpty else { throw MailError(-10002) }
      var first = true
      var seen = self.knownIDs
      repeat {
        try Task.checkCancellation()
        self.busy = true
        self.nextCheck = nil
        var changed = first
        if !first {
          self.status = "正在检查新邮件…"
          let ids = try await self.read(
            MailRequest(.ids, account: self.account, limit: settings.limit))
          changed = Set(ids.map { $0[0] }) != self.knownIDs
        }
        if changed {
          let request = MailRequest(.list, account: self.account, limit: settings.limit)
          var result: [[String]]
          do { result = try await self.read(request) } catch let error as MailError
            where error.code == -1731
          { result = try await self.read(request) }
          let ids = Set(result.map { $0[0] })
          guard ids.count == result.count else { throw MailError(-1731) }
          let matching = result.filter(scope.includes)
          // Deleting a recent item can bring an old one into the bottom of the window.
          // A new arrival must appear before the first previously seen message.
          let previous = seen ?? ids
          let incoming = Set(
            result.prefix { !previous.contains($0[0]) }.filter(scope.includes).map { $0[0] })
          self.rows = matching
          self.knownIDs = ids
          self.newIDs = incoming
          seen = (seen ?? []).union(ids)
          if !matching.contains(where: { $0[0] == self.selection }) {
            self.selection = ""
            self.message = ""
          }
        }
        self.lastChecked = Date()
        self.busy = false
        if scope.subject != nil && !self.rows.isEmpty {
          self.status = "已匹配测试邮件。"
          completion?(self.rows)
          return
        }
        if !self.newIDs.isEmpty {
          self.status = scope.recipient == nil ? "收到 \(self.newIDs.count) 封新邮件。" : "该地址有新邮件，请核对发件人。"
          completion?(self.rows)
          return
        }
        if !watch {
          self.status =
            scope.subject != nil
            ? "未匹配到测试主题和收件人。请确认已发送，或点「等待测试信」。"
            : scope.recipient == nil
              ? "已读取 \(self.rows.count) 封邮件摘要。"
              : (self.rows.isEmpty
                ? "最近 \(settings.limit) 封里没有此地址的来信。" : "找到 \(self.rows.count) 封匹配邮件。")
          completion?(self.rows)
          return
        }
        self.status =
          scope.subject != nil
          ? "正在等待匹配的测试邮件。" : (scope.recipient == nil ? "正在等待新邮件。" : "等待此地址的新来信。")
        first = false
        let delay = Double(settings.interval) * self.tick
        self.nextCheck = Date().addingTimeInterval(delay)
        try await Task.sleep(for: .seconds(delay))
      } while !Task.isCancelled
    }
    if watch {
      let seconds = Double(settings.minutes * 60) * tick
      let id = requestID
      waitingUntil = Date().addingTimeInterval(seconds)
      deadline = Task { @MainActor [weak self] in
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
        guard let self, self.requestID == id else { return }
        self.invalidate()
        self.status = "等待已到时。请检查垃圾邮件或 Mac 收件箱的同步状态。"
      }
    }
  }
}
