import SwiftUI

// An isolated exercise. There is no connection to Workspace, Mail, WebKit, or the keychain.
struct Practice {
  enum Stage: Int, CaseIterable {
    case site, email, open, password, fill, send, inbox, code, submit, save, confirm, finished
    var title: String {
      switch self {
      case .site: "选择要注册的网站"
      case .email: "选择给网站使用的邮箱"
      case .open: "检查网址和邮箱"
      case .password: "给新网站准备一个密码"
      case .fill: "把资料填到网页上"
      case .send: "请网站发送验证码"
      case .inbox: "该去哪个邮箱查信？"
      case .code: "把最新验证码填回网站"
      case .submit: "亲自完成提交"
      case .save: "注册成功后，再保存资料"
      case .confirm: "最后核对一次"
      case .finished: "你已经走完一次注册流程"
      }
    }
    var hint: String {
      switch self {
      case .site: "点「读书角」卡片，把它的注册入口带到网址栏。"
      case .email: "点「地址簿」，选示例中的 Gmail 加号别名。实际使用时也可以直接填写自己的常用邮箱。"
      case .open: "核对网站是 books.example，邮箱带有 +books，然后点「开始注册」。"
      case .password: "点「生成 20 位密码」。不要在这里填写邮箱密码。"
      case .fill: "点「填写本页」。这一步只填空白输入框，不会提交。"
      case .send: "现在轮到网页上的按钮了。点「发送验证码」，练习会显示一封示例邮件。"
      case .inbox: "注册用的地址带 +books，但信会寄到原来的 Gmail。请选择能登录的真实收件箱。"
      case .code: "对照示例邮件，点选相同的四位数字。实际使用时，应在官网手动输入刚收到的验证码。"
      case .submit: "检查各项内容后点网页上的「创建账号」。在实际网站上，请先阅读条款，再自己决定是否提交。"
      case .save: "网站已提示成功。回到注册助手，点左侧的「保存到账号库」。"
      case .confirm: "确认网站和账号无误后点「确认保存」。真实注册时，这一步才会写入本机。"
      case .finished: "记住三件事。网站填写别名，原邮箱收信，看到网站注册成功后再保存。"
      }
    }
  }
  var stage: Stage = .site
  var mistake = ""
  var picking = false
  mutating func showChoices() { if stage == .email { picking.toggle() } }
  static let alias = "mina+books@gmail.com"
  static let original = "mina@gmail.com"
  static let site = "books.example"
  static let exampleCode = "4826"
  mutating func advance(_ expected: Stage) {
    guard stage == expected, let next = Stage(rawValue: expected.rawValue + 1) else { return }
    mistake = ""
    picking = false
    stage = next
  }
  mutating func chooseMailbox(_ address: String) {
    guard stage == .inbox else { return }
    if address == Self.original {
      advance(.inbox)
    } else {
      mistake = "加号别名没有单独的收件箱。请选不带 +books 的原邮箱。"
    }
  }
  mutating func chooseCode(_ value: String) {
    guard stage == .code else { return }
    if value == Self.exampleCode { advance(.code) } else { mistake = "数字顺序不同。请再看上方邮件里的四位数字。" }
  }
  mutating func back() {
    guard let previous = Stage(rawValue: stage.rawValue - 1) else { return }
    mistake = ""
    picking = false
    stage = previous
  }
}

