import Foundation

// The helper accepts a closed set of Mail queries. No caller-provided script or file path.
struct MailRequest: Codable, Sendable, Equatable {
  enum Action: Int, Codable, Sendable { case accounts, list, body, ids }
  let action: Action
  var account: String = ""
  var limit: Int = 25
  var messageID: String = "0"
  init(_ action: Action, account: String = "", limit: Int = 25, messageID: String = "0") {
    self.action = action
    self.account = account
    self.limit = [25, 50, 100].contains(limit) ? limit : 25
    self.messageID = messageID
  }
  var script: String {
    let key = account.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(
      of: "\"", with: "\\\"")
    let n = [25, 50, 100].contains(limit) ? limit : 25
    return """
      with timeout of 20 seconds
       return runQuery(\(action.rawValue), "\(key)", \(Int(messageID) ?? 0), \(n))
      end timeout
      on runQuery(modeID, accountID, messageID, maxCount)
       tell application "Mail"
        set rowsOut to {}
        set skippedAccount to false
        repeat with acct in accounts
         if modeID is 0 then
          try
           set addresses to email addresses of acct
           if addresses is not missing value then
            if class of addresses is text then set addresses to {addresses}
            repeat with addr in addresses
             if addr is not missing value and (addr as text) contains "@" then
              set end of rowsOut to {id of acct as text, addr as text}
              exit repeat
             end if
            end repeat
           end if
          on error number errCode
           if errCode is not -1700 and errCode is not -1728 then error number errCode
           set skippedAccount to true
          end try
         else if (id of acct as text) is accountID then
          repeat with boxRef in mailboxes of acct
           if (name of boxRef as text) is in {"INBOX", "收件箱", "收件匣", "Inbox"} then
            if modeID is 2 then
             set msg to first message of boxRef whose id is messageID
             set bodyText to content of msg as text
             if length of bodyText > 50000 then set bodyText to (text 1 thru 50000 of bodyText) & "…"
             return {{bodyText}}
            end if
            set n to count of messages of boxRef
            if n > maxCount then set n to maxCount
            if n is 0 then return {}
            if modeID is 3 then
             try
              set itemIDs to id of messages 1 thru n of boxRef
              repeat with k in itemIDs
               set end of rowsOut to {k as text}
              end repeat
              return rowsOut
             on error
              set rowsOut to {}
             end try
            end if
            repeat with j from 1 to n
             set msg to message j of boxRef
             set theID to id of msg as text
             if modeID is 3 then
              set end of rowsOut to {theID}
             else
              set toText to ""
              try
               set recipientsList to address of every to recipient of msg
               repeat with a in recipientsList
                if toText is not "" then set toText to toText & ", "
                set toText to toText & (a as text)
               end repeat
              end try
              set titleText to subject of msg
              if titleText is missing value then set titleText to ""
              set fromText to sender of msg
              if fromText is missing value then set fromText to ""
              if theID is not (id of msg as text) then error number -1731
              set end of rowsOut to {theID, titleText as text, fromText as text, date received of msg as text, toText}
             end if
            end repeat
            return rowsOut
           end if
          end repeat
          error number -1728
         end if
        end repeat
        if modeID is not 0 then error number -1728
        if skippedAccount and rowsOut is {} then error number -1700
        return rowsOut
       end tell
      end runQuery
      """
  }
  var columns: Int { [2, 5, 1, 1][action.rawValue] }
}

struct MailReply: Codable, Sendable {
  var rows: [[String]] = []
  var failure: Int? = nil
}

#if MAIL_READER
  // NSAppleScript executes on this process's main thread. A pipe returns the response only
  // to the parent. There are no cache files, mail logs, or network connections here.
  @main struct MailReader {
    static func process(_ request: MailRequest) -> MailReply {
      guard request.account.utf8.count <= 512,
        request.account.rangeOfCharacter(from: .controlCharacters) == nil,
        request.action == .accounts || !request.account.isEmpty,
        request.action != .body || (Int(request.messageID) ?? 0) > 0
      else { return MailReply(failure: -10101) }
      var err: NSDictionary?
      #if MAIL_FIXTURE
        let query = Fixture.query(request)
      #else
        let query = request.script
      #endif
      guard let result = NSAppleScript(source: query)?.executeAndReturnError(&err), err == nil
      else {
        let code = (err?[NSAppleScript.errorNumber] as? Int) ?? -1
        return MailReply(failure: code)
      }
      var data = [[String]]()
      for i in 0..<result.numberOfItems {
        guard let r = result.atIndex(i + 1), r.numberOfItems == request.columns else {
          return MailReply(failure: -10102)
        }
        data.append((0..<r.numberOfItems).map { r.atIndex($0 + 1)?.stringValue ?? "" })
      }
      return MailReply(rows: data)
    }
    static func main() {
      // The parent must be the adjacent application, never a shell invoking the helper.
      var parent = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
      guard proc_pidpath(getppid(), &parent, UInt32(parent.count)) > 0,
        let executable = Bundle.main.executableURL?.resolvingSymlinksInPath()
      else { exit(2) }
      let expected = executable.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("MacOS/注册助手")
      guard
        URL(fileURLWithPath: String(cString: parent)).resolvingSymlinksInPath().path
          == expected.path
      else { exit(2) }
      guard
        let request = try? JSONDecoder().decode(
          MailRequest.self, from: FileHandle.standardInput.readDataToEndOfFile()),
        let data = try? JSONEncoder().encode(process(request))
      else { exit(3) }
      FileHandle.standardOutput.write(data)
    }
  }
#endif
