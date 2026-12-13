import SwiftUI

@MainActor final class Options: ObservableObject {
  static let shared = Options()
  @AppStorage("prefs.hideBasics") var hideBasics = false
  @AppStorage("prefs.theme") var theme = 0
  @AppStorage("prefs.launch") var launch = 0
  @AppStorage("prefs.external") var external = false
  @AppStorage("prefs.email") var defaultEmail = ""
  @AppStorage("prefs.length") var length = 20
  @AppStorage("prefs.symbols") var symbols = true
  @AppStorage("prefs.timeout") var timeout = 45
  @AppStorage("prefs.fill") var fill = true
  @AppStorage("prefs.mailLimit") var mailLimit = 25
  @AppStorage("prefs.mailInterval") var mailInterval = 10
  @AppStorage("prefs.mailMinutes") var mailMinutes = 3
  var mailPolicy: MailSettings {
    MailSettings(limit: mailLimit, interval: mailInterval, minutes: mailMinutes)
  }
  var scheme: ColorScheme? { theme == 1 ? .light : theme == 2 ? .dark : nil }
  func reset() {
    mailLimit = 25
    mailInterval = 10
    mailMinutes = 3
    hideBasics = false
    theme = 0
    launch = 0
    external = false
    defaultEmail = ""
    length = 20
    symbols = true
    timeout = 45
    fill = true
  }
}

