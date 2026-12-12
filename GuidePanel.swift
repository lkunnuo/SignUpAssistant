import AppKit
import SwiftUI

// The handbook deliberately leaves the registration and address forms usable.
@MainActor final class GuidePanel {
  static let shared = GuidePanel()
  private var window: NSPanel?
  private var regularFrame: NSRect?

  func open(_ topic: GuideTopic, step: String? = nil, practice: Bool = false) {
    let screen = NSApp.keyWindow?.screen ?? NSScreen.main
    let bounds = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1024, height: 768)
    let panel =
      window
      ?? NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 776, height: 592),
        styleMask: [.titled, .closable, .miniaturizable],
        backing: .buffered, defer: false)
    if panel.level == .floating { compact(false) }
    panel.title = "注册助手 · 使用指南"
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.isFloatingPanel = false
    let host = NSHostingView(rootView: GuideContainer(topic: topic, step: step, practice: practice))
    host.sizingOptions = []
    panel.contentView = host
    panel.setContentSize(.init(width: 776, height: 592))
    if !panel.isVisible || panel.screen != screen {
      panel.setFrameOrigin(
        .init(x: bounds.midX - panel.frame.width / 2, y: bounds.midY - panel.frame.height / 2))
    }
    window = panel
    panel.makeKeyAndOrderFront(nil)
  }
  func close() { window?.close() }
  func compact(_ on: Bool) {
    guard let window else { return }
    let bounds = (window.screen ?? NSScreen.main)?.visibleFrame ?? window.frame
    if on {
      regularFrame = window.frame
      window.level = .floating
      window.setContentSize(.init(width: 514, height: 552))
      window.setFrameOrigin(
        .init(x: bounds.maxX - window.frame.width - 14, y: bounds.maxY - window.frame.height - 14))
      window.title = "注册助手 · 边看边做"
    } else {
      window.level = .normal
      if let regularFrame {
        window.setFrame(window.constrainFrameRect(regularFrame, to: window.screen), display: true)
      }
      window.title = "注册助手 · 使用指南"
      regularFrame = nil
    }
  }
}

private struct GuideContainer: View {
  let topic: GuideTopic
  let step: String?
  let practice: Bool
  @ObservedObject var options = Options.shared
  var body: some View {
    FeatureGuide(topic: topic, step: step, practice: practice).preferredColorScheme(options.scheme)
  }
}
