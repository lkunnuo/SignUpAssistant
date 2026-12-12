import SwiftUI

struct LibraryView: View {
  @ObservedObject var lib = Library.shared
  @ObservedObject var directory = Directory.shared
  @State private var query = ""
  @State private var pendingRemoval: Account?
  var filtered: [Account] {
    lib.accounts.filter { item in
      query.cleaned.isEmpty
        || [item.domain, item.label, directory.site(item.domain)?.title ?? ""]
          .contains { $0.cleaned.contains(query.cleaned) }
    }
  }
  func row(_ item: Account) -> some View {
    let site = directory.site(item.domain)
    return HStack(spacing: 12) {
      SiteBadge(domain: item.domain)
      VStack(alignment: .leading, spacing: 5) {
        HStack(spacing: 6) {
          Text(item.domain).font(.headline).help(item.domain)
          if item.passwordless { Text("无独立密码").font(.caption).foregroundStyle(.secondary) }
          if item.legacy { Text("Quick · 7.0").font(.caption).foregroundStyle(.secondary) }
        }
        Text(item.label).foregroundStyle(.secondary).help(item.label)
      }.lineLimit(1).truncationMode(.middle).textSelection(.enabled)
      Spacer(minLength: 2)
      if let link = site?.login ?? URL(string: "https://" + item.domain + "/") {
        Link(destination: link) { Image(systemName: "arrow.up.right.square") }
          .help("在系统浏览器打开 " + link.absoluteString)
      }
      Button("复制" + item.kind.title) { lib.copy(item, field: 0) }
      if item.kind != .username { Button("复制用户名") { lib.copy(item, field: 1) } }
      if !item.passwordless { Button("复制密码") { lib.copy(item, field: 2) } }
      Button(role: .destructive) {
        pendingRemoval = item
      } label: {
        Image(systemName: "trash")
      }.help("移除本机凭据")
    }.buttonStyle(.glass).padding(14).surface(17)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text("账号库").font(.system(size: 27, weight: .bold))
        GuideButton(.library)
        Spacer()
        if !lib.accounts.isEmpty {
          HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索网站、邮箱或尾号", text: $query).textFieldStyle(.plain)
            if !query.isEmpty {
              Button {
                query = ""
              } label: {
                Image(systemName: "xmark.circle.fill")
              }.buttonStyle(.plain)
            }
          }.padding(.horizontal, 14).frame(width: 228, height: 35).glassEffect().spot(
            "library.search")
        }
      }
      HStack(spacing: 14) {
        Emblem(symbol: "lock.shield.fill", color: iris, size: 46)
        VStack(alignment: .leading, spacing: 5) {
          Text("系统钥匙串").font(.headline)
          Text("账号按注册域名分别保存。用户名、手机号和密码在复制时从钥匙串读取。").foregroundStyle(.secondary)
        }
        Spacer()
      }.padding(18).surface().spot("library.info")
      if !lib.warning.isEmpty {
        Quiet(symbol: "exclamationmark.triangle", title: "账号库暂停使用", detail: lib.warning)
      } else if filtered.isEmpty {
        Quiet(
          symbol: lib.accounts.isEmpty ? "key.fill" : "magnifyingglass",
          title: lib.accounts.isEmpty ? "还没有保存的账号" : "没有匹配的账号",
          detail: lib.accounts.isEmpty ? "注册成功后，在注册助手核对网站与邮箱，点击「保存到账号库」。" : "试试网站域名或邮箱的一部分。"
        ).spot("library.empty")
      } else {
        ScrollView {
          LazyVStack(spacing: 10) { ForEach(filtered) { item in row(item) } }.padding(2)
        }.spot("library.rows")
      }
      if !lib.message.isEmpty { Text(lib.message).foregroundStyle(.secondary) }
    }.padding(.horizontal, 25).padding(.vertical, 18)
      .task(id: lib.message) {
        guard !lib.message.isEmpty else { return }
        do {
          try await Task.sleep(for: .seconds(5))
          lib.message = ""
        } catch {}
      }
      .alert(
        "移除这条本机凭据？",
        isPresented: Binding(
          get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
        presenting: pendingRemoval
      ) { item in
        Button("取消", role: .cancel) {}
        Button("移除", role: .destructive) { lib.remove(item) }
      } message: { item in
        Text(
          item.domain + "\n" + item.label + "\n仅删除这条钥匙串凭据和索引，网站账号和邮箱别名将保留。"
            + (item.legacy ? "此旧凭据也会从 7.0 分发版中移除。" : ""))
      }
  }
}
