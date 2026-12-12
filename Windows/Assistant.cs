using System;
using System.Collections.Generic;
using System.Drawing;
using System.Diagnostics;
using System.IO;
using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;
using System.Windows.Forms;
using System.Web.Script.Serialization;
using System.Reflection;

[assembly: AssemblyTitle("注册助手 · Windows")]
[assembly: AssemblyVersion("8.2.1.0")]

public class Records {
    public List<string> Sites = new List<string>();
    public List<string> Addresses = new List<string>();
    public List<string> Accounts = new List<string>();
    public bool Large;
}

public class Assistant : Form {
    readonly string path;
    Records data;
    readonly TabControl tabs = new TabControl { Dock = DockStyle.Fill };
    readonly Label status = new Label { Dock = DockStyle.Bottom, Height = 44,
        TextAlign = ContentAlignment.MiddleLeft, ForeColor = Color.Teal };
    readonly TextBox site = Input("site"), alias = Input("alias"), target = Input("target"),
        query = Input("query"), preview = Input("preview");
    readonly ListBox sites = List("sites"), addresses = List("addresses"), accounts = List("accounts");
    readonly CheckBox large = new CheckBox { Text = "放大文字", AutoSize = true };
    readonly JavaScriptSerializer json = new JavaScriptSerializer();
    const string Sample = "To: learner@example.invalid\r\nSubject: 练习回执\r\n\r\n这是本地合成邮件。请回到练习页自行确认。";

    [STAThread]
    public static void Main() {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        bool first;
        using (var gate = new System.Threading.Mutex(true, @"Local\SignUpAssistant.Win.821", out first)) {
            if (!first) { MessageBox.Show("请切换到已打开的注册助手窗口。"); return; }
            try {
                Application.Run(new Assistant(Path.Combine(Environment.GetFolderPath(
                    Environment.SpecialFolder.LocalApplicationData), "SignUpAssistant", "records-v1.bin")));
            } catch { MessageBox.Show("启动失败。请核对 Windows 用户、数据文件与访问权限。原文件未自动重置。"); }
        }
    }

    public Assistant(string file) {
        path = file;
        data = File.Exists(path) ? Read(path) : new Records();
        Text = "注册助手  ·  Windows 8.2.1";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(800, 620);
        MinimumSize = new Size(510, 440);
        Padding = new Padding(16);
        BackColor = Color.White;
        Controls.Add(tabs);
        Controls.Add(status);
        var p = Page("网站");
        Note(p, "手动注册", "输入域名或 HTTPS 入口。将核对主机与端口，网址只保留站点根目录。");
        p.Controls.Add(site);
        Row(p, Button("核对并打开…", Open), Button("收藏站点", AddSite), Remove(sites, r => r.Sites));
        p.Controls.Add(sites);
        sites.SelectedIndexChanged += delegate { if (sites.SelectedItem != null) site.Text = sites.Text; };
        Row(p, Button("离线练习…", Demo));

        p = Page("地址");
        Note(p, "我的收件路径", "给网站的地址（别名）");
        p.Controls.Add(alias);
        Hint(p, "最终收件地址。这里只做记录，转发需自行开通。");
        p.Controls.Add(target);
        Row(p, Button("保存地址", AddAddress), Remove(addresses, r => r.Addresses));
        p.Controls.Add(addresses);
        addresses.SelectedIndexChanged += delegate {
            if (addresses.SelectedIndex < 0) return;
            var parts = addresses.Text.Split(new string[]{"  →  "}, StringSplitOptions.None);
            alias.Text = parts[0]; target.Text = parts[1];
        };

        p = Page("收信");
        Note(p, "本地预览", "仅打开你选择的一封 UTF-8 纯文本邮件。不会连接邮箱。切换标签即清空。");
        Hint(p, "可选筛选条件 · 首行 To: 后的单个邮箱地址");
        p.Controls.Add(query);
        Row(p, Button("选择文本…", Choose), Button("合成示例", () => ShowMail(Sample)), Button("清空", Clear));
        query.TextChanged += delegate { preview.Clear(); };
        preview.Multiline = true;
        preview.ReadOnly = true;
        preview.MaxLength = 65536;
        preview.ScrollBars = ScrollBars.Vertical;
        preview.Height = 210;
        p.Controls.Add(preview);
        tabs.SelectedIndexChanged += delegate { Clear(); };

        p = Page("账号");
        Note(p, "已确认的账号", "在「网站」核对站点，在「地址」填写别名。手动完成注册后可在此记录站点和邮箱。");
        Hint(p, "不保存密码、验证码、邮件或登录状态。");
        Row(p, Button("确认并记录…", Account), Remove(accounts, r => r.Accounts));
        p.Controls.Add(accounts);

        p = Page("设置");
        Note(p, "通用与隐私", "默认离线，无邮箱授权。系统浏览器使用自己的 Cookie、历史与登录状态。");
        Hint(p, "本地记录由当前 Windows 用户加密保存。同一用户下的程序可能读取。");
        Hint(p, "输入框仅在本次使用时保留。请勿输入口令或带有密钥的链接。");
        large.Checked = data.Large;
        p.Controls.Add(large);
        Row(p, Button("应用设置", () => Save(r => r.Large = large.Checked)),
            Button("重置字号", () => { large.Checked = false; Save(r => r.Large = false); }));
        Hint(p, "注册助手 8.2.1  ·  02A 云瓷  ·  未签名便携版");
        RefreshLists();
        status.Text = "离线  ·  未连接邮箱";
    }

