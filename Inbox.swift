import SwiftUI

struct MailProgress: View {
  @ObservedObject var mail: MailData
  var compact = false
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(alignment: .center, spacing: 7) {
        if mail.busy {
          ProgressView().controlSize(.small)
        } else if mail.failed {
          Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
        } else if mail.waiting {
          Image(systemName: "clock").foregroundStyle(Color.accentColor)
        } else if !mail.newIDs.isEmpty {
          Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        }
        Text(mail.status).font(.callout.weight(.medium)).fixedSize(
          horizontal: false, vertical: true)
      }
      if mail.waiting || mail.lastChecked != nil {
        TimelineView(.periodic(from: .now, by: mail.waiting ? 1 : 60)) { context in
          let now = context.date
          let checked = mail.lastChecked.map {
            "上次检查 " + $0.formatted(.dateTime.hour().minute().second())
          }
          let remaining = mail.waitingUntil.map { max(0, Int(ceil($0.timeIntervalSince(now)))) }
          let seconds = mail.nextCheck.map { max(0, Int(ceil($0.timeIntervalSince(now)))) }
          let next = seconds.map { "\($0) 秒后再查" }
          let end = remaining.map { "剩余 \(String(format:"%d:%02d",$0/60,$0%60))" }
          let pieces = [checked, next, end].compactMap { $0 }
          Text(pieces.joined(separator: compact && pieces.count > 2 ? "  " : "    "))
            .monospacedDigit()
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
      }
    }.accessibilityElement(children: .combine)
  }
}

struct Inbox: View {
  @StateObject private var d = MailData()
  @ObservedObject private var options = Options.shared
  @State private var query = ""
  var visible: [[String]] {
    d.filtered(query)
  }
  var intro: some View {
    VStack(spacing: 17) {
      Spacer()
      Emblem(symbol: "tray.fill", color: ocean, size: 66)
      Text("连接 Apple 邮件").font(.title2.bold())
      Text("先在 Mac 自带的「邮件」中添加真正收信的邮箱，并确认能看到新邮件。\n使用加号或转发别名时，请绑定最终收件账户。").lineSpacing(5)
        .multilineTextAlignment(.center).foregroundStyle(.secondary)
      Text("无需 iCloud 邮箱。手动查收或开启限时等待，断开后清空预览。").font(.callout).foregroundStyle(.secondary)
      Button(d.busy ? "取消连接" : "连接邮件") {
        if d.busy { d.stop() } else { d.connect() }
      }.mainAction().spot("inbox.connect")
      ManualLink(.apple, "绑定 Apple 邮件教程").spot("inbox.guide")
      MailProgress(mail: d)
      Spacer()
    }.frame(maxWidth: .infinity).surface(24)
  }

