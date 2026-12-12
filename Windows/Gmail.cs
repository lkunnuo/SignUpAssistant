using System;
using System.Drawing;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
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
    readonly ListBox letters = List("letters");
    Button connectMail, refreshMail, openMail, localMail, sampleMail;
    GmailReader session;
    GmailReader.Letter[] summaries;
    CancellationTokenSource pending;
    string account;

    void MakeInbox(FlowLayoutPanel p) {
        Note(p, "收信", "默认离线。连接后列出最近 25 封，点选再读正文。切换标签即断开。");
        connectMail = Button("连接 Gmail…", PromptGmail);
        refreshMail = Button("刷新", () => Request(null, null));
        openMail = Button("读正文", ReadSelected);
        localMail = Button("选择文本…", Choose);
        sampleMail = Button("合成示例", () => ShowMail(Sample));
        Row(p, connectMail, refreshMail, openMail, Button("断开并清空", Clear));
        Hint(p, "按收件人或抄送地址筛选（选填，留空显示全部）");
        p.Controls.Add(query);
        query.TextChanged += delegate { preview.Clear(); FilterList(); };
        letters.Height = 115;
        letters.SelectedIndexChanged += delegate { preview.Clear(); };
        letters.DoubleClick += delegate { ReadSelected(); };
        p.Controls.Add(letters);
        Row(p, localMail, sampleMail, Button("清空", Clear));
        FormClosed += delegate { EndSession(); };
        UpdateMailButtons();
    }

    void UpdateMailButtons() {
        bool online = session != null;
        connectMail.Enabled = localMail.Enabled = sampleMail.Enabled = !online;
        openMail.Enabled = refreshMail.Enabled = online && pending == null;
        letters.Enabled = query.Enabled = pending == null;
        letters.Visible = online;
        localMail.Parent.Visible = !online;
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

    void PromptGmail() {
        using (var dialog = new Form { Text = "连接个人 Gmail", Font = Font, ClientSize = new Size(550, 400),
            StartPosition = FormStartPosition.CenterParent, MinimizeBox = false, MaximizeBox = false }) {
            var panel = new FlowLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(16),
                FlowDirection = FlowDirection.TopDown, AutoScroll = true, WrapContents = false };
            dialog.Controls.Add(panel);
            var address = Input("gmailAddress");
            var secret = Input("appPassword");
            secret.UseSystemPasswordChar = true;
            secret.MaxLength = 24;
            Hint(panel, "个人邮箱（完整的 @gmail.com 地址）");
            panel.Controls.Add(address);
            Hint(panel, "Google 应用专用密码（16 位，请勿输入主密码）");
            panel.Controls.Add(secret);
            var info = new Label { AutoSize = true, MaximumSize = new Size(475,0),
                Text = "开启两步验证后，在 Google 账号中生成应用专用密码。\r\n\r\n仅连接 imap.gmail.com:993，读取收件箱最近 25 封的摘要和结构。应用只读，密码本身权限更广。不会保存密码或邮件。断开后可在 Google 账号中撤销密码。" };
            panel.Controls.Add(info);
            var yes = new Button { AutoSize = true, Text = "同意并连接", DialogResult = DialogResult.OK };
            var no = new Button { AutoSize = true, Text = "取消", DialogResult = DialogResult.Cancel };
            Row(panel, yes, no);
            dialog.CancelButton = no;
            if (dialog.ShowDialog(this) == DialogResult.OK) {
                string code = secret.Text;
                secret.Clear();
                BeginGmail(address.Text, code);
            }
            secret.Clear();
        }
    }
}
