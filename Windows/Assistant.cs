using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
using System.Diagnostics;
using System.IO;
using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;

using System.Web.Script.Serialization;
using System.Reflection;

[assembly: AssemblyTitle("注册助手 · Windows")]
[assembly: AssemblyVersion("8.4.0.0")]

public class Records {
    public List<string> Sites = new List<string>();
    public List<string> Addresses = new List<string>();
    public List<string> Accounts = new List<string>();
    public bool Large, Dark;
    public List<string> Hidden = new List<string>();
}

public partial class Assistant : Window {
    internal static readonly string ReleaseVersion = typeof(Assistant).Assembly.GetName().Version.ToString(2);
    readonly string path;
    Records data;
    readonly JavaScriptSerializer json = new JavaScriptSerializer();
    const string Sample = "To: learner@example.invalid\r\nSubject: 练习回执\r\n\r\n这是本地合成邮件。请回到练习页自行确认。";

    [STAThread]
    public static void Main(string[] args) {
        bool test = args.Length == 1 && args[0] == "--preview-only";
        bool first;
        using (var gate = new System.Threading.Mutex(true, test ? null : @"Local\SignUpAssistant.Win.821", out first)) {
            if (!first) { MessageBox.Show("请先退出已打开的注册助手，再打开新版。"); return; }
            try {
                var app = new Application();
                var main = new Assistant(test ? null : Path.Combine(Environment.GetFolderPath(
                    Environment.SpecialFolder.LocalApplicationData), "SignUpAssistant", "records-v1.bin"));
                app.Run(main);
            } catch { MessageBox.Show("启动失败。请退出旧版并完整解压 ZIP，使用原 Windows 用户重试。若数据文件无法读取，请保留原文件，不要覆盖。"); }
        }
    }

    public Assistant(string file) {
        path = file;
        data = File.Exists(path) ? Read(path) : new Records();
        LayoutDesk();
    }

    protected virtual bool Confirm(string msg) {
        return MessageBox.Show(this, msg, "请核对", MessageBoxButton.YesNo,
            MessageBoxImage.Question, MessageBoxResult.No) == MessageBoxResult.Yes;
    }

    Records Read(string file) {
        var bytes = ProtectedData.Unprotect(File.ReadAllBytes(file), null, DataProtectionScope.CurrentUser);
        return json.Deserialize<Records>(Encoding.UTF8.GetString(bytes));
    }
    void Save(Action<Records> change) {
        if (path == null) { status.Text = "预览模式不会保存记录"; return; }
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
        Box("accountUrl").Text = origin;
        Box("accountEmail").Text = Box("login").Text;
        if (Confirm("在系统浏览器手动访问？\n" + origin + "\n请自行核对网页、填写、验证及提交。"))
            Process.Start(new ProcessStartInfo(origin) { UseShellExecute = true });
    }
    void Demo() {
        if (!File.Exists(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "practice.html"))) {
            status.Text = "未找到练习页。请将整个 ZIP 解压到新目录，再打开程序。";
            return;
        }
        if (Confirm("用系统浏览器打开随包练习页？请只填虚构资料。"))
            Process.Start(new ProcessStartInfo(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,
                "practice.html")) { UseShellExecute = true });
    }
    void AddSite() {
        string value = Origin(site.Text);
        if (AllSites().Contains(value)) { status.Text = "站点已存在"; return; }
        Save(r => { r.Hidden.Remove(value); if (!IsPreset(value)) r.Sites.Add(value); });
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
        string value = Origin(Box("accountUrl").Text) + "  ·  " + Email(Box("accountEmail").Text);
        if (data.Accounts.Contains(value)) { status.Text = "账号已存在"; return; }
        if (Confirm("确认已手动注册成功并保存？\n" + value)) Save(r => r.Accounts.Add(value));
    }
    void Clear() {
        EndSession();
        query.Clear();
        preview.Clear();
        status.Text = "离线  ·  未连接邮箱";
    }
    void Choose() {
        preview.Clear();
        var dlg = new OpenFileDialog { Filter = "UTF-8 文本|*.txt" };
        if (dlg.ShowDialog(this) == true) ReadMail(dlg.FileName);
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
