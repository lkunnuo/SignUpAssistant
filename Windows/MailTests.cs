using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using MailKit.Security;

// Entirely in memory. Never connect a synthetic login to a network socket.
sealed class FixtureReader : GmailReader {
    public FixtureStream Fixture = new FixtureStream();
    protected override void ConnectTransport(CancellationToken token) {
        client.Connect(Fixture, "fixture.invalid", 993, SecureSocketOptions.None, token);
    }
}

sealed class FixtureStream : Stream {
    const string Caps = "IMAP4rev1 AUTH=PLAIN SASL-IR";
    string reply = "* OK [CAPABILITY " + Caps + "] Ready\r\n";
    string input = "";
    public bool Denied, Empty, Delayed, Html;
    public int Reads, Lists;
    public bool Examined, Unexpected;
    public override bool CanRead { get { return true; } }
    public override bool CanWrite { get { return true; } }
    public override bool CanSeek { get { return false; } }
    public override long Length { get { throw new NotSupportedException(); } }
    public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
    public override void Flush() {}
    public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException(); }
    public override void SetLength(long value) { throw new NotSupportedException(); }

    public override int Read(byte[] bytes, int start, int count) {
        int n = Math.Min(count, reply.Length);
        Encoding.ASCII.GetBytes(reply, 0, n, bytes, start);
        reply = reply.Substring(n);
        return n;
    }
    public override void Write(byte[] bytes, int start, int count) {
        input += Encoding.ASCII.GetString(bytes, start, count);
        while (input.Contains("\r\n")) {
            int i = input.IndexOf("\r\n", StringComparison.Ordinal);
            string line = input.Substring(0, i);
            input = input.Substring(i + 2);
            Respond(line);
        }
    }
    void Respond(string line) {
        string tag = line.Split(' ')[0], cmd = line.Substring(tag.Length+1);
        if (cmd.StartsWith("AUTHENTICATE PLAIN ")) {
            reply += tag + (Denied ? " NO denied\r\n" : " OK [CAPABILITY " + Caps + "] authorized\r\n"); return;
        }
        if (cmd.StartsWith("LIST ")) reply += "* LIST (\\HasNoChildren) \"/\" \"INBOX\"\r\n";
        else if (cmd.StartsWith("EXAMINE ")) {
            Examined = true;
            reply += "* FLAGS (\\Seen)\r\n* " + (Empty ? "0" : "30") +
                " EXISTS\r\n* 0 RECENT\r\n* OK [UIDVALIDITY 1] valid\r\n" + tag + " OK [READ-ONLY] done\r\n";
            return;
        }
        else if (cmd == "NOOP") { if (Delayed) Thread.Sleep(400); }
        else if (cmd.StartsWith("FETCH 6:30 ") && cmd.Contains("ENVELOPE") && cmd.Contains("BODYSTRUCTURE")) {
            Lists++;
            string structure = Html ? "((\"TEXT\" \"HTML\" (\"CHARSET\" \"UTF-8\") NIL NIL \"7BIT\" 128 1)(\"APPLICATION\" \"PDF\" NIL NIL NIL \"BASE64\" 1024 NIL (\"ATTACHMENT\" NIL)) \"MIXED\")" :
                "(\"TEXT\" \"PLAIN\" (\"CHARSET\" \"UTF-8\") NIL NIL \"7BIT\" 128 1)";
            reply += "* 30 FETCH (UID 99 ENVELOPE (NIL \"Synthetic\" ((NIL NIL \"sender\" \"example.invalid\")) NIL NIL " +
                "((NIL NIL \"alias\" \"example.invalid\")) ((NIL NIL \"copy\" \"example.invalid\")) NIL NIL NIL) " +
                "BODYSTRUCTURE " + structure + ")\r\n";
        }
        else if (cmd.StartsWith("UID FETCH 99 ") && cmd.Contains("BODY.PEEK[")) {
            if (Html && (!cmd.Contains("BODY.PEEK[1]") || cmd.Contains("BODY.PEEK[2]"))) throw new InvalidOperationException();
            Reads++;
            string mime = "Content-Type: text/" + (Html ? "html" : "plain") + "; charset=utf-8\r\n\r\n";
            string text = Html ? "<b>Example</b><img src='https://example.invalid/a.png'>" : "Example mail";
            if (cmd.Contains("BODY.PEEK[]")) reply += "* 30 FETCH (UID 99 BODY[] {" + (mime.Length + text.Length) + "}\r\n" + mime + text + ")\r\n";
            else reply += "* 30 FETCH (UID 99 BODY[1.MIME] {" + mime.Length + "}\r\n" + mime +
                " BODY[1] {" + text.Length + "}\r\n" + text + ")\r\n";
        }
        else {
            Unexpected = true;
            Console.WriteLine("Unexpected fixture command " + cmd.Split(' ')[0]);
            throw new InvalidOperationException();
        }
        reply += tag + " OK done\r\n";
    }
}

