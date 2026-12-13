import AppKit
import SwiftUI

func valid(_ address: String) -> Bool {
  guard address.utf8.count <= 254, !address.contains(".."),
    let split = address.lastIndex(of: "@")
  else { return false }
  let local = String(address[..<split])
  let domain = String(address[address.index(after: split)...])
  return !local.isEmpty && local.utf8.count <= 64 && !local.hasPrefix(".") && !local.hasSuffix(".")
    && local.range(of: #"^[a-zA-Z0-9.!#$%&'*+/=?^_{}|`~-]+$"#, options: .regularExpression) != nil
    && WebAddress.validHost(domain.lowercased())
}
struct Entry: Codable, Identifiable {
  var id = UUID()
  var email: String
  var target: String
  var purpose: String
  var method: String
  var state = "未使用"
  var first: Date?
  var tested: Date?
  var subject = ""
  func matches(_ rows: [[String]], _ mailbox: String) -> Bool {
    !subject.isEmpty && mailbox.cleaned == target.cleaned
      && rows.contains { row in
        row.count == 5 && row[1] == subject
          && row[4].components(separatedBy: ",").map { $0.cleaned }.contains(email.cleaned)
      }
  }
}
extension Entry {
  // Keep the local status consistent with a confirmed save in the registration window.
  static func markingRegistered(_ email: String, in raw: String) -> String? {
    guard var entries = try? JSONDecoder().decode([Entry].self, from: Data(raw.utf8)),
      let index = entries.firstIndex(where: { $0.email.cleaned == email.cleaned })
    else { return nil }
    if entries[index].first == nil { entries[index].first = Date() }
    entries[index].state = "已注册"
    guard let data = try? JSONEncoder().encode(entries) else { return nil }
    return String(decoding: data, as: UTF8.self)
  }
}
extension String {
  var cleaned: String { trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
  var gmail: Bool {
    range(of: "^[a-z0-9]+([.][a-z0-9]+)*@gmail[.]com$", options: .regularExpression) != nil
  }
}
func build(_ target: String, _ label: String, _ method: String) -> String {
  let tag = label.cleaned
  guard valid(target) else { return "" }
  if method == "普通邮箱" { return target }
  if method == "Gmail +" {
    guard target.gmail else { return "" }
    guard tag.range(of: "^[a-z0-9]{1,32}$", options: .regularExpression) != nil else { return "" }
    let a = String(target.dropLast(10)) + "+" + tag + "@gmail.com"
    return a.count <= 74 ? a : ""
  }
  return valid(tag) && tag != target
    && tag.range(of: "^[a-z0-9._+-]+@[a-z0-9.-]+$", options: .regularExpression) != nil ? tag : ""
}
func discover(_ rows: [[String]], _ target: String, _ known: [Entry]) -> [Entry] {
  guard target.gmail else { return [] }
  let prefix = String(target.dropLast(10)) + "+"
  var seen = Set(known.map { $0.email.cleaned })
  var out = [Entry]()
  for row in rows where row.count == 5 {
    for part in row[4].components(separatedBy: ",") {
      let a = part.cleaned
      guard a.hasPrefix(prefix), a.hasSuffix("@gmail.com") else { continue }
      let tag = String(a.dropFirst(prefix.count).dropLast(10))
      guard build(target, tag, "Gmail +") == a, seen.insert(a).inserted else { continue }
      var e = Entry(email: a, target: target, purpose: "收件记录 · " + tag, method: "Gmail +")
      e.state = "已收信"
      out.append(e)
    }
  }
  return out
}
enum GmailPlus {
  // Only personal Gmail addresses support this shortcut. Leave forwarding addresses alone.
  static func base(_ value: String) -> String? {
    let clean = value.cleaned
    guard valid(clean), clean.hasSuffix("@gmail.com") else { return nil }
    let local = clean.dropLast("@gmail.com".count)
    let name = local.prefix(while: { $0 != "+" })
    let address = String(name) + "@gmail.com"
    return address.gmail ? address : nil
  }
  static func mailboxes(_ inputs: [String]) -> [String] {
    var seen = Set<String>()
    return inputs.compactMap(base).filter {
      seen.insert($0.replacingOccurrences(of: ".", with: "")).inserted
    }
  }
  static func label(excluding previous: String, saved: [Entry], random: () -> String = randomTag)
    -> String
  {
    var used = Set([previous.cleaned, "awsquick"])
    for entry in saved {
      let address = entry.email.cleaned
      guard address.hasSuffix("@gmail.com"), let start = address.firstIndex(of: "+") else {
        continue
      }
      used.insert(String(address[address.index(after: start)...].dropLast("@gmail.com".count)))
    }
    var tag = random()
    while used.contains(tag) { tag = random() }
    return tag
  }
  private static func randomTag() -> String {
    let alphabet = Array("abcdefghjkmnpqrstuvwxyz23456789")
    return String((0..<8).map { _ in alphabet.randomElement()! })
  }
}

func quickEntry(_ input: String, _ owner: String, _ saved: [Entry]) -> Entry? {
  let target = input.cleaned
  let alias = build(target, "awsquick", "Gmail +")
  guard !alias.isEmpty else { return nil }
  func key(_ value: String) -> String { value.cleaned.replacingOccurrences(of: ".", with: "") }
  if let existing = saved.first(where: { key($0.email) == key(alias) }) { return existing }
  let name = owner.trimmingCharacters(in: .whitespacesAndNewlines)
  return Entry(
    email: alias, target: target, purpose: name.isEmpty ? "AWS Quick" : "AWS Quick · " + name,
    method: "Gmail +")
}
func newSecret(length: Int = 20, symbols: Bool = true) -> String {
  var groups = [
    "ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz", "0123456789", "!@#$%*-_",
  ]
  if !symbols { groups.removeLast() }
  var rng = SystemRandomNumberGenerator()
  let alphabet = Array(groups.joined())
  var chars = groups.map { $0.randomElement(using: &rng)! }
  for _ in 0..<(min(64, max(12, length)) - groups.count) {
    chars.append(alphabet.randomElement(using: &rng)!)
  }
  chars.shuffle(using: &rng)
  return String(chars)
}
func nickname() -> String {
  let a = ["Mint", "Dawn", "River", "Lake", "Rain", "Jade", "Star", "Sky", "Cedar", "Indigo"]
  let b = ["Finch", "Fox", "Pine", "Lynx", "Leaf", "Hill", "Ray", "Bay", "Iris", "Moon"]
  return a.randomElement()! + b.randomElement()! + String(Int.random(in: 10...99))
}
struct Credential: Codable {
  let name: String
  let password: String
  var identifier: String? = nil
}
