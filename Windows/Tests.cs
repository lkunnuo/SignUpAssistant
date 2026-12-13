using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Diagnostics;

class TestForm : Assistant {
    public bool Accept, PracticeAsked;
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
    protected override bool Confirm(string msg) { PracticeAsked = msg.Contains("练习页"); return Accept; }
}

partial class Tests {
    static TestForm form;
    static T Element<T>(string name) where T : FrameworkElement {
        return (T)((Grid)form.Content).FindName(name);
    }
    static TextBox Field(string name) { return Element<TextBox>(name); }
    static int Count(string name) { return Element<ListBox>(name).Items.Count; }
    static void Pump() {
        Dispatcher.CurrentDispatcher.Invoke(DispatcherPriority.ApplicationIdle, new Action(() => {}));
    }
    static void Page(int i) { Click("nav" + i); }
    static void Click(string name) {
        var b = Element<Button>(name);
        if (!b.IsEnabled || !b.IsVisible) throw new Exception("Disabled or hidden button " + name);
        b.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        Pump();
    }
    static void Snapshot(string name) {
        string directory = Environment.GetEnvironmentVariable("SIGNUP_TEST_IMAGES");
        if (String.IsNullOrEmpty(directory)) return;
        var view = (Grid)form.Content;
        view.UpdateLayout();
        var image = new RenderTargetBitmap((int)view.ActualWidth,(int)view.ActualHeight,96,96,PixelFormats.Pbgra32);
        image.Render(view);
        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(image));
        using (var output = File.Create(Path.Combine(directory,name + ".png"))) encoder.Save(output);
    }
    static void Check(bool ok, string label) {
        Console.WriteLine((ok ? "PASS " : "FAIL ") + label);
        if (!ok) throw new Exception(label);
    }
    [STAThread]
    static int Main(string[] args) {
        try {
            using (var p = Process.Start(args[0],"--preview-only")) {
                try {
                    p.WaitForInputIdle(8000);
                    System.Threading.Thread.Sleep(1500);
                    p.Refresh();
                    Check(p.Responding && p.MainWindowTitle.Contains("Windows 8.4"), "EXE startup");
                } finally { if (!p.HasExited) p.CloseMainWindow(); }
                Check(p.WaitForExit(5000) && p.ExitCode == 0, "EXE exit");
            }
            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            app.DispatcherUnhandledException += (sender,e) => { Console.WriteLine("UI error " + e.Exception.GetType().FullName + " " + e.Exception.Message); Environment.Exit(1); };
            System.Threading.SynchronizationContext.SetSynchronizationContext(new DispatcherSynchronizationContext());
            Run();
            return 0;
        } catch (Exception e) { Console.WriteLine("FAIL " + e.GetType().FullName + " " + e.Message); return 1; }
        finally { if (form != null) form.Close(); }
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
        Snapshot("home");
        Check(Element<Panel>("tiles").Children.Count == 6, "six preset tiles");
        Field("search").Text = "absent.invalid";
        Check(Element<StackPanel>("noHits").IsVisible, "empty search state");
        Click("recoverSites");
        Check(Field("search").Text == "" && Element<Panel>("tiles").Children.Count == 6, "restore search");
        Field("search").Text = "github";
        Check(Element<Panel>("tiles").Children.Count == 1, "filter preset");
        var tile = (Border)Element<Panel>("tiles").Children[0];
        var choose = ((DockPanel)tile.Child).Children.OfType<Button>().Last();
        choose.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        Check(Field("site").Text == "https://github.com/", "select card without opening browser");
        Field("search").Clear();
        Page(6);
        Check(Element<ScrollViewer>("page6").IsVisible, "about");
        Check(Element<TextBlock>("aboutVersion").Text.Contains("8.4") && Element<TextBlock>("railVersion").Text=="8.4", "assembly version in about and sidebar");
        Snapshot("about");
        for(int i=0;i<3;i++) {
            Click("section"+i);
            Snapshot("section"+i);
            for(int j=0;j<3;j++) {
                var btn=Element<StackPanel>("lessonRows").Children.OfType<Button>().ElementAt(j);
                var title=System.Windows.Automation.AutomationProperties.GetName(btn);
                btn.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
                Pump();
                Check(Element<Border>("lesson").IsVisible && Element<TextBlock>("lessonTitle").Text==title &&
                    Element<StackPanel>("lessonSteps").Children.Count==3, "open lesson "+i+"."+j);
                if(i==1 && j==1) Snapshot("lesson");
                Click("lessonBack");
                Check(Element<ScrollViewer>("page6").IsVisible && (string)Element<Button>("section"+i).Tag=="active", "return to section "+i+"."+j);
            }
        }
        Click("section0");
        Element<StackPanel>("lessonRows").Children.OfType<Button>().ElementAt(1).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        Pump();
        Click("lessonAction");
        Check(Element<DockPanel>("page2").IsVisible, "guide goes to inbox");
        Page(6);
        Click("aboutPractice");
        Check(form.PracticeAsked, "offline practice confirmation and cancellation");
        string practice = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "practice.html");
        File.Move(practice, practice+".bak");
        try {
            form.PracticeAsked=false;
            Click("aboutPractice");
            Check(!form.PracticeAsked && Element<TextBlock>("status").Text.Contains("未找到练习页"), "missing practice guidance");
        } finally { File.Move(practice+".bak",practice); }
        Click("aboutHelp");
        Check(Element<ScrollViewer>("page5").IsVisible && Element<StackPanel>("guideIndex").IsVisible, "guide");
        Click("guideAbout");
        Check(Element<ScrollViewer>("page6").IsVisible, "guide to about");
        Page(4);
        Click("settingsAbout");
        Check(Element<ScrollViewer>("page6").IsVisible, "settings to about");
        Page(0);
        Check(!File.Exists(file), "fresh start");
        Field("site").Text = "http://example.invalid";
        Click("favorite");
        Check(Element<TextBlock>("status").Text.Contains("HTTPS") && !File.Exists(file), "bad address advice");
        Field("site").Text = "example.invalid";
        Click("favorite");
        Click("favorite");
        Check(Element<Panel>("tiles").Children.Count == 7, "save and deduplicate");
        Page(1);
        Field("target").Text = "example.test" + "@gmail.com";
        Click("plus");
        Check(Field("alias").Text.StartsWith("example.test+") && Count("addresses")==0, "single unsaved Gmail alias preview");
        Field("alias").Text = "learner@example.invalid";
        Field("target").Text = "target@example.invalid";
        Click("saveAddress");
        Check(Count("addresses") == 1, "alias");
        Click("useAlias");
        Check(Field("login").Text == "learner@example.invalid", "choose address for registration");
        Page(2);
        Snapshot("inbox");
        MailTests();
        Field("query").Text = "other@example.invalid";
        Click("sampleMail");
        Check(Field("preview").Text.Length == 0, "unrelated recipient");
        Field("query").Text = "LEARNER@example.invalid";
        Click("sampleMail");
        Check(Field("preview").Text.Contains("练习回执"), "matched synthetic mail");
        Click("clear");
        string body = new string('a',65535) + "Z";
        File.WriteAllText(mail,body);
        form.ReadMail(mail);
        Check(Field("preview").Text == body,"64 KiB complete");
        File.AppendAllText(mail,"x");
        form.ReadMail(mail);
        Check(Field("preview").Text.Length == 0,"oversize rejected");
        Click("sampleMail");
        Page(3);
        Click("record");
        Check(Count("accounts")==0,"account cancellation");
        form.Accept = true;
        Click("record");
        Click("record");
        Check(Count("accounts")==1,"account confirmation and deduplication");
        Element<ListBox>("accounts").SelectedIndex = 0;
        form.Accept = false;
        Click("removeAccount");
        Check(Count("accounts")==1,"delete cancelled");
        form.Accept = true;
        Click("removeAccount");
        Check(Count("accounts")==0,"delete confirmed");
        Page(4);
        Check(Field("preview").Text.Length == 0, "preview cleared");
        Element<CheckBox>("large").IsChecked = true;
        Element<CheckBox>("dark").IsChecked = true;
        Click("apply");
        form.Close();
        Check(!Encoding.UTF8.GetString(File.ReadAllBytes(file)).Contains("example.invalid"), "encrypted file");
        form = new TestForm(file);
        form.Show();
        Page(4);
        Check(form.FontSize == 16 && Element<CheckBox>("dark").IsChecked == true, "restore settings");
        form.Width = 930; form.Height = 690;
        Page(6); Click("section1"); Snapshot("nightAbout");
        Page(0); Snapshot("dark");
        Page(1); Snapshot("address");
        Page(2); Snapshot("compact");
        Page(3); Snapshot("account");
        Page(4); Snapshot("settings");
        Click("reset");
        Check(form.FontSize == 14 && Element<Panel>("tiles").Children.Count==7 && Count("addresses")==1, "reset retains data");
        form.Close();
        var previous = Encoding.UTF8.GetBytes(@"{""Sites"":[""https://example.invalid/""],""Addresses"":[],""Accounts"":[],""Large"":false}");
        var protectedBytes = System.Security.Cryptography.ProtectedData.Protect(previous,null,System.Security.Cryptography.DataProtectionScope.CurrentUser);
        File.WriteAllBytes(file, protectedBytes);
        form = new TestForm(file);
        form.Show();
        Pump();
        Check(Element<Panel>("tiles").Children.Count == 7 && File.ReadAllBytes(file).SequenceEqual(protectedBytes), "8.2 records load without modification");
        form.Close();
        var old = Encoding.UTF8.GetBytes(@"{""Sites"":[""https://example.invalid/""],""Addresses"":[""learner@example.invalid  →  inbox@example.invalid""],""Accounts"":[""https://example.invalid/  ·  learner@example.invalid""],""Hidden"":[""https://github.com/""],""Dark"":true,""Large"":true}");
        var prior = System.Security.Cryptography.ProtectedData.Protect(old,null,System.Security.Cryptography.DataProtectionScope.CurrentUser);
        File.WriteAllBytes(file, prior);
        form = new TestForm(file);
        form.Show(); Pump();
        Check(File.ReadAllBytes(file).SequenceEqual(prior) && form.FontSize==16 && Element<CheckBox>("dark").IsChecked==true && Count("addresses")==1 && Count("accounts")==1 && Element<Panel>("tiles").Children.Count==6, "8.3 encrypted upgrade, hidden site and settings preserved");
        Page(4); Click("reset"); form.Close();
        form = new TestForm(file); form.Show(); Pump();
        Check(Count("addresses")==1 && Count("accounts")==1 && form.FontSize==14 && Element<Panel>("tiles").Children.Count==6,"8.3 data survives save and restart");
        form.Close();
        File.WriteAllText(file,"invalid");
        bool rejected = false;
        try { form = new TestForm(file); } catch (System.Security.Cryptography.CryptographicException) { rejected = true; }
        Check(rejected && File.ReadAllText(file) == "invalid", "corrupt data retained");
    }
}
