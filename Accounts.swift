import AppKit
import Security
import SwiftUI

struct Account: Codable, Identifiable, Equatable {
  let id: UUID
  let domain: String
  let kind: LoginKind
  let index: String
  let label: String
  var legacy: Bool
  var passwordless: Bool
  var updated: Date?
  var key: String { legacy ? index.cleaned : "site-v2." + id.uuidString }
  var validIndex: Bool {
    WebAddress.domain(WebAddress.parse(domain)) == domain
      && (kind == .email
        ? valid(index) && label == index
        : index.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil)
      && (!legacy || (domain == Website.quick.id && kind == .email))
  }
}

protocol SecretStore {
  func save(_ key: String, _ item: Credential) -> OSStatus
  func read(_ key: String) -> Credential?
  func delete(_ key: String) -> OSStatus
}

struct Vault: SecretStore {
  let service: String
  init(service: String = "app.quickalias.distribution.credentials") { self.service = service }
  private func query(_ key: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
      kSecAttrAccount as String: key,
    ]
  }
  func save(_ key: String, _ item: Credential) -> OSStatus {
    guard let data = try? JSONEncoder().encode(item) else { return errSecParam }
    var q = query(key)
    q[kSecValueData as String] = data
    q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    let code = SecItemAdd(q as CFDictionary, nil)
    if code == errSecDuplicateItem {
      return SecItemUpdate(
        query(key) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    }
    return code
  }
  func read(_ key: String) -> Credential? {
    var q = query(key)
    q[kSecReturnData as String] = true
    var ref: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &ref) == errSecSuccess, let data = ref as? Data
    else { return nil }
    return try? JSONDecoder().decode(Credential.self, from: data)
  }
  func delete(_ key: String) -> OSStatus { SecItemDelete(query(key) as CFDictionary) }
}

@MainActor final class Library: ObservableObject {
  static let shared = Library()
  private let defaults: UserDefaults
  private let vault: SecretStore
  private let key = "accounts.v2"
  @Published private(set) var accounts: [Account] = []
  @Published private(set) var warning = ""
  @Published var message = ""
  init(_ defaults: UserDefaults = .standard, vault: SecretStore = Vault()) {
    self.defaults = defaults
    self.vault = vault
    if defaults.object(forKey: key) != nil {
      guard let data = defaults.data(forKey: key),
        let index = try? JSONDecoder().decode([Account].self, from: data),
        index.allSatisfy(\.validIndex), Set(index.map(\.id)).count == index.count,
        Set(index.map { $0.domain + "|" + $0.kind.rawValue + "|" + $0.index }).count == index.count
      else {
        warning = "账号索引无法读取，已暂停修改并保留原始记录。"
        return
      }
      accounts = index
    } else if defaults.object(forKey: "accounts.v1") != nil {
      guard let emails = defaults.stringArray(forKey: "accounts.v1"),
        emails.allSatisfy({ valid($0.cleaned) })
      else {
        warning = "旧版账号索引无法读取，已暂停迁移。原始记录仍保留。"
        return
      }
      var seen = Set<String>()
      accounts = emails.filter { seen.insert($0.cleaned).inserted }.map {
        Account(
          id: UUID(), domain: Website.quick.id, kind: .email, index: $0.cleaned, label: $0.cleaned,
          legacy: true, passwordless: false, updated: nil)
      }
      if let data = try? JSONEncoder().encode(accounts) { defaults.set(data, forKey: key) }
    }
  }
  func find(_ domain: String, _ value: String, kind: LoginKind = .email) -> Account? {
    guard let id = kind.normalize(value) else { return nil }
    let index = kind.index(id, domain: domain)
    return accounts.first { $0.domain == domain && $0.kind == kind && $0.index == index }
  }
  @discardableResult func store(
    domain: String, identifier: String, kind: LoginKind = .email, name: String, password: String,
    passwordless: Bool
  ) -> Bool {
    guard warning.isEmpty, let login = kind.normalize(identifier), passwordless || !password.isEmpty
    else {
      message = warning.isEmpty ? "请检查登录资料和密码。" : warning
      return false
    }
    let old = find(domain, login, kind: kind)
    if old?.passwordless == false && passwordless {
      message = "此账号已有密码。请保留原记录，或在确认后先从账号库移除。"
      return false
    }
    // A v7 update gets a separate key, leaving the old item's contents intact.
    let entry = Account(
      id: old?.id ?? UUID(), domain: domain, kind: kind, index: kind.index(login, domain: domain),
      label: kind.label(login), legacy: false,
      passwordless: passwordless, updated: Date())
    let list = [entry] + accounts.filter { $0.id != entry.id }
    guard entry.validIndex, let data = try? JSONEncoder().encode(list) else {
      message = "无法保存，请检查网站域名。"
      return false
    }
    let status = vault.save(
      entry.key,
      Credential(
        name: kind == .username ? login : name, password: passwordless ? "" : password,
        identifier: login))
    guard status == errSecSuccess else {
      message = "钥匙串写入失败（\(status)），原索引未更改。"
      return false
    }
    defaults.set(data, forKey: key)
    accounts = list
    if kind == .email, let raw = defaults.string(forKey: "aliases.v1"),
      let changed = Entry.markingRegistered(login, in: raw)
    {
      defaults.set(changed, forKey: "aliases.v1")
    }
    message = "已保存到账号库。"
    return true
  }
  func remove(_ item: Account) {
    guard warning.isEmpty, accounts.contains(item) else { return }
    let list = accounts.filter { $0.id != item.id }
    guard let data = try? JSONEncoder().encode(list) else { return }
    let status = vault.delete(item.key)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      message = "钥匙串移除失败（\(status)），记录仍保留。"
      return
    }
    if item.legacy, let old = defaults.stringArray(forKey: "accounts.v1") {
      defaults.set(old.filter { $0.cleaned != item.index.cleaned }, forKey: "accounts.v1")
    }
    defaults.set(data, forKey: key)
    accounts = list
    message = "已移除这条本机记录。"
  }
  func copy(_ item: Account, field: Int) {
    if field == 0 && item.kind == .email {
      message = Clipboard.copy(item.index)
      return
    }
    guard let secret = vault.read(item.key) else {
      message = "无法读取凭据，请检查系统钥匙串授权。"
      return
    }
    message = Clipboard.copy(
      field == 0 ? (secret.identifier ?? "") : field == 1 ? secret.name : secret.password)
  }
}

@MainActor enum Clipboard {
  static var stamp: Int?
  static func clear(_ expected: Int? = nil) {
    guard let active = stamp, expected == nil || active == expected else { return }
    if NSPasteboard.general.changeCount == active { NSPasteboard.general.clearContents() }
    stamp = nil
  }
  static func copy(_ value: String) -> String {
    guard !value.isEmpty else { return "该字段为空。" }
    let p = NSPasteboard.general
    p.prepareForNewContents(with: .currentHostOnly)
    p.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
    guard p.setString(value, forType: .string) else { return "复制失败，请重试。" }
    let mark = p.changeCount
    stamp = mark
    let seconds = Options.shared.timeout
    DispatchQueue.main.asyncAfter(deadline: .now() + Double(seconds)) { clear(mark) }
    return "已复制。剪贴板内容未改变时，\(seconds) 秒后清除。"
  }
}
