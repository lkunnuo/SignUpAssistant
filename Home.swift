import AppKit
import SwiftUI

final class DeskState: ObservableObject {
  @Published var owner = ""
  var manual: Bool { method != "Quick 别名" }
  @Published var method = "普通邮箱"
  @Published var label = ""
  @Published var purpose = ""
  @Published var query = ""
  @Published var note = ""
  @Published var chosen: UUID?
  @Published var remove = false
  @Published var subject = ""
}
struct Desk: View {
  @Environment(\.openWindow) var open
  @StateObject private var mail = MailData()
  @ObservedObject private var options = Options.shared
  @AppStorage("aliases.v1") private var raw = "[]"
  @AppStorage("destination.v1") private var lastTarget = ""
  @State private var target = ""
  @ObservedObject private var workspace = Workspace.shared
  @ObservedObject private var site = Site.shared
  @StateObject private var ui = DeskState()
  let methods = ["普通邮箱", "Gmail +", "Addy.io", "自有域名", "Quick 别名"]
  var records: [Entry] { (try? JSONDecoder().decode([Entry].self, from: Data(raw.utf8))) ?? [] }
  var readable: Bool { (try? JSONDecoder().decode([Entry].self, from: Data(raw.utf8))) != nil }
  var current: Entry? { visible.first { $0.id == ui.chosen } ?? visible.first }
  var address: String { build(target.cleaned, ui.label, ui.method) }
  func save(_ list: [Entry]) {
    guard readable else {
      ui.note = "地址数据无法读取，已保留原记录。"
      return
    }
    if let data = try? JSONEncoder().encode(list) { raw = String(decoding: data, as: UTF8.self) }
  }
  func update(_ e: Entry) { save(records.map { $0.id == e.id ? e : $0 }) }
  func add() {
    guard !address.isEmpty else { return }
    if let e = records.first(where: {
      $0.email.cleaned == address
    }) {
      ui.chosen = e.id
      ui.query = ""
      ui.note = "已选中现有地址。"
      return
    }
    let e = Entry(
      email: address, target: target.cleaned,
      purpose: ui.purpose.cleaned.isEmpty
        ? ui.method : ui.purpose.trimmingCharacters(in: .whitespacesAndNewlines), method: ui.method)
    save([e] + records)
    ui.chosen = e.id
    ui.query = ""
    ui.purpose = ""
    ui.label = ""
    ui.note = "地址已保存。"
  }
  func compose(_ e: Entry) {
    guard valid(e.email) else {
      ui.note = "无法打开草稿，请检查地址。"
      return
    }
    var c = URLComponents()
    c.scheme = "mailto"
    c.percentEncodedPath =
      e.email.addingPercentEncoding(
        withAllowedCharacters: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~@"))
      ) ?? ""
    c.queryItems = [
      URLQueryItem(name: "subject", value: ui.subject),
      URLQueryItem(name: "body", value: "此邮件仅用于确认别名收件，无需回复。"),
    ]
    guard let u = c.url, NSWorkspace.shared.open(u) else {
      ui.note = "无法打开默认邮件应用。"
      return
    }
    var item = e
    item.subject = ui.subject
    update(item)
    ui.note = "请从另一个邮箱发送草稿，待同步后点「检查收件」。"
  }
  func verify(_ e: Entry, watch: Bool) {
    guard !e.subject.isEmpty else { return }
    let scope = MailScope(target: e.target, recipient: e.email, subject: e.subject)
    mail.check(scope, settings: options.mailPolicy, watch: watch) { rows in
      guard testing, var item = records.first(where: { $0.id == e.id && $0.subject == e.subject }),
        item.matches(rows, e.target)
      else { return }
      item.tested = Date()
      item.subject = ""
      if item.state == "未使用" { item.state = "已测试" }
      update(item)
      testing = false
      ui.note = "已在目标邮箱匹配测试邮件。此结果只验证收件。"
    }
  }
  func scan(_ acc: [String]) {
    let selected = acc[1].cleaned
    mail.check(settings: options.mailPolicy) { rows in
      guard importing, mail.account == acc[0] else { return }
      let old = records
      let found = discover(rows, selected, old)
      target = selected
      lastTarget = selected
      filter = "全部"
      ui.method = "Gmail +"
      ui.label = ""
      ui.query = ""
      ui.purpose = ""
      if let first = found.first {
        save(found + old)
        ui.chosen = first.id
        ui.note = "已导入 " + String(found.count) + " 个别名。"
      } else {
        ui.chosen = old.first(where: { $0.target == selected })?.id
        ui.note = "检查了 " + String(rows.count) + " 封邮件，没有发现新的加号地址。"
      }
      importing = false
    }
  }
  var importSheet: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Label("从邮件导入", systemImage: "tray.and.arrow.down").font(.title2.bold())
        Spacer()
        GuideButton(.transfer)
      }
      Text("在所选 Gmail 最近的 \(options.mailPolicy.limit) 封收件中查找加号地址。已保存的地址会自动跳过。").lineSpacing(4)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      if mail.accounts.isEmpty {
        Label("请先把原 Gmail 添加到 Mac 的「邮件」App，并确认收件箱已经同步。", systemImage: "envelope")
          .fixedSize(horizontal: false, vertical: true)
        ManualLink(.apple, "查看绑定 Apple 邮件的图解")

      } else {
        Spacer(minLength: 0)
        Picker("收件邮箱", selection: Binding(get: { mail.account }, set: { mail.choose($0) })) {
          ForEach(mail.accounts, id: \.self) { a in Text(a[1]).tag(a[0]) }
        }.spot("transfer.account")
      }
      if mail.running || mail.failed { MailProgress(mail: mail) }
      Spacer(minLength: 0)
      HStack {
        Button("取消") {
          importing = false
          mail.clear()
        }.buttonStyle(.glass).formShortcut(.cancelAction)
        Spacer()
        if mail.accounts.isEmpty {
          Button("连接邮件") { mail.connect(gmailOnly: true, preferred: lastTarget) }.mainAction()
            .disabled(mail.running).formShortcut(.defaultAction).spot(
              "transfer.connect")
        } else {
          Button("导入别名") {
            guard let a = mail.accounts.first(where: { $0[0] == mail.account }) else { return }
            scan(a)
          }.mainAction().disabled(mail.running).formShortcut(.defaultAction).spot("transfer.go")
        }
      }
    }.padding(26).frame(width: 446, height: 351).background(Backdrop()).guided(.transfer)
  }
  func generate() {
    guard let e = quickEntry(target, ui.owner, records) else { return }
    let old = records
    if old.contains(where: { $0.id == e.id }) {
      ui.note = "已选中现有 Quick 别名。"
    } else {
      save([e] + old)
      ui.note = "地址已保存。"
    }
    ui.query = ""
    ui.chosen = e.id
  }
  func copyAlias(_ e: Entry) {
    ui.note = Clipboard.copy(e.email)
  }
  @State private var applyToSite = false
  @State private var editing = false
  @State private var testing = false
  @State private var importing = false
  @Environment(\.openSettings) var openSettings
  @State private var filter = "全部"
  @ObservedObject private var lib = Library.shared
  var visible: [Entry] {
    records.filter { e in
      (filter == "全部" || e.state == filter)
        && (ui.query.cleaned.isEmpty
          || [e.email, e.target, e.purpose].contains { $0.lowercased().contains(ui.query.cleaned) })
    }
  }
  var gmailChoices: [String] {
    GmailPlus.mailboxes(
      [lastTarget, options.defaultEmail, workspace.email] + records.map { $0.target })
  }
  func changeLabel() {
    ui.label = GmailPlus.label(excluding: ui.label, saved: records)
  }
  func newEntry(plus: Bool = false, fromSite: Bool = false) {
    applyToSite = fromSite
    if plus {
      let preferred = fromSite ? workspace.email : (current?.target ?? "")
      target = GmailPlus.base(preferred) ?? gmailChoices.first ?? ""
    } else {
      target = lastTarget.isEmpty ? options.defaultEmail : lastTarget
    }
    ui.method = plus ? "Gmail +" : methods[0]
    ui.label = ""
    if plus { changeLabel() }
    ui.purpose = ""
    ui.owner = ""
    mail.clear()
    ui.note = ""
    editing = true
  }
  func showGuide() {
    GuidePanel.shared.open(workspace.page == .sites ? .beginner : workspace.page.topic)
  }
  func test(_ e: Entry) {
    mail.clear()
    ui.chosen = e.id
    ui.subject =
      e.subject.isEmpty ? "注册助手-" + String(UUID().uuidString.prefix(12)) : e.subject
    testing = true
  }
  var rail: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 9) {
        BrandIcon(size: 45)
        Text("注册助手").font(.system(size: 21, weight: .bold, design: .rounded)).tracking(-0.6)
      }.padding(.leading, 7).padding(.top, 14).padding(.bottom, 26)
      SideItem(title: "网站注册", symbol: "globe", selected: workspace.page == .sites) {
        workspace.page = .sites
      }
      SideItem(
        title: "邮箱与别名", symbol: "at", selected: workspace.page == .aliases, count: records.count
      ) { workspace.page = .aliases }.spot("main.alias")
      SideItem(title: "收件箱", symbol: "tray", selected: workspace.page == .inbox) {
        workspace.page = .inbox
      }.spot("main.mail")
      SideItem(
        title: "账号库", symbol: "key", selected: workspace.page == .library, count: lib.accounts.count
      ) { workspace.page = .library }.spot("main.accounts")
      if site.active {
        Divider().padding(.horizontal, 10).padding(.vertical, 10)
        SideItem(title: "继续注册", symbol: "macwindow") { open(id: "registration") }.spot(
          "main.resume")
      }
      Spacer(minLength: 12)
      SideItem(title: "设置", symbol: "gearshape") { openSettings() }.help("软件设置（⌘,）").spot(
        "main.settings")
      SideItem(title: "使用指南", symbol: "questionmark.circle") { showGuide() }.help(
        "按功能查找步骤，或按 ⌘/ 开始分步引导"
      ).spot("main.manual")
      Divider().padding(.horizontal, 10).padding(.vertical, 8)
      Button {
        open(id: ProductInfo.windowID)
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "info.circle")
          Text("关于注册助手")
          Spacer()
          Text(ProductInfo.version).monospacedDigit()
        }.font(.callout.weight(.medium)).contentShape(Rectangle())
      }.buttonStyle(.plain).foregroundStyle(.secondary).padding(.horizontal, 13).padding(
        .bottom, 13
      )
      .help("介绍、快速上手、隐私与功能限制").spot("main.about")
    }.padding(12).frame(width: 218).glassEffect(.regular, in: .rect(cornerRadius: 28))
  }
  func field(_ caption: String, _ placeholder: String, _ value: Binding<String>) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(caption).font(.system(size: 13, weight: .semibold))
      TextField(placeholder, text: value).editBox().accessibilityLabel(caption)
    }
  }
  var editor: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Emblem(symbol: "plus", size: 36)
        Text("添加邮箱或别名").font(.title2.bold())
        Spacer()
        GuideButton(.address)
      }
      Picker("地址类型", selection: $ui.method) { ForEach(methods, id: \.self) { Text($0).tag($0) } }
        .pickerStyle(.segmented).labelsHidden().controlSize(.large).onChange(of: ui.method) {
          _, next in
          ui.label = ""
          if next == "Gmail +" {
            target = GmailPlus.base(target) ?? gmailChoices.first ?? ""
            changeLabel()
          }
        }.spot("address.type")
      HStack {
        ManualLink(.virtual, "虚拟邮箱的要求")
        Spacer()
        ManualLink(.apple, "如何绑定 Apple 邮件")
      }.font(.callout)
      let plus = ui.method == "Gmail +" || !ui.manual
      let direct = ui.method == "普通邮箱"
      HStack(alignment: .bottom, spacing: 10) {
        field(direct ? "邮箱地址" : "收件邮箱", plus ? "原始 Gmail 地址" : "name@example.com", $target)
        if plus && !gmailChoices.isEmpty {
          Menu("选择邮箱") {
            ForEach(gmailChoices, id: \.self) { item in Button(item) { target = item } }
          }.fixedSize().controlSize(.large)
        }
      }.spot("address.target")
      if ui.manual {
        if ui.method == "Gmail +" {
          HStack(alignment: .bottom, spacing: 10) {
            field("加号标签", "1–32 位英文字母或数字", $ui.label)
            Button(action: changeLabel) {
              Label(
                ui.label.cleaned.isEmpty ? "自动生成" : "换一个",
                systemImage: "arrow.triangle.2.circlepath")
            }.buttonStyle(.bordered).controlSize(.large).help("生成一个新的随机标签，也可以直接编辑")
          }.spot("address.tag")
        } else if !direct {
          field("转发地址", "已配置的完整别名", $ui.label).spot("address.tag")
        }
        field("用途（选填）", "例如，个人邮箱", $ui.purpose).spot("address.purpose")
      } else {
        field("使用者昵称（选填）", "用于区分本机记录", $ui.owner).spot("address.purpose")
      }
      let preview = ui.manual ? address : build(target.cleaned, "awsquick", "Gmail +")
      HStack(spacing: 12) {
        Image(systemName: "at").font(.title3).foregroundStyle(.blue)
        Text(
          !preview.isEmpty
            ? preview
            : target.cleaned.isEmpty
              ? "填写后预览地址"
              : plus && !target.cleaned.gmail
                ? "请使用不含加号的 @gmail.com 原邮箱"
                : !valid(target.cleaned)
                  ? "请检查邮箱格式"
                  : plus
                    ? "标签只填 1–32 位英文字母或数字，无需输入 +"
                    : ui.label.cleaned == target.cleaned ? "转发地址不能和收件邮箱相同" : "请填写已开通转发的完整邮箱地址"
        ).textSelection(.enabled).lineLimit(2)
        Spacer()
      }.padding(14).surface(14).spot("address.preview")
      Text(
        direct
          ? "用这个地址注册，也在这个邮箱收信。"
          : !plus
            ? "请先在服务商处开通转发。注册时使用转发地址，验证邮件会寄到收件邮箱。"
            : preview.isEmpty
              ? "例如标签填 books，验证邮件仍然在原 Gmail 收件箱里。" : "网站填写上方别名，收信请登录 " + target.cleaned
      ).font(.callout).foregroundStyle(.secondary).lineLimit(2).truncationMode(.middle)
      HStack {
        Button("取消") { editing = false }.formShortcut(.cancelAction).buttonStyle(.glass)
        Spacer()
        Button(applyToSite && ui.method == "Gmail +" ? "保存并使用" : "保存地址") {
          guard readable, !preview.isEmpty else { return }
          editing = false
          filter = "全部"
          lastTarget = target.cleaned
          if ui.manual { add() } else { generate() }
          if applyToSite && ui.method == "Gmail +" {
            workspace.kind = .email
            workspace.email = preview
            ui.note = "加号邮箱已保存并填入首页。"
          }
        }.mainAction().formShortcut(.defaultAction).disabled(
          preview.isEmpty || !readable
        ).spot("address.save")
      }
    }.padding(24).frame(width: 510).background(Backdrop()).tint(ocean).guided(.address)
  }
  func useAddress(_ e: Entry) {
    ui.chosen = e.id
    workspace.kind = .email
    workspace.email = e.email
    workspace.page = .sites
  }
  func hero(_ e: Entry) -> some View {
    ZStack(alignment: .leading) {
      Sky()
      HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 9) {
            Text(e.purpose).font(.system(size: 15, weight: .semibold)).lineLimit(1)
            StatusMark(value: e.state)
          }
          Text(e.email).font(.system(size: 24, weight: .bold, design: .rounded)).minimumScaleFactor(
            0.68
          ).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(e.email)
          HStack(spacing: 7) {
            Image(systemName: "arrow.turn.down.right")
            Text(e.target == e.email ? "直接收件" : "收件至 " + e.target).lineLimit(1).truncationMode(
              .middle
            ).textSelection(.enabled)
              .help(e.target)
          }.foregroundStyle(.secondary).font(.system(size: 13))
          HStack(spacing: 9) {
            Button {
              useAddress(e)
            } label: {
              Label("用于注册", systemImage: "arrow.up.right")
            }.mainAction().help("带入网站注册页").spot("aliases.use")
            Button {
              copyAlias(e)
            } label: {
              Label("复制地址", systemImage: "doc.on.doc")
            }.buttonStyle(.glass).controlSize(.large).spot("aliases.copy")
            Button {
              test(e)
            } label: {
              Label(
                e.subject.isEmpty ? "收信测试" : "检查收件",
                systemImage: e.tested == nil ? "envelope.badge" : "checkmark.circle")
            }.buttonStyle(.glass).controlSize(.large).help(
              e.tested.map { "上次收信测试  " + $0.formatted(date: .numeric, time: .shortened) }
                ?? "查看测试草稿与检查收件"
            ).spot("aliases.test")
          }.padding(.top, 8).fixedSize()
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 25)
        LetterArt().scaleEffect(0.75).frame(width: 188).padding(.horizontal, 16)
      }
    }.frame(height: 210).clipShape(.rect(cornerRadius: 25)).overlay(
      RoundedRectangle(cornerRadius: 25).stroke(.white.opacity(0.42)))
  }
  var firstAddress: some View {
    ZStack {
      Sky()
      VStack(spacing: 14) {
        Spacer(minLength: 30)
        LetterArt(adding: true).scaleEffect(0.82).padding(.bottom, 5)
        Text("添加第一个邮箱").font(.system(size: 25, weight: .bold))
        Text("有 Gmail？点「生成加号邮箱」即可预览新别名，来信仍进原收件箱。").font(.system(size: 14)).foregroundStyle(
          .secondary)
        HStack(spacing: 12) {
          createButton
          plusButton
          importButton
        }.padding(.top, 10)
        Spacer(minLength: 20)
        HStack(spacing: 24) {
          ManualLink(.virtual, "虚拟邮箱怎么用")
          ManualLink(.apple, "如何绑定 Apple 邮件")
        }.padding(.bottom, 26)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).clipShape(.rect(cornerRadius: 25))
  }
  var plusButton: some View {
    Button {
      newEntry(plus: true)
    } label: {
      Label("生成加号邮箱", systemImage: "envelope.badge")
    }.buttonStyle(.bordered).controlSize(.large).spot("aliases.plus")
      .help("用原 Gmail 生成一个加号别名")
  }
  var createButton: some View {
    Button {
      newEntry()
    } label: {
      Label("添加地址", systemImage: "plus")
    }.mainAction().formShortcut(
      KeyboardShortcut("n")
    ).spot("aliases.add")
  }
  var importButton: some View {
    Button {
      mail.clear()
      importing = true
    } label: {
      Label("从邮件导入", systemImage: "tray.and.arrow.down")
    }.buttonStyle(.bordered).controlSize(.large).help("在 Apple 邮件中查找已有 Gmail 加号地址").spot(
      "aliases.import")
  }
  func changeState(_ e: Entry, _ name: String) {
    var item = e
    item.state = name
    if item.first == nil && (name == "已注册" || name == "被拒绝") { item.first = Date() }
    update(item)
  }
  func line(_ e: Entry, selected: Bool) -> some View {
    return HStack(spacing: 12) {
      Button {
        ui.chosen = e.id
      } label: {
        HStack(spacing: 12) {
          Emblem(
            symbol: e.method == "Gmail +"
              ? "envelope.fill" : e.method == "Addy.io" ? "arrowshape.turn.up.right.fill" : "globe",
            color: e.method == "Gmail +" ? ocean : e.method == "Addy.io" ? iris : aqua, size: 36)
          VStack(alignment: .leading, spacing: 4) {
            Text(e.purpose).font(.system(size: 14, weight: .semibold))
            Text(e.email).font(.callout).foregroundStyle(.secondary).truncationMode(.middle)
          }
          Spacer()
          Text(e.method).font(.callout).foregroundStyle(.secondary)
          StatusMark(value: e.state).frame(width: 76)
        }.lineLimit(1).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
      Menu {
        Menu("记录状态") {
          ForEach(["未使用", "已注册", "被拒绝", "已停用"], id: \.self) { v in Button(v) { changeState(e, v) } }
        }
        Divider()
        Button("移除本地记录", role: .destructive) {
          ui.chosen = e.id
          ui.remove = true
        }
      } label: {
        Image(systemName: "ellipsis.circle")
      }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 25).help("更多操作")
    }.padding(.horizontal, 14).padding(.vertical, 12).background(
      selected ? Color.blue.opacity(0.08) : Color.clear, in: .rect(cornerRadius: 13))
  }
  var aliases: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack {
        Text("邮箱与别名").font(.system(size: 27, weight: .bold))
        GuideButton(.aliases)
        Spacer()
        if !records.isEmpty {
          importButton
          plusButton
          createButton
        }
      }
      if !readable {
        Quiet(symbol: "exclamationmark.triangle", title: "地址列表无法读取", detail: "为保留原始数据，已暂停对地址列表的修改。")
      } else if records.isEmpty {
        firstAddress
      } else {
        if let e = current { hero(e).surface(25) }
        HStack {
          Text("地址列表").font(.system(size: 18, weight: .semibold))
          Text("\(visible.count)").font(.callout).foregroundStyle(.secondary)
          Spacer()
          HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索地址或用途", text: $ui.query).textFieldStyle(.plain)
            if !ui.query.isEmpty {
              Button {
                ui.query = ""
              } label: {
                Image(systemName: "xmark.circle.fill")
              }.buttonStyle(.plain)
            }
          }.padding(.horizontal, 13).frame(width: 185, height: 34).glassEffect()
          Menu {
            ForEach(["全部", "已测试", "未使用", "已收信", "已注册", "被拒绝", "已停用"], id: \.self) { x in
              Button(x) { filter = x }
            }
          } label: {
            Label(filter == "全部" ? "筛选" : filter, systemImage: "line.3.horizontal.decrease")
          }.menuStyle(.button).buttonStyle(.glass)
        }.spot("aliases.filter")
        if visible.isEmpty {
          VStack {
            Spacer()
            Image(systemName: "magnifyingglass").font(.system(size: 32)).foregroundStyle(.secondary)
            Text("没有匹配的地址").font(.title3.bold()).padding(.top, 7)
            Button("清除搜索和筛选") {
              filter = "全部"
              ui.query = ""
            }.buttonStyle(.glass).controlSize(.large).padding(.top, 4)
            Spacer()
          }.frame(maxWidth: .infinity).surface()
        } else {
          let selectedID = current?.id
          ScrollView {
            LazyVStack(spacing: 4) {
              ForEach(visible) { e in line(e, selected: selectedID == e.id) }
            }.padding(7)
          }.surface().spot("aliases.list")
        }
      }
    }.padding(.horizontal, 27).padding(.vertical, 18)
  }
  var testEntry: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let e = current {
        HStack {
          Label("收信测试", systemImage: "envelope.badge").font(.title2.bold())
          Spacer()
          GuideButton(.check)
        }
        Text("用另一个邮箱手动发送草稿。回来点「检查收件」只查一次，或点「等待测试信」自动检查，最多等 \(options.mailPolicy.minutes) 分钟。")
          .foregroundStyle(.secondary)
          .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 10) {
          LabeledContent("收件人", value: e.email)
          Divider()
          LabeledContent("主题", value: ui.subject)
          Divider()
          LabeledContent("正文", value: "此邮件仅用于确认别名收件，无需回复。")
        }.textSelection(.enabled).padding(15).surface(15).spot("check.info")
        if let date = e.tested {
          Text("上次测试通过  " + date.formatted(date: .numeric, time: .shortened)).foregroundStyle(
            .secondary)
        }
        if mail.hasRead || mail.failed || mail.running || mail.status.hasPrefix("已停止")
          || mail.status.hasPrefix("等待已")
        {
          MailProgress(mail: mail)
        }
        HStack {
          Button("取消") {
            mail.clear()
            testing = false
          }.buttonStyle(.glass).formShortcut(.cancelAction)
          Spacer()
          if e.subject.isEmpty {
            Button("打开草稿") {
              testing = false
              compose(e)
            }.mainAction()
          } else if mail.running {
            Button(mail.waiting ? "停止等待" : "停止检查") { mail.stop() }
          } else {
            Button("重开草稿") {
              testing = false
              compose(e)
            }.buttonStyle(.glass)
            Button("检查收件") { verify(e, watch: false) }.buttonStyle(.bordered)
            Button("等待测试信") { verify(e, watch: true) }.mainAction()
          }
        }.spot("check.go")
      }
    }.padding(26).frame(width: 485).background(Backdrop()).guided(.check)
  }
  var body: some View {
    ZStack {
      Backdrop()
      HStack(spacing: 0) {
        rail
        Group {
          switch workspace.page {
          case .sites:
            Start(entries: records, generatePlus: { newEntry(plus: true, fromSite: true) })
          case .inbox: Inbox()
          case .library: LibraryView()
          case .aliases: aliases
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      }.padding(.leading, 13).padding(.bottom, 13).padding(.top, 6)
    }.frame(minWidth: 920, minHeight: 636).tint(ocean)
      .onAppear { if ui.chosen == nil { ui.chosen = records.first?.id } }
      .guided(workspace.page.topic)

      .sheet(isPresented: $editing) { editor }
      .sheet(isPresented: $importing, onDismiss: { mail.clear() }) { importSheet }
      .sheet(isPresented: $testing, onDismiss: { mail.clear() }) { testEntry }
      .onDisappear { mail.clear() }
      .onChange(of: options.mailPolicy) { _, _ in if mail.running { mail.stop() } }
      .overlay(alignment: .bottom) {
        if !ui.note.isEmpty && !editing && workspace.page == .aliases {
          HStack {
            Image(systemName: "info.circle")
            Text(ui.note).lineLimit(3)
            Button {
              ui.note = ""
            } label: {
              Image(systemName: "xmark")
            }.buttonStyle(.plain).help("关闭提示")
          }.padding(15).frame(maxWidth: 530).glassEffect(.regular, in: .rect(cornerRadius: 20))
            .padding(.bottom, 24)
        }
      }.task(id: ui.note) {
        if !ui.note.isEmpty {
          do {
            try await Task.sleep(for: .seconds(5))
            ui.note = ""
          } catch {}
        }
      }
      .alert("只移除本机记录？", isPresented: $ui.remove) {
        Button("取消", role: .cancel) {}
        Button("移除", role: .destructive) {
          save(records.filter { $0.id != ui.chosen })
          ui.chosen = visible.first?.id
          ui.note = "本地记录已移除。"
        }
      } message: {
        Text((current?.email ?? "") + "\n账号库和外部转发规则都会保留。")
      }
  }
}