struct Preferences: View {
  @Environment(\.openWindow) private var openWindow
  @ObservedObject var options = Options.shared
  @ObservedObject var directory = Directory.shared
  @State private var tab = 0
  @State private var reset = false
  @AppStorage("aliases.v1") var raw = "[]"
  @State private var email = ""
  private var entries: [Entry] {
    (try? JSONDecoder().decode([Entry].self, from: Data(raw.utf8))) ?? []
  }
  var general: some View {
    Form {
      Section("外观与启动") {
        Picker("外观", selection: $options.theme) {
          Text("跟随系统").tag(0)
          Text("浅色").tag(1)
          Text("深色").tag(2)
        }.pickerStyle(.segmented).spot("settings.theme")
        Picker("启动时显示", selection: $options.launch) {
          ForEach(Page.allCases) { page in Text(page.topic.name).tag(page.rawValue) }
        }.spot("settings.launch")
      }
      Section("注册偏好") {
        Picker("打开网站", selection: $options.external) {
          Text("内置浏览器").tag(false)
          Text("系统浏览器").tag(true)
        }.spot("settings.browser")
        HStack {
          TextField("默认邮箱", text: $email, prompt: Text("每次手动填写"))
            .onSubmit { applyEmail() }
          if !entries.isEmpty {
            Menu {
              ForEach(entries) { e in Button(e.email) { email = e.email } }
            } label: {
              Image(systemName: "at.circle")
            }.menuStyle(.borderlessButton).frame(width: 32)
          }
          Button("应用") { applyEmail() }.disabled(email == options.defaultEmail || !canApply)
        }.spot("settings.email")
        if !canApply {
          Text("请输入有效邮箱，或留空以取消默认值。").foregroundStyle(.orange)
        } else {
          Text("应用后更新注册首页。清空后点「应用」可取消默认邮箱。").font(.callout).foregroundStyle(.secondary)
        }
        Toggle(
          "首页显示新手教程入口",
          isOn: Binding(get: { !options.hideBasics }, set: { options.hideBasics = !$0 })
        ).spot("settings.basics")
      }
    }.formStyle(.grouped)
  }
  var canApply: Bool { email.cleaned.isEmpty || valid(email.cleaned) }
  func applyEmail() {
    guard canApply else { return }
    email = email.cleaned
    options.defaultEmail = email
    Workspace.shared.kind = .email
    Workspace.shared.email = email
  }
  var privacy: some View {
    Form {
      Section("密码生成") {
        Stepper("长度  \(options.length) 位", value: $options.length, in: 12...64).spot(
          "settings.length")
        Slider(
          value: Binding(get: { Double(options.length) }, set: { options.length = Int($0) }),
          in: 12...64, step: 1
        ) {
          Text("长度")
        }.labelsHidden().accessibilityLabel("密码长度")
        Toggle("包含特殊符号", isOn: $options.symbols).spot("settings.symbols")
      }
      Section("填写与复制") {
        Toggle("在内置浏览器显示「填写本页」", isOn: $options.fill).spot("settings.fill")
        Text("仅在你点击后填写同域空白字段。网页提交与验证码由你完成。").font(.callout).foregroundStyle(.secondary)
        Picker("自动清除剪贴板", selection: $options.timeout) {
          ForEach([15, 30, 45, 60, 120], id: \.self) { n in Text("\(n) 秒后").tag(n) }
        }.spot("settings.clip")
      }
    }.formStyle(.grouped)
  }
  var mailSettings: some View {
    Form {
      Section("收件箱和注册窗口") {
        Picker("每次查收范围", selection: $options.mailLimit) {
          ForEach([25, 50, 100], id: \.self) { n in Text("最近 \(n) 封").tag(n) }
        }.pickerStyle(.segmented).spot("settings.mailRange")
        Text("范围越大，初次读取用时越长。也会用于导入别名和收信测试。")
          .font(.callout).foregroundStyle(.secondary)
      }
      Section("等待新邮件") {
        Picker("检查间隔", selection: $options.mailInterval) {
          ForEach([5, 10, 20, 30], id: \.self) { n in Text("每 \(n) 秒").tag(n) }
        }.spot("settings.interval")
        Picker("最多等待", selection: $options.mailMinutes) {
          ForEach([1, 3, 5, 10], id: \.self) { n in Text("\(n) 分钟").tag(n) }
        }.spot("settings.duration")
        Text("点「等待新邮件」才会开始。找到新信、切换账户或离开所在页面会停止。自动检查只看邮件编号和摘要，点标题才读取正文。")
          .font(.callout).foregroundStyle(.secondary).lineSpacing(3).fixedSize(
            horizontal: false, vertical: true)
        ManualLink(.apple, "如何绑定 Apple 邮件")
      }
    }.formStyle(.grouped)
  }
  var data: some View {
    Form {
      Section {
        HStack(spacing: 12) {
          BrandIcon(size: 58)
          VStack(alignment: .leading, spacing: 4) {
            Text("注册助手").font(.title2.bold())
            Text("版本 \(ProductInfo.version)  ·  macOS").foregroundStyle(.secondary)
          }
          Spacer()
          Button("关于注册助手") { openWindow(id: ProductInfo.windowID) }
            .controlSize(.large).spot("settings.about")
        }
        Text("网站收藏、邮箱和索引保存在此 Mac 的偏好设置中。完整手机号、用户名和密码保存在系统钥匙串。关闭注册窗口会结束内置网页会话。").fixedSize(
          horizontal: false, vertical: true)
      }
      Section {
        LabeledContent("补回缺少的预设网站") {
          Button("恢复预设") { directory.restore() }
            .disabled(
              !directory.warning.isEmpty
                || Website.presets.allSatisfy { directory.site($0.id) != nil })
        }.spot("settings.restore")
        LabeledContent("保留网站、地址和账号") {
          Button("重置偏好设置") { reset = true }
        }.spot("settings.reset")
      }
    }.formStyle(.grouped)
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 14) {
        Picker("设置分类", selection: $tab) {
          Text("通用").tag(0)
          Text("密码与隐私").tag(1)
          Text("收信").tag(2)
          Text("数据与关于").tag(3)
        }.labelsHidden().pickerStyle(.segmented).controlSize(.large).spot("settings.tabs")
        GuideButton(.settings)
      }.padding(.horizontal, 22).padding(.top, 16)
      switch tab {
      case 1: privacy
      case 2: mailSettings
      case 3: data
      default: general
      }
    }.frame(width: 526, height: 464).tint(ocean).guided(.settings)
      .onAppear { email = options.defaultEmail }
      .alert("恢复默认偏好设置？", isPresented: $reset) {
        Button("取消", role: .cancel) {}
        Button("重置", role: .destructive) {
          let previous = options.defaultEmail
          options.reset()
          email = ""
          if Workspace.shared.email == previous { Workspace.shared.email = "" }
        }
      } message: {
        Text("清除默认邮箱并恢复外观、启动、浏览器、收信和密码选项。已保存的网站、地址和账号将保留。")
      }
  }
}
