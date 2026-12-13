import SwiftUI

enum ProductInfo {
  static let version =
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "8.4"
  static let windowID = "about"
}

struct AboutLesson: Identifiable {
  let icon: String
  let title: String
  let detail: String
  let topic: GuideTopic
  let step: String
  var id: String { step }
  init(_ icon: String, _ title: String, _ detail: String, _ topic: GuideTopic, _ step: String) {
    self.icon = icon
    self.title = title
    self.detail = detail
    self.topic = topic
    self.step = step
  }
}

enum AboutSection: String, CaseIterable, Identifiable {
  case start = "快速上手"
  case privacy = "隐私与权限"
  case limits = "功能限制"
  var id: String { rawValue }
  var accent: Color {
    switch self {
    case .start: ocean
    case .privacy: Color(red: 0.02, green: 0.55, blue: 0.53)
    case .limits: iris
    }
  }
  var lessons: [AboutLesson] {
    switch self {
    case .start:
      [
        .init(
          "globe", "选网站，填登录资料", "在「网站注册」输入 HTTPS 网址，或选常用网站。填入邮箱、手机号或用户名，核对域名再点「开始注册」。", .sites,
          "sites.url"),
        .init(
          "envelope", "查收验证邮件", "可直接用原邮箱查信。想在助手里查看，先在 Mac「邮件」绑定实际收信的账户，再到「收件箱」点「连接邮件」。", .apple,
          "apple.open"),
        .init(
          "key", "自己提交，成功后再保存", "按网站提示完成验证和提交。确认注册成功后，核对侧栏的登录资料，点「保存到账号库」。", .register,
          "register.save"),
      ]
    case .privacy:
      [
        .init(
          "internaldrive", "这台 Mac 保存哪些资料", "网站、邮箱、别名和账号索引保存在本机偏好设置中。确认保存的完整手机号、用户名和密码放在系统钥匙串。",
          .library, "library.info"),
        .init(
          "envelope.open", "何时访问邮件", "连接需允许系统「自动化」访问「邮件」。查收时先读摘要，点开才读正文。断开会清空当前预览。测试草稿需你自己发送。",
          .inbox,
          "inbox.disconnect"),
        .init(
          "doc.on.clipboard", "网页和剪贴板",
          "网页能读取你填入的资料。关闭注册窗口会结束内置网页会话。助手默认在 45 秒后清除未变化的复制内容，其他剪贴板工具可能留存副本。", .settings,
          "settings.clip"),
      ]
    case .limits:
      [
        .init(
          "hand.raised", "网站操作由你确认", "点「填写本页」只填原网站可见的空白栏。验证和提交都需要你亲自完成。遇到特殊表单或登录受限，可改用系统浏览器。",
          .register, "register.external"),
        .init(
          "at", "加号邮箱共用原收件箱", "「生成加号邮箱」只为个人 Gmail 生成别名，没有独立密码或收件箱。部分网站不接受加号地址。转发服务需另行开通。", .aliases,
          "aliases.plus"),
        .init(
          "clock", "收信依赖系统同步",
          "只查本机已同步的近期收件。默认查看 25 封，开启等待后每 10 秒检查一次，最多 3 分钟。找不到时请查原邮箱、垃圾邮件或转发设置。", .apple,
          "apple.nothing"),
      ]
    }
  }
}

struct AboutView: View {
  @State var section: AboutSection = .start
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 14) {
        BrandIcon(size: 76)
        VStack(alignment: .leading, spacing: 6) {
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("注册助手").font(.system(size: 24, weight: .bold))
            Text("macOS · \(ProductInfo.version)").font(.callout).monospacedDigit().foregroundStyle(
              .secondary)
          }
          Text("帮你整理邮箱别名、查收验证邮件，记住每个网站用过的账号。")
            .font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(
              horizontal: false, vertical: true)
        }
      }
      Picker("介绍内容", selection: $section) {
        ForEach(AboutSection.allCases) { part in Text(part.rawValue).tag(part) }
      }.labelsHidden().pickerStyle(.segmented).controlSize(.large)
      VStack(spacing: 0) {
        ForEach(section.lessons) { lesson in
          if lesson.id != section.lessons.first?.id {
            Divider().padding(.leading, 66).padding(.trailing, 16)
          }
          Button {
            GuidePanel.shared.open(lesson.topic, step: lesson.step)
          } label: {
            HStack(alignment: .top, spacing: 12) {
              Emblem(symbol: lesson.icon, color: section.accent, size: 36)
              VStack(alignment: .leading, spacing: 4) {
                Text(lesson.title).font(.system(size: 14, weight: .semibold))
                Text(lesson.detail).font(.system(size: 13)).foregroundStyle(.secondary)
                  .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
              }.frame(maxWidth: .infinity, alignment: .leading)
              Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(
                .tertiary
              ).padding(.top, 5)
            }.padding(.horizontal, 18).frame(
              maxWidth: .infinity, maxHeight: .infinity, alignment: .leading
            )
            .contentShape(Rectangle())
          }.buttonStyle(.plain).help("查看图解 · " + lesson.title)
            .accessibilityHint("打开对应的使用指南")
        }
      }.surface(20)
      HStack(spacing: 10) {
        Text("模拟练习仅用示例资料，不会联网。").font(.callout).foregroundStyle(.secondary)
        Spacer()
        Button("使用指南") { GuidePanel.shared.open(.beginner) }.buttonStyle(.bordered).controlSize(
          .large)
        Button {
          GuidePanel.shared.open(.beginner, practice: true)
        } label: {
          Label("模拟注册", systemImage: "graduationcap")
        }.buttonStyle(.borderedProminent).controlSize(.large)
      }
    }.padding(.horizontal, 24).padding(.vertical, 20)
      .frame(width: 574, height: 542).background(Backdrop()).tint(ocean)
  }
}
