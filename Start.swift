import SwiftUI
import UniformTypeIdentifiers

private struct SiteDraft: Identifiable {
  let id = UUID()
  var old: Website?
  var address: String
}

private struct WebsiteEditor: View {
  let draft: SiteDraft
  let didSave: (Website) -> Void
  @ObservedObject var directory = Directory.shared
  @Environment(\.dismiss) var dismiss
  @State var iconData: Data?
  @State var chooseFile = false
  @State var importError = ""
  @State var title = ""
  @State var signup = ""
  @State var login = ""
  var url: URL? { WebAddress.parse(signup) }
  var domain: String { WebAddress.domain(url) ?? "" }
  var conflict: Bool { directory.site(domain) != nil && domain != draft.old?.id }
  var error: String {
    if signup.cleaned.isEmpty { return "" }
    if url == nil { return "请输入完整域名或 HTTPS 网址。" }
    if conflict { return "此域名已收藏，请直接编辑原网站。" }
    if url != Website.quick.signup && WebAddress.publicLink(signup) == nil {
      return "请移除查询参数和 # 片段，仅收藏公开入口。"
    }
    if !login.cleaned.isEmpty && WebAddress.domain(WebAddress.publicLink(login)) != domain {
      return "登录链接需与注册页同域，且不含查询参数或 # 片段。"
    }
    if title.count > 50 { return "名称最多 50 个字符。" }
    return ""
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        SiteBadge(domain: domain, preview: iconData, editing: true)
        Text(draft.old == nil ? "添加网站" : "编辑网站").font(.title2.bold())
        Spacer()
        GuideButton(.editor)
      }
      Group {
        HStack {
          Button("选择本地图标…") { chooseFile = true }
          if iconData != nil {
            Button("恢复默认") { iconData = nil }
          } else {
            Text("选填，支持 PNG、JPEG 和 ICO").font(.callout).foregroundStyle(.secondary)
          }
        }.spot("editor.icon")
        if !importError.isEmpty { Text(importError).foregroundStyle(.orange) }
      }
      Group {
        Text("注册入口").font(.headline)
        TextField("example.com/signup", text: $signup).editBox().spot("editor.url")
        Text("网站名称").font(.headline)
        TextField(domain.isEmpty ? "留空使用域名" : domain, text: $title).editBox().spot("editor.name")
        Text("登录入口（选填）").font(.headline)
        TextField("example.com/login", text: $login).editBox().spot("editor.login")
      }
      Text(error.isEmpty ? "请使用公开的固定网址，避免填写含私人信息的邀请或验证链接。账号库始终按注册域名区分。" : error)
        .foregroundStyle(error.isEmpty ? Color.secondary : Color.orange).lineSpacing(3).fixedSize(
          horizontal: false, vertical: true)
      HStack {
        Button("取消") { dismiss() }.formShortcut(.cancelAction).buttonStyle(.glass)
        Spacer()
        Button("保存网站") {
          guard let url, error.isEmpty else { return }
          let site = Website(
            title: title.cleaned.isEmpty
              ? domain : title.trimmingCharacters(in: .whitespacesAndNewlines),
            signup: url, login: WebAddress.publicLink(login))
          guard site.valid else { return }
          directory.save(site, replacing: draft.old?.id)
          let icons = LocalIcons.shared
          if let old = draft.old, old.id != site.id { icons.save(nil, for: old.id) }
          icons.save(iconData, for: site.id)
          didSave(site)
          dismiss()
        }.mainAction().formShortcut(.defaultAction).disabled(!error.isEmpty || url == nil).spot(
          "editor.save")
      }
    }.padding(26).frame(width: 480).background(Backdrop())
      .guided(.editor)
      .fileImporter(isPresented: $chooseFile, allowedContentTypes: [.png, .jpeg, .ico]) { result in
        do {
          let file = try result.get()
          let scoped = file.startAccessingSecurityScopedResource()
          defer { if scoped { file.stopAccessingSecurityScopedResource() } }
          guard let data = LocalIcons.thumbnail(file) else {
            importError = "无法读取图片，请选用其他文件。"
            return
          }
          iconData = data
          importError = ""
        } catch { importError = "未能载入图片，请重试。" }
      }
      .onAppear {
        if let old = draft.old { iconData = LocalIcons.shared.get(old.id) }
        title = draft.old?.title ?? ""
        signup = draft.old?.signup.absoluteString ?? draft.address
        login = draft.old?.login?.absoluteString ?? ""
      }
  }
}

