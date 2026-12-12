import SwiftUI
import WebKit

struct RegisterWindow: View {
  @ObservedObject var s = Site.shared
  @ObservedObject var lib = Library.shared
  @ObservedObject var options = Options.shared
  @Environment(\.openWindow) var open
  @Environment(\.dismissWindow) var closeWindow
  @Environment(\.openSettings) var openSettings
  @StateObject private var mail = MailData()
  @State private var mailChecked = false
  @State private var location = ""
  @FocusState private var editing: Bool
  @State private var confirming = false
  @State private var hostAtPrompt = ""
  @State private var regenerate = false
  @State private var updating = false
  func checkMail(watch: Bool) {
    mailChecked = true
    mail.check(
      MailScope(target: s.target, recipient: s.address), settings: options.mailPolicy, watch: watch)
  }
  func randomPassword() {
    s.secret = newSecret(length: options.length, symbols: options.symbols)
    s.show = false
    s.note = "已生成 \(s.secret.count) 位密码，请核对网站要求。"
  }
  func copy(_ value: String) -> some View {
    Button {
      s.note = Clipboard.copy(value)
    } label: {
      Image(systemName: "doc.on.doc")
    }
    .buttonStyle(.glass).help("复制").disabled(value.isEmpty)
  }
  var details: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text("注册资料").font(.system(size: 20, weight: .bold))
        Spacer()
        Button {
          openSettings()
        } label: {
          Image(systemName: "gearshape")
        }.help("密码与隐私设置").buttonStyle(.glass).spot("register.rules").id("register.rules")
        GuideButton(.register)
      }
      VStack(alignment: .leading, spacing: 6) {
        Label(s.domain, systemImage: "globe").font(.headline).textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
        HStack {
          Text(s.address).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
          Spacer()
          copy(s.address)
        }
      }.padding(13).surface(14).spot("register.account").id("register.account")
      if s.kind != .username {
        HStack {
          Text("用户名").font(.headline)
          Spacer()
          Button("随机生成") { s.username = nickname() }.buttonStyle(.link)
        }
        HStack {
          TextField("选填", text: $s.username).editBox().accessibilityLabel("用户名")
          copy(s.username)
        }.spot("register.name").id("register.name")
      }
      Toggle("验证码或第三方登录，无独立密码", isOn: $s.passwordless).font(.callout).spot("register.noPassword")
        .id("register.noPassword")
      if !s.passwordless {
        HStack {
          Text("密码").font(.headline)
          Spacer()
          Button("生成 \(options.length) 位密码") {
            if s.secret.isEmpty { randomPassword() } else { regenerate = true }
          }.buttonStyle(.link)
        }
        HStack {
          HStack {
            if s.show {
              TextField("自定义密码", text: $s.secret)
            } else {
              SecureField("自定义密码", text: $s.secret)
            }
            Button {
              s.show.toggle()
            } label: {
              Image(systemName: s.show ? "eye.slash" : "eye")
            }
            .buttonStyle(.plain).help(s.show ? "隐藏密码" : "显示密码")
          }.editBox()
          Button {
            s.copyPassword()
          } label: {
            Image(systemName: "doc.on.doc")
          }
          .buttonStyle(.glass).help("复制密码").disabled(s.secret.isEmpty)
        }.spot("register.password").id("register.password")
      }
      if s.web != nil {
        if s.changed && !s.host.isEmpty {
          Label("网页已跳转至 \(s.host)。请核对域名，已暂停填写。", systemImage: "exclamationmark.triangle")
            .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
        }
        if options.fill {
          Button {
            s.fill()
          } label: {
            Label("填写本页", systemImage: "rectangle.and.pencil.and.ellipsis").frame(
              maxWidth: .infinity)
          }.buttonStyle(.glass).controlSize(.large).disabled(!s.canFill || editing)
            .help("仅填入当前注册域名下可识别的空白字段，不提交表单。").spot("register.fill").id("register.fill")
        }
      }
    }
  }
  var inbox: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label("验证邮件", systemImage: "envelope").font(.headline)
        Spacer()
        Button("收件箱") {
          if mail.running { mail.stop() }
          Workspace.shared.go(.inbox, open)
        }.buttonStyle(.link)
      }
      if s.target != s.address {
        Text("收件至 " + s.target).foregroundStyle(.secondary).font(.callout).lineLimit(1)
          .truncationMode(.middle).help(s.target)
      }
      if !mailChecked {
        Text("先在网站请求发信，再点刷新。也可以先开始等待，最多等 \(options.mailPolicy.minutes) 分钟。")
          .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        if mail.running {
          Button(mail.waiting ? "停止等待" : "取消读取") { mail.stop() }.buttonStyle(.bordered)
        } else {
          Button {
            checkMail(watch: true)
          } label: {
            Label("等待新邮件", systemImage: "clock")
          }.buttonStyle(.bordered)
          Button {
            checkMail(watch: false)
          } label: {
            Label("刷新", systemImage: "arrow.clockwise")
          }.buttonStyle(.bordered)
        }
      }.spot("register.wait").id("register.wait")
      if mailChecked { MailProgress(mail: mail, compact: true) }
      ForEach(Array(mail.rows.prefix(3)), id: \.self) { row in
        Button {
          mail.open(row[0])
        } label: {
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
              if mail.newIDs.contains(row[0]) {
                Image(systemName: "circle.fill").font(.system(size: 7)).foregroundStyle(ocean)
              }
              Text(row[1].isEmpty ? row[2] : row[1]).fontWeight(.medium).lineLimit(2)
            }
            Text(row[2]).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary).font(
              .caption)
            Text(row[3]).lineLimit(1).foregroundStyle(.secondary).font(.caption)
          }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
            .background(
              mail.selection == row[0] ? ocean.opacity(0.14) : Color.primary.opacity(0.05),
              in: .rect(cornerRadius: 10))
        }.buttonStyle(.plain)
        if mail.selection == row[0] && !mail.message.isEmpty {
          ScrollView {
            Text(mail.message).textSelection(.enabled).font(.callout).frame(
              maxWidth: .infinity, alignment: .leading)
          }.frame(height: 125)
        }
      }
      ManualLink(.apple, "收不到验证码？", step: "apple.nothing").font(.callout)
    }
  }
  var sidebar: some View {
    VStack(alignment: .leading, spacing: 0) {
      TourScroll {
        VStack(alignment: .leading, spacing: 17) {
          details
          if s.kind == .email {
            Divider()
            inbox.spot("register.mail").id("register.mail")
          } else if s.kind == .phone {
            Label("短信验证码请在网站上手动填写。", systemImage: "message").font(.callout).foregroundStyle(
              .secondary
            ).spot("register.sms").id("register.sms")
          }
        }.padding(18)
      }
      Divider()
      VStack(alignment: .leading, spacing: 11) {
        Text(!lib.warning.isEmpty ? lib.warning : s.note.isEmpty ? "请自行完成验证，注册成功后核对资料再保存。" : s.note)
          .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Button {
          hostAtPrompt = s.host
          updating = lib.find(s.domain, s.address, kind: s.kind) != nil
          confirming = true
        } label: {
          Label("保存到账号库", systemImage: "key.fill").frame(maxWidth: .infinity)
        }.mainAction().disabled(
          (!s.passwordless && s.secret.isEmpty) || s.kind.normalize(s.address) == nil
            || !lib.warning.isEmpty
        ).spot("register.save")
      }.padding(16)
    }.frame(width: 304).glassEffect(.regular, in: .rect(cornerRadius: 24))
      .alert("替换当前密码？", isPresented: $regenerate) {
        Button("取消", role: .cancel) {}
        Button("生成新密码") { randomPassword() }
      } message: {
        Text("会替换侧栏中的密码，网页中已填的内容不会更改。")
      }
      .alert(updating ? "确认更新已有账号？" : "已确认注册成功？", isPresented: $confirming) {
        Button("取消", role: .cancel) {}
        Button(updating ? "确认更新" : "确认保存") {
          guard s.host == hostAtPrompt,
            (lib.find(s.domain, s.address, kind: s.kind) != nil) == updating
          else {
            s.note = "页面或账号已改变，请重新确认。"
            return
          }
          if lib.store(
            domain: s.domain, identifier: s.address, kind: s.kind, name: s.username,
            password: s.secret, passwordless: s.passwordless)
          {
            if mail.running { mail.stop() }
            s.dirty = false
            s.show = false
          }
          s.note = lib.message
        }
      } message: {
        Text(
          "保存网站  \(s.domain)\n\(s.kind.title)  \(s.address)\n"
            + (s.username.isEmpty ? "" : "用户名  " + s.username + "\n")
            + (s.passwordless ? "无独立密码" : "密码保存到本机钥匙串") + "\n"
            + (s.web == nil
              ? "请在系统浏览器中核对真实域名。"
              : s.changed
                ? "当前网页为 \(hostAtPrompt.isEmpty ? "未知网站" : hostAtPrompt)，仍会保存到原注册网站。请仔细核对。"
                : "当前网页  \(hostAtPrompt)") + (updating ? "\n此操作会更新该网站与登录标识对应的资料。" : ""))
      }
  }
  var bar: some View {
    HStack(spacing: 9) {
      Button {
        if mail.running { mail.stop() }
        Workspace.shared.go(.sites, open)
      } label: {
        Label("返回主页", systemImage: "house")
      }.spot("register.back")
      if let view = s.web {
        Button {
          view.goBack()
        } label: {
          Image(systemName: "chevron.left")
        }.disabled(!s.canBack).help("后退")
        Button {
          view.goForward()
        } label: {
          Image(systemName: "chevron.right")
        }.disabled(!s.canForward).help("前进")
        Button {
          if s.busy {
            view.stopLoading()
            s.resetLoad()
          } else if view.url == nil {
            if let entry = s.entryURL { s.navigate(entry.absoluteString) }
          } else {
            view.reload()
          }
        } label: {
          Image(systemName: s.busy ? "xmark" : "arrow.clockwise")
        }.help(s.busy ? "停止" : "刷新")
        HStack(spacing: 8) {
          Image(systemName: "globe").foregroundStyle(.secondary)
          TextField("HTTPS 网址", text: $location).textFieldStyle(.plain).focused($editing)
            .onSubmit {
              s.navigate(location)
              editing = false
            }
            .onExitCommand {
              editing = false
              location = s.currentURL?.absoluteString ?? ""
            }
            .onChange(of: s.currentURL) { _, value in
              if !editing { location = value?.absoluteString ?? "" }
            }
            .onChange(of: editing) { _, value in
              if !value { location = s.currentURL?.absoluteString ?? "" }
            }
        }.padding(.horizontal, 14).frame(height: 34).glassEffect().spot("register.nav")
        Button {
          if let entry = s.entryURL { s.navigate(entry.absoluteString) }
        } label: {
          Image(systemName: "arrow.uturn.backward.circle")
        }.help("重新打开原注册入口")
      } else {
        Spacer()
      }
      Button {
        s.openExternal()
      } label: {
        Label("系统浏览器", systemImage: "safari")
      }
      .help("用默认浏览器打开原注册入口，不转移网页会话").spot("register.external")
    }.controlSize(.large).buttonStyle(.glass).padding(.horizontal, 5)
  }
  var body: some View {
    VStack(spacing: 12) {
      bar
      if !s.hint.isEmpty {
        HStack {
          Label(s.hint, systemImage: "info.circle").foregroundStyle(.secondary).lineLimit(2)
          Button("关闭提示") { s.hint = "" }.buttonStyle(.link)
        }
      }
      HStack(spacing: 12) {
        sidebar
        ZStack(alignment: .top) {
          if let view = s.web {
            Embedded(view: view).id(ObjectIdentifier(view))
          } else {
            VStack(spacing: 20) {
              Spacer()
              SiteBadge(domain: s.domain, size: 70)
              Text(s.domain).font(.title.bold()).textSelection(.enabled)
              Text("在系统浏览器中完成注册").font(.title3.bold())
              Text("从左侧复制资料，完成验证后回到这里保存。\n请勿把第三方登录密码保存在本站。")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(5)
              HStack {
                Button("改用内置浏览器") { s.createWeb() }.buttonStyle(.glass).controlSize(.large).spot(
                  "register.embedded")
                Button("重新打开注册入口") { s.openExternal() }.mainAction()
              }
              Spacer()
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
          }
          if s.busy { ProgressView(value: s.progress).progressViewStyle(.linear).tint(ocean) }
        }.clipShape(.rect(cornerRadius: 22)).surface(22)
      }
    }.padding(14).frame(minWidth: 955, minHeight: 620).background(Backdrop())
      .guided(.register)
      .onChange(of: s.secret) { _, _ in if s.dirty && s.note.hasPrefix("已保存") { s.note = "" } }
      .onChange(of: s.username) { _, _ in if s.dirty && s.note.hasPrefix("已保存") { s.note = "" } }
      .onChange(of: s.passwordless) { _, _ in s.note = "" }
      .onChange(of: options.mailPolicy) { _, _ in
        mail.clear()
        mailChecked = false
      }
      .onChange(of: s.session, initial: true) { _, _ in
        location = s.currentURL?.absoluteString ?? s.entryURL?.absoluteString ?? ""
        mail.clear()
        mailChecked = false
        editing = false
        confirming = false
        regenerate = false
      }
      .onReceive(
        NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
      ) { _ in if s.show { s.show = false } }
      .dismissalConfirmationDialog("要放弃未保存的注册资料吗？", shouldPresent: s.dirty) {
        Button("放弃并关闭", role: .destructive) {
          s.dirty = false
          DispatchQueue.main.async { closeWindow(id: "registration") }
        }
        Button("取消", role: .cancel) {}
      } message: {
        Text("关闭后将清空临时资料和内置网页。")
      }
      .onDisappear {
        mail.clear()
        s.end()
      }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification))
    { _ in s.end() }
  }
}
