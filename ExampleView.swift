import SwiftUI

struct ExampleView: View {
  let example: LessonExample
  @Environment(\.colorScheme) private var scheme
  private var ink: Color { scheme == .dark ? Color(red: 0.44, green: 0.76, blue: 1) : ocean }
  private var panel: Color { scheme == .dark ? Color(red: 0.13, green: 0.18, blue: 0.26) : .white }
  private var field: Color {
    scheme == .dark ? .white.opacity(0.08) : Color(red: 0.946, green: 0.96, blue: 0.985)
  }
  @ViewBuilder private func part(_ item: ExamplePart) -> some View {
    switch item {
    case .label(let title):
      Text(title).foregroundStyle(.secondary)
    case .symbol(let icon, let title):
      HStack(spacing: 6) {
        Image(systemName: icon).font(.system(size: 16, weight: .medium)).foregroundStyle(ink)
        if !title.isEmpty { Text(title) }
      }
    case .action(let title, let icon):
      HStack(spacing: 6) {
        if !icon.isEmpty { Image(systemName: icon) }
        if !title.isEmpty { Text(title) }
      }.fontWeight(.semibold).padding(.horizontal, 14).frame(height: 31)
        .foregroundStyle(.white).background(ocean.gradient, in: .capsule)
        .overlay(Capsule().inset(by: -3).stroke(ink.opacity(0.28), lineWidth: 1.4))
    case .field(let title, let input):
      HStack(spacing: 10) {
        if !title.isEmpty {
          Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
          Divider().frame(height: 15)
        }
        Text(input)
      }.padding(.horizontal, 12).frame(height: 34).background(field, in: .rect(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(.primary.opacity(0.09)))
    case .menu(let title):
      HStack(spacing: 11) {
        Text(title)
        Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(ink)
      }
      .padding(.horizontal, 12).frame(height: 32).background(field, in: .rect(cornerRadius: 9))
    case .enabled(let title):
      HStack(spacing: 12) {
        Text(title)
        Capsule().fill(ocean).frame(width: 34, height: 20)
          .overlay(alignment: .trailing) {
            Circle().fill(.white).frame(width: 16, height: 16).padding(2)
          }
      }
    case .pass(let title):
      HStack(spacing: 6) {
        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        Text(title)
      }
    case .caution(let title):
      Label(title, systemImage: "exclamationmark.triangle.fill").foregroundStyle(
        scheme == .dark ? Color.orange : Color(red: 0.67, green: 0.32, blue: 0.04))
    case .arrow:
      Image(systemName: "arrow.right").foregroundStyle(ink).fontWeight(.bold)
    case .site:
      HStack(spacing: 9) {
        SiteBadge(domain: "github.com", size: 30)
        VStack(alignment: .leading, spacing: 2) {
          Text("GitHub").bold()
          Text("github.com").font(.caption).foregroundStyle(.secondary)
        }
      }.padding(.horizontal, 11).padding(.vertical, 6).background(
        field, in: .rect(cornerRadius: 10)
      )
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(ink, lineWidth: 1.6))
    case .qr:
      Image(systemName: "qrcode.viewfinder").font(.system(size: 46)).foregroundStyle(.primary)
    case .slider:
      Capsule().fill(.primary.opacity(0.12)).frame(width: 158, height: 5)
        .overlay(alignment: .leading) {
          Capsule().fill(ocean).frame(width: 30)
            .overlay(alignment: .trailing) {
              Circle().fill(.white).frame(width: 15, height: 15).shadow(
                color: .black.opacity(0.24), radius: 2)
            }
        }
    case .copy:
      Image(systemName: "doc.on.doc").foregroundStyle(ink).font(.title3).frame(
        width: 31, height: 31
      ).background(field, in: .circle)
    case .search(let term):
      HStack(spacing: 11) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        Text(term)
        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
      }.padding(.horizontal, 11).frame(height: 31).background(field, in: .capsule)
    }
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 7) {
        Image(systemName: "macwindow").foregroundStyle(ink)
        Text(example.location).fontWeight(.medium)
        Spacer()
        Text("操作示意").foregroundStyle(.secondary)
      }.font(.system(size: 12)).padding(.horizontal, 15).frame(height: 34).background(
        ink.opacity(0.075))
      Divider()
      VStack(spacing: 13) {
        ForEach(example.rows.indices, id: \.self) { row in
          HStack(spacing: 13) {
            ForEach(example.rows[row].indices, id: \.self) { col in
              part(example.rows[row][col])
            }
          }.lineLimit(1).minimumScaleFactor(0.86)
        }
      }.font(.system(size: 14, weight: .medium)).frame(maxWidth: .infinity, minHeight: 104)
        .padding(.horizontal, 10).padding(.vertical, 5)
    }.background(panel, in: .rect(cornerRadius: 15)).clipShape(.rect(cornerRadius: 15))
      .overlay(RoundedRectangle(cornerRadius: 15).stroke(ink.opacity(0.22)))
      .shadow(color: .black.opacity(0.04), radius: 7, y: 3)
      .allowsHitTesting(false).accessibilityElement(children: .combine)
  }
}
