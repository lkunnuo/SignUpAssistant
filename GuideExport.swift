#if QUICKALIAS_TESTS
  import SwiftUI
  import WebKit

  @MainActor enum GuideExport {
    static func escaped(_ text: String) -> String {
      text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func image(_ sample: LessonExample, _ scheme: ColorScheme, _ width: CGFloat) -> Data {
      let view = ExampleView(example: sample).frame(width: width).padding(7).environment(
        \.colorScheme, scheme)
      let renderer = ImageRenderer(content: view)
      renderer.scale = 2
      guard let bitmap = renderer.cgImage else { preconditionFailure("图解无法渲染") }
      precondition(bitmap.width == Int(width + 14) * 2 && bitmap.height >= 300)
      return NSBitmapImageRep(cgImage: bitmap).representation(using: .png, properties: [:])!
    }

    static func run() async throws {
      _ = NSApplication.shared
      let items = GuideTopic.allCases
      let count = items.reduce(0) { $0 + $1.features.count }
      var doc = """
        <!doctype html><html lang="zh-Hans"><head><meta charset="utf-8">
        <title>注册助手 · 图解指南</title>
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:">
        <style>
        [hidden]{display:none!important}*{box-sizing:border-box}body{margin:0;font:16px/1.75 -apple-system,BlinkMacSystemFont,sans-serif;background:#f1f5fc;color:#172540}
        main{max-width:1040px;margin:0 auto;display:grid;grid-template-columns:245px minmax(0,1fr);gap:40px;padding:25px}
        aside{position:sticky;top:0;max-height:100vh;overflow:auto;padding:10px 0}h1{font-size:22px;margin:0 0 15px}
        input{font:inherit;border:1px solid #dce4f0;background:#fff;color:#172540;border-radius:12px;width:100%;padding:7px 14px}
        nav{margin-top:12px}nav a{display:flex;justify-content:space-between;padding:6px 13px;text-decoration:none;color:#355071;border-radius:9px;font-size:15px}
        nav a:hover,nav a:focus{background:#e0ebff;color:#064be3} nav small{color:#6781a7}h2{margin:8px 0;font-size:26px}
        section{margin-bottom:52px;scroll-margin-top:16px}p{margin:8px 0;overflow-wrap:anywhere}section>p{color:#566a86}
        article{border-radius:20px;border:1px solid #e2e9f4;background:white;margin:18px 0;padding:24px 28px;break-inside:avoid}
        article h3{margin:0;display:flex;gap:12px;align-items:center}b{background:#e8f0ff;color:#1359db;font-size:14px;min-width:31px;line-height:31px;text-align:center;border-radius:10px}
        img{display:block;width:100%;height:auto;margin:12px auto}article div{font-size:15px;color:#166555;margin-top:13px}
        .kicker{color:#1b57c9;font-size:14px;font-weight:600;margin-top:7px}#status{font-size:14px;color:#566a86}
        @media(max-width:760px){main{display:block;padding:18px}aside{position:static;max-height:none}nav{display:flex;overflow-x:auto;padding-bottom:10px}nav a{white-space:nowrap;background:#fff;margin-right:8px}nav small{display:none}article{padding:16px}h2{font-size:22px}}
        @media print{main{display:block;padding:0}aside{display:none}article{padding:12px}img{width:85%}}
        </style></head><body>
        <main><aside><h1>注册助手 · 图解指南</h1>
        <input id="search" type="search" aria-label="搜索步骤" placeholder="搜索验证码、转发、授权">
        <p id="status" aria-live="polite">\(items.count) 章 · \(count) 步</p><nav>
        """
      for topic in items {
        doc +=
          "<a href='#c\(topic.id)'>\(escaped(topic.name))<small>\(topic.features.count)</small></a>"
      }
      doc += """
        </nav></aside><div><p class="kicker">版本 8.4　·　离线阅读</p>
        <p>第一次用？先在注册助手首页点「模拟注册」，用示例资料练一次。打开软件里的「使用指南」，点「边看边做」可以把教程缩到屏幕一侧。下图仅供对照，操作请回到应用内完成。</p>
        """
      for topic in items {
        doc +=
          "<section id='c\(topic.id)'><h2>\(escaped(topic.heading))</h2><p>\(escaped(topic.summary))</p>"
        for (index, lesson) in topic.features.enumerated() {
          let example = lesson.example!
          let data = autoreleasepool {
            _ = image(example, .dark, 482)
            return image(example, .light, 534)
          }
          doc += """
            <article data-topic="\(escaped(topic.name))"><h3><b>\(index+1)</b>\(escaped(lesson.title))</h3>
            <img alt="操作示意 · \(escaped(example.location))" width="1096" height="326" src="data:image/png;base64,\(data.base64EncodedString())">
            <p>\(escaped(lesson.body))</p><div>✓　\(escaped(example.check))</div></article>
            """
        }
        doc += "</section>"
        await Task.yield()
      }
      doc += """
        </div></main><script>
        const q=document.getElementById('search'),statusText=document.getElementById('status');
        const tidy=s=>s.toLowerCase().replace(/\\s/g,'').replace(/苹果邮箱|苹果邮件/g,'apple邮件').replace(/收不到验证码/g,'验证码');
        q.addEventListener('input',()=>{
          let n=0;
          for(const section of document.querySelectorAll('section')){
            const rows=section.querySelectorAll('article');let matches=0;
            for(const row of rows){
              row.hidden=!tidy(row.dataset.topic+row.textContent+row.querySelector('img').alt).includes(tidy(q.value));
              if(!row.hidden)matches++;
            }
            section.hidden=!matches;
            document.querySelector('a[href="#'+section.id+'"]').hidden=!matches;
            n+=matches;
          }
          statusText.textContent=n?'共 '+n+' 步':'没有匹配项，请试试其他关键词';
          window.scrollTo(0,0)
        });
        </script></body></html>
        """
      let url = URL(fileURLWithPath: "build/注册助手-8.4-图解指南.html")
      try doc.write(to: url, atomically: true, encoding: .utf8)
      let config = WKWebViewConfiguration()
      config.websiteDataStore = .nonPersistent()
      let w = WKWebView(frame: CGRect(x: 0, y: 0, width: 1080, height: 760), configuration: config)
      w.loadFileURL(url, allowingReadAccessTo: url)
      for _ in 0..<120 {
        try await Task.sleep(for: .milliseconds(100))
        if !w.isLoading && w.url != nil { break }
      }
      let ok =
        try await w.evaluateJavaScript(
          """
          (()=> {
            const a=[...document.images];
            if (a.length!==\(count) || a.some(i=>!i.complete || i.naturalWidth<900)) return false;
            const q=document.querySelector('#search');q.value='转发';q.dispatchEvent(new Event('input'));
            const n=document.querySelectorAll('article:not([hidden])').length;
            return n>0 && n<a.length && document.documentElement.scrollWidth<=innerWidth
          })()
          """) as? Bool
      precondition(ok == true, "Guide check failed")
      print("PASS · native diagrams in both appearances, offline HTML image loading and search")
    }
  }
#endif
