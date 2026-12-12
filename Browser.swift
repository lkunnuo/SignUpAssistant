import SwiftUI
import WebKit

@MainActor final class Site: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
  static let shared = Site()
  @Published var entryURL: URL?
  @Published var kind: LoginKind = .email
  @Published var dirty = false
  @Published var address = ""
  @Published var target = ""
  @Published var currentURL: URL?
  @Published var note = ""
  @Published var web: WKWebView?
  @Published var progress = 0.0
  @Published var busy = false
  @Published var hint = ""
  @Published var show = false
  @Published var username = "" { didSet { if username != oldValue { dirty = true } } }
  @Published var secret = "" { didSet { if secret != oldValue { dirty = true } } }
  @Published var passwordless = false {
    didSet {
      if passwordless != oldValue {
        dirty = true
        show = false
      }
    }
  }
  @Published var session = UUID()
  @Published var filling = false
  @Published var canBack = false
  @Published var canForward = false
  private var watch: Task<Void, Never>?
  private var observations: [NSKeyValueObservation] = []
  private var stamp: Int?
  var active: Bool { entryURL != nil }
  var domain: String { WebAddress.domain(entryURL) ?? "" }
  var host: String { WebAddress.domain(currentURL) ?? "" }
  var canFill: Bool { !busy && !filling && web != nil && !host.isEmpty && host == domain }
  var changed: Bool { web != nil && host != domain }
  func launch(_ url: URL, _ login: String, kind: LoginKind, target: String?, external: Bool) {
    guard WebAddress.domain(url) != nil, kind.normalize(login) == login else { return }
    end()
    entryURL = url
    self.kind = kind
    address = login
    let parts = login.split(separator: "@")
    if let target {
      self.target = target
    } else if parts.last == "gmail.com", let base = parts.first?.split(separator: "+").first {
      self.target = String(base) + "@gmail.com"
    } else {
      self.target = login
    }
    if external { openExternal() } else { createWeb() }
  }
  func openExternal() {
    guard let url = entryURL else { return }
    if !NSWorkspace.shared.open(url) { note = "系统浏览器打开失败。请复制网址手动打开。" }
  }
  func createWeb() {
    guard let entryURL, web == nil else { return }
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    let view = WKWebView(frame: .zero, configuration: config)
    view.navigationDelegate = self
    view.uiDelegate = self
    view.allowsBackForwardNavigationGestures = true
    web = view
    observations = [\WKWebView.canGoBack, \WKWebView.canGoForward].map { path in
      view.observe(path, options: [.new]) { [weak self] v, _ in
        Task { @MainActor in self?.sync(v) }
      }
    }
    observations.append(
      view.observe(\.url, options: [.new]) { [weak self] v, _ in
        Task { @MainActor in self?.sync(v) }
      })
    view.load(URLRequest(url: entryURL))
  }
  func sync(_ view: WKWebView) {
    guard view === web else { return }
    canBack = view.canGoBack
    canForward = view.canGoForward
    currentURL = view.url
  }
  func navigate(_ text: String) {
    guard let url = WebAddress.parse(text) else {
      hint = "请输入有效的 HTTPS 网址。"
      return
    }
    web?.load(URLRequest(url: url))
  }
  func resetLoad() {
    watch?.cancel()
    watch = nil
    busy = false
    hint = ""
    progress = 0
  }
  func end() {
    observations.removeAll()
    resetLoad()
    if let stamp { Clipboard.clear(stamp) }
    stamp = nil
    username = ""
    secret = ""
    show = false
    passwordless = false
    address = ""
    target = ""
    note = ""
    currentURL = nil
    entryURL = nil
    web?.navigationDelegate = nil
    web?.uiDelegate = nil
    web?.stopLoading()
    web = nil
    filling = false
    canBack = false
    canForward = false
    dirty = false
    session = UUID()
  }
  func copyPassword() {
    note = Clipboard.copy(secret)
    stamp = Clipboard.stamp
  }
  func fill() {
    guard canFill, let view = web else { return }
    filling = true
    Task { @MainActor in
      let count = try? await FormFill.apply(
        view, domain: domain, email: kind == .email ? address : "",
        username: kind == .username ? address : username, password: passwordless ? "" : secret,
        phone: kind == .phone ? address : "")
      guard web === view else { return }
      filling = false
      if let count, count > 0 {
        note = "已填写 \(count) 个空白字段，请核对后自行提交。"
      } else if count == -1 {
        note = "页面已切换，未填写。请先核对域名。"
      } else {
        note = "未找到可安全填写的空白字段，请复制后手动填写。"
      }
    }
  }
  func webView(
    _ w: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    guard w === web, let url = action.request.url else {
      decisionHandler(.cancel)
      return
    }
    if action.targetFrame?.isMainFrame == false
      && ["about", "blob", "data"].contains(url.scheme ?? "")
    {
      decisionHandler(.allow)
    } else if WebAddress.domain(url) != nil {
      decisionHandler(.allow)
    } else {
      if action.targetFrame?.isMainFrame != false { hint = "已阻止非 HTTPS 或无效的网页跳转。" }
      decisionHandler(.cancel)
    }
  }
  func webView(
    _ w: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
    for action: WKNavigationAction, windowFeatures: WKWindowFeatures
  ) -> WKWebView? {
    if w === web, action.targetFrame == nil, WebAddress.domain(action.request.url) != nil {
      w.load(action.request)
    }
    return nil
  }
  func webView(_ w: WKWebView, didStartProvisionalNavigation nav: WKNavigation!) {
    guard w === web else { return }
    resetLoad()
    busy = true
    show = false
    watch = Task { @MainActor [weak self, weak w] in
      for step in 1...600 {
        do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
        guard let self, let w, self.web === w, self.busy else { return }
        self.progress = w.estimatedProgress
        if step == 60 { self.hint = "加载较慢，可以继续等待，或在系统浏览器中打开注册入口。" }
      }
    }
  }
  func webView(_ w: WKWebView, didCommit nav: WKNavigation!) { sync(w) }
  func webView(_ w: WKWebView, didFinish nav: WKNavigation!) {
    guard w === web else { return }
    resetLoad()
    sync(w)
  }
  func fail(_ w: WKWebView, _ error: Error) {
    guard w === web, (error as NSError).code != NSURLErrorCancelled || !w.isLoading else { return }
    resetLoad()
    sync(w)
    if (error as NSError).code != NSURLErrorCancelled {
      hint = error.localizedDescription + "  请重试或改用系统浏览器。"
    }
  }
  func webView(_ w: WKWebView, didFail nav: WKNavigation!, withError error: Error) {
    fail(w, error)
  }
  func webView(
    _ w: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError error: Error
  ) { fail(w, error) }
  func webViewWebContentProcessDidTerminate(_ w: WKWebView) {
    guard w === web else { return }
    resetLoad()
    currentURL = nil
    hint = "网页进程已退出，请重新打开注册入口。"
  }
}

struct Embedded: NSViewRepresentable {
  let view: WKWebView
  func makeNSView(context: Context) -> WKWebView { view }
  func updateNSView(_ nsView: WKWebView, context: Context) {}
}
