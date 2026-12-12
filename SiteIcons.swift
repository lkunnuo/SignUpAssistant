import ImageIO
import SwiftUI
import UniformTypeIdentifiers

enum Brand: String, CaseIterable {
  case quick, github, notion, canva, dropbox, gitlab
  init?(domain: String) {
    switch domain {
    case "signup.aws.amazon.com", "quick.aws.com": self = .quick
    case "github.com", "www.github.com": self = .github
    case "app.notion.com", "www.notion.com", "notion.so", "www.notion.so", "notion.com":
      self = .notion
    case "canva.com", "www.canva.com": self = .canva
    case "dropbox.com", "www.dropbox.com": self = .dropbox
    case "gitlab.com", "www.gitlab.com": self = .gitlab
    default: return nil
    }
  }
  // Locally typeset initials distinguish the presets without redistributing brand artwork.
  var initials: String {
    switch self {
    case .quick: "AQ"
    case .github: "GH"
    case .notion: "N"
    case .canva: "CA"
    case .dropbox: "DB"
    case .gitlab: "GL"
    }
  }
  var tint: Color {
    switch self {
    case .quick: Color(red: 0.78, green: 0.34, blue: 0.02)
    case .github: Color(red: 0.18, green: 0.22, blue: 0.31)
    case .notion: Color(red: 0.35, green: 0.29, blue: 0.55)
    case .canva: Color(red: 0.02, green: 0.46, blue: 0.48)
    case .dropbox: Color(red: 0.1, green: 0.34, blue: 0.85)
    case .gitlab: Color(red: 0.76, green: 0.2, blue: 0.23)
    }
  }
}

@MainActor final class LocalIcons: ObservableObject {
  static let shared = LocalIcons()
  private let defaults: UserDefaults
  @Published private var revision = 0
  init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
  private func key(_ domain: String) -> String { "customIcon.v1." + domain }
  func get(_ domain: String) -> Data? { defaults.data(forKey: key(domain)) }
  func save(_ data: Data?, for domain: String) {
    guard !domain.isEmpty else { return }
    if let data {
      defaults.set(data, forKey: key(domain))
    } else {
      defaults.removeObject(forKey: key(domain))
    }
    revision &+= 1
  }
  // Store only a small local thumbnail without the original path or metadata.
  static func thumbnail(_ file: URL) -> Data? {
    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 160,
        ] as CFDictionary)
    else { return nil }
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
  }
}

struct SiteBadge: View {
  let domain: String
  var size: CGFloat = 40
  var preview: Data? = nil
  var editing = false
  @ObservedObject private var icons = LocalIcons.shared
  var brand: Brand? { Brand(domain: domain) }
  var custom: NSImage? { (editing ? preview : icons.get(domain)).flatMap(NSImage.init(data:)) }
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
    ZStack {
      if let icon = custom {
        shape.fill(.white)
        Image(nsImage: icon).resizable().interpolation(.high).scaledToFit().padding(size * 0.08)
      } else if let brand {
        shape.fill(brand.tint.gradient)
        Text(brand.initials).font(
          .system(
            size: size * (brand.initials.count == 1 ? 0.53 : 0.4), weight: .bold, design: .rounded)
        )
        .foregroundStyle(.white)
      } else {
        let label = domain.hasPrefix("www.") ? String(domain.dropFirst(4)) : domain
        let colors: [Color] = [.indigo, .purple, .blue, .teal, .orange, .pink]
        let color = colors[domain.utf8.reduce(0) { ($0 + Int($1)) % colors.count }]
        shape.fill(color.opacity(0.14))
        if label.isEmpty {
          Image(systemName: "globe").font(.title2).foregroundStyle(.secondary)
        } else {
          Text(String(label.prefix(1)).uppercased()).font(
            .system(size: size * 0.52, weight: .semibold, design: .rounded)
          ).foregroundStyle(color)
        }
      }
    }.frame(width: size, height: size).clipShape(shape)
      .overlay(shape.stroke(.primary.opacity(0.085), lineWidth: 0.7))
      .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
      .accessibilityHidden(true)
  }
}
