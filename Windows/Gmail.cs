using System;
using System.Windows;
using System.Windows.Controls;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

using MailKit;
using MailKit.Net.Imap;
using MailKit.Security;
using MimeKit;
using MimeKit.Text;

public class GmailReader : IDisposable {
    protected readonly ImapClient client = new ImapClient { Timeout = 15000 };
    protected virtual void ConnectTransport(CancellationToken token) {
        client.Connect("imap.gmail.com", 993, SecureSocketOptions.SslOnConnect, token);
    }

    public void Login(string address, string password, CancellationToken token) {
        ConnectTransport(token);
        client.Authenticate(new SaslMechanismPlain(address, password), token);
        client.Inbox.Open(FolderAccess.ReadOnly, token);
    }

    public sealed class Letter {
        internal IMessageSummary Summary;
        internal uint Validity;
        public bool Matches(string filter) {
            var e = Summary.Envelope;
            return filter.Length == 0 || e.To.Mailboxes.Concat(e.Cc.Mailboxes)
                .Any(m => String.Equals(m.Address, filter, StringComparison.OrdinalIgnoreCase));
        }
        public override string ToString() {
            var e = Summary.Envelope;
            var sender = e.From.Mailboxes.FirstOrDefault();
            string text = (e.Date.HasValue ? e.Date.Value.ToLocalTime().ToString("MM-dd HH:mm") : "") +
                "   " + (sender == null ? "未知发件人" : sender.Address) + "   " + (e.Subject ?? "无主题");
            return new string(text.Take(240).Where(c => !Char.IsControl(c) &&
                Char.GetUnicodeCategory(c) != System.Globalization.UnicodeCategory.Format).ToArray());
        }
    }

    public Letter[] Refresh(CancellationToken token) {
        client.NoOp(token);
        var box = client.Inbox;
        int count = box.Count;
        if (count == 0) return new Letter[0];
        var rows = box.Fetch(Math.Max(0, count - 25), count - 1, MessageSummaryItems.UniqueId |
            MessageSummaryItems.Envelope | MessageSummaryItems.BodyStructure, token);
        return rows.Where(m => m.UniqueId.IsValid && m.Envelope != null)
            .OrderByDescending(m => m.UniqueId.Id).Take(25)
            .Select(m => new Letter { Summary = m, Validity = box.UidValidity }).ToArray();
    }

    public string Read(Letter row, CancellationToken token) {
        var m = row.Summary;
        var part = m.TextBody ?? m.HtmlBody;
        if (part == null || part.IsAttachment) return "没有可显示的正文，请在 Gmail 中查看。";
        if (part.Octets > 1048576) return "该正文超过 1 MiB，请在 Gmail 中查看。";
        if (row.Validity != client.Inbox.UidValidity) throw new InvalidOperationException();
        using (var body = client.Inbox.GetBodyPart(m.UniqueId, part, token) as TextPart) {
            if (body == null) return "无法预览此格式，请在 Gmail 中查看。";
            var text = body.IsHtml ? new HtmlToText().Convert(body.Text) : body.Text;
            text = text.Replace("\0", "").Replace("\r\n", "\n").Replace("\n", "\r\n");
            if (text.Length > 50000) text = text.Substring(0, 50000) + "\r\n（已截断）";
            return row + "\r\n\r\n" + text;
        }
    }
    public void Dispose() { client.Dispose(); }
}

public partial class Assistant {
    ListBox letters;
    Button refreshMail, openMail;
    GmailReader session;
    GmailReader.Letter[] summaries;
    CancellationTokenSource pending;
    string account;

    void MakeInbox() {
        letters = Find<ListBox>("letters");
        Act("connectMail", PromptGmail);
        refreshMail = Act("refreshMail", () => Request(null, null));
        openMail = Act("openMail", ReadSelected);
        Act("localMail", Choose);
        Act("sampleMail", () => ShowMail(Sample));
        Act("disconnect", Clear);
        Act("clear", Clear);
        query.TextChanged += delegate { preview.Clear(); FilterList(); };
        letters.SelectionChanged += delegate { preview.Clear(); };
        letters.MouseDoubleClick += delegate { ReadSelected(); };
        Closed += delegate { EndSession(); };
        UpdateMailButtons();
    }

