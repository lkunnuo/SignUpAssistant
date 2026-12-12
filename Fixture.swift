#if MAIL_FIXTURE
  import Foundation

  // Compiled exclusively into build/FixtureReader. Replace Mail's object graph with local
  // AppleScript records, leaving response construction and the process boundary intact.
  enum Fixture {
    static func query(_ request: MailRequest) -> String {
      let source = request.script
        .replacingOccurrences(
          of: "tell application \"Mail\"",
          with: """
            using terms from application "Mail"
              set accountsFixture to {{id:"empty", email addresses:missing value}, {id:"sample", email addresses:{"reader@example.org"}}, {id:"second", email addresses:"other@example.org"}}
              set inboxFixture to {{name:"Inbox"}}
              set testMsg to {id:12345, subject:"示例主题", sender:"Sample", date received:current date, content:"合成正文"}
              set testMessages to {testMsg}
            """
        )
        .replacingOccurrences(of: "end tell", with: "end using terms from")
        .replacingOccurrences(of: "acct in accounts", with: "acct in accountsFixture")
        .replacingOccurrences(of: "boxRef in mailboxes of acct", with: "boxRef in inboxFixture")
        .replacingOccurrences(
          of: "first message of boxRef whose id is messageID", with: "item 1 of testMessages"
        )
        .replacingOccurrences(of: "count of messages of boxRef", with: "count of testMessages")
        .replacingOccurrences(of: "id of messages 1 thru n of boxRef", with: "{12345}")
        .replacingOccurrences(of: "message j of boxRef", with: "item j of testMessages")
        .replacingOccurrences(
          of: "address of every to recipient of msg",
          with: "{\"reader+test@example.org\", \"other@example.org\"}")
      precondition(!source.lowercased().contains("tell ") && source.contains("using terms from"))
      return source
    }
  }
#endif
