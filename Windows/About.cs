using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

public partial class Assistant {
    sealed class Lesson {
        public readonly string Icon, Title, Summary;
        public readonly string[] Steps;
        public readonly int Page;
        public Lesson(string icon, string title, string summary, int page, params string[] steps) {
            Icon = icon; Title = title; Summary = summary; Page = page; Steps = steps;
        }
    }
    static readonly Lesson[] lessons = {
        new Lesson("\uE774", "选网站，填邮箱", "输入域名或选择常用网站。用自己的邮箱或地址簿里的别名，核对主机后再打开系统浏览器。", 0,
            "在「网站注册」中输入域名，或用搜索框找到并选中常用网站。选择卡片本身不会联网。",
            "填写自己的邮箱，或点「地址簿」选一个已有地址。填写的邮箱只用于助手里的记录。",
            "点「开始注册」，核对主机和端口。确认后会打开站点根目录，请在浏览器里自行找到注册页。"),
        new Lesson("\uE715", "查收邮件", "可直接在原邮箱查看。也可以在「收件箱」手动连接个人 Gmail，或打开自己选中的本地文本。", 2,
            "先确认哪个邮箱实际收信。若只想练习，在「收件箱」点「合成示例」，无需登录。",
            "连接个人 Gmail 前，先在 Google 账号开启两步验证并生成应用专用密码。没有该选项时请使用官方客户端。",
            "点「连接 Gmail」，只在本机输入完整地址和 16 位应用专用密码。点击「刷新」查新信，双击摘要读正文。"),
        new Lesson("\uE8D7", "成功后再保存", "验证和提交由你在浏览器里完成。确认成功后，到「账号库」核对网站和邮箱，保存到本机。", 3,
            "查看网站的注册结果，不要根据收到一封邮件就判断注册成功。",
            "在「账号库」核对网站根地址和邮箱。有误时可直接修改这两栏，勿输入密码。",
            "点「确认并记录」，核对后再确认。删除时选中记录并确认，删除本地记录不会注销网站账号。"),
        new Lesson("\uEDA2", "这台电脑保存什么", "收藏、地址、账号标识与外观设置由 Windows 当前用户加密保存。同一用户下运行的程序仍可能读取。", 4,
            "本机记录位于 %LOCALAPPDATA%\\SignUpAssistant\\records-v1.bin。使用 Windows DPAPI，不另存邮箱密码或邮件。",
            "升级时退出旧版，完整解压到新目录，使用同一 Windows 用户启动。无需复制或覆盖数据文件。",
            "若读取失败，请保留原文件并检查账号与权限。重置字号不会清空记录，删除程序目录也不会移除本机数据。"),
        new Lesson("\uE72E", "何时访问邮件", "默认离线。确认连接后先读最近 25 封的摘要和结构，点开才读正文。应用只读，应用专用密码的权限更广。", 2,
            "只在你确认后通过 TLS 连接 imap.gmail.com 的 993 端口。请勿输入主密码或向他人发送专用密码。",
            "邮件结构可能含附件名称。程序只显示文字，不加载外部图片。切换页面或点「断开并清空」结束会话。",
            "断开不会撤销授权。不再使用时，请在 Google 账号中撤销该应用专用密码。"),
        new Lesson("\uE77F", "浏览器、文件与剪贴板", "浏览器可保留历史和登录状态。打开文件可能留下最近项目，Windows 剪贴板历史也可能保留复制内容。", 4,
            "网站只在外部浏览器中打开。请自行检查跳转后的域名和浏览器保存表单的设置。",
            "本地预览仅打开你选中的文本。云同步目录可能触发系统下载，优先选择本地文件。",
            "助手不会主动清除系统剪贴板。若复制过敏感内容，请检查系统和第三方剪贴板历史。"),
        new Lesson("\uE7C9", "网站操作需要你确认", "本版仅辅助单次手动操作。不会自动填表、处理验证或提交，也不保存网站密码。", 0,
            "只管理本人有权使用的资料，遵守网站条款。请勿把含临时凭据或邀请参数的链接存入收藏。",
            "系统浏览器中出现的登录、条款和验证由你处理。若访问受限，请按网站官方指引操作。",
            "助手无法判断操作是否成功。请在网站确认结果后再记录，勿将账号库当作密码库。"),
        new Lesson("\uE910", "加号邮箱共用收件箱", "Gmail 加号地址沿用原邮箱，没有独立登录或密码。部分网站不接受加号，转发服务也需单独配置。", 1,
            "在「邮箱与别名」核对网站使用的地址和实际收件邮箱。普通邮箱可以点「使用相同地址」。",
            "个人 Gmail 的加号标签只用于区分来信。使用前确认网站接受这种格式，并核对原始收件地址。",
            "保存地址仅建立本机记录。收不到信时，请先检查原邮箱和转发设置。"),
        new Lesson("\uE823", "找不到邮件怎么办", "仅手动查看收件箱最近 25 封，不后台轮询。归档、密送、转发改写或垃圾邮件过滤都可能影响显示。", 2,
            "点「刷新」并清空筛选。筛选按收件人或抄送完整地址匹配，别名与原地址可能不同。",
            "在官方客户端检查全部邮件、垃圾邮件和转发设置。正文过大或格式不支持时也请用原客户端查看。",
            "本地文件需是 64 KiB 以内的 UTF-8 纯文本。启用筛选时，首行应为 To: learner@example.invalid 这样的单一地址。")
    };
    int activeLesson;

