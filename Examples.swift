import SwiftUI

// All examples are drawn from static, fictional data. No user records, inbox, or network.
enum ExamplePart {
  case label(String)
  case symbol(String, String)
  case action(String, String = "")
  case field(String, String)
  case menu(String)
  case enabled(String)
  case pass(String)
  case caution(String)
  case arrow, site, qr, slider, copy
  case search(String)
}

struct LessonExample {
  let location: String
  let rows: [[ExamplePart]]
  let check: String
  init(_ location: String, _ rows: [[ExamplePart]], _ check: String) {
    self.location = location
    self.rows = rows
    self.check = check
  }
}

extension Feature {
  var example: LessonExample? {
    let gmail = "mina@gmail.com"
    let alias = "mina+books@gmail.com"
    let home = "网站注册"
    let details = "注册窗口  /  左侧资料"
    let menu = "左侧栏"
    let aliases = "邮箱与别名"
    let apple = "Mac  /  邮件"
    let inbox = "注册助手  /  收件箱"
    let addr = "邮箱与别名  /  添加地址"
    let editor = "常用网站  /  添加网站"
    let general = "设置  /  通用"
    let privacy = "设置  /  密码与隐私"
    let data = "设置  /  数据与关于"
    switch id {
    case "first.prepare":
      return .init(
        "选择一种收信方式",
        [
          [.symbol("iphone", "手机或网页邮箱"), .arrow, .pass("直接查收")],
          [.symbol("macwindow", "注册助手内收信"), .arrow, .action("绑定 Apple 邮件", "envelope")],
        ], "能打开自己的收件箱、看到新邮件，就可以开始。")
    case "first.site":
      return .init(
        home, [[.site, .arrow, .field("注册网址", "github.com/signup")]], "上方网址栏会出现选中网站的地址。")
    case "first.identity":
      return .init(
        home,
        [
          [.menu("邮箱"), .field("", gmail)],
          [.menu("内置浏览器"), .arrow, .action("开始注册", "arrow.up.right")],
        ], "会打开注册窗口，左侧是资料，右侧是网站。")
    case "first.create":
      return .init(
        details,
        [
          [.field("用户名", "mina_books"), .copy], [.field("密码", "••••••••••"), .action("生成 20 位密码")],
        ], "左侧出现一串圆点。用眼睛图标可以临时查看密码。")
    case "first.verify":
      return .init(
        "注册窗口  /  右侧网页",
        [
          [.action("填写本页"), .arrow, .symbol("envelope", "发送验证码")],
          [.symbol("tray", "查新邮件"), .arrow, .field("网站验证码", "• • • • • •")],
        ], "若收到的是验证链接，先核对发件人和网址，再按邮件提示操作。")
    case "first.finish", "library.empty":
      return .init(
        "注册窗口  /  左下角",
        [[.pass("已在网站注册成功")], [.action("保存到账号库", "key.fill"), .arrow, .action("确认保存")]],
        "回到账号库，能搜到刚刚保存的网站和账号。")
    case "first.help":
      return .init(
        "注册窗口  /  浏览器工具栏",
        [
          [.symbol("globe", "未找到注册表单"), .arrow, .action("系统浏览器", "safari")],
          [.symbol("person.crop.circle.badge.plus", "Sign up    /    Create account")],
        ], "在新打开的浏览器里，从网站的注册入口继续。")
    case "virtual.route":
      return .init(
        "一封验证邮件的去向",
        [[.field("网站上填", alias)], [.symbol("arrow.turn.down.right", "最终收到"), .pass(gmail)]],
        "两个地址共用一个收件箱。请换成你自己的邮箱。")
    case "virtual.basic":
      return .init(
        addr,
        [
          [.action("普通邮箱"), .label("Gmail +"), .label("Addy.io")],
          [.field("邮箱地址", "me@example.com")],
        ], "普通邮箱可以直接用，网站填写和收信使用同一个地址。")
    case "virtual.gmail":
      return .init(
        addr + "  /  Gmail +",
        [
          [.field("收件邮箱", gmail), .field("加号标签", "books")],
          [.symbol("arrow.turn.down.right", "预览"), .pass(alias)],
        ], "预览里只应有一个 +，并且 books 在 @ 前面。")
    case "virtual.quick":
      return .init(
        addr + "  /  Quick 别名",
        [[.field("收件邮箱", gmail), .symbol("lock", "固定标签")], [.pass("mina+awsquick@gmail.com")]],
        "检查 +awsquick 是否在 @ 前面。")
    case "virtual.forward":
      return .init(
        addr + "  /  已开通转发",
        [
          [.field("转发地址", "books@alias.example")],
          [.symbol("arrow.turn.down.right", "收件邮箱"), .pass(gmail)],
        ], "先从另一个邮箱给别名发信，在最终收件箱看到来信才算转发成功。")
    case "virtual.privacy":
      return .init(
        "遇到网站拒绝别名时",
        [
          [.caution("网站提示不支持加号地址")],
          [.symbol("arrow.turn.down.right", "换为"), .field("普通邮箱", gmail)],
        ], "仍无法使用时，查看网站支持的邮箱类型。")
    case "virtual.bind":
      return .init(
        "绑定前核对", [[.field("注册用", alias)], [.symbol("envelope", "Mac 邮件"), .arrow, .pass(gmail)]],
        "系统邮件的账户列表里能看到不带加号的真实邮箱。")
    case "apple.open":
      return .init(
        "Mac  /  聚焦搜索",
        [
          [.symbol("command", "⌘ + 空格"), .arrow, .search("邮件")],
          [.symbol("envelope.fill", "邮件"), .action("按回车打开", "return")],
        ], "打开后，屏幕左上角苹果标志旁会显示「邮件」。")
    case "apple.account":
      return .init(
        apple + "  /  屏幕顶部菜单",
        [
          [.menu("邮件"), .arrow, .action("添加账户…")],
          [.symbol("person.crop.circle", "Google"), .arrow, .field("账户", gmail)],
        ], "如果已添加这个邮箱，直接进入下一步检查同步。")
    case "apple.sync":
      return .init(
        "Mac  /  互联网账户",
        [[.menu(gmail), .enabled("邮件")], [.symbol("tray", "收件箱"), .arrow, .pass("能看到最近的新邮件")]],
        "网页邮箱有新信，Mac 上也有，说明同步正常。")
    case "apple.allow":
      return .init(
        inbox,
        [
          [.action("连接邮件"), .arrow, .symbol("lock.shield", "系统授权提示")],
          [.label("注册助手请求控制「邮件」"), .action("允许")],
        ], "软件会显示可选收件账户。已授权时可能不再询问。")
    case "apple.read":
      return .init(
        inbox,
        [
          [.menu(gmail), .action("读取收件箱", "arrow.clockwise")],
          [.symbol("envelope", "网站验证邮件"), .label("刚刚")],
        ], "看到最近的邮件标题，就可以点开查看正文。")
    case "apple.denied":
      return .init(
        "系统设置  /  隐私与安全性  /  自动化",
        [
          [.symbol("chevron.down", "注册助手")],
          [.symbol("arrow.turn.down.right", "邮件"), .enabled("允许访问")],
        ], "回到「收件箱」再点一次「连接邮件」。")
    case "apple.nothing":
      return .init(
        "排查收不到验证码的情况",
        [
          [
            .symbol("tray", "网页邮箱"), .arrow, .symbol("envelope", "Mac 邮件"), .arrow,
            .action("刷新", "arrow.clockwise"),
          ], [.symbol("tray.full", "也查一下垃圾邮件和被归档的信件")],
        ], "只用最近一次申请的验证码。请勿把验证码提供给其他人。")
    case "sites.tile":
      return .init(
        home + "  /  常用网站", [[.site, .arrow, .field("网址", "github.com/signup")]],
        "蓝框标出当前选择。需要打开网页时再点「开始注册」。")
    case "sites.url":
      return .init(
        home, [[.field("注册网址", "https://example.com/signup"), .symbol("star", "")]],
        "若出现「网址无效」等提示，请检查空格、拼写和网址格式。")
    case "sites.method":
      return .init(
        home + "  /  第二行左侧", [[.menu("邮箱"), .arrow, .label("邮箱"), .action("手机号"), .label("用户名")]],
        "切换后输入框会提示对应的填写内容。")
    case "sites.login":
      return .init(
        home, [[.menu("邮箱"), .field("", gmail), .symbol("xmark.circle.fill", "")]],
        "检查 @ 前后都有内容，末尾没有多余空格。")
    case "sites.addresses":
      return .init(
        home + "  /  邮箱一栏右侧",
        [
          [.action("地址簿", "book.closed"), .arrow, .menu(alias)],
          [.action("生成加号邮箱…"), .arrow, .action("保存并使用")],
        ],
        "选中的地址会出现在邮箱栏。")
    case "sites.random":
      return .init(
        home, [[.menu("用户名"), .field("", "Mina7421"), .action("随机生成", "dice")]],
        "按网站规则检查长度和字符，重名时再生成一次。")
    case "sites.browser", "settings.browser":
      return .init(
        id == "sites.browser" ? home : general,
        [
          [.action("内置浏览器", "macwindow"), .label("系统浏览器")],
          [.symbol("sidebar.left", "注册资料"), .symbol("globe", "网页并排显示")],
        ], "要使用 Safari 等默认浏览器，改选「系统浏览器」。")
    case "sites.go":
      return .init(
        home, [[.pass("网址"), .pass("登录资料"), .action("开始注册", "arrow.up.right")]],
        "打开网页后，按网站要求继续。打开页面不会自动注册。")
    case "sites.star":
      return .init(
        home + "  /  网址栏右侧",
        [[.symbol("star", "未收藏"), .arrow, .action("保存网站"), .arrow, .symbol("star.fill", "已收藏")]],
        "网址栏右侧的星标会变成实心。")
    case "sites.add":
      return .init(
        home, [[.label("常用网站"), .search("搜索网站或域名"), .action("添加网站", "plus")]], "弹窗会让你填写「注册入口」。")
    case "sites.search":
      return .init("常用网站", [[.search("git"), .arrow, .site]], "匹配的卡片会保留。点 × 可以看全部网站。")
    case "sites.more":
      return .init(
        "常用网站  /  卡片右侧", [[.site, .action("", "ellipsis"), .arrow, .symbol("qrcode", "手机扫码…")]],
        "菜单中也有「编辑网站」和「移除收藏」。")
    case "main.alias":
      return .init(
        menu, [[.action("邮箱与别名", "at"), .arrow, .action("添加地址", "plus")]], "首次进入时选择「添加地址」即可手动填写。")
    case "main.mail":
      return .init(
        menu, [[.action("收件箱", "tray"), .arrow, .symbol("envelope", "连接 Apple 邮件")]],
        "没绑定过时，先打开「绑定 Apple 邮件教程」。")
    case "main.accounts":
      return .init(menu, [[.action("账号库", "key"), .arrow, .search("GitHub")]], "已保存的账号会出现在列表里。")
    case "main.resume":
      return .init(
        menu, [[.symbol("arrow.uturn.backward", "返回主页"), .arrow, .action("继续注册", "macwindow")]],
        "原注册窗口会重新出现在前方。")
    case "sites.basics", "settings.basics":
      return .init(
        id == "sites.basics" ? "网站注册  /  底部" : general,
        [
          [.enabled("首页显示新手教程入口")],
          [.action("模拟注册"), .label("注册第一步"), .label("虚拟邮箱怎么用"), .label("绑定 Apple 邮件")],
        ], "开启后，在网站注册页底部可以看到练习和三篇新手教程。")
    case "main.settings":
      return .init(
        menu,
        [
          [.action("设置", "gearshape"), .arrow, .symbol("timer", "密码与隐私")],
          [.menu("45 秒后"), .label("自动清除剪贴板")],
        ], "复制前先确认剪贴板保留多久。")
    case "main.manual":
      return .init(
        menu, [[.action("使用指南", "questionmark.circle"), .arrow, .search("验证码")]], "点搜索结果，直接打开对应的图解。"
      )

    case "editor.url":
      return .init(
        editor,
        [[.field("注册入口", "example.com/signup")], [.pass("公开的固定地址"), .caution("避开私人邀请链接")]],
        "保存前确保是公开页面，别把一次性验证码放进收藏。")
    case "editor.name":
      return .init(
        editor, [[.field("网站名称", "我的读书网站"), .arrow, .symbol("star.fill", "我的读书网站")]],
        "以后可以在首页用这个名字查找。")
    case "editor.login":
      return .init(
        editor, [[.field("注册入口", "example.com/signup")], [.field("登录入口", "example.com/login")]],
        "对照两个地址，确保域名和端口一致。")
    case "editor.icon":
      return .init(
        editor,
        [
          [.symbol("photo", "PNG、JPEG 或 ICO"), .arrow, .action("选择本地图标…")],
          [.symbol("arrow.counterclockwise", "恢复默认")],
        ], "选择后左侧出现缩略图，点「保存网站」才生效。")
    case "editor.save":
      return .init(
        editor, [[.label("取消"), .action("保存网站"), .arrow, .symbol("star.fill", "常用网站")]],
        "返回首页后，检查卡片上的名称、图标和域名。")
    case "qr.image":
      return .init(
        "常用网站  /  …  /  手机扫码",
        [[.symbol("camera", "手机相机"), .arrow, .qr, .arrow, .symbol("iphone", "显示链接")]],
        "请扫实际网站卡片生成的二维码。这里的示意图不能扫码。")
    case "qr.domain":
      return .init(
        "在手机上注册",
        [
          [.symbol("macbook", "example.com"), .arrow, .symbol("iphone", "example.com")],
          [.pass("域名一致")],
        ], "不要打开拼写相近、实际不同的地址。")
    case "qr.done":
      return .init("在手机上注册", [[.symbol("iphone", "手机继续填写"), .action("完成")]], "电脑上会关闭二维码，手机仍可继续操作。")
    case "aliases.add":
      return .init(
        aliases, [[.action("添加地址", "plus"), .arrow, .menu("普通邮箱")]], "不需要创建别名时，直接填原邮箱即可。")
    case "aliases.plus":
      return .init(
        aliases,
        [
          [.action("生成加号邮箱", "envelope.badge"), .arrow, .field("收件邮箱", gmail)],
          [.field("加号标签", "mx7k3d8p"), .action("换一个", "arrow.triangle.2.circlepath")],
          [.pass("mina+mx7k3d8p@gmail.com"), .arrow, .action("保存地址")],
        ], "标签自动生成。要自己命名，直接改写加号标签即可。")
    case "aliases.import":
      return .init(
        aliases,
        [[.symbol("envelope", "原 Gmail 已同步"), .arrow, .action("从邮件导入", "tray.and.arrow.down")]],
        "可以找到近期邮件中使用过的加号地址。")
    case "aliases.use":
      return .init(
        aliases,
        [
          [.field("选中", alias), .action("用于注册", "arrow.up.right")],
          [.symbol("arrow.turn.down.right", "网站注册"), .field("邮箱", alias)],
        ], "回到首页，确认第二行已经填好。")
    case "aliases.copy":
      return .init(
        aliases,
        [
          [.field("地址", alias), .action("复制地址", "doc.on.doc")],
          [.symbol("clipboard", "按 ⌘V 粘贴到网页")],
        ], "在网页里检查粘贴的地址是否完整。")
    case "aliases.test":
      return .init(
        aliases,
        [
          [
            .action("收信测试", "envelope.badge"), .arrow, .label("打开草稿"), .arrow,
            .symbol("paperplane", "手动发送"),
          ], [.action("检查收件"), .arrow, .pass("已测试")],
        ], "按原主题发送后，请再次选择这条地址，再点「检查收件」。")
    case "aliases.filter":
      return .init(
        aliases, [[.search("books"), .menu("已测试")], [.symbol("at", alias)]], "没有结果就清空搜索，并把筛选改回「全部」。"
      )
    case "aliases.list":
      return .init(
        aliases,
        [
          [.symbol("at", alias), .action("", "ellipsis")], [.label("未使用"), .arrow, .label("已注册")],
        ], "状态只帮助整理记录。请在注册窗口单独保存登录资料。")
    case "address.type":
      return .init(
        addr,
        [
          [
            .action("普通邮箱"), .label("Gmail +"), .label("Addy.io"), .label("自有域名"),
            .label("Quick 别名"),
          ]
        ], "不确定选哪个时，先从最左边的普通邮箱开始。")
    case "address.target":
      return .init(
        addr, [[.field("收件邮箱", gmail)], [.pass("能登录并收到邮件的原始邮箱")]], "需要用 Gmail 加号别名时，这里不要填 + 后面的标签。")
    case "address.tag":
      return .init(
        addr,
        [
          [.label("Gmail +"), .field("加号标签", "books"), .action("换一个")],
          [.label("自有域名"), .field("转发地址", "books@alias.example")],
        ], "根据顶部选择的类型，只填当前显示的那一项。")
    case "address.purpose":
      return .init(
        addr, [[.field("用途（选填）", "读书网站"), .arrow, .search("读书")]], "在地址列表里输入备注的一部分，就能找回它。")
    case "address.preview":
      return .init(
        addr,
        [[.field("原邮箱", gmail), .field("标签", "books")], [.symbol("at", "预览"), .pass(alias)]],
        "预览显示的完整地址，就是稍后给网站使用的地址。")
    case "address.save":
      return .init(
        addr,
        [[.action("保存地址"), .arrow, .action("收信测试"), .arrow, .symbol("arrow.up.right", "用于注册")]],
        "保存后列表会选中这条地址。")
    case "transfer.connect":
      return .init(
        "邮箱与别名  /  从邮件导入",
        [
          [.symbol("envelope", "原 Gmail 已同步"), .arrow, .action("连接邮件")],
          [.symbol("lock.shield", "系统询问时"), .arrow, .action("允许")],
        ], "看到「收件邮箱」选择栏就能继续。")
    case "transfer.account":
      return .init(
        "从邮件导入", [[.label("收件邮箱"), .menu(gmail)], [.symbol("tray", "默认检查最近 25 封")]],
        "如果列表没有你的 Gmail，请先检查「邮件」App 的账户和同步。")
    case "transfer.go":
      return .init(
        "从邮件导入", [[.action("导入别名"), .arrow, .symbol("at", alias)]], "没有新别名时不会重复添加，可以改用「添加地址」。")
    case "check.info":
      return .init(
        "收信测试", [[.field("收件人", alias)], [.field("主题", "保留自动生成的主题")]], "选择另一个邮箱做发件人，避免同一邮箱给自己发信。")
    case "check.go":
      return .init(
        "收信测试",
        [
          [
            .action("打开草稿"), .arrow, .symbol("paperplane", "手动发送"), .arrow, .symbol("tray", "等待同步"),
          ], [.action("等待测试信"), .arrow, .pass("匹配测试邮件")],
        ], "如未找到，核对收件人、主题和 Apple 邮件同步状态。")
    case "inbox.add":
      return .init(
        inbox,
        [
          [.action("添加账户"), .arrow, .symbol("person.crop.circle", "互联网账户")],
          [.menu(gmail), .enabled("邮件")],
        ], "系统邮件能正常收信就可以回注册助手。")
    case "inbox.connect":
      return .init(
        inbox, [[.action("连接邮件"), .arrow, .action("允许"), .arrow, .menu("收件账户")]],
        "提示授权失败时，查看「绑定 Apple 邮件」里的拒绝授权处理办法。")
    case "inbox.guide":
      return .init(
        inbox, [[.symbol("book", "绑定 Apple 邮件教程"), .arrow, .pass("按图核对")]],
        "绑定之前先确认，想在软件内查看的信最终寄到哪个邮箱。")
    case "inbox.pick":
      return .init(
        inbox, [[.label("收件账户"), .menu(gmail)], [.symbol("tray", "当前账户的邮件")]], "切换账户后，请再点一次读取。")
    case "inbox.range":
      return .init(inbox, [[.menu("最近 50 封"), .arrow, .action("读取收件箱")]], "读取后可在左侧列表找到更早的邮件。")
    case "inbox.wait":
      return .init(
        inbox,
        [
          [.action("等待新邮件", "clock"), .arrow, .symbol("timer", "10 秒后再查")],
          [.symbol("envelope.badge", "收到新邮件"), .arrow, .pass("停止等待")],
        ], "有新邮件时，列表中会出现蓝色的「新」标记。")
    case "inbox.search":
      return .init(
        inbox,
        [[.search("+books"), .arrow, .symbol("envelope", "确认你的邮箱")], [.field("收件人", alias)]],
        "搜不到时请清空筛选或扩大查收范围。")
    case "inbox.refresh":
      return .init(
        inbox, [[.action("读取收件箱", "arrow.clockwise"), .arrow, .action("刷新", "arrow.clockwise")]],
        "新信到达后点「刷新」就会更新列表。")
    case "inbox.messages":
      return .init(
        inbox,
        [
          [.symbol("envelope", "确认你的邮箱"), .arrow, .field("验证码", "• • • • • •")],
          [.symbol("globe", "回到网站输入")],
        ], "只把验证码填回刚才申请它的网站。")
    case "inbox.disconnect":
      return .init(inbox, [[.action("断开"), .arrow, .symbol("tray", "预览已清空")]], "以后需要时可重新连接。")
    case "register.account":
      return .init(
        details, [[.symbol("globe", "example.com")], [.field("邮箱", gmail), .copy]],
        "核对域名，再用右侧的双页图标复制。")
    case "register.name":
      return .init(
        details, [[.field("用户名", "mina_books"), .action("随机生成")]], "网站提示可用后，请保持左侧与网页上的名字一致。")
    case "register.noPassword":
      return .init(
        details,
        [[.symbol("checkmark.square.fill", "验证码或第三方登录，无独立密码")], [.symbol("key", "隐藏独立密码输入框")]],
        "如果在这个网站单独设置了密码，就不要勾选。")
    case "register.password":
      return .init(
        details,
        [[.action("生成 20 位密码"), .arrow, .field("密码", "••••••••"), .symbol("eye", ""), .copy]],
        "更换密码后，网页中的旧密码也要手动替换。")
    case "register.rules":
      return .init(
        details,
        [[.action("", "gearshape"), .arrow, .symbol("key", "密码与隐私")], [.slider, .label("20 位")]],
        "修改规则后，在注册窗口重新生成一次。")
    case "register.fill":
      return .init(
        "注册窗口  /  内置浏览器",
        [[.action("填写本页"), .arrow, .field("网页邮箱", gmail)], [.pass("检查网页中的内容，再手动提交")]],
        "没填上的项目可以用左侧的复制按钮逐项粘贴。")
    case "register.mail":
      return .init(
        details,
        [
          [.symbol("envelope", "验证邮件"), .label("收件箱"), .action("", "arrow.clockwise")],
          [.symbol("tray", "找到最新邮件"), .arrow, .symbol("globe", "回到网页")],
        ], "找不到邮件时，点下方「收不到验证码？」查看排查步骤。")
    case "register.wait":
      return .init(
        details,
        [
          [.action("等待新邮件", "clock"), .arrow, .symbol("globe", "网页请求发信")],
          [.symbol("envelope", alias), .pass("地址匹配")],
        ], "看到匹配标题后请核对发件人。助手不会代你填写验证码。")
    case "register.sms":
      return .init(
        "注册窗口  /  短信验证", [[.symbol("message", "手机短信"), .arrow, .field("网站验证码", "• • • • • •")]],
        "在手机确认短信中的网站名称，再填到网页。")
    case "register.nav":
      return .init(
        "注册窗口  /  顶部",
        [
          [
            .symbol("chevron.left", ""), .symbol("chevron.right", ""),
            .symbol("arrow.clockwise", ""), .field("", "example.com"),
            .symbol("arrow.uturn.backward", ""),
          ]
        ], "跳转后先核对地址。网页域名改变时，点击填写会暂停。")
    case "register.external":
      return .init(
        "注册窗口  /  顶部", [[.action("系统浏览器", "safari"), .arrow, .symbol("macwindow", "原注册入口")]],
        "先保留左侧资料，外部浏览器不会沿用内置页面的进度。")
    case "register.embedded":
      return .init(
        "注册窗口  /  外部打开后", [[.action("改用内置浏览器"), .arrow, .symbol("sidebar.left", "资料与网页并排")]],
        "确认自己正在使用的窗口，避免重复提交。")
    case "register.save":
      return .init(
        details,
        [
          [.pass("网站注册成功"), .arrow, .action("保存到账号库", "key.fill")],
          [.label("取消"), .action("确认保存")],
        ], "已有同一条记录时，先核对提示再决定是否更新。")
    case "register.back":
      return .init(
        "注册窗口", [[.action("返回主页", "house"), .arrow, .action("继续注册", "macwindow")]],
        "如果还想回来，保留注册窗口，不要点红色关闭按钮。")
    case "library.info":
      return .init(
        "账号库",
        [
          [.symbol("globe", "网站和邮箱索引"), .arrow, .symbol("internaldrive", "本机偏好设置")],
          [.symbol("key", "密码等资料"), .arrow, .symbol("lock.shield", "系统钥匙串")],
        ], "系统询问是否允许访问钥匙串时，先核对应用名称。")
    case "library.search":
      return .init(
        "账号库",
        [
          [.search("github"), .arrow, .symbol("globe", "github.com")],
          [.symbol("person.crop.circle", gmail)],
        ], "点 × 后会重新显示全部保存的记录。")
    case "library.rows":
      return .init(
        "账号库  /  记录右侧",
        [
          [
            .symbol("arrow.up.right.square", "打开"), .label("复制邮箱"), .label("复制密码"),
            .symbol("trash", "移除"),
          ]
        ], "需要登录时，先打开目标网页，核对域名后再复制资料。")
    case "settings.tabs":
      return .init(
        "设置  /  顶部",
        [
          [
            .action("通用"), .label("密码与隐私"), .label("收信"), .label("数据与关于"),
            .symbol("questionmark.circle", ""),
          ]
        ],
        "切换到相应页面后，右侧问号只讲当前能看到的设置。")
    case "settings.theme":
      return .init(
        general, [[.action("跟随系统"), .symbol("sun.max", "浅色"), .symbol("moon", "深色")]],
        "设置窗口会立即切换外观。")
    case "settings.launch":
      return .init(general, [[.label("启动时显示"), .menu("网站注册")]], "退出应用再打开时，会显示你选的页面。")
    case "settings.email":
      return .init(general, [[.field("默认邮箱", gmail), .action("应用")]], "回首页，确认邮箱栏已更新。想取消就清空后再应用。")
    case "settings.length":
      return .init(
        privacy,
        [[.label("长度    20 位"), .action("−    ＋")], [.label("12"), .slider, .label("64")]],
        "上方数字会跟着变化，已保存的密码不变。")
    case "settings.symbols":
      return .init(
        privacy, [[.enabled("包含特殊符号"), .arrow, .symbol("number", "!    @    #")]],
        "如果网站只接受字母和数字，关掉后重新生成。")
    case "settings.fill":
      return .init(
        privacy,
        [[.enabled("在内置浏览器显示「填写本页」")], [.symbol("macwindow", "注册窗口"), .arrow, .action("填写本页")]],
        "即使打开开关，仍需要自己点击才会填写。")
    case "settings.clip":
      return .init(
        privacy, [[.symbol("clipboard", "自动清除剪贴板"), .menu("45 秒后")]], "请在设定时间内粘贴，超时可以回账号库重新复制。")
    case "settings.mailRange":
      return .init(
        "设置  /  收信", [[.action("最近 25 封"), .label("最近 50 封"), .label("最近 100 封")]],
        "只查看最新几封时，选 25 封即可。")
    case "settings.interval":
      return .init(
        "设置  /  收信",
        [
          [.label("检查间隔"), .menu("每 10 秒")], [.symbol("timer", "检查完成"), .arrow, .label("10 秒后再查")],
        ], "检查间隔不会改变 Mac 邮件自身的同步频率。")
    case "settings.duration":
      return .init(
        "设置  /  收信",
        [[.label("最多等待"), .menu("3 分钟")], [.symbol("clock", "时间到"), .arrow, .pass("自动停止")]],
        "不想继续等待时，随时可以点「停止等待」。")
    case "main.about", "settings.about":
      return .init(
        "关于注册助手",
        [
          [.action("关于注册助手", "info.circle"), .arrow, .menu("快速上手")],
          [.label("隐私与权限"), .label("功能限制"), .action("模拟注册", "graduationcap")],
        ], "点介绍中的任意一行，直接查看对应步骤。")
    case "settings.restore":
      return .init(data, [[.action("恢复预设"), .arrow, .site]], "回到常用网站查找之前移除的预设。")
    case "settings.reset":
      return .init(
        data, [[.label("重置偏好设置"), .arrow, .action("重置")], [.pass("保留地址、网站和账号")]],
        "只在确定要恢复默认选项时确认，想保留设置就点「取消」。")
    default: return nil
    }
  }
}
