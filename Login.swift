import CryptoKit
import Foundation

enum LoginKind: String, Codable, CaseIterable {
  case email, phone, username
  var title: String {
    switch self {
    case .email: "邮箱"
    case .phone: "手机号"
    case .username: "用户名"
    }
  }
  var symbol: String {
    switch self {
    case .email: "envelope"
    case .phone: "iphone"
    case .username: "person"
    }
  }
  var prompt: String {
    switch self {
    case .email: "输入邮箱或选择已有地址"
    case .phone: "输入手机号，可含国际区号"
    case .username: "输入网站用户名"
    }
  }
  func normalize(_ text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    switch self {
    case .email: return valid(trimmed.cleaned) ? trimmed.cleaned : nil
    case .phone:
      let phone = trimmed.filter { !" -()".contains($0) }
      return phone.range(of: #"^\+?[0-9]{6,15}$"#, options: .regularExpression) != nil ? phone : nil
    case .username:
      guard !trimmed.isEmpty, trimmed.count <= 100, !trimmed.contains("@"),
        trimmed.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil
      else { return nil }
      return trimmed.precomposedStringWithCanonicalMapping
    }
  }
  func index(_ value: String, domain: String) -> String {
    if self == .email { return value }
    let data = Data((domain + "|" + rawValue + "|" + value).utf8)
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }
  func label(_ value: String) -> String {
    switch self {
    case .email: return value
    case .phone: return "手机号 · •••• " + value.suffix(4)
    case .username:
      return "用户名 · " + (value.count > 3 ? String(value.prefix(2)) : "") + "•••"
        + (value.count > 5 ? String(value.suffix(2)) : "")
    }
  }
}
