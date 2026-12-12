import SwiftUI

// All folds and the insert share a vertical axis at x = 84.
struct LetterArt: View {
  var adding = false
  var body: some View {
    ZStack(alignment: .top) {
      Path { path in
        path.move(to: .init(x: 0, y: 60))
        path.addQuadCurve(to: .init(x: 11, y: 43), control: .init(x: 0, y: 50))
        path.addLine(to: .init(x: 71, y: 5))
        path.addQuadCurve(to: .init(x: 97, y: 5), control: .init(x: 84, y: -3))
        path.addLine(to: .init(x: 157, y: 43))
        path.addQuadCurve(to: .init(x: 168, y: 60), control: .init(x: 168, y: 50))
        path.addLine(to: .init(x: 168, y: 110))
        path.addLine(to: .init(x: 0, y: 110))
        path.closeSubpath()
      }.fill(
        LinearGradient(
          colors: [ocean, Color(red: 0.05, green: 0.20, blue: 0.66)], startPoint: .top,
          endPoint: .bottom))
      RoundedRectangle(cornerRadius: 13)
        .fill(
          LinearGradient(
            colors: [.white, Color(red: 0.81, green: 0.94, blue: 1)], startPoint: .top,
            endPoint: .bottom)
        )
        .overlay(alignment: .top) {
          if adding {
            ZStack {
              Capsule().frame(width: 27, height: 6)
              Capsule().frame(width: 6, height: 27)
            }.foregroundStyle(ocean).padding(.top, 15)
          } else {
            Image(systemName: "person.fill").font(.system(size: 30, weight: .bold)).foregroundStyle(
              ocean
            ).padding(.top, 13)
          }
        }
        .frame(width: 126, height: 94).shadow(color: .black.opacity(0.12), radius: 5, y: 3).offset(
          y: 20)
      ZStack {
        Path { path in
          path.move(to: .init(x: 0, y: 4))
          path.addLine(to: .init(x: 84, y: 53))
          path.addLine(to: .init(x: 168, y: 4))
          path.addLine(to: .init(x: 168, y: 100))
          path.addLine(to: .init(x: 0, y: 100))
          path.closeSubpath()
        }.fill(
          LinearGradient(
            colors: [Color(red: 0.27, green: 0.88, blue: 1), ocean], startPoint: .top,
            endPoint: .bottom))
        Path { path in
          path.move(to: .init(x: -8, y: 100))
          path.addLine(to: .init(x: 71, y: 48))
          path.addQuadCurve(to: .init(x: 97, y: 48), control: .init(x: 84, y: 39))
          path.addLine(to: .init(x: 176, y: 100))
          path.closeSubpath()
        }.fill(
          LinearGradient(
            colors: [Color(red: 0.42, green: 0.80, blue: 1), ocean],
            startPoint: UnitPoint(x: 0.5, y: 0.44), endPoint: .bottom)
        )
        .shadow(color: .blue.opacity(0.4), radius: 4, y: -2)
      }.frame(width: 168, height: 100).clipShape(.rect(cornerRadius: 18)).offset(y: 44)
    }.frame(width: 168, height: 144).shadow(color: ocean.opacity(0.20), radius: 14, y: 9)
      .accessibilityHidden(true)
  }
}

struct Sky: View {
  @Environment(\.colorScheme) var scheme
  var body: some View {
    ZStack {
      (scheme == .dark ? Color(red: 0.098, green: 0.14, blue: 0.214) : Color.white.opacity(0.76))
      RadialGradient(
        colors: [ocean.opacity(scheme == .dark ? 0.19 : 0.09), .clear],
        center: UnitPoint(x: 0.5, y: 0.36), startRadius: 0, endRadius: 270)
    }.allowsHitTesting(false)
  }
}