partial class Tests {
    static void WaitForMail() {
        var start = DateTime.UtcNow;
        do {
            Thread.Sleep(20);
            Pump();
            if ((DateTime.UtcNow - start).TotalSeconds > 5) throw new TimeoutException();
        } while (!Field("query").IsEnabled);
    }
    static void MailTests() {
        Check(form.Mock == null, "no startup connection");
        form.InvalidLogin();
        Check(form.Mock == null, "invalid input rejected locally");
        var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) };
        timer.Tick += delegate {
            var dialog = form.OwnedWindows.Cast<Window>().FirstOrDefault(f => f.Title == "连接个人 Gmail");
            if (dialog == null) return;
            timer.Stop();
            var fields = ((StackPanel)dialog.Content).Children.OfType<Border>().ToArray();
            ((TextBox)fields[0].Child).Text = "fixture-no-mailbox@gmail.com";
            var field = (PasswordBox)fields[1].Child;
            Check(field.IsVisible, "masked prompt");
            field.Password = new string('a', 16);
            dialog.DialogResult = true;
        };
        timer.Start();
        Click("connectMail");
        WaitForMail();
        var s = form.Mock.Fixture;
        Check(s.Examined && s.Lists == 1 && Count("letters")==1 && s.Reads==0, "EXAMINE and latest 25 without body");
        Field("query").Text = "other@example.invalid";
        Check(Count("letters")==0, "unrelated email hidden");
        Field("query").Text = "COPY@example.invalid";
        Check(Count("letters")==1, "Cc match");
        Field("query").Text = "alias@example.invalid";
        Element<ListBox>("letters").SelectedIndex = 0;
        Click("openMail");
        WaitForMail();
        Snapshot("mail");
        Check(s.Reads==1 && Field("preview").Text.Contains("Example mail"), "UID BODY.PEEK plain text");
        s.Html = true;
        Click("refreshMail");
        WaitForMail();
        Check(s.Lists==2 && Field("preview").Text.Length==0, "manual refresh clears preview");
        Element<ListBox>("letters").SelectedIndex = 0;
        Click("openMail");
        WaitForMail();
        Check(s.Reads==2 && Field("preview").Text.Contains("Example") && !Field("preview").Text.Contains("<img"), "HTML converted to text");
        Check(!s.Unexpected, "only expected IMAP commands");
        s.Delayed = true;
        Click("refreshMail");
        Click("disconnect");
        Thread.Sleep(600);
        Pump();
        Check(Count("letters")==0 && Field("preview").Text.Length==0, "cancelled results discarded");
        form.FakeLogin(true,false);
        WaitForMail();
        Check(!form.Mock.Fixture.Examined && Count("letters")==0, "refused login");
        form.FakeLogin(false,true);
        WaitForMail();
        Check(form.Mock.Fixture.Examined && Count("letters")==0, "empty mailbox");
        Page(1);
        Page(2);
        Check(!Element<ListBox>("letters").IsVisible, "leave page disconnects");
    }
}