struct PracticeView: View {
  @State var session = Practice()
  let exit: () -> Void
  @Environment(\.colorScheme) private var scheme
  var stage: Practice.Stage { session.stage }
  var number: Int { stage.rawValue }
  var count: Int { Practice.Stage.finished.rawValue }
  var accent: Color { scheme == .dark ? Color(red: 0.45, green: 0.74, blue: 1) : ocean }
  func button(_ title: String, _ expected: Practice.Stage, _ icon: String) -> some View {
    Button {
      session.advance(expected)
    } label: {
      Label(title, systemImage: icon).padding(.horizontal, 4)
    }.buttonStyle(.borderedProminent).controlSize(.large).disabled(stage != expected)
  }
  func line(_ title: String, _ value: String) -> some View {
    HStack(spacing: 10) {
      Text(title).foregroundStyle(.secondary)
      Spacer(minLength: 4)
      Text(value).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.82)
    }.padding(.horizontal, 14).frame(height: 37).background(
      .primary.opacity(0.05), in: .rect(cornerRadius: 10))
  }
  var selection: some View {
    VStack(spacing: 13) {
      line("注册网址", stage == .site ? "请选择网站" : "https://books.example/signup")
      HStack {
        line("邮箱", stage == .open ? Practice.alias : "从地址簿选择")
        Button {
          session.showChoices()
        } label: {
          Label("地址簿", systemImage: "book.closed")
        }.fixedSize().controlSize(.large).disabled(stage != .email)
          .overlay(
            Capsule().stroke(stage == .email && !session.picking ? accent : .clear, lineWidth: 2)
              .allowsHitTesting(false))
      }
      if session.picking {
        Button {
          session.advance(.email)
        } label: {
          HStack(spacing: 11) {
            Image(systemName: "at").font(.title2).foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 4) {
              Text(Practice.alias).font(.headline)
              Text("收件至 " + Practice.original).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Text("选用").fontWeight(.semibold).foregroundStyle(accent)
          }.padding(.horizontal, 16).frame(height: 62)
            .background(accent.opacity(0.08), in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent, lineWidth: 1.6))
        }.buttonStyle(.plain)
      } else {
        HStack {
          Button {
            session.advance(.site)
          } label: {
            HStack(spacing: 10) {
              Image(systemName: "books.vertical.fill").font(.title).foregroundStyle(accent)
              VStack(alignment: .leading, spacing: 2) {
                Text("读书角").font(.headline)
                Text(Practice.site).foregroundStyle(.secondary)
              }
            }.padding(11).frame(width: 172).background(
              accent.opacity(0.08), in: .rect(cornerRadius: 12)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 12).stroke(
                stage == .site ? accent : .clear, lineWidth: 2))
          }.buttonStyle(.plain).disabled(stage != .site)
          Spacer()
          button("开始注册", .open, "arrow.right")
        }
      }
    }
  }
  var form: some View {
    HStack(spacing: 16) {
      VStack(spacing: 10) {
        Label("注册资料", systemImage: "sidebar.left").font(.headline)
        Text(Practice.alias).font(.callout)
        if stage == .password {
          button("生成 20 位密码", .password, "key")
        } else {
          Text("••••••••").monospaced()
          button("填写本页", .fill, "square.and.pencil")
        }
      }.frame(maxWidth: .infinity)
      Divider().frame(height: 154)
      VStack(spacing: 9) {
        Label(Practice.site, systemImage: "globe").font(.headline)
        if stage == .send {
          Text(Practice.alias).font(.callout.weight(.medium)).lineLimit(1).minimumScaleFactor(0.88)
            .frame(maxWidth: .infinity).frame(height: 37).background(
              .primary.opacity(0.05), in: .rect(cornerRadius: 10)
            )
            .accessibilityLabel("网页邮箱 " + Practice.alias)
        } else {
          line("邮箱", "待填")
        }
        line("密码", stage == .send ? "••••••••" : "待填")
        button("发送验证码", .send, "paperplane")
      }.frame(maxWidth: .infinity)
    }
  }
  @ViewBuilder var task: some View {
    switch stage {
    case .site, .email, .open: selection
    case .password, .fill, .send: form
    case .inbox:
      VStack(spacing: 15) {
        line("网站发送至", Practice.alias)
        ForEach([Practice.alias, Practice.original], id: \.self) { address in
          Button {
            session.chooseMailbox(address)
          } label: {
            Label(address, systemImage: "tray").frame(width: 230)
          }.controlSize(.large)
        }
      }
    case .code:
      VStack(spacing: 14) {
        line("示例收件箱", Practice.original)
        Label("读书角发来验证邮件，示例验证码为 " + Practice.exampleCode, systemImage: "envelope.open").font(
          .headline)
        HStack(spacing: 14) {
          ForEach(["4862", Practice.exampleCode, "4286"], id: \.self) { value in
            Button(value) { session.chooseCode(value) }.monospacedDigit().controlSize(.large)
          }
        }
      }
    case .submit:
      VStack(spacing: 12) {
        line("网站账号", Practice.alias)
        line("示例验证码", Practice.exampleCode)
        button("创建账号", .submit, "person.crop.circle.badge.plus")
      }
    case .save:
      HStack(spacing: 17) {
        button("保存到账号库", .save, "key.fill")
        Divider().frame(height: 114)
        VStack(spacing: 10) {
          Image(systemName: "checkmark.circle.fill").font(.system(size: 32)).foregroundStyle(.green)
          Text("读书角 · 注册成功").font(.headline)
        }.frame(maxWidth: .infinity)
      }
    case .confirm:
      VStack(spacing: 12) {
        line("网站", Practice.site)
        line("注册邮箱", Practice.alias)
        button("确认保存", .confirm, "checkmark")
      }
    case .finished:
      VStack(spacing: 12) {
        Image(systemName: "checkmark.seal.fill").font(.system(size: 49)).foregroundStyle(.green)
        Text("练习完成").font(.title2.bold())
        Text("没有注册真实账号，也没有保存任何资料。").foregroundStyle(.secondary)
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Label("模拟注册", systemImage: "graduationcap.fill").font(.title2.bold())
        Text("\(min(number+1,count)) / \(count)").monospacedDigit().foregroundStyle(.secondary)
        Spacer()
        Button("返回图解", action: exit)
      }
      ProgressView(value: Double(min(number + 1, count)), total: Double(count))
      Text(stage.title).font(.system(size: 18, weight: .bold))
      Text(stage.hint).font(.system(size: 14)).lineSpacing(4).fixedSize(
        horizontal: false, vertical: true)
      task.padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 192).surface(17)
      if !session.mistake.isEmpty {
        Label(session.mistake, systemImage: "lightbulb").foregroundStyle(accent)
      } else {
        Label("全程离线，只用示例资料，无需登录或授权。", systemImage: "lock.shield").foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
      HStack {
        Button("重新练习") { session = Practice() }.buttonStyle(.link)
        Spacer()
        if stage == .finished {
          Button("回到使用指南", action: exit).buttonStyle(.borderedProminent)
        } else {
          Button("上一步") { session.back() }.disabled(stage == .site)
        }
      }.controlSize(.large)
    }.frame(maxWidth: 616).padding(.horizontal, 20).padding(.vertical, 18).frame(
      maxWidth: .infinity)
  }
}
