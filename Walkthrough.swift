import SwiftUI

private struct GuideActionKey: FocusedValueKey { typealias Value = () -> Void }
extension FocusedValues {
  var guideAction: (() -> Void)? {
    get { self[GuideActionKey.self] }
    set { self[GuideActionKey.self] = newValue }
  }
}
extension EnvironmentValues {
  @Entry var tourStep: String? = nil
  @Entry var tourSelection: Binding<String?>? = nil
}
private struct Targets: PreferenceKey {
  static let defaultValue: [String: Anchor<CGRect>] = [:]
  static func reduce(
    value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]
  ) {
    value.merge(nextValue(), uniquingKeysWith: { first, _ in first })
  }
}
extension View {
  func spot(_ name: String?) -> some View {
    transformAnchorPreference(key: Targets.self, value: .bounds) { targets, box in
      if let name { targets[name] = box }
    }
  }
  func guided(_ topic: GuideTopic) -> some View { modifier(Walkthrough(topic: topic)) }
}

struct TourScroll<Content: View>: View {
  @Environment(\.tourStep) var step
  @ViewBuilder let content: () -> Content
  var body: some View {
    ScrollViewReader { reader in
      ScrollView { content() }
        .onChange(of: step) { _, value in
          if let value { reader.scrollTo(value, anchor: .center) }
        }
    }
  }
}

struct GuideButton: View {
  var topic: GuideTopic
  @Environment(\.tourSelection) var selection
  init(_ topic: GuideTopic) { self.topic = topic }
  var body: some View {
    Button {
      NSApp.keyWindow?.makeFirstResponder(nil)
      selection?.wrappedValue = ""
    } label: {
      if topic == .sites {
        Label("分步引导", systemImage: "play.circle").font(.system(size: 13, weight: .medium)).padding(
          .horizontal, 5)
      } else {
        Image(systemName: "questionmark.circle").font(.system(size: 17, weight: .medium)).frame(
          width: 20, height: 20)
      }
    }.buttonStyle(.plain).foregroundStyle(Color.accentColor).help("逐步讲解「" + topic.name + "」（⌘/）")
      .accessibilityLabel(topic.name + "分步引导")
  }
}

// While the overlay has focus, Return and Escape belong to the tour, not the form underneath it.
private struct GuidedShortcut: ViewModifier {
  @Environment(\.tourStep) var step
  let shortcut: KeyboardShortcut
  func body(content: Content) -> some View {
    content.keyboardShortcut(step == nil ? shortcut : nil)
  }
}
extension View {
  func formShortcut(_ shortcut: KeyboardShortcut) -> some View {
    modifier(GuidedShortcut(shortcut: shortcut))
  }
}

private struct Walkthrough: ViewModifier {
  let topic: GuideTopic
  @State var key: String? = nil
  func start() {
    if key != nil {
      key = nil
      return
    }
    NSApp.keyWindow?.makeFirstResponder(nil)
    key = ""
  }
  func body(content: Content) -> some View {
    content.environment(\.tourSelection, $key).environment(\.tourStep, key)
      .allowsHitTesting(key == nil).accessibilityHidden(key != nil)
      .overlayPreferenceValue(Targets.self) { targets in
        if key != nil {
          GeometryReader { geo in
            let available = topic.features.filter { targets[$0.id] != nil }
            let steps = available.isEmpty ? topic.features : available
            let index = steps.firstIndex { $0.id == key } ?? 0
            let step = steps[index]
            let target = targets[step.id].map { geo[$0] } ?? .zero
            CoachOverlay(
              topic: topic, steps: steps, index: index, target: target, size: geo.size, key: $key
            )
            .onChange(of: step.id, initial: true) { _, value in
              if key != nil && key != value { key = value }
            }
          }
        }
      }.focusedSceneValue(\.guideAction, start)
      .onChange(of: topic) { _, _ in key = nil }
  }
}

