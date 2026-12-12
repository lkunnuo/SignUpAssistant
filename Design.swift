import AppKit
import SwiftUI

let ocean = Color(red: 0.07, green: 0.38, blue: 0.95)
let aqua = Color(red: 0.01, green: 0.73, blue: 0.79)
let iris = Color(red: 0.41, green: 0.34, blue: 0.94)

struct Backdrop: View {
  @Environment(\.colorScheme) var scheme
  @Environment(\.accessibilityReduceTransparency) var opaque
  var bright = false
  var body: some View {
    let dark = scheme == .dark
    GeometryReader { geo in
      let w = geo.size.width
      ZStack {
        (dark
          ? Color(red: 0.058, green: 0.077, blue: 0.129)
          : Color(red: 0.966, green: 0.976, blue: 0.998))
        RadialGradient(
          colors: [ocean.opacity(bright ? 0.22 : (opaque ? 0 : 0.095)), .clear],
          center: .init(x: 0, y: 0.14),
          startRadius: 0, endRadius: w * 0.64)
        RadialGradient(
          colors: [aqua.opacity(bright ? 0.22 : (opaque ? 0 : 0.095)), .clear],
          center: .init(x: bright ? 0.88 : 0.04, y: bright ? 0.12 : 0.96), startRadius: 0,
          endRadius: w * 0.45)
        RadialGradient(
          colors: [iris.opacity(bright ? 0.18 : (opaque ? 0 : 0.07)), .clear],
          center: .init(x: 1, y: 0.96),
          startRadius: 0, endRadius: w * 0.5)
      }
    }.allowsHitTesting(false).ignoresSafeArea()
  }
}
struct BrandIcon: View {
  let size: CGFloat
  var body: some View {
    Image(nsImage: NSApplication.shared.applicationIconImage).resizable().interpolation(.high)
      .aspectRatio(contentMode: .fit).frame(width: size, height: size).accessibilityHidden(true)
  }
}
struct Emblem: View {
  let symbol: String
  var color: Color = ocean
  var size: CGFloat = 40
  var body: some View {
    Image(systemName: symbol).font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(
      .white
    )
    .frame(width: size, height: size)
    .background(
      LinearGradient(
        colors: [color.mix(with: .white, by: 0.21), color], startPoint: .topLeading,
        endPoint: .bottomTrailing), in: .rect(cornerRadius: size * 0.29)
    )
    .overlay(RoundedRectangle(cornerRadius: size * 0.29).stroke(.white.opacity(0.3), lineWidth: 1))
    .shadow(color: color.opacity(0.20), radius: 5, y: 3)
  }
}
extension View {
  func surface(_ radius: CGFloat = 19) -> some View { modifier(Surface(radius: radius)) }
  func editBox() -> some View {
    self.textFieldStyle(.plain).font(.system(size: 14)).padding(.horizontal, 12).frame(height: 38)
      .background(.primary.opacity(0.048), in: .rect(cornerRadius: 11)).overlay(
        RoundedRectangle(cornerRadius: 11).stroke(.primary.opacity(0.07)))
  }
  func mainAction() -> some View {
    self.buttonStyle(.glassProminent).controlSize(.large).tint(ocean)
  }
}
struct Surface: ViewModifier {
  let radius: CGFloat
  @Environment(\.colorScheme) var scheme
  func body(content: Content) -> some View {
    content.background(
      scheme == .dark ? Color.white.opacity(0.064) : Color.white.opacity(0.81),
      in: .rect(cornerRadius: radius)
    )
    .overlay(
      RoundedRectangle(cornerRadius: radius).stroke(.white.opacity(scheme == .dark ? 0.085 : 0.72))
        .allowsHitTesting(false)
    )
    .shadow(color: .black.opacity(0.035), radius: 12, y: 4)
  }
}
struct Quiet: View {
  let symbol: String
  let title: String
  let detail: String
  var body: some View {
    VStack(spacing: 13) {
      Image(systemName: symbol).font(.system(size: 36, weight: .medium)).symbolRenderingMode(
        .hierarchical
      ).foregroundStyle(.blue).frame(width: 78, height: 78).glassEffect(
        .regular.tint(ocean.opacity(0.1)), in: .circle)
      Text(title).font(.system(size: 19, weight: .semibold))
      Text(detail).lineSpacing(4).foregroundStyle(.secondary).frame(maxWidth: 330)
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
struct StatusMark: View {
  let value: String
  var color: Color {
    switch value {
    case "已注册", "已测试", "已收信": return .teal
    case "被拒绝": return .orange
    case "未使用": return .blue
    default: return .secondary
    }
  }
  var body: some View {
    HStack(spacing: 6) {
      Circle().fill(color).frame(width: 6, height: 6)
      Text(value).font(.system(size: 12, weight: .medium))
    }
    .padding(.vertical, 5).padding(.horizontal, 10).background(color.opacity(0.11), in: .capsule)
    .fixedSize()
  }
}
struct SideItem: View {
  var title: String
  var symbol: String
  var selected = false
  var count: Int? = nil
  var action: () -> Void
  @State private var hover = false
  var body: some View {
    Button(action: action) {
      HStack(spacing: 11) {
        Image(systemName: symbol).font(.system(size: 16, weight: .medium)).frame(width: 22)
          .foregroundStyle(selected ? Color.white : Color.secondary)
        Text(title).font(.system(size: 14, weight: selected ? .semibold : .regular))
        Spacer()
        if let count, count > 0 {
          Text(String(count)).monospacedDigit().font(.system(size: 12, weight: .medium))
            .foregroundStyle(selected ? Color.white.opacity(0.9) : .secondary)
        }
      }.foregroundStyle(selected ? Color.white : Color.primary).padding(.horizontal, 13).frame(
        height: 42
      ).contentShape(Rectangle())
        .background {
          if selected {
            RoundedRectangle(cornerRadius: 13).fill(ocean.gradient).shadow(
              color: ocean.opacity(0.12), radius: 5, y: 2)
          } else if hover {
            RoundedRectangle(cornerRadius: 13).fill(.primary.opacity(0.06))
          }
        }
    }
    .buttonStyle(.plain).onHover { hover = $0 }.accessibilityAddTraits(selected ? .isSelected : [])
  }
}
