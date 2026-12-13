using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Markup;

public partial class Assistant {
    Grid desk;
    TextBox site, alias, target, query, preview;
    TextBlock status;
    ListBox addresses, accounts;
    CheckBox large, dark;
    int current = -1;
    readonly string[] labels = {"网站注册", "邮箱与别名", "收件箱", "账号库", "设置", "使用指南", "关于注册助手"};
    readonly string[] tips = {"仅打开网站根地址，填写和提交由你完成。", "地址簿保存在本机。", "离线  ·  未连接邮箱",
        "仅在确认注册成功后记录账号。", "外观偏好和记录保存在当前 Windows 用户下。", "按 Ctrl + Tab 切换页面。", "本机存储   ·   仅用于个人手动操作"};

    T Find<T>(string name) where T : FrameworkElement { return (T)desk.FindName(name); }
    TextBox Box(string name) { return Find<TextBox>(name); }
    void ShowPart(string name, bool show) { Find<FrameworkElement>(name).Visibility = show ? Visibility.Visible : Visibility.Collapsed; }
    Button Act(string name, Action action) {
        var button = Find<Button>(name);
        button.Click += delegate { TryAction(action); };
        return button;
    }
    void TryAction(Action action) {
        try { action(); }
        catch (System.Text.DecoderFallbackException) { status.Text = "无法解码。请将邮件另存为 UTF-8 纯文本后重新选择。"; }
        catch (FormatException) {
            status.Text = current == 1 ? "请核对邮箱格式，填写地址和最终收件邮箱。两者相同可点「使用相同地址」。" :
                current == 2 ? "请检查筛选邮箱和文本首行的 To 地址，或清空筛选后重试。" :
                current == 3 ? "请同时填写有效的网站域名和完整邮箱地址。" :
                "请填写域名或 HTTPS 网址，移除登录凭据、查询参数与 # 片段。";
        }
        catch (UnauthorizedAccessException) { status.Text = "文件访问受限。请检查当前用户的文件权限，再重试。"; }
        catch (System.IO.IOException) { status.Text = "文件无法读写。请检查文件位置、占用情况与剩余空间。"; }
        catch { status.Text = "操作失败。请检查文件、访问权限或默认浏览器设置。"; }
    }
    static Brush Paint(string s) { return (Brush)new BrushConverter().ConvertFromString(s); }
    void Appearance() {
        bool night = data.Dark;
        string[] names = { "Base", "Rail", "Surface", "Ink", "Sub", "Accent", "Edge", "Fill", "Soft", "Line", "Tint" };
        string[] colors = night
            ? new[]{"#0F1421","#B9222D43","#ED222C41","#F2F5FF","#B1C0DA","#83BBFF","#21FFFFFF","#182235","#283650","#33D6E0FF","#294671"}
            : new[]{"#F6F9FE","#94FFFFFF","#D9FFFFFF","#152139","#596A83","#125EE0","#EDFFFFFF","#F4F7FC","#F9FBFF","#1F465679","#E6F0FF"};
        for (int i = 0; i < names.Length; i++) Resources[names[i]] = Paint(colors[i]);
        Background = (Brush)Resources["Base"];
        Foreground = (Brush)Resources["Ink"];
        FontSize = data.Large ? 16 : 14;
        large.IsChecked = data.Large;
        dark.IsChecked = data.Dark;
    }

