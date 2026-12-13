#if QUICKALIAS_TESTS
  import Foundation
  import SwiftUI
  import WebKit
  import Security

  @main struct Tests {
    @MainActor static func main() async throws {
      guard let suiteID = Bundle.main.bundleIdentifier,
        suiteID.hasPrefix("app.signupassistant.tests.")
      else { fatalError("Use test.sh with a clean domain") }
      defer { UserDefaults.standard.removePersistentDomain(forName: suiteID) }
      let options = Options.shared
      var notifications = 0
      let changes = options.objectWillChange.sink { _ in notifications += 1 }
      options.mailLimit = 100
      options.mailInterval = 20
      options.mailMinutes = 5
      options.theme = 2
      options.launch = 2
      options.defaultEmail = "reader@example.org"
      precondition(Options().mailPolicy == MailSettings(limit: 100, interval: 20, minutes: 5))
      precondition(options.scheme == .dark && notifications >= 6)
      options.reset()
      precondition(
        options.mailPolicy == MailSettings() && options.defaultEmail.isEmpty && options.launch == 0
          && options.scheme == nil)
      changes.cancel()
      print("PASS · isolated preferences, change notifications, persistence and reset")
      try await MailChecks.run()
      let tg = "example@gmail.com"
      precondition(GmailPlus.base(" Ex.Ample+books@gmail.com ") == "ex.ample@gmail.com")
      precondition(GmailPlus.base("non@gmail.com.example") == nil)
      precondition(GmailPlus.base("reader@example.com") == nil)
      precondition(GmailPlus.base("+bad@gmail.com") == nil)
      precondition(
        GmailPlus.mailboxes(["", "ex.ample+books@gmail.com", tg, "second@gmail.com"]) == [
          "ex.ample@gmail.com", "second@gmail.com",
        ])
      let existingPlus = Entry(
        email: "ex.ample+BOOKS@gmail.com", target: tg, purpose: "", method: "Gmail +")
      var candidates = ["books", "awsquick", "previous", "newlabel"].makeIterator()
      let unique = GmailPlus.label(
        excluding: "PREVIOUS", saved: [existingPlus], random: { candidates.next()! })
      precondition(unique == "newlabel")
      let automatic = GmailPlus.label(excluding: "", saved: [existingPlus])
      let rerolled = GmailPlus.label(excluding: automatic, saved: [existingPlus])
      precondition(automatic.count == 8 && rerolled.count == 8 && automatic != rerolled)
      precondition(build(tg, automatic, "Gmail +") == "example+" + automatic + "@gmail.com")
      precondition(!LessonHit.results("生成加号邮箱").isEmpty)
      print(
        "PASS · Gmail + automatic label, changing label, existing tags, address normalization and exclusions"
      )
      let a = quickEntry(tg, "", [])!
      precondition(a.email == "example+awsquick@gmail.com")
      precondition(quickEntry("Ex.ample@gmail.com", "", [a])?.id == a.id)
      precondition(quickEntry("example+work@gmail.com", "", []) == nil)
      precondition(build(tg, "mycat", "Gmail +") == "example+mycat@gmail.com")
      precondition(build(tg, "my cat", "Gmail +").isEmpty)
      precondition(build(tg, "abc@sample.example", "自有域名") == "abc@sample.example")
      precondition(build(tg, "alpha@name.example", "Addy.io") == "alpha@name.example")
      let rows = [
        ["4", "test", "name", "date", "example+work@gmail.com"],
        ["5", "test", "name", "date", "example+work@gmail.com, " + a.email],
      ]
      let found = discover(rows, tg, [a])
      precondition(found.count == 1 && found[0].state == "已收信")
      var test = found[0]
      test.subject = "test"
      precondition(test.matches(rows, tg))
      precondition(!test.matches(rows, "other@gmail.com"))
      precondition(
        !test.matches([["4", "test", "name", "date", "example+different@gmail.com"]], tg))
      let raw = String(decoding: try JSONEncoder().encode([a, test]), as: UTF8.self)
      let updated = Entry.markingRegistered(a.email, in: raw)!
      let result = try JSONDecoder().decode([Entry].self, from: Data(updated.utf8))
      precondition(
        result.count == 2 && result[0].id == a.id && result[0].state == "已注册"
          && result[0].first != nil)
      precondition(result[1].subject == "test" && result[1].state == "已收信")
      precondition(Entry.markingRegistered("no@example.com", in: raw) == nil)
      precondition(Entry.markingRegistered(a.email, in: "malformed") == nil)
      precondition(Workspace.shared.page == .sites)
      precondition(Page.allCases.map { $0.topic } == [.sites, .aliases, .inbox, .library])
      precondition(GuideTopic.allCases.count == 14)
      var practice = Practice()
      for item in Practice.Stage.allCases {
        precondition(!item.title.isEmpty && !item.hint.isEmpty && practice.stage == item)
        if item == .email {
          practice.showChoices()
          precondition(practice.picking)
        }
        if item == .inbox {
          practice.chooseMailbox(Practice.alias)
          precondition(practice.stage == .inbox && !practice.mistake.isEmpty)
          practice.chooseMailbox(Practice.original)
        } else if item == .code {
          practice.chooseCode("4862")
          precondition(practice.stage == .code && !practice.mistake.isEmpty)
          practice.chooseCode(Practice.exampleCode)
        } else {
          practice.advance(item)
        }
        precondition(practice.mistake.isEmpty && !practice.picking)
      }
      precondition(practice.stage == .finished)
      for _ in 1...12 { practice.back() }
      precondition(practice.stage == .site)
      for (query, expected) in [
        "苹果邮箱": "apple.open", "收不到验证码": "apple.nothing", "授权失败": "apple.denied",
        "虚拟邮箱": "virtual.route", "Gmail +": "virtual.gmail",
      ] {
        precondition(LessonHit.results(query).first?.feature.id == expected, query)
      }
      precondition(LessonHit.results("   ").isEmpty && LessonHit.results("emptyzzz").isEmpty)
      precondition(LessonHit.results("转发").contains { $0.feature.id == "virtual.forward" })
      print(
        "PASS · offline practice, incorrect answer recovery, backtracking and Chinese help search")
      let lessons = AboutSection.allCases.flatMap(\.lessons)
      precondition(lessons.count == 9 && Set(lessons.map(\.id)).count == lessons.count)
      precondition(LessonHit.results("关于注册助手").contains { $0.feature.id == "main.about" })
      for lesson in lessons {
        precondition(!lesson.title.isEmpty && !lesson.detail.isEmpty)
        precondition(NSImage(systemSymbolName: lesson.icon, accessibilityDescription: nil) != nil)
        precondition(lesson.topic.features.contains { $0.id == lesson.step && $0.example != nil })
      }
      print("PASS · Chinese About sections, nine illustrated destinations and guide search")
      let chapters = GuideTopic.allCases
      for t in chapters {
        precondition(
          NSImage(systemSymbolName: t.symbol, accessibilityDescription: nil) != nil, t.symbol)
        precondition(t.features.count >= 2 && Set(t.features.map(\.id)).count == t.features.count)
        for feature in t.features {
          guard let example = feature.example else { preconditionFailure("Missing " + feature.id) }
          precondition(
            !feature.body.isEmpty && !feature.title.isEmpty && !example.rows.isEmpty
              && !example.check.isEmpty)
          for part in example.rows.flatMap({ $0 }) {
            switch part {
            case .action(_, let icon), .symbol(let icon, _):
              if !icon.isEmpty {
                precondition(
                  NSImage(systemSymbolName: icon, accessibilityDescription: nil) != nil, icon)
              }
            default: break
            }
          }
        }
      }
      precondition(Set(Brand.allCases.map(\.initials)).count == 6)
      for preset in Website.presets { precondition(Brand(domain: preset.id) != nil, preset.id) }
      precondition(Brand(domain: "github.com.example.org") == nil)
      print(
        "PASS · \(chapters.count) chapters, \(chapters.flatMap(\.features).count) illustrated steps, symbols and six preset initials"
      )
      precondition(valid("a+b@sample.example"))
      precondition(!valid("a@bad@site.org") && !valid("a@sample.example:443"))
      precondition(build("hello@sample.example", "", "普通邮箱") == "hello@sample.example")
      precondition(build("hello@sample.example", "tag", "Gmail +") == "")
      precondition(
        build("hello@sample.example", "help@alias.example", "Addy.io") == "help@alias.example")
      for length in [12, 20, 32, 64] {
        for special in [false, true] {
          for _ in 0..<12 {
            let word = newSecret(length: length, symbols: special)
            precondition(
              word.count == length && word.contains(where: \.isLowercase)
                && word.contains(where: \.isUppercase) && word.contains(where: \.isNumber)
                && word.contains(where: { !$0.isLetter && !$0.isNumber }) == special)
          }
        }
      }
      precondition(
        WebAddress.domain(WebAddress.parse(" Https://EXAMPLE.ORG:443/path?x=1 ")) == "example.org")
      precondition(
        WebAddress.domain(WebAddress.parse("example.org:9443/signup")) == "example.org:9443")
      precondition(WebAddress.publicLink("https://example.org/access?code=private") == nil)
      for bad in [
        "", "file:///a", "javascript:alert(1)", "http://example.org", "ftp://example.org",
        "https://user:password@example.org", "https://good.example@bad.example",
        "https://example.org:65536", "localhost", "a..b.com", "example.org:",
        "https://a.example\\@b.example",
        "https://example.org%40site.net", "https://exa mple.org", "//example.org",
      ] {
        precondition(WebAddress.parse(bad) == nil, "Unexpected URL: " + bad)
      }
      precondition(Website.presets.allSatisfy(\.valid))
      let suite = "app.sitenest.qa." + UUID().uuidString
      let prefs = UserDefaults(suiteName: suite)!
      defer { prefs.removePersistentDomain(forName: suite) }
      let icons = LocalIcons(prefs)
      let small = LocalIcons.thumbnail(
        URL(fileURLWithPath: "Assets/AppIcon.icon/Assets/Cloud02A.png"))!
      icons.save(small, for: "example.org")
      precondition(icons.get("example.org") == small && icons.get("example.com") == nil)
      icons.save(nil, for: "example.org")
      precondition(icons.get("example.org") == nil)
      for size in [
        CGSize(width: 920, height: 636), CGSize(width: 1100, height: 700),
        CGSize(width: 526, height: 464),
      ] {
        for x in [CGFloat(20), size.width / 2, size.width - 85] {
          for y in [CGFloat(25), size.height / 2, size.height - 60] {
            let box = CoachPlacement(in: size, anchor: CGRect(x: x, y: y, width: 66, height: 26))
            precondition(
              CGRect(origin: .zero, size: size).contains(box.card)
                && !box.card.intersects(box.focus))
          }
        }
      }
      print("PASS · custom icon save, restore and guide layout bounds")
      let dir = Directory(prefs)
      let custom = Website(
        title: "Test", signup: WebAddress.parse("test.example/register")!, login: nil)
      dir.save(custom)
      dir.save(custom)
      precondition(Directory(prefs).sites.count == Website.presets.count + 1)
      dir.remove(Website.quick.id)
      precondition(Directory(prefs).site(Website.quick.id) == nil)
      dir.restore()
      precondition(dir.site(Website.quick.id) != nil && dir.site(custom.id) == custom)
      prefs.set(Data("invalid".utf8), forKey: "sites.v2")
      let damaged = Directory(prefs)
      damaged.restore()
      precondition(
        !damaged.warning.isEmpty && prefs.data(forKey: "sites.v2") == Data("invalid".utf8))
      print("PASS · URL validation, presets, persistence, corrupted data and passwords")
      prefs.set([tg, tg.uppercased()], forKey: "accounts.v1")
      prefs.set(raw, forKey: "aliases.v1")
      let vault = FakeVault()
      vault.items[tg] = Credential(name: "legacy", password: "old")
      let library = Library(prefs, vault: vault)
      let original = library.accounts[0]
      precondition(library.accounts.count == 1 && original.legacy && original.key == tg)
      precondition(Library(prefs, vault: vault).accounts == [original])
      vault.issue = errSecAuthFailed
      precondition(
        !library.store(
          domain: "a.example", identifier: a.email, name: "A", password: "secretA",
          passwordless: false))
      precondition(prefs.string(forKey: "aliases.v1") == raw && library.accounts == [original])
      vault.issue = nil
      precondition(
        library.store(
          domain: "a.example", identifier: a.email, name: "A", password: "secretA",
          passwordless: false))
      let first = library.find("a.example", a.email)!
      precondition(prefs.string(forKey: "aliases.v1")!.contains("已注册"))
      precondition(
        library.store(
          domain: "b.example", identifier: a.email, name: "B", password: "secretB",
          passwordless: false))
      precondition(
        library.store(
          domain: "a.example", identifier: tg, name: "OTP", password: "", passwordless: true))
      precondition(
        library.store(
          domain: "a.example", identifier: a.email.uppercased(), name: "A", password: "fresh",
          passwordless: false))
      precondition(library.find("a.example", a.email)?.id == first.id)
      precondition(vault.read(first.key)?.password == "fresh")
      let second = library.find("b.example", a.email)!
      precondition(vault.read(second.key)?.password == "secretB")
      precondition(
        !library.store(
          domain: "a.example", identifier: a.email, name: "n", password: "", passwordless: true))
      precondition(
        library.store(
          domain: Website.quick.id, identifier: tg, name: "v8", password: "v8secret",
          passwordless: false))
      precondition(
        vault.read(tg)?.password == "old" && library.find(Website.quick.id, tg)?.legacy == false)
      precondition(library.accounts.count == 4)
      let index = prefs.data(forKey: "accounts.v2")!
      precondition(!String(decoding: index, as: UTF8.self).contains("v8secret"))
      vault.issue = errSecAuthFailed
      library.remove(second)
      precondition(library.accounts.count == 4)
      vault.issue = nil
      library.remove(second)
      precondition(
        Library(prefs, vault: vault).accounts.count == 3
          && vault.read(first.key)?.password == "fresh")
      precondition(LoginKind.phone.normalize("abc") == nil)
      precondition(LoginKind.username.normalize("abc def") == nil)
      precondition(
        library.store(
          domain: "a.example", identifier: "+1 202-555-0134", kind: .phone, name: "Test",
          password: "", passwordless: true))
      let phone = library.find("a.example", "+12025550134", kind: .phone)!
      precondition(vault.read(phone.key)?.identifier == "+12025550134")
      precondition(
        library.store(
          domain: "a.example", identifier: "TestUser", kind: .username, name: "", password: "P",
          passwordless: false))
      let person = library.find("a.example", "TestUser", kind: .username)!
      precondition(vault.read(person.key)?.name == "TestUser")
      let privateIndex = String(decoding: prefs.data(forKey: "accounts.v2")!, as: UTF8.self)
      precondition(!privateIndex.contains("+12025550134") && !privateIndex.contains("TestUser"))
      precondition(Library(prefs, vault: vault).accounts.count == 5)
      prefs.set(Data([0, 1, 2]), forKey: "accounts.v2")
      let broken = Library(prefs, vault: vault)
      precondition(
        !broken.warning.isEmpty
          && !broken.store(
            domain: "test.example", identifier: tg, name: "", password: "p", passwordless: false)
      )
      precondition(prefs.data(forKey: "accounts.v2") == Data([0, 1, 2]))
      print("PASS · email, phone, username and masked index")
      print("PASS · legacy migration, account isolation, passwordless, write failures and deletion")
      if CommandLine.arguments.contains("--keychain") {
        try checkVault()
      }
      if CommandLine.arguments.contains("--web") { try await checkWeb() }
      if CommandLine.arguments.contains("--guide") { try await GuideExport.run() }
      print("All requested checks passed.")
    }
    static func checkVault() throws {
      let v = Vault(service: "app.sitenest.qa." + UUID().uuidString)
      let key = UUID().uuidString
      defer { _ = v.delete(key) }
      precondition(v.save(key, Credential(name: "Example", password: "sample-A")) == errSecSuccess)
      precondition(v.read(key)?.password == "sample-A")
      precondition(v.save(key, Credential(name: "Example", password: "sample-B")) == errSecSuccess)
      precondition(v.read(key)?.password == "sample-B")
      precondition(v.delete(key) == errSecSuccess && v.read(key) == nil)
      print("PASS · temporary isolated macOS Keychain item")
    }
    @MainActor static func checkWeb() async throws {
      _ = NSApplication.shared
      let config = WKWebViewConfiguration()
      config.websiteDataStore = .nonPersistent()
      let w = WKWebView(frame: .init(x: 0, y: 0, width: 900, height: 650), configuration: config)
      let window = NSWindow(
        contentRect: w.frame, styleMask: [.borderless], backing: .buffered, defer: false)
      window.contentView = w
      window.setFrameOrigin(.init(x: -10000, y: -10000))
      window.orderFrontRegardless()
      let url = URL(string: "https://signup.example/join")!
      let markup = """
        <!doctype html><body>
        <form method="post" onsubmit="window.didSubmit=true; return false;">
        <input type=email id=email><input autocomplete=username>
        <input type=password autocomplete=new-password>
        <input type=password autocomplete=new-password>
        <input type=text autocomplete=one-time-code name=otp>
        <input type=tel autocomplete=tel>
        <input type=tel name="otp" autocomplete=one-time-code>
        <input type=email value=existing><input type=email style="display:none">
        <input type=email readonly><input type=email disabled>
        <button type=submit>Signup</button>
        </form>
        <form action="https://other.example/send"><input type=email></form>
        <form><input type=password autocomplete=current-password></form>
        <iframe srcdoc="<input type=email>"></iframe>
        </body>
        """
      w.loadHTMLString(markup, baseURL: url)
      for _ in 0..<120 {
        try await Task.sleep(for: .milliseconds(100))
        if !w.isLoading && w.url != nil { break }
      }
      let other = try await FormFill.apply(
        w, domain: "other.example", email: "n@example.org", username: "user", password: "secret")
      precondition(other == -1)
      let count = try await FormFill.apply(
        w, domain: "signup.example", email: "n@example.org", username: "user",
        password: "test'\"\\123")
      precondition(
        count == 4,
        "Expected four synthetic inputs. count=\(count), url=\(String(describing:w.url))")
      let tel = try await FormFill.apply(
        w, domain: "signup.example", email: "", username: "", password: "", phone: "+12025550134")
      precondition(tel == 1)
      let verify =
        try await w.evaluateJavaScript(
          """
          [...document.querySelectorAll('input')].map(e=>e.value).concat([String(!!window.didSubmit), document.querySelector('iframe').contentDocument.querySelector('input').value])
          """) as! [String]
      precondition(
        verify == [
          "n@example.org", "user", "test'\"\\123", "test'\"\\123", "", "+12025550134", "",
          "existing", "", "", "", "", "", "false", "",
        ])
      let retry = try await FormFill.apply(
        w, domain: "signup.example", email: "new@example.org", username: "other", password: "new")
      precondition(retry == 0)
      print(
        "PASS · offline WebKit registration form, no overwrites, no submission, cross-origin/OTP/iframe exclusions"
      )
      window.orderOut(nil)
    }
  }

  final class FakeVault: SecretStore {
    var items = [String: Credential]()
    var issue: OSStatus?
    func save(_ key: String, _ item: Credential) -> OSStatus {
      if let issue { return issue }
      items[key] = item
      return errSecSuccess
    }
    func read(_ key: String) -> Credential? { items[key] }
    func delete(_ key: String) -> OSStatus {
      if let issue { return issue }
      items.removeValue(forKey: key)
      return errSecSuccess
    }
  }
#endif
