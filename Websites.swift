import Foundation
import SwiftUI

enum WebAddress {
  static func validHost(_ host: String) -> Bool {
    let labels = host.components(separatedBy: ".")
    return host.utf8.count <= 253 && labels.count >= 2
      && labels.last!.range(of: "^[a-z]{2,63}$|^xn--[a-z0-9-]{2,59}$", options: .regularExpression)
        != nil
      && labels.allSatisfy {
        $0.utf8.count <= 63 && !$0.hasPrefix("-") && !$0.hasSuffix("-")
          && $0.range(of: "^[a-z0-9-]+$", options: .regularExpression) != nil
      }
  }
  static func parse(_ input: String) -> URL? {
    let v = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !v.isEmpty, v.utf8.count <= 4096, !v.contains("\\"),
      v.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil
    else { return nil }
    let raw = v.lowercased().hasPrefix("https://") ? String(v.dropFirst(8)) : v
    guard !raw.hasPrefix("/"),
      let authority = raw.split(
        omittingEmptySubsequences: false, whereSeparator: { "/?#".contains($0) }
      ).first,
      !authority.contains("%"), !authority.hasSuffix(":"), !authority.contains("@"),
      var c = URLComponents(string: "https://" + raw), c.user == nil, c.password == nil,
      let host = c.url?.host?.lowercased(), validHost(host),
      (1...65535).contains(c.port ?? 443)
    else { return nil }
    c.host = host
    if c.port == 443 { c.port = nil }
    return c.url
  }

  // The identity used for credentials never includes paths, queries or fragments.
  static func domain(_ url: URL?) -> String? {
    guard let url, url.scheme?.lowercased() == "https", let parsed = parse(url.absoluteString),
      let host = parsed.host?.lowercased()
    else { return nil }
    return host + (parsed.port.map { ":" + String($0) } ?? "")
  }
  static func publicLink(_ value: String) -> URL? {
    guard let url = parse(value), url.query == nil, url.fragment == nil else { return nil }
    return url
  }
}
struct Website: Identifiable, Codable, Equatable {
  var title: String
  let signup: URL
  let login: URL?
  var id: String { WebAddress.domain(signup) ?? "" }
  var homepage: URL { URL(string: "https://" + id + "/") ?? signup }
  var valid: Bool {
    guard !id.isEmpty, !title.cleaned.isEmpty, title.count <= 50,
      login == nil
        || WebAddress.domain(login) == id && login?.query == nil && login?.fragment == nil
    else { return false }
    return WebAddress.publicLink(signup.absoluteString) != nil || signup == Self.quick.signup
  }
  static let quick = Website(
    title: "AWS Quick",
    signup: URL(
      string:
        "https://signup.aws.amazon.com/billing/signup/service?app=AmazonQuickSuite&tier=free&funnel=boost#/validation"
    )!, login: nil)
  static let presets: [Website] = [
    .quick,
    Website(
      title: "GitHub", signup: URL(string: "https://github.com/signup")!,
      login: URL(string: "https://github.com/login")!),
    Website(
      title: "Notion", signup: URL(string: "https://app.notion.com/signup")!,
      login: URL(string: "https://app.notion.com/login")!),
    Website(
      title: "Canva", signup: URL(string: "https://www.canva.com/signup/")!,
      login: URL(string: "https://www.canva.com/login/")!),
    Website(
      title: "Dropbox", signup: URL(string: "https://www.dropbox.com/register")!,
      login: URL(string: "https://www.dropbox.com/login")!),
    Website(
      title: "GitLab", signup: URL(string: "https://gitlab.com/users/sign_up")!,
      login: URL(string: "https://gitlab.com/users/sign_in")!),
  ]
}
@MainActor final class Directory: ObservableObject {
  static let shared = Directory()
  private let defaults: UserDefaults
  private let key = "sites.v2"
  @Published private(set) var sites: [Website] = []
  @Published var warning = ""
  init(_ defaults: UserDefaults = .standard) {
    self.defaults = defaults
    guard defaults.object(forKey: key) != nil else {
      sites = Website.presets
      return
    }
    guard let data = defaults.data(forKey: key),
      let list = try? JSONDecoder().decode([Website].self, from: data),
      list.allSatisfy(\.valid), Set(list.map(\.id)).count == list.count
    else {
      warning = "无法读取网站收藏，已暂停修改以保留原数据。仍可直接输入网址。"
      return
    }
    sites = list
  }
  func site(_ domain: String) -> Website? { sites.first { $0.id == domain } }
  private func write(_ list: [Website]) {
    guard warning.isEmpty, list.allSatisfy(\.valid), let data = try? JSONEncoder().encode(list)
    else { return }
    defaults.set(data, forKey: key)
    sites = list
  }
  func save(_ site: Website, replacing id: String? = nil) {
    var list = sites
    if let id, let index = list.firstIndex(where: { $0.id == id }) {
      guard id == site.id || self.site(site.id) == nil else { return }
      list[index] = site
    } else if self.site(site.id) == nil {
      list.insert(site, at: 0)
    } else {
      return
    }
    write(list)
  }
  func remove(_ id: String) { write(sites.filter { $0.id != id }) }
  func restore() { write(sites + Website.presets.filter { site($0.id) == nil }) }
}