struct Start: View {
  let entries: [Entry]
  let generatePlus: () -> Void
  @ObservedObject var directory = Directory.shared
  @ObservedObject var ws = Workspace.shared
  @ObservedObject var site = Site.shared
  @ObservedObject var options = Options.shared
  @ObservedObject var lib = Library.shared
  @Environment(\.openWindow) var open
  @State private var filter = ""
  @State private var editing: SiteDraft?
  @State private var removal: Website?
  @State private var qr: Website?
  @State private var replacing = false
  @State private var attempted = false
  @State private var browserOverride: Bool?
  @AppStorage("prefs.hideBasics") private var hideBasics = false
  @Environment(\.colorScheme) var scheme
  @Environment(\.tourStep) private var step
  var external: Bool { browserOverride ?? options.external }
  @FocusState private var focus: Int?
  var url: URL? { WebAddress.parse(ws.url) }
  var domain: String { WebAddress.domain(url) ?? "" }
  var picked: Website? { directory.site(domain) }
  var filtered: [Website] {
    directory.sites.filter {
      filter.cleaned.isEmpty || $0.id.contains(filter.cleaned)
        || $0.title.cleaned.contains(filter.cleaned)
    }
  }
  var identifier: String? { ws.kind.normalize(ws.login) }
  var issue: String? {
    if ws.url.cleaned.isEmpty { return attempted ? "请输入网址，或从下方选择网站。" : nil }
    if url == nil { return attempted || focus != 1 ? "请填写有效的网址，如 example.com/signup" : nil }
    if ws.login.cleaned.isEmpty && !attempted { return nil }
    if identifier == nil && (attempted || focus != 2) {
      return ws.kind == .username ? "请填写用户名，不能包含空格或 @。" : "请填写有效的" + ws.kind.title + "。"
    }
    return nil
  }
  var label: String {
    if let issue { return issue }
    if lib.find(domain, ws.login, kind: ws.kind) != nil { return "账号库已收录此组合。保存时会再次确认更新。" }
    if !domain.isEmpty {
      if ws.login.cleaned.isEmpty { return "接下来，填写" + ws.kind.title }
      return domain
    }
    return "输入注册网址，或从下方选择网站"
  }
  func choose(_ saved: Website) {
    ws.url = saved.signup.absoluteString
    attempted = false
    focus = identifier != nil ? nil : 2
  }
  func begin() {
    attempted = true
    guard url != nil else {
      focus = 1
      return
    }
    guard let identifier else {
      focus = 2
      return
    }
    if site.active {
      if site.entryURL == url && site.address == identifier && site.kind == ws.kind {
        open(id: "registration")
        return
      }
      replacing = true
    } else {
      launch()
    }
  }
  func launch() {
    guard let url, let address = identifier else { return }
    let inbox = entries.first { $0.email.cleaned == address }?.target
    site.launch(url, address, kind: ws.kind, target: inbox, external: external)
    if ws.kind != .email { ws.login = "" }
    if url.query != nil || url.fragment != nil, url != Website.quick.signup { ws.url = "" }
    browserOverride = nil
    attempted = false
    focus = nil
    open(id: "registration")
  }
  func edit(_ value: Website? = nil, _ address: String = "") {
    editing = SiteDraft(old: value, address: address)
  }
  @ViewBuilder func clear(_ text: Binding<String>) -> some View {
    if !text.wrappedValue.isEmpty {
      Button {
        text.wrappedValue = ""
      } label: {
        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
      }.buttonStyle(.plain).help("清空")
    }
  }
  var accent: Color { scheme == .dark ? Color(red: 0.39, green: 0.71, blue: 1) : ocean }
  func fieldSurface<V: View>(_ index: Int, @ViewBuilder content: () -> V) -> some View {
    let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
    return HStack(spacing: 12) { content() }
      .textFieldStyle(.plain).font(.system(size: 14)).padding(.horizontal, 14).frame(height: 50)
      .background(
        scheme == .dark ? Color.black.opacity(0.23) : Color(red: 0.962, green: 0.973, blue: 0.99),
        in: shape
      )
      .overlay(
        shape.stroke(
          focus == index ? accent.opacity(0.9) : .primary.opacity(0.085),
          lineWidth: focus == index ? 1.4 : 1
        ).allowsHitTesting(false))
  }
  var urlField: some View {
    fieldSurface(1) {
      HStack(spacing: 8) {
        if !domain.isEmpty {
          SiteBadge(domain: domain, size: 25)
        } else {
          Image(systemName: "globe").font(.system(size: 17)).foregroundStyle(.secondary).frame(
            width: 25)
        }
        Text("注册网址").font(.system(size: 13, weight: .medium))
      }.frame(width: 100, alignment: .leading)
      Divider().frame(height: 19)
      TextField("输入域名或粘贴注册页链接", text: $ws.url)
        .focused($focus, equals: 1).onSubmit {
          if url == nil { attempted = true } else if ws.login.isEmpty { focus = 2 } else { begin() }
        }.accessibilityLabel("注册网址")
      clear($ws.url)
      Button {
        edit(picked, ws.url)
      } label: {
        Image(systemName: picked == nil ? "star" : "star.fill")
          .foregroundStyle(picked == nil ? Color.secondary : Color.orange).font(.system(size: 16))
          .frame(width: 24, height: 28).contentShape(Rectangle())
      }.buttonStyle(.plain).disabled(url == nil || !directory.warning.isEmpty)
        .help(picked == nil ? "添加到常用网站" : "已收藏，点此编辑网站").spot("sites.star")
    }.spot("sites.url")
  }
  var methodMenu: some View {
    Menu {
      ForEach(LoginKind.allCases, id: \.self) { type in
        Button {
          ws.kind = type
          attempted = false
          focus = 2
        } label: {
          Label(type.title, systemImage: type.symbol)
        }
      }
    } label: {
      Label(ws.kind.title, systemImage: ws.kind.symbol).font(.system(size: 13, weight: .semibold))
    }.menuStyle(.borderlessButton).menuIndicator(.visible).frame(width: 100, alignment: .leading)
      .help("切换邮箱、手机号或用户名").spot("sites.method")
  }
  var savedAddresses: some View {
    Menu {
      Button("生成加号邮箱…", systemImage: "envelope.badge", action: generatePlus)
      Divider()
      if valid(options.defaultEmail.cleaned) {
        Button("默认 · " + options.defaultEmail) { ws.email = options.defaultEmail }
      }
      ForEach(entries) { entry in
        Button(entry.email + "  ·  " + entry.purpose) { ws.email = entry.email }
      }
      if !entries.isEmpty { Divider() }
      Button("管理邮箱与别名…") { ws.page = .aliases }
    } label: {
      HStack(spacing: 6) {
        Image(systemName: "person.crop.rectangle.stack")
        Text("地址簿").font(.system(size: 13, weight: .medium))
      }.foregroundStyle(accent)
    }.menuIndicator(.visible).menuStyle(.borderlessButton).fixedSize()
      .help("生成 Gmail 加号邮箱或选择已有地址").spot("sites.addresses")
  }
  var accountField: some View {
    fieldSurface(2) {
      methodMenu
      Divider().frame(height: 19)
      TextField(ws.kind.prompt, text: $ws.login).focused($focus, equals: 2)
        .onSubmit { begin() }.accessibilityLabel("注册" + ws.kind.title)
      clear($ws.login)
      switch ws.kind {
      case .email: savedAddresses
      case .username:
        Button {
          ws.username = nickname()
        } label: {
          Label("随机生成", systemImage: "dice").foregroundStyle(accent).font(.callout)
        }
        .buttonStyle(.plain).help("生成随机用户名").spot("sites.random")
      case .phone: EmptyView()
      }
    }.spot("sites.login")
  }
  var actions: some View {
    HStack(spacing: 12) {
      Menu {
        Picker("此次打开方式", selection: Binding(get: { external }, set: { browserOverride = $0 })) {
          Text("内置浏览器").tag(false)
          Text("系统浏览器").tag(true)
        }.pickerStyle(.inline)
      } label: {
        Label(external ? "系统浏览器" : "内置浏览器", systemImage: external ? "safari" : "macwindow")
      }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
        .padding(.horizontal, 10).frame(height: 32).background(
          .primary.opacity(0.054), in: .rect(cornerRadius: 9)
        )
        .help("仅选择本次的打开方式。默认值可在设置里修改。").spot("sites.browser")
      Text(label).font(.system(size: 12)).foregroundStyle(
        issue != nil ? Color.orange : Color.secondary
      )
      .lineLimit(2).truncationMode(.middle).help(label).frame(
        maxWidth: .infinity, alignment: .leading)
      Button(action: begin) {
        HStack(spacing: 10) {
          Text("开始注册").font(.system(size: 14, weight: .semibold))
          Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
        }.padding(.horizontal, 12).frame(height: 26)
      }.mainAction().formShortcut(KeyboardShortcut(.return, modifiers: .command)).help("打开注册窗口（⌘↩）")
        .spot("sites.go")
    }
  }
  var hero: some View {
    VStack(spacing: 12) {
      urlField
      accountField
      actions.padding(.top, 5)
    }.padding(20).surface(21)
  }
  @State private var hoverID: String?
  func tile(_ saved: Website, first: Bool) -> some View {
    let selected = picked?.id == saved.id
    let hover = hoverID == saved.id
    let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    return HStack(spacing: 3) {
      Button {
        choose(saved)
      } label: {
        HStack(spacing: 12) {
          SiteBadge(domain: saved.id, size: 42)
          VStack(alignment: .leading, spacing: 5) {
            Text(saved.title).font(.system(size: 15, weight: .semibold))
            Text(saved.id).font(.system(size: 12)).foregroundStyle(.secondary).truncationMode(
              .middle)
          }.lineLimit(1)
          Spacer(minLength: 0)
        }.padding(.vertical, 18).contentShape(Rectangle())
      }.buttonStyle(.plain).help("选择 " + saved.signup.absoluteString)
        .accessibilityAddTraits(selected ? .isSelected : []).spot(first ? "sites.tile" : nil)
      Menu {
        Button("选择网站") { choose(saved) }
        Button("编辑网站…") { edit(saved) }
        Button("手机扫码…") { qr = saved }
        Divider()
        Link("在浏览器打开主页", destination: saved.homepage)
        if let login = saved.login { Link("打开登录页", destination: login) }
        Divider()
        Button("移除收藏", role: .destructive) { removal = saved }
      } label: {
        Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold))
          .foregroundStyle(hover || selected ? accent : Color.secondary).frame(
            width: 26, height: 30)
      }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help("编辑、扫码、打开登录页或移除收藏").accessibilityLabel(saved.title + " 的更多操作").spot(
          first ? "sites.more" : nil)
    }.padding(.horizontal, 14)
      .background(accent.opacity(selected ? 0.095 : hover ? 0.045 : 0), in: shape)
      .surface(16)
      .overlay(
        shape.stroke(
          selected ? accent : hover ? accent.opacity(0.45) : .clear, lineWidth: selected ? 1.6 : 1
        ).allowsHitTesting(false)
      )
      .onHover { inTile in
        if inTile { hoverID = saved.id } else if hoverID == saved.id { hoverID = nil }
      }
  }
  var sectionHeader: some View {
    HStack(spacing: 12) {
      Text("常用网站").font(.system(size: 19, weight: .semibold))
      Spacer()
      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("搜索网站或域名", text: $filter).textFieldStyle(.plain).focused($focus, equals: 3)
        clear($filter)
      }.padding(.horizontal, 12).frame(width: 192, height: 34).background(
        .primary.opacity(0.055), in: .rect(cornerRadius: 11)
      )
      .spot("sites.search")
      Button {
        edit()
      } label: {
        Label("添加网站", systemImage: "plus")
      }
      .buttonStyle(.glass).controlSize(.large).formShortcut(KeyboardShortcut("n"))
      .disabled(!directory.warning.isEmpty).spot("sites.add")
    }
  }
  var grid: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(spacing: 12) {
          Color.clear.frame(height: 0).id("top").padding(.bottom, -12)
          if !directory.warning.isEmpty {
            Text(directory.warning).foregroundStyle(.orange)
          } else if filtered.isEmpty {
            VStack(spacing: 12) {
              Image(systemName: filter.isEmpty ? "star" : "magnifyingglass").font(.title2)
                .foregroundStyle(.secondary)
              Text(directory.sites.isEmpty ? "还没有常用网站" : "没有找到匹配的网站").font(.headline)
              if !filter.isEmpty {
                Button("清空搜索") { filter = "" }
              } else {
                Text("点击右上方的「添加网站」，保存常用的注册入口。").foregroundStyle(.secondary)
              }
            }.frame(maxWidth: .infinity).padding(20).surface()
          } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 224), spacing: 14)], spacing: 14) {
              ForEach(filtered) { saved in tile(saved, first: saved.id == filtered.first?.id) }
            }
          }
        }.padding(2).padding(.bottom, 12)
      }.onChange(of: filter) { _, _ in proxy.scrollTo("top", anchor: .top) }
        .onChange(of: step) { _, key in if key != nil { proxy.scrollTo("top", anchor: .top) } }
    }
  }
  var basics: some View {
    HStack(spacing: 16) {
      Button {
        GuidePanel.shared.open(.beginner, practice: true)
      } label: {
        Label("模拟注册", systemImage: "graduationcap").font(.system(size: 13, weight: .semibold))
      }.buttonStyle(.plain).foregroundStyle(accent).help("用示例资料练习，不会创建真实账号")
      Divider().frame(height: 16)
      ManualLink(.beginner, "注册第一步")
      ManualLink(.virtual, "虚拟邮箱怎么用")
      ManualLink(.apple, "绑定 Apple 邮件")
      Spacer(minLength: 0)
      Button {
        hideBasics = true
      } label: {
        Image(systemName: "xmark").foregroundStyle(.secondary)
      }
      .buttonStyle(.plain).help("隐藏新手提示。可在设置中重新显示。")
    }.padding(.horizontal, 14).frame(height: 44).background(
      .primary.opacity(0.035), in: .rect(cornerRadius: 12)
    ).spot("sites.basics")
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 17) {
      HStack(spacing: 12) {
        Text("网站注册").font(.system(size: 27, weight: .bold))
        Spacer()
        GuideButton(.sites)
      }
      hero
      sectionHeader.padding(.top, 6).padding(.horizontal, 2)
      grid
      if !hideBasics { basics }
    }.padding(.horizontal, 27).padding(.top, 20).padding(.bottom, 12)
      .onChange(of: step) { _, current in if current != nil { focus = nil } }
      .onChange(of: options.external) { _, _ in browserOverride = nil }

      .onChange(of: ws.url) { _, _ in attempted = false }
      .onChange(of: ws.kind) { _, _ in attempted = false }
      .sheet(item: $editing) { draft in
        WebsiteEditor(draft: draft) { saved in
          filter = ""
          if draft.old == nil || draft.old?.id == domain { choose(saved) }
        }
      }
      .sheet(item: $qr) { item in Mobile(site: item) }
      .alert(
        "移除网站收藏？", isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
        presenting: removal
      ) { item in
        Button("取消", role: .cancel) {}
        Button("移除", role: .destructive) {
          directory.remove(item.id)
          LocalIcons.shared.save(nil, for: item.id)
        }
      } message: { item in
        Text(item.id + "\n会保留账号库里的所有记录。")
      }
      .alert("已有注册窗口", isPresented: $replacing) {
        Button("继续原注册") { open(id: "registration") }
        Button("结束并切换", role: .destructive) { launch() }
        Button("取消", role: .cancel) {}
      } message: {
        Text("当前正在为 \(site.address) 打开 \(site.domain)。切换到 \(domain) 会丢弃未保存的资料并关闭原内置页面。")
      }
  }
}