    void UpdateMailButtons() {
        bool online = session != null;
        ShowPart("intro", !online);
        ShowPart("offlineActions", !online);
        ShowPart("mailActions", online);
        ShowPart("letters", online);
        Find<TextBlock>("mailHeading").Text = online ? account : "本地预览";
        openMail.IsEnabled = refreshMail.IsEnabled = online && pending == null;
        letters.IsEnabled = query.IsEnabled = pending == null;
    }

    void FilterList() {
        letters.Items.Clear();
        if (summaries == null) return;
        foreach (var row in summaries)
            if (row.Matches(query.Text.Trim())) letters.Items.Add(row);
        status.Text = account + "  ·  " + letters.Items.Count + " / " + summaries.Length +
            (summaries.Length == 0 ? "  收件箱为空" : letters.Items.Count == 0 ? "  未匹配，请检查地址" : "  选中邮件后点「读正文」");
    }

    void EndSession() {
        var old = session;
        session = null;
        var cancel = pending;
        pending = null;
        if (cancel != null) cancel.Cancel();
        else if (old != null) old.Dispose();
        account = null;
        summaries = null;
        letters.Items.Clear();
        preview.Clear();
        UpdateMailButtons();
    }

    void ReadSelected() {
        if (pending != null || session == null) return;
        var item = letters.SelectedItem as GmailReader.Letter;
        if (item == null) { status.Text = "请先选中一封邮件"; return; }
        Request(null, item);
    }

    protected virtual GmailReader CreateReader() { return new GmailReader(); }
    protected void BeginGmail(string address, string code) {
        if (session != null) return;
        try { address = Email(address); }
        catch (FormatException) { status.Text = "请输入完整 Gmail 邮箱地址"; return; }
        if (!address.EndsWith("@gmail.com", StringComparison.OrdinalIgnoreCase)) {
            status.Text = "仅接受个人 @gmail.com 地址"; return;
        }
        code = code.Replace(" ", "");
        if (code.Length != 16 || code.Any(c => c < 'a' || c > 'z')) {
            status.Text = "请使用 Google 生成的 16 位小写字母应用专用密码，勿用主密码"; return;
        }
        account = address;
        session = CreateReader();
        Request(code, null);
    }

    async void Request(string code, GmailReader.Letter item) {
        if (session == null || pending != null) return;
        var reader = session;
        string address = account;
        var cancel = new CancellationTokenSource(TimeSpan.FromSeconds(30));
        pending = cancel;
        preview.Clear();
        UpdateMailButtons();
        status.Text = code != null ? "正在连接 Gmail…" : item == null ? "正在刷新…" : "正在读取所选邮件…";
        try {
            GmailReader.Letter[] rows = null;
            string body = null;
            await Task.Run(() => {
                if (code != null) reader.Login(address, code, cancel.Token);
                code = null;
                if (item == null) rows = reader.Refresh(cancel.Token);
                else body = reader.Read(item, cancel.Token);
            }, cancel.Token);
            if (session != reader) return;
            cancel.Token.ThrowIfCancellationRequested();
            if (item == null) { summaries = rows; FilterList(); }
            else { preview.Text = body; status.Text = "仅预览正文  ·  不加载外部图片，请自行核实发件人"; }
        } catch (Exception ex) {
            if (session != reader) return;
            session = null;
            pending = null;
            EndSession();
            status.Text = cancel.IsCancellationRequested ? "连接超时，请检查网络后重试" :
                ex is MailKit.Security.AuthenticationException ? "登录被拒绝，请核对 Gmail 地址、两步验证与应用专用密码" :
                ex is SslHandshakeException ? "安全连接失败，请检查系统时间和证书，不要关闭验证" :
                "Gmail 读取失败，已断开。请检查网络或重新连接后刷新。";
        } finally {
            code = null;
            if (session != reader) reader.Dispose();
            else { pending = null; UpdateMailButtons(); }
            cancel.Dispose();
        }
    }

}