    void LayoutDesk() {
        Title = "注册助手  ·  Windows " + ReleaseVersion;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        Width = Math.Min(1100, SystemParameters.WorkArea.Width);
        Height = Math.Min(764, SystemParameters.WorkArea.Height);
        MinWidth = Math.Min(930, Width);
        MinHeight = Math.Min(690, Height);
        FontFamily = new FontFamily("Microsoft YaHei UI, Segoe UI");
        UseLayoutRounding = true;
        var assembly = typeof(Assistant).Assembly;
        using (var stream = assembly.GetManifestResourceStream("Desk.xaml"))
            desk = (Grid)XamlReader.Load(stream);
        Content = desk;
        using (var stream = assembly.GetManifestResourceStream("Logo.png")) {
            var image = new BitmapImage();
            image.BeginInit();
            image.CacheOption = BitmapCacheOption.OnLoad;
            image.DecodePixelWidth = 180;
            image.StreamSource = stream;
            image.EndInit();
            image.Freeze();
            Find<Image>("brand").Source = Find<Image>("logo").Source = Find<Image>("aboutLogo").Source = image;
            Icon = image;
        }
        status = Find<TextBlock>("status");
        site = Box("site"); alias = Box("alias"); target = Box("target");
        query = Box("query"); preview = Box("preview");
        addresses = Find<ListBox>("addresses"); accounts = Find<ListBox>("accounts");
        large = Find<CheckBox>("large"); dark = Find<CheckBox>("dark");
        for (int i = 0; i < labels.Length; i++) {
            int index = i;
            Act("nav" + i, () => SelectPage(index));
        }
        PreviewKeyDown += delegate(object sender, KeyEventArgs e) {
            if (e.Key == Key.F1) { SelectPage(5); e.Handled = true; }
            if ((Keyboard.Modifiers & ModifierKeys.Control) == 0) return;
            if (e.Key == Key.Tab) {
                SelectPage((current + ((Keyboard.Modifiers & ModifierKeys.Shift) == 0 ? 1 : labels.Length - 1)) % labels.Length);
                e.Handled = true;
            }
            if (current == 0 && e.Key == Key.Enter) { TryAction(Open); e.Handled = true; }
        };
        PrepareAbout();
        Act("plus", MakePlus);
        Act("help", () => SelectPage(5));
        Act("first", () => OpenLesson(0));
        Act("virtual", () => SelectPage(1));
        Act("bind", () => SelectPage(2));
        Act("mailHelp", () => OpenLesson(1));
        Act("manage", () => SelectPage(1));
        Act("inbox", () => SelectPage(2));
        Act("library", () => SelectPage(3));
        Act("practice", Demo);
        Act("demo", Demo);
        Act("book", AddressMenu);
        Act("start", Open);
        Act("favorite", AddSite);
        Act("addSite", () => Prompt(false));
        Act("recoverSites", () => {
            if (String.IsNullOrWhiteSpace(Box("search").Text)) Prompt(false);
            else Box("search").Clear();
        });
        Box("search").TextChanged += delegate { RefreshTiles(); };
        Find<System.Windows.Controls.Primitives.UniformGrid>("tiles").SizeChanged += delegate { ResizeGrid(); };
        site.TextChanged += delegate {
            string text = "输入网址，或从下方选择网站";
            if (site.Text.Trim().Length > 0) {
                try { text = new Uri(Origin(site.Text)).Authority; }
                catch (FormatException) { text = "请输入有效域名或 HTTPS 网址"; }
            }
            Find<TextBlock>("urlTip").Text = text;
            UpdateSelection();
        };
        Act("sameAddress", () => target.Text = alias.Text);
        Act("saveAddress", AddAddress);
        Act("removeAlias", () => Delete(addresses, r => r.Addresses));
        Act("removeAccount", () => Delete(accounts, r => r.Accounts));
        Act("record", Account);
        addresses.SelectionChanged += delegate {
            if (addresses.SelectedIndex < 0) return;
            var parts = addresses.SelectedItem.ToString().Split(new string[]{"  →  "}, StringSplitOptions.None);
            alias.Text = parts[0]; target.Text = parts[1];
        };
        Act("useAlias", UseAlias);
        addresses.MouseDoubleClick += delegate { TryAction(UseAlias); };
        Act("apply", () => Save(r => { r.Large = large.IsChecked == true; r.Dark = dark.IsChecked == true; }));
        Act("reset", () => Save(r => r.Large = false));
        MakeInbox();
        RefreshLists();
        SelectPage(0);
    }
    void SelectPage(int next) {
        if (next == 5) {
            ShowPart("guideIndex", true);
            ShowPart("lesson", false);
            Find<ScrollViewer>("page5").ScrollToTop();
        }
        if (current == next) return;
        if (current == 2) Clear();
        current = next;
        for (int i = 0; i < labels.Length; i++) {
            ShowPart("page" + i, i == next);
            Find<Button>("nav" + i).Tag = i == next ? "active" : "";
        }
        Find<TextBlock>("heading").Text = labels[next];
        status.Text = tips[next];
        if (next == 3) {
            Box("accountUrl").Text = site.Text;
            Box("accountEmail").Text = Box("login").Text.Length > 0 ? Box("login").Text : alias.Text;
        }
    }
    void UseAlias() {
        Box("login").Text = Email(alias.Text);
        SelectPage(0);
    }
    void MakePlus() {
        string source = target.Text.Trim().Length == 0 ? alias.Text : target.Text;
        if (!source.Trim().EndsWith("@gmail.com", StringComparison.OrdinalIgnoreCase)) {
            status.Text = "请先在最终收件邮箱中填写个人 Gmail 地址。";
            target.Focus();
            return;
        }
        string local = Email(source).Split('@')[0].Split('+')[0];
        if (!System.Text.RegularExpressions.Regex.IsMatch(local, @"^[a-z0-9]+(\.[a-z0-9]+)*$"))
            throw new FormatException();
        target.Text = local + "@gmail.com";
        string label = Guid.NewGuid().ToString("N").Substring(0,8);
        alias.Text = local + "+" + label + "@gmail.com";
        alias.Focus();
        alias.Select(local.Length + 1,label.Length);
        status.Text = "可编辑选中的标签。核对后点「保存地址」，来信仍进入原 Gmail。";
    }
    void AddressMenu() {
        var button = Find<Button>("book");
        var menu = new ContextMenu { PlacementTarget = button, Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom };
        var plus = new MenuItem { Header = "生成加号邮箱…" };
        plus.Click += delegate { TryAction(() => {
            SelectPage(1);
            target.Text = Box("login").Text;
            if (target.Text.Length > 0) MakePlus();
            else { status.Text = "填写最终收件邮箱，再点「生成加号邮箱」。"; target.Focus(); }
        }); };
        menu.Items.Add(plus);
        menu.Items.Add(new Separator());
        foreach (string row in data.Addresses) {
            string address = row.Split(new string[]{"  →  "}, StringSplitOptions.None)[0];
            var item = new MenuItem { Header = new TextBlock { Text = address } };
            item.Click += delegate { Box("login").Text = address; };
            menu.Items.Add(item);
        }
        var edit = new MenuItem { Header = "管理邮箱与别名…" };
        edit.Click += delegate { SelectPage(1); };
        menu.Items.Add(edit);
        menu.IsOpen = true;
    }
    void Delete(ListBox list, Func<Records,List<string>> get) {
        string value = list.SelectedItem as string;
        if (value == null) { status.Text = "请先选择记录"; return; }
        if (Confirm("删除这条记录？\n" + value)) Save(r => get(r).Remove(value));
    }
    void RefreshLists() {
        Appearance();
        addresses.ItemsSource = data.Addresses;
        accounts.ItemsSource = data.Accounts;
        ShowPart("addressEmpty", data.Addresses.Count == 0);
        ShowPart("accountEmpty", data.Accounts.Count == 0);
        Find<TextBlock>("count1").Text = data.Addresses.Count == 0 ? "" : data.Addresses.Count.ToString();
        Find<TextBlock>("count3").Text = data.Accounts.Count == 0 ? "" : data.Accounts.Count.ToString();
        RefreshTiles();
    }

