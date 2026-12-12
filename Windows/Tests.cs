using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Windows.Forms;
using System.Diagnostics;

class TestForm : Assistant {
    public bool Accept;
    public FixtureReader Mock;
    bool deny, empty;
    protected override GmailReader CreateReader() {
        Mock = new FixtureReader();
        Mock.Fixture.Denied = deny;
        Mock.Fixture.Empty = empty;
        return Mock;
    }
    public void InvalidLogin() { BeginGmail("fixture-no-mailbox@gmail.com", "bad"); }
    public void FakeLogin(bool refuse, bool blank) {
        deny = refuse; empty = blank;
        BeginGmail("fixture-no-mailbox@gmail.com", new string('a', 16));
    }
    public TestForm(string path) : base(path) {}
    protected override bool Confirm(string msg) { return Accept; }
}

partial class Tests {
    static TestForm form;
    static TabControl tabs;
    static Control Field(string name) { return form.Controls.Find(name, true)[0]; }
    static int Count(string name) { return ((ListBox)Field(name)).Items.Count; }
    static void Page(int i) {
        tabs = form.Controls.OfType<TabControl>().Single();
        tabs.SelectedIndex = i;
        Application.DoEvents();
    }
    static void Click(string name) {
        tabs.SelectedTab.Controls[0].Controls.OfType<FlowLayoutPanel>()
            .SelectMany(p => p.Controls.OfType<Button>()).Single(b => b.Text == name).PerformClick();
        Application.DoEvents();
    }
    static void Check(bool ok, string label) {
        Console.WriteLine((ok ? "PASS " : "FAIL ") + label);
        if (!ok) throw new Exception(label);
    }
    [STAThread]
    static int Main(string[] args) {
        try {
            using (var p = Process.Start(args[0])) {
                try {
                    p.WaitForInputIdle(8000);
                    System.Threading.Thread.Sleep(850);
                    p.Refresh();
                    Check(p.Responding && p.MainWindowTitle.Contains("Windows 8.2.2"), "EXE startup");
                } finally { if (!p.HasExited) p.CloseMainWindow(); }
                Check(p.WaitForExit(5000) && p.ExitCode == 0, "EXE exit");
            }
            Run();
            return 0;
        } catch (Exception e) { Console.Error.WriteLine(e); return 1; }
        finally { if (form != null) form.Dispose(); }
    }
    static void Run() {
        Check(Assistant.Origin("Example.invalid:8443/a") == "https://example.invalid:8443/", "origin");
        foreach (var url in new[]{"http://example.invalid","file:///C:/a","https://abc@example.invalid","https://example.invalid/?q=x"}) {
            bool denied = false;
            try { Assistant.Origin(url); } catch (FormatException) { denied = true; }
            Check(denied, "unsafe URL rejected");
        }
        var root = AppDomain.CurrentDomain.BaseDirectory;
        string file = Path.Combine(root, "synthetic.bin"), mail = Path.Combine(root, "mail.txt");
        form = new TestForm(file);
        form.Show();
        Page(0);
        Check(!File.Exists(file), "fresh start");
        Field("site").Text = "example.invalid";
        Click("收藏站点");
        Click("收藏站点");
        Check(Count("sites") == 1, "save and deduplicate");
        Page(1);
        Field("alias").Text = "learner@example.invalid";
        Field("target").Text = "target@example.invalid";
        Click("保存地址");
        Check(Count("addresses") == 1, "alias");
        Page(2);
        MailTests();
        Field("query").Text = "other@example.invalid";
        Click("合成示例");
        Check(Field("preview").Text.Length == 0, "unrelated recipient");
        Field("query").Text = "LEARNER@example.invalid";
        Click("合成示例");
        Check(Field("preview").Text.Contains("练习回执"), "matched synthetic mail");
        Click("清空");
        string body = new string('a',65535) + "Z";
        File.WriteAllText(mail,body);
        form.ReadMail(mail);
        Check(Field("preview").Text == body,"64 KiB complete");
        File.AppendAllText(mail,"x");
        form.ReadMail(mail);
        Check(Field("preview").Text.Length == 0,"oversize rejected");
        Click("合成示例");
        Page(3);
        Click("确认并记录…");
        Check(Count("accounts")==0,"account cancellation");
        form.Accept = true;
        Click("确认并记录…");
        Click("确认并记录…");
        Check(Count("accounts")==1,"account confirmation and deduplication");
        ((ListBox)Field("accounts")).SelectedIndex = 0;
        form.Accept = false;
        Click("删除所选");
        Check(Count("accounts")==1,"delete cancelled");
        form.Accept = true;
        Click("删除所选");
        Check(Count("accounts")==0,"delete confirmed");
        Page(4);
        Check(Field("preview").Text.Length == 0, "preview cleared");
        tabs.SelectedTab.Controls[0].Controls.OfType<CheckBox>().Single().Checked = true;
        Click("应用设置");
        form.Close();
        Check(!Encoding.UTF8.GetString(File.ReadAllBytes(file)).Contains("example.invalid"), "encrypted file");
        form = new TestForm(file);
        form.Show();
        Page(4);
        Check(form.Font.Size == 13, "restore settings");
        Click("重置字号");
        Check(form.Font.Size == 11 && Count("sites")==1 && Count("addresses")==1, "reset retains data");
        form.Close();
        File.WriteAllText(file,"invalid");
        bool rejected = false;
        try { form = new TestForm(file); } catch (System.Security.Cryptography.CryptographicException) { rejected = true; }
        Check(rejected && File.ReadAllText(file) == "invalid", "corrupt data retained");
    }
}