    static TextBox Input(string name) {
        return new TextBox { Name = name, Width = 415, MaxLength = 512 };
    }
    static ListBox List(string name) {
        return new ListBox { Name = name, Width = 415, Height = 165, HorizontalScrollbar = true };
    }
    FlowLayoutPanel Page(string name) {
        var page = new TabPage(name) { BackColor = Color.White };
        var panel = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoScroll = true,
            FlowDirection = FlowDirection.TopDown, WrapContents = false, Padding = new Padding(12) };
        page.Controls.Add(panel);
        panel.Resize += delegate {
            foreach (Control c in panel.Controls) {
                int w = Math.Max(350, panel.ClientSize.Width - 60);
                if (c is Label) c.MaximumSize = new Size(w, 0);
                else if (!(c is CheckBox)) c.Width = w;
            }
        };
        tabs.TabPages.Add(page);
        return panel;
    }
    static void Hint(Control p, string s) {
        p.Controls.Add(new Label { AutoSize = true, Text = s, Margin = new Padding(3, 9, 3, 7) });
    }
    static void Note(Control p, string title, string hint) {
        p.Controls.Add(new Label { Text = title, AutoSize = true, ForeColor = Color.Teal,
            Font = new Font("Microsoft YaHei UI", 17, FontStyle.Bold) });
        Hint(p, hint);
    }
    static void Row(Control p, params Button[] buttons) {
        var row = new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink };
        row.Controls.AddRange(buttons);
        p.Controls.Add(row);
    }
    Button Button(string text, Action action) {
        var b = new Button { Text = text, AutoSize = true, Padding = new Padding(6,4,6,4),
            FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(231,245,244), ForeColor = Color.FromArgb(14,73,76) };
        b.Click += delegate {
            try { action(); }
            catch (FormatException) { status.Text = "请检查域名、地址或文本编码。网址不能包含凭据、参数或片段。"; }
            catch { status.Text = "操作失败。请检查文件、访问权限或默认浏览器设置。"; }
        };
        return b;
    }

    Records Read(string file) {
        var bytes = ProtectedData.Unprotect(File.ReadAllBytes(file), null, DataProtectionScope.CurrentUser);
        return json.Deserialize<Records>(Encoding.UTF8.GetString(bytes));
    }
    void Save(Action<Records> change) {
        var next = json.Deserialize<Records>(json.Serialize(data));
        change(next);
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        string temp = path + Guid.NewGuid().ToString("N");
        try {
            File.WriteAllBytes(temp, ProtectedData.Protect(Encoding.UTF8.GetBytes(json.Serialize(next)),
                null, DataProtectionScope.CurrentUser));
            Read(temp);
            if (File.Exists(path)) File.Replace(temp, path, null);
            else File.Move(temp, path);
        } finally { if (File.Exists(temp)) File.Delete(temp); }
        data = next;
        RefreshLists();
        status.Text = "已加密保存到本机";
    }
    void RefreshLists() {
        if (Font.Size != (data.Large ? 13 : 11)) Font = new Font("Microsoft YaHei UI", data.Large ? 13 : 11);
        sites.Items.Clear(); sites.Items.AddRange(data.Sites.ToArray());
        addresses.Items.Clear(); addresses.Items.AddRange(data.Addresses.ToArray());
        accounts.Items.Clear(); accounts.Items.AddRange(data.Accounts.ToArray());
        sites.SelectedIndex = addresses.SelectedIndex = accounts.SelectedIndex = -1;
    }
    Button Remove(ListBox list, Func<Records,List<string>> get) {
        return Button("删除所选", () => {
            string value = list.SelectedItem as string;
            if (value == null) { status.Text = "请先选择记录"; return; }
            if (Confirm("删除这条记录？\n" + value)) Save(r => get(r).Remove(value));
        });
    }
    protected virtual bool Confirm(string msg) {
        return MessageBox.Show(this, msg, "请核对", MessageBoxButtons.YesNo,
            MessageBoxIcon.Question, MessageBoxDefaultButton.Button2) == DialogResult.Yes;
    }
    public static string Origin(string s) {
        s = s.Trim();
        if (!s.Contains("://")) s = "https://" + s;
        Uri u;
        if (s.IndexOfAny(new char[]{'@','\\','?','#','\r','\n'}) >= 0 ||
            !Uri.TryCreate(s, UriKind.Absolute, out u) || u.Scheme != "https" ||
            u.HostNameType != UriHostNameType.Dns || u.UserInfo.Length != 0 ||
            !u.Host.Contains(".") || u.Port < 1) throw new FormatException();
        return new UriBuilder("https", u.IdnHost, u.Port).Uri.AbsoluteUri;
    }
    static string Email(string s) {
        s = s.Trim();
        if (s.Length > 254 || s.Length == 0 || s.IndexOfAny(new char[]{'\r','\n',' '}) >= 0 ||
            new MailAddress(s).Address != s) throw new FormatException();
        return s.ToLowerInvariant();
    }
    void Open() {
        string origin = Origin(site.Text);
        if (Confirm("在系统浏览器手动访问？\n" + origin + "\n请自行核对网页、填写、验证及提交。"))
            Process.Start(new ProcessStartInfo(origin) { UseShellExecute = true });
    }
    void Demo() {
        if (Confirm("用系统浏览器打开随包练习页？请只填虚构资料。"))
            Process.Start(new ProcessStartInfo(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,
                "practice.html")) { UseShellExecute = true });
    }
    void AddSite() {
        string value = Origin(site.Text);
        if (data.Sites.Contains(value)) { status.Text = "站点已存在"; return; }
        Save(r => r.Sites.Add(value));
        site.Text = value;
    }
    void AddAddress() {
        string key = Email(alias.Text) + "  →  ";
        string value = key + Email(target.Text);
        if (data.Addresses.Exists(v => v.StartsWith(key, StringComparison.Ordinal))) {
            status.Text = "该别名已有记录。修改前请先删除原记录。"; return;
        }
        Save(r => r.Addresses.Add(value));
    }
    void Account() {
        string value = Origin(site.Text) + "  ·  " + Email(alias.Text);
        if (data.Accounts.Contains(value)) { status.Text = "账号已存在"; return; }
        if (Confirm("确认已手动注册成功并保存？\n" + value)) Save(r => r.Accounts.Add(value));
    }
    void Clear() {
        query.Clear();
        preview.Clear();
        status.Text = "离线  ·  未连接邮箱";
    }
    void Choose() {
        preview.Clear();
        using (var dlg = new OpenFileDialog { Filter = "UTF-8 文本|*.txt", RestoreDirectory = true }) {
            if (dlg.ShowDialog(this) != DialogResult.OK) return;
            ReadMail(dlg.FileName);
        }
    }
    public void ReadMail(string file) {
            preview.Clear();
            if (file.StartsWith(@"\\") || new DriveInfo(Path.GetPathRoot(file)).DriveType == DriveType.Network ||
                !file.EndsWith(".txt", StringComparison.OrdinalIgnoreCase)) throw new FormatException();
            using (var f = File.OpenRead(file)) {
                if (f.Length > 65536) { status.Text = "请选择 64 KiB 以内的文本"; return; }
                using (var reader = new StreamReader(f, new UTF8Encoding(false,true), false))
                    ShowMail(reader.ReadToEnd().TrimStart('\uFEFF'));
            }
    }
    void ShowMail(string text) {
        preview.Clear();
        if (query.Text.Trim().Length != 0) {
            string first = text.Split('\n')[0].Trim();
            if (!first.StartsWith("To:", StringComparison.OrdinalIgnoreCase) ||
                Email(first.Substring(3)) != Email(query.Text)) {
                status.Text = "首行收件人不匹配。请核对或清空筛选。"; return;
            }
        }
        preview.Text = text;
        status.Text = text.Length == 0 ? "空文本，请重新选择" : "仅本次预览  ·  不写入记录";
    }
}