  var controls: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        Picker(
          "收件账户",
          selection: Binding(
            get: { d.account },
            set: { id in
              d.choose(id)
              query = ""
            })
        ) {
          ForEach(d.accounts, id: \.self) { a in Text(a[1]).tag(a[0]) }
        }.lineLimit(1).truncationMode(.middle).spot("inbox.pick")
        Spacer(minLength: 4)
        Picker("范围", selection: $options.mailLimit) {
          ForEach([25, 50, 100], id: \.self) { n in Text("最近 \(n) 封").tag(n) }
        }.labelsHidden().fixedSize().accessibilityLabel("查收范围").spot("inbox.range")
      }
      Divider()
      HStack(spacing: 12) {
        MailProgress(mail: d).frame(maxWidth: .infinity, alignment: .leading)
        if d.running {
          Button(d.waiting ? "停止等待" : "取消读取") { d.stop() }
            .buttonStyle(.bordered).controlSize(.large).spot("inbox.wait")
        } else {
          Button {
            d.check(settings: options.mailPolicy, watch: true)
          } label: {
            Label("等待新邮件", systemImage: "clock")
          }
          .buttonStyle(.bordered).controlSize(.large).spot("inbox.wait")
          .help("每 \(options.mailPolicy.interval) 秒检查一次，最多等 \(options.mailPolicy.minutes) 分钟")
          Button {
            d.check(settings: options.mailPolicy)
          } label: {
            Label(d.hasRead ? "刷新" : "读取收件箱", systemImage: "arrow.clockwise")
          }.mainAction().spot("inbox.refresh")
        }
      }.frame(minHeight: 40)
    }.padding(.horizontal, 17).padding(.vertical, 14).surface(17)
  }
  var list: some View {
    VStack(spacing: 0) {
      HStack(spacing: 7) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("主题、发件人或收件人", text: $query).textFieldStyle(.plain)
        if !query.isEmpty {
          Button {
            query = ""
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
          }
          .buttonStyle(.plain).accessibilityLabel("清空邮件搜索")
        }
      }.padding(10).background(.primary.opacity(0.055), in: .rect(cornerRadius: 10)).padding(10)
        .spot("inbox.search")
      if !query.cleaned.isEmpty && !d.newIDs.isEmpty
        && !visible.contains(where: { d.newIDs.contains($0[0]) })
      {
        Button("清空筛选，查看新邮件") { query = "" }.buttonStyle(.link)
      }
      if visible.isEmpty {
        Spacer()
        Text(query.cleaned.isEmpty ? "收件箱暂时为空" : "没有匹配的邮件").foregroundStyle(.secondary)
        Spacer()
      } else {
        ScrollViewReader { reader in
          ScrollView {
            LazyVStack(spacing: 4) {
              ForEach(visible, id: \.self) { r in
                Button {
                  d.open(r[0])
                } label: {
                  VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                      if d.newIDs.contains(r[0]) {
                        Text("新").font(.caption2.bold()).foregroundStyle(.white)
                          .padding(.vertical, 2).padding(.horizontal, 5).background(
                            ocean, in: .capsule)
                      }
                      Text(r[1].isEmpty ? "无主题" : r[1]).font(.headline).lineLimit(2)
                    }
                    Text(r[2]).font(.callout).lineLimit(1).truncationMode(.middle)
                    Text(r[3]).lineLimit(1).font(.caption).foregroundStyle(.secondary)
                  }.frame(maxWidth: .infinity, alignment: .leading).padding(11)
                    .background(
                      d.selection == r[0] ? ocean.opacity(0.13) : Color.clear,
                      in: .rect(cornerRadius: 12)
                    )
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).id(r[0])
              }
            }.padding(.horizontal, 7).padding(.bottom, 7)
          }.onChange(of: visible.first?.first) { _, id in
            if let id { reader.scrollTo(id, anchor: .top) }
          }
        }
      }
    }.frame(minWidth: 208, idealWidth: 255, maxWidth: 335)
  }
  @ViewBuilder var preview: some View {
    if let row = visible.first(where: { $0[0] == d.selection }) {
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          Text(row[1].isEmpty ? "无主题" : row[1]).font(.title3.bold())
          Text(row[2]).foregroundStyle(.secondary)
          Text("收件人  " + (row[4].isEmpty ? "未显示" : row[4])).font(.callout).foregroundStyle(.blue)
          Divider()
          if d.busy && d.message.isEmpty {
            ProgressView().controlSize(.small)
          } else {
            Text(d.message.isEmpty ? d.status : d.message).lineSpacing(4)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled).padding(19)
      }.id(row[0]).frame(minWidth: 278, maxWidth: .infinity)
    } else {
      Quiet(symbol: "envelope.open", title: "选择一封邮件", detail: "点标题才会读取正文。").frame(minWidth: 278)
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Text("收件箱").font(.system(size: 27, weight: .bold))
        GuideButton(.inbox)
        Spacer()
        if !d.accounts.isEmpty {
          Button("断开") {
            d.clear()
            query = ""
          }.buttonStyle(.glass).spot("inbox.disconnect")
        } else {
          Button("添加账户") {
            NSWorkspace.shared.open(
              URL(
                string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!
            )
          }.buttonStyle(.glass).spot("inbox.add")
        }
      }
      if d.accounts.isEmpty {
        intro
      } else {
        controls
        if d.hasRead {
          HSplitView {
            list
            preview
          }.frame(maxHeight: .infinity).surface(18).spot("inbox.messages")
        } else {
          Quiet(
            symbol: "tray", title: d.busy ? "正在读取收件箱" : "选择收信方式",
            detail:
              "「读取收件箱」只查一次。「等待新邮件」每 \(options.mailPolicy.interval) 秒检查一次，最多 \(options.mailPolicy.minutes) 分钟。"
          )
          .frame(maxHeight: .infinity).surface(18)
        }
      }
    }.padding(.horizontal, 24).padding(.vertical, 20).frame(minWidth: 620, minHeight: 455)
      .onChange(of: options.mailPolicy) { old, new in
        if old.limit != new.limit {
          d.resetRange()
          query = ""
        } else if d.waiting {
          d.stop()
        }
      }
      .onDisappear { d.clear() }
  }
}
