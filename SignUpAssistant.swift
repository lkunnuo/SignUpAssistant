import SwiftUI

enum Page: Int, CaseIterable, Identifiable {
  case sites, aliases, inbox, library
  var id: Int { rawValue }
  var topic: GuideTopic { [GuideTopic.sites, .aliases, .inbox, .library][rawValue] }
}

@MainActor final class Workspace: ObservableObject {
  static let shared = Workspace()
  @Published var page: Page
  @Published var url = ""
  @Published var kind: LoginKind = .email
  @Published var phone = ""
  @Published var username = ""
  @Published var email = ""
  var login: String {
    get {
      switch kind {
      case .email: email
      case .phone: phone
      case .username: username
      }
    }
    set {
      switch kind {
      case .email: email = newValue
      case .phone: phone = newValue
      case .username: username = newValue
      }
    }
  }
  init() {
    page = Page(rawValue: Options.shared.launch) ?? .sites
    let preset = Options.shared.defaultEmail.cleaned
    if valid(preset) { email = preset }
  }
  func go(_ target: Page, _ open: OpenWindowAction) {
    page = target
    open(id: "main")
  }
}

struct HelpCommands: Commands {
  @Environment(\.openWindow) private var openWindow
  @FocusedValue(\.guideAction) private var action
  var body: some Commands {
    CommandGroup(replacing: .appInfo) {
      Button("关于注册助手") { openWindow(id: ProductInfo.windowID) }
    }
    CommandGroup(replacing: .help) {
      Button("当前页面分步引导") { action?() }
        .disabled(action == nil).keyboardShortcut("/", modifiers: .command)
    }
  }
}

#if !QUICKALIAS_TESTS
  @main struct SignUpAssistantApp: App {
    @ObservedObject var options = Options.shared
    var body: some Scene {
      Window("注册助手", id: "main") {
        Desk().preferredColorScheme(options.scheme)
          .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
          ) { _ in Clipboard.clear() }
      }.defaultSize(width: 1100, height: 730)
        .windowStyle(.hiddenTitleBar)
        .commands { HelpCommands() }
      Window("注册助手 · 注册窗口", id: "registration") {
        RegisterWindow().preferredColorScheme(options.scheme)
      }.defaultSize(width: 1220, height: 800).restorationBehavior(.disabled).defaultLaunchBehavior(
        .suppressed)
      Window("关于注册助手", id: ProductInfo.windowID) {
        AboutView().preferredColorScheme(options.scheme)
      }.windowResizability(.contentSize).restorationBehavior(.disabled).defaultLaunchBehavior(
        .suppressed)
      Settings {
        Preferences().preferredColorScheme(options.scheme)
      }.windowResizability(.contentSize)
    }
  }
#endif