    void PrepareAbout() {
        Find<TextBlock>("railVersion").Text = ReleaseVersion;
        Find<TextBlock>("aboutVersion").Text = "Windows  " + ReleaseVersion + "    ·    未签名便携版";
        Find<TextBlock>("settingsVersion").Text = "注册助手  " + ReleaseVersion;
        Act("guideAbout", () => SelectPage(6));
        Act("settingsAbout", () => SelectPage(6));
        Act("aboutHelp", () => SelectPage(5));
        Act("aboutPractice", Demo);
        Act("lessonAction", () => SelectPage(lessons[activeLesson].Page));
        Act("lessonAll", () => SelectPage(5));
        Act("lessonBack", () => SelectPage(6));
        for (int i = 0; i < 3; i++) {
            int section = i;
            Act("section" + i, () => SetSection(section));
        }
        SetSection(0);
    }

    static Border Badge(string symbol, int section, bool numbered) {
        return new Border {
            CornerRadius = new CornerRadius(11), Width = 36, Height = 36,
            Background = Paint(new[]{"#1868EE", "#058B86", "#6856E9"}[section]),
            Margin = new Thickness(0,0,15,0), VerticalAlignment = VerticalAlignment.Top,
            Child = new TextBlock {
                Text = symbol, FontSize = 17, Foreground = Brushes.White,
                FontFamily = new FontFamily(numbered ? "Segoe UI" : "Segoe MDL2 Assets"),
                HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center
            }
        };
    }

    void SetSection(int section) {
        var panel = Find<StackPanel>("lessonRows");
        panel.Children.Clear();
        for (int i = 0; i < 3; i++) {
            var tab = Find<Button>("section" + i);
            tab.Tag = i == section ? "active" : "";
            System.Windows.Automation.AutomationProperties.SetItemStatus(tab, i == section ? "已选中" : "");
            int index = section * 3 + i;
            var item = lessons[index];
            var row = new DockPanel();
            row.Children.Add(Badge(item.Icon,section,false));
            var arrow = new TextBlock { Text = "\uE76C", FontFamily = new FontFamily("Segoe MDL2 Assets"), FontSize = 14, Margin = new Thickness(14,0,0,0) };
            arrow.SetResourceReference(ForegroundProperty, "Sub");
            DockPanel.SetDock(arrow, Dock.Right);
            row.Children.Add(arrow);
            var words = new StackPanel();
            words.Children.Add(new TextBlock { Text = item.Title, FontWeight = FontWeights.Bold, Margin = new Thickness(0,0,0,5) });
            words.Children.Add(new TextBlock { Text = item.Summary, Style = (Style)desk.FindResource("Muted") });
            row.Children.Add(words);
            var button = new Button {
                Content = row, HorizontalContentAlignment = HorizontalAlignment.Stretch,
                Background = Brushes.Transparent, BorderBrush = Brushes.Transparent,
                Padding = new Thickness(13,11,13,11), ToolTip = "查看指南 · " + item.Title
            };
            System.Windows.Automation.AutomationProperties.SetName(button,item.Title);
            button.Click += delegate { OpenLesson(index); };
            if (i != 0) {
                var line = new Border { Height = 1, Margin = new Thickness(65,0,15,0) };
                line.SetResourceReference(Border.BackgroundProperty,"Line");
                panel.Children.Add(line);
            }
            panel.Children.Add(button);
        }
        Find<ScrollViewer>("page6").ScrollToTop();
    }

    void OpenLesson(int index) {
        activeLesson = index;
        SetSection(index / 3);
        SelectPage(5);
        ShowPart("guideIndex", false);
        ShowPart("lesson", true);
        var item = lessons[index];
        Find<TextBlock>("lessonTitle").Text = item.Title;
        Find<Button>("lessonAction").Content = "前往" + labels[item.Page];
        var steps = Find<StackPanel>("lessonSteps");
        steps.Children.Clear();
        for (int i = 0; i < item.Steps.Length; i++) {
            var row = new DockPanel { Margin = new Thickness(5,14,5,10) };
            row.Children.Add(Badge((i+1).ToString(),index / 3,true));
            row.Children.Add(new TextBlock { Text = item.Steps[i], TextWrapping = TextWrapping.Wrap, LineHeight = 25 });
            steps.Children.Add(row);
        }
        Find<Button>("lessonBack").Focus();
    }
}