    static readonly string[][] Presets = {
        new[]{"signup.aws.amazon.com","AWS Quick","AQ","#C75705"}, new[]{"github.com","GitHub","GH","#2E384F"},
        new[]{"app.notion.com","Notion","N","#594A8C"}, new[]{"www.canva.com","Canva","CA","#05757A"},
        new[]{"www.dropbox.com","Dropbox","DB","#1A57D9"}, new[]{"gitlab.com","GitLab","GL","#C2333B"}
    };
    bool IsPreset(string url) { return Presets.Any(p => Origin(p[0]) == url); }
    List<string> AllSites() {
        return data.Sites.Concat(Presets.Select(p => Origin(p[0])).Except(data.Hidden)).Distinct().ToList();
    }
    void ResizeGrid() {
        var panel = Find<System.Windows.Controls.Primitives.UniformGrid>("tiles");
        panel.Columns = Math.Max(1, (int)(panel.ActualWidth / (data.Large ? 254 : 236)));
    }
    void UpdateSelection() {
        string picked = "";
        try { picked = Origin(site.Text); } catch (FormatException) {}
        foreach (Border card in Find<Panel>("tiles").Children) {
            bool selected = picked == (string)card.Tag;
            card.SetResourceReference(Border.BorderBrushProperty, selected ? "Accent" : "Edge");
            card.SetResourceReference(Border.BackgroundProperty, selected ? "Tint" : "Surface");
        }
        Find<Button>("favorite").Foreground = (Brush)Resources[AllSites().Contains(picked) ? "Accent" : "Sub"];
        ((TextBlock)Find<Button>("favorite").Content).Text = AllSites().Contains(picked) ? "\uE735" : "\uE734";
    }
    void RefreshTiles() {
        var panel = Find<Panel>("tiles");
        panel.Children.Clear();
        string filter = Box("search").Text.Trim();
        foreach (string value in AllSites()) {
            string domain = new Uri(value).Authority;
            var p = Presets.FirstOrDefault(x => x[0] == domain);
            string name = p == null ? domain.Split('.')[0] : p[1];
            if ((name + " " + domain).IndexOf(filter, StringComparison.OrdinalIgnoreCase) < 0) continue;
            var card = new Border { Tag = value, Style = (Style)desk.FindResource("Card"), CornerRadius = new CornerRadius(16),
                Margin = new Thickness(5,6,5,6), Padding = new Thickness(0), Height = 87 };
            var row = new DockPanel();
            var more = new Button { Content = "•••", Style = (Style)desk.FindResource("Link"), ToolTip = "更多操作",
                Padding = new Thickness(4), Margin = new Thickness(0,0,7,0), VerticalAlignment = VerticalAlignment.Center };
            more.SetResourceReference(ForegroundProperty,"Sub");
            DockPanel.SetDock(more, Dock.Right);
            row.Children.Add(more);
            var title = new DockPanel();
            var chip = new Border { Width = 42, Height = 42, Background = Paint(p == null ? "#1876D7" : p[3]),
                CornerRadius = new CornerRadius(13), Margin = new Thickness(0,0,12,0) };
            chip.Child = new TextBlock { Text = p == null ? name.Substring(0,Math.Min(2, name.Length)).ToUpperInvariant() : p[2],
                FontSize = 16, FontWeight = FontWeights.Bold, Foreground = Brushes.White, HorizontalAlignment = HorizontalAlignment.Center };
            title.Children.Add(chip);
            var stack = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            stack.Children.Add(new TextBlock { Text = name, FontWeight = FontWeights.SemiBold, FontSize = FontSize + 1, TextTrimming = TextTrimming.CharacterEllipsis });
            var sub = new TextBlock { Text = domain, FontSize = FontSize - 2, Margin = new Thickness(0,4,0,0), TextTrimming = TextTrimming.CharacterEllipsis };
            sub.SetResourceReference(TextBlock.ForegroundProperty, "Sub");
            stack.Children.Add(sub);
            title.Children.Add(stack);
            var choose = new Button { Content = title, Background = Brushes.Transparent, BorderBrush = Brushes.Transparent,
                Padding = new Thickness(13,0,1,0), HorizontalContentAlignment = HorizontalAlignment.Stretch, ToolTip = "选择 " + domain };
            System.Windows.Automation.AutomationProperties.SetName(choose, name);
            choose.Click += delegate { site.Text = value; Box("login").Focus(); };
            more.Click += delegate {
                var menu = new ContextMenu { PlacementTarget = more };
                var remove = new MenuItem { Header = "移除收藏" };
                remove.Click += delegate { TryAction(() => {
                    if (Confirm("移除 " + domain + "？账号记录将保留。"))
                        Save(r => { r.Sites.Remove(value); if (IsPreset(value)) r.Hidden.Add(value); });
                }); };
                menu.Items.Add(remove);
                menu.IsOpen = true;
            };
            row.Children.Add(choose);
            card.Child = row;
            panel.Children.Add(card);
        }
        ShowPart("noHits", panel.Children.Count == 0);
        Find<TextBlock>("emptyLabel").Text = filter.Length == 0 ? "还没有常用网站" : "没有匹配的网站";
        Find<TextBlock>("emptyHint").Text = filter.Length == 0 ? "收藏常用域名，之后可以直接选用。" : "试试网站简称或域名的一部分。";
        Find<Button>("recoverSites").Content = filter.Length == 0 ? "添加网站" : "清空搜索";
        ResizeGrid();
        UpdateSelection();
    }

