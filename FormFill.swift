import WebKit

// Run in a WebKit-isolated world, after an explicit user action. No DOM values
// leave the page. Do not cross origins, submit forms or focus/click anything.
enum FormFill {
  static let script = #"""
    if (location.origin !== expected || window !== top || location.protocol !== "https:") return -1;
    const candidates = new Map();
    for (const field of document.querySelectorAll("input")) {
      if (field.disabled || field.readOnly || field.value !== "" ||
          field.closest("[hidden],[inert],[aria-hidden=true]") ||
          !field.checkVisibility({opacityProperty:true,visibilityProperty:true})) continue;
      const rect = field.getBoundingClientRect();
      if (rect.width < 32 || rect.height < 12 || rect.right <= 0 || rect.bottom <= 0 ||
          rect.left >= innerWidth || rect.top >= innerHeight) continue;
      const form = field.form;
      if (form) {
        try { if (new URL(form.action || location.href, document.baseURI).origin !== expected) continue; }
        catch { continue; }
        if (form.querySelector('input[autocomplete~="current-password"]')) continue;
      }
      const hint = (field.name + ' ' + field.id + ' ' + field.placeholder + ' ' +
        (field.getAttribute('aria-label') || '')).toLowerCase();
      const ac = field.autocomplete.toLowerCase().split(/\s+/).pop();
      if (['one-time-code','current-password','cc-number','cc-csc'].includes(ac) ||
          /captcha|security.?code|验证码|校验码|动态码|原密码|旧密码|otp|verification|token|current.?pass|old.?pass/i.test(hint)) continue;
      let kind;
      const registrationPath = /(^|\/)(sign[-_]?up|register|join|create[-_]?account)(\/|$)/i.test(location.pathname);
      if (field.type === 'password' && (ac === 'new-password' ||
          (registrationPath && /password|passwd|密码/.test(hint)) ||
          /new.?pass|confirm.?pass|repeat.?pass|新密码|确认密码/.test(hint))) kind='password';
      else if (field.type === 'tel' && ac === 'tel') kind='phone';
      else if (['email','text'].includes(field.type)) {
        if (field.type === 'email' || ac === 'email' || /e-?mail|邮箱|邮件地址/.test(hint)) kind='email';
        else if (ac === 'username' || /user.?name|用户名|昵称/.test(hint)) kind='username';
      }
      if (!kind || !values[kind] || (field.maxLength >= 0 && values[kind].length > field.maxLength)) continue;
      const group = form || document;
      if (!candidates.has(group)) candidates.set(group, []);
      candidates.get(group).push([field,kind]);
    }
    if (candidates.size !== 1) return 0;
    const fields = candidates.values().next().value;
    if (fields.filter(x=>x[1]==="email").length > 1 ||
        fields.filter(x=>x[1]==="username").length > 1 ||
        fields.filter(x=>x[1]==="phone").length > 1 ||
        fields.filter(x=>x[1]==="password").length > 2) return 0;
    let count=0;
    for (const [field,kind] of fields) {
      if (location.origin !== expected || !field.isConnected || field.value ||
          field.disabled || field.readOnly || !field.checkVisibility({opacityProperty:true,visibilityProperty:true})) continue;
      if (kind==='password' && field.type!=='password') continue;
      if (field.form && new URL(field.form.action || location.href,document.baseURI).origin !== expected) continue;
      field.value=values[kind];
      field.dispatchEvent(new Event('input',{bubbles:true}));
      field.dispatchEvent(new Event('change',{bubbles:true}));
      count++;
    }
    return count;
    """#
  @MainActor static func apply(
    _ view: WKWebView, domain: String, email: String, username: String, password: String,
    phone: String = ""
  ) async throws -> Int {
    guard WebAddress.domain(view.url) == domain, !domain.isEmpty, !view.isLoading else { return -1 }
    return try await withCheckedThrowingContinuation { continuation in
      view.callAsyncJavaScript(
        script,
        arguments: [
          "expected": "https://" + domain,
          "values": ["email": email, "username": username, "password": password, "phone": phone],
        ],
        in: nil, in: .defaultClient
      ) { result in
        continuation.resume(with: result.map { $0 as? Int ?? 0 })
      }
    }
  }
}