struct CoachPlacement {
  let focus: CGRect
  let card: CGRect
  init(in size: CGSize, anchor: CGRect) {
    let bounds = CGRect(origin: .zero, size: size)
    let box = anchor.insetBy(dx: -5, dy: -5).intersection(bounds.insetBy(dx: 4, dy: 4))
    let w = min(362, max(250, size.width - 24))
    let h = min(204, max(152, size.height - 24))
    func limit(_ v: CGFloat, _ length: CGFloat, _ total: CGFloat) -> CGFloat {
      min(max(12, v - length / 2), max(12, total - length - 12))
    }
    var x = limit(box.midX, w, size.width)
    var y = limit(box.midY, h, size.height)
    var highlight = box
    if anchor.isEmpty || box.isNull || box.isEmpty {
      x = (size.width - w) / 2
      y = (size.height - h) / 2
      highlight = .zero
    } else if box.maxX + w + 28 <= size.width && box.width < size.width * 0.43 {
      x = box.maxX + 16
    } else if box.minX >= w + 28 && box.width < size.width * 0.43 {
      x = box.minX - 16 - w
    } else if box.maxX + w + 28 <= size.width {
      x = box.maxX + 16
    } else if box.minX >= w + 28 {
      x = box.minX - 16 - w
    } else if box.maxY + h + 28 <= size.height {
      y = box.maxY + 16
    } else if box.minY >= h + 28 {
      y = box.minY - 16 - h
    } else {
      y = box.midY <= size.height / 2 ? size.height - h - 12 : 12
      if box.minY < y + h && box.maxY > y {
        let visible =
          y == 12
          ? CGRect(x: 0, y: y + h + 10, width: size.width, height: max(0, size.height - y - h - 10))
          : CGRect(x: 0, y: 0, width: size.width, height: max(0, y - 10))
        let fragment = box.intersection(visible)
        highlight = fragment.isNull || fragment.height < 10 ? .zero : fragment
      }
    }
    focus = highlight
    card = CGRect(x: x, y: y, width: w, height: h)
  }
}

private struct CoachOverlay: View {
  let topic: GuideTopic
  let steps: [Feature]
  let index: Int
  let target: CGRect
  let size: CGSize
  @Binding var key: String?
  @Environment(\.colorScheme) var scheme
  @FocusState private var focused: Bool
  var current: Feature { steps[index] }
  var last: Bool { index == steps.count - 1 }
  func next() { key = last ? nil : steps[index + 1].id }
  func back() { if index > 0 { key = steps[index - 1].id } }
  var body: some View {
    let place = CoachPlacement(in: size, anchor: target)
    ZStack(alignment: .topLeading) {
      Color.black.opacity(0.001).contentShape(Rectangle()).onTapGesture {}
      Path { path in
        path.addRect(CGRect(origin: .zero, size: size))
        if !place.focus.isEmpty {
          path.addRoundedRect(in: place.focus, cornerSize: .init(width: 12, height: 12))
        }
      }.fill(.black.opacity(scheme == .dark ? 0.56 : 0.35), style: FillStyle(eoFill: true))
        .allowsHitTesting(false)
      if !place.focus.isEmpty {
        RoundedRectangle(cornerRadius: 12).stroke(
          Color(red: 0.28, green: 0.67, blue: 1), lineWidth: 2.5
        )
        .frame(width: place.focus.width, height: place.focus.height)
        .position(x: place.focus.midX, y: place.focus.midY).allowsHitTesting(false)
      }
      VStack(alignment: .leading, spacing: 9) {
        HStack {
          Menu {
            ForEach(steps) { step in Button(step.title) { key = step.id } }
          } label: {
            Text(topic.name).font(.callout.weight(.medium))
          }.menuStyle(.borderlessButton).fixedSize().help("跳到指定步骤")
          Text("\(index+1) / \(steps.count)").monospacedDigit().font(.caption.bold())
            .foregroundStyle(Color.accentColor)
          Spacer()
          Button {
            key = nil
          } label: {
            Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary)
          }
          .buttonStyle(.plain).help("退出引导（Esc）").accessibilityLabel("退出引导")
        }
        ProgressView(value: Double(index + 1), total: Double(steps.count)).progressViewStyle(
          .linear
        ).tint(ocean)
        Text(current.title).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(
          0.84)
        ScrollView {
          Text(current.body).font(.system(size: 13)).lineSpacing(3).fixedSize(
            horizontal: false, vertical: true
          )
          .frame(maxWidth: .infinity, alignment: .leading)
        }.id(current.id)
        HStack {
          Button("查看图解") {
            GuidePanel.shared.open(topic, step: current.id)
            key = nil
          }.buttonStyle(.link)
          Spacer()
          Button("上一步", action: back).disabled(index == 0)
          Button(last ? "完成" : "下一步", action: next).buttonStyle(.borderedProminent).tint(ocean)
        }.controlSize(.regular)
      }.padding(17).frame(width: place.card.width, height: place.card.height)
        .background(
          scheme == .dark ? Color(red: 0.135, green: 0.16, blue: 0.215) : .white,
          in: .rect(cornerRadius: 18)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.16)).allowsHitTesting(false)
        )
        .shadow(color: .black.opacity(0.24), radius: 15, y: 6)
        .position(x: place.card.midX, y: place.card.midY)
    }.frame(width: size.width, height: size.height)
      .focusable().focused($focused).focusEffectDisabled()
      .onAppear { focused = true }
      .onKeyPress(.escape) {
        key = nil
        return .handled
      }
      .onKeyPress(.leftArrow) {
        back()
        return .handled
      }
      .onKeyPress(.rightArrow) {
        next()
        return .handled
      }
      .onKeyPress(.return) {
        next()
        return .handled
      }

  }
}