    void PromptGmail() { Prompt(true); }
    void Prompt(bool gmail) {
        var win = new Window { Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner, Width = 490,
            Title = gmail ? "连接个人 Gmail" : "添加网站", SizeToContent = SizeToContent.Height, Icon = Icon,
            FontFamily = FontFamily, FontSize = FontSize, Background = Background, Foreground = Foreground,
            ResizeMode = ResizeMode.NoResize, ShowInTaskbar = false };
        win.Resources.MergedDictionaries.Add(Resources);
        win.Resources.MergedDictionaries.Add(desk.Resources);
        var stack = new StackPanel { Margin = new Thickness(26) };
        win.Content = stack;
        stack.Children.Add(new TextBlock { Text = win.Title, Style = (Style)desk.FindResource("Head") });
        stack.Children.Add(new TextBlock { Text = gmail ? "个人 Gmail 地址" : "网站域名或 HTTPS 地址", Margin = new Thickness(0,18,0,7) });
        var entry = new TextBox { Name = "gmailAddress", Tag = gmail ? "name@gmail.com" : "example.com", Text = gmail ? "" : site.Text };
        var field = (Style)desk.FindResource("Field");
        stack.Children.Add(new Border { Style = field, Child = entry });
        var secret = new PasswordBox { Name = "appPassword", MaxLength = 24, Foreground = Foreground, CaretBrush = Foreground,
            VerticalContentAlignment = VerticalAlignment.Center, Background = Brushes.Transparent, BorderThickness = new Thickness(0) };
        if (gmail) {
            stack.Children.Add(new TextBlock { Text = "Google 应用专用密码（16 位，勿填主密码）", Margin = new Thickness(0,16,0,7) });
            stack.Children.Add(new Border { Style = field, Child = secret });
        }
        stack.Children.Add(new TextBlock { Style = (Style)desk.FindResource("Muted"), Margin = new Thickness(0,15,0,20),
            Text = gmail ? "开启两步验证后，在 Google 账号中生成应用专用密码。仅连接 imap.gmail.com:993，读取最近 25 封的摘要和结构。程序只读，密码本身权限更广。本次使用后不保存。"
            : "仅收藏网站根地址。请勿输入凭据、查询参数或验证链接。" });
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        var ok = new Button { Content = gmail ? "同意并连接" : "收藏站点", Style = (Style)desk.FindResource("Main") };
        ok.Click += delegate { win.DialogResult = true; };
        buttons.Children.Add(new Button { Content = "取消", IsCancel = true, Margin = new Thickness(0,0,10,0) });
        buttons.Children.Add(ok);
        stack.Children.Add(buttons);
        win.Loaded += delegate { entry.Focus(); };
        try {
            if (win.ShowDialog() != true) return;
            if (gmail) BeginGmail(entry.Text, secret.Password);
            else { site.Text = Origin(entry.Text); Box("search").Clear(); AddSite(); }
        } finally { secret.Clear(); }
    }
}
