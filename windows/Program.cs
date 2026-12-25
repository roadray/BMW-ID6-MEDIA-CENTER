// BMW-ID6-MEDIA-CENTER.exe - Korean window for the scripts of this repository (they run in WSL through gui.sh).
// Built with the C# compiler that is part of Windows (build/build-exe.ps1); needs nothing but .NET Framework 4.x.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

static class Program {
    [STAThread]
    static void Main() {
        bool first;
        using (var one = new Mutex(true, "BMW-ID6-MEDIA-CENTER", out first)) {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            if (!first) { MessageBox.Show("프로그램이 이미 실행 중입니다.", MainForm.AppName); return; }
            try { Application.Run(new MainForm()); }
            catch (Exception e) { MessageBox.Show("프로그램을 시작하지 못했습니다.\n\n" + e.Message, MainForm.AppName, MessageBoxButtons.OK, MessageBoxIcon.Error); }
        }
    }
}

// The scripts travel inside the EXE. They live in one fixed folder, so logs, copied files and backups survive an update.
static class Payload {
    public static readonly string Dir = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "BMW-ID6-MEDIA-CENTER");

    public static void Unpack() {
        var me = Assembly.GetExecutingAssembly();
        string stamp = Path.Combine(Dir, ".unpacked"), id = me.ManifestModule.ModuleVersionId.ToString();
        if (File.Exists(stamp) && File.ReadAllText(stamp) == id) return;
        Directory.CreateDirectory(Dir);
        string root = Path.GetFullPath(Dir) + Path.DirectorySeparatorChar;
        using (var zip = new ZipArchive(me.GetManifestResourceStream("payload.zip"), ZipArchiveMode.Read))
            foreach (var entry in zip.Entries) {
                string to = Path.GetFullPath(Path.Combine(Dir, entry.FullName));
                if (!to.StartsWith(root, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException(entry.FullName);
                if (entry.FullName.EndsWith("/")) { Directory.CreateDirectory(to); continue; }
                Directory.CreateDirectory(Path.GetDirectoryName(to));
                using (var from = entry.Open()) using (var file = File.Create(to)) from.CopyTo(file);
            }
        File.WriteAllText(stamp, id);
    }
}

class MainForm : Form {
    public const string AppName = "BMW ID6 MEDIA CENTER";
    static readonly string[] FrameNames = {
        "레이싱 · M 리본", "레이싱 · M Sport 곡선", "레이싱 · Toro 불꽃", "레이싱 · ID7 블레이드", "레이싱 · ID7 라이브", "ID7 콕핏 (속도·RPM)", "ID8 콕핏 (속도·RPM)",
        "럭셔리 · ID8 구리빛", "럭셔리 · 골드 트위스트", "럭셔리 · 진주",
        "빛 · 네온", "빛 · 오로라", "빛 · 앰비언트 조명",
        "자연 · 바다 물결", "자연 · 벚꽃", "자연 · 별밤", "끄기" },
        FrameIds = { "m", "msport", "toro", "id7", "id7live", "id7cockpit", "id8cockpit", "id8", "gold", "pearl", "neon", "aurora", "ambient", "ocean", "sakura", "star", "off" };
    static readonly string[] ShowNames = { "지도", "지도 + 회전 안내", "회전 안내 (순정식)", "HUD: ID7 속도·RPM", "HUD: ID8 속도·RPM", "HUD: 지도 + RPM 막대", "HUD: 지도만", "길 안내: G30용", "길 안내: 원본" }, ShowIds = { "map", "both", "turns", "hud7", "hud8", "hudbar", "hudmap", "g30", "org" };
    static readonly Color Ink = Color.FromArgb(28, 32, 38), Accent = Color.FromArgb(22, 88, 168);

    readonly TextBox password = new TextBox { UseSystemPasswordChar = true, Dock = DockStyle.Fill, AccessibleName = "헤드유닛 비밀번호" };
    readonly TextBox log = new TextBox { Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, Dock = DockStyle.Fill, BackColor = Color.White, AccessibleName = "진행 내용" };
    readonly Label result = new Label { Dock = DockStyle.Fill, AutoSize = true, Padding = new Padding(12, 10, 12, 10), BackColor = Color.FromArgb(232, 238, 246) };
    readonly ProgressBar busy = new ProgressBar { Dock = DockStyle.Fill, Style = ProgressBarStyle.Blocks };
    readonly ComboBox frame = new ComboBox { Font = new Font("Malgun Gothic", 10F), DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill, AccessibleName = "테두리 디자인" };
    readonly ComboBox show = new ComboBox { Font = new Font("Malgun Gothic", 10F), DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill, AccessibleName = "HUD 표시 내용" };
    readonly CheckBox practice = new CheckBox { Text = "가상 테스트 (차 없이 연습)", AutoSize = true, Margin = new Padding(0, 0, 0, 8) };
    VirtualCar car;                  // the practice window; not null = nothing goes to a real car
    readonly List<Button> buttons = new List<Button>();
    readonly Button install;
    Process running;
    string action = "", distro;      // distro: null = not looked up yet, "" = none usable
    bool passed, untried;            // the check of this session allows the installation; no record of this build in a car

    public MainForm() {
        Text = AppName + " " + Assembly.GetExecutingAssembly().GetName().Version.ToString(3);
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Font = new Font("Malgun Gothic", 10F);
        AutoScaleDimensions = new SizeF(96F, 96F);
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(900, 740);
        MinimumSize = new Size(760, 770);
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.White; ForeColor = Ink;

        var page = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 5, Padding = new Padding(16) };
        page.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 290));
        page.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        for (int i = 0; i < 3; i++) page.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        page.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        page.RowStyles.Add(new RowStyle(SizeType.AutoSize));

        var title = new Label { Text = "G30 CarPlay 지도 · HUD 설치", Font = new Font("Malgun Gothic", 16F, FontStyle.Bold), AutoSize = true, Margin = new Padding(0, 0, 0, 2) };
        page.Controls.Add(title, 0, 0); page.SetColumnSpan(title, 2);
        var hint = new Label { Text = "주차하고 시동을 켠 뒤 기어를 P에 두세요. 위에서부터 차례로 누르면 됩니다.", AutoSize = true, Margin = new Padding(0, 0, 0, 12) };
        page.Controls.Add(hint, 0, 1); page.SetColumnSpan(hint, 2);

        var left = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, AutoSize = true, Margin = new Padding(0, 0, 16, 0) };
        left.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        practice.CheckedChanged += delegate { Practice(practice.Checked); };
        left.Controls.Add(practice);
        left.Controls.Add(new Label { Text = "헤드유닛 비밀번호 (저장 안 함)", AutoSize = true, Margin = new Padding(0, 0, 0, 2) });
        left.Controls.Add(password);
        password.Margin = new Padding(0, 0, 0, 12);
        left.Controls.Add(MakeButton("1. 노트북 준비", delegate { Start("prep", ""); }));
        left.Controls.Add(MakeButton("2. 차량 버전 검사", delegate { if (HasPassword()) Start("check", ""); }));
        install = MakeButton("3. 설치", delegate { Install(); });
        left.Controls.Add(install);
        left.Controls.Add(MakeButton("4. 지도 앱 진단", delegate { Diagnose(); }));
        left.Controls.Add(MakeChoice("HUD · 계기판 표시", show, ShowNames, i => "show " + ShowIds[i]));
        left.Controls.Add(MakeChoice("계기판 지도 테두리", frame, FrameNames, i => "frame " + FrameIds[i]));
        left.Controls.Add(MakeButton("원래대로 복구", delegate { Remove(); }));
        left.Controls.Add(MakeButton("복구 확인 (읽기만 함)", delegate { if (HasPassword()) Start("verify", ""); }));
        left.Controls.Add(new Panel { Size = Size.Empty, Margin = Padding.Empty });  // takes the spare height
        page.Controls.Add(left, 0, 2); page.SetRowSpan(left, 2);

        result.Font = new Font("Malgun Gothic", 11F, FontStyle.Bold);
        result.Margin = new Padding(0, 0, 0, 10);
        page.Controls.Add(result, 1, 2);
        page.Controls.Add(log, 1, 3);

        var bottom = new TableLayoutPanel { ColumnCount = 2, Dock = DockStyle.Fill, AutoSize = true, Margin = new Padding(0, 12, 0, 0) };
        bottom.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        bottom.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        busy.Height = 12; busy.Margin = new Padding(0, 12, 16, 0);
        bottom.Controls.Add(busy, 0, 0);
        var open = new Button { Text = "결과 폴더 열기", AutoSize = true, Height = 34, Margin = new Padding(0) };
        open.Click += delegate {
            string logs = Path.Combine(Payload.Dir, "logs"); Directory.CreateDirectory(logs);
            Process.Start("explorer.exe", "\"" + logs + "\"");
        };
        bottom.Controls.Add(open, 1, 0);
        page.Controls.Add(bottom, 0, 4); page.SetColumnSpan(bottom, 2);
        Controls.Add(page);

        SetBusy(true);
        Show("프로그램 파일을 준비하는 중입니다...");
        Shown += delegate { ThreadPool.QueueUserWorkItem(delegate { Prepare(); }); };
        FormClosing += OnClosing;
    }

    void Prepare() {  // the first start unpacks the scripts: in the background, with the window already there
        string error = null;
        try { Payload.Unpack(); } catch (Exception e) { error = e.Message; }
        try {
            BeginInvoke((Action)(() => {
                if (error != null) { busy.Style = ProgressBarStyle.Blocks; Show("프로그램 파일을 준비하지 못했습니다: " + error); return; }
                SetBusy(false);
                Show("처음이면 집에서 인터넷에 연결하고 1번을 누르세요.");
            }));
        } catch (InvalidOperationException) { }  // window already closed
    }

    // a label, a list and an "apply" button that runs gui.sh with the chosen entry
    TableLayoutPanel MakeChoice(string label, ComboBox list, string[] names, Func<int, string> command) {
        var pick = new TableLayoutPanel { ColumnCount = 2, Dock = DockStyle.Fill, AutoSize = true, Margin = new Padding(0, 4, 0, 6) };
        pick.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        pick.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        var title = new Label { Text = label, AutoSize = true, Margin = new Padding(0, 0, 0, 2) };
        pick.Controls.Add(title, 0, 0); pick.SetColumnSpan(title, 2);
        list.Items.AddRange(names); list.SelectedIndex = 0; list.Margin = new Padding(0, 2, 8, 4);
        pick.Controls.Add(list, 0, 1);
        var apply = MakeButton("적용", delegate { if (HasPassword()) Start(command(list.SelectedIndex), ""); });
        apply.AccessibleName = label + " 적용";
        apply.Dock = DockStyle.None; apply.Width = 64; apply.Height = 32; apply.Margin = new Padding(0); apply.TextAlign = ContentAlignment.MiddleCenter; apply.Padding = new Padding(0);
        pick.Controls.Add(apply, 1, 1);
        return pick;
    }
    Button MakeButton(string text, EventHandler click) {
        var b = new Button { Text = text, Dock = DockStyle.Fill, Height = 42, Margin = new Padding(0, 0, 0, 8), TextAlign = ContentAlignment.MiddleLeft, Padding = new Padding(10, 0, 0, 0), UseVisualStyleBackColor = true };
        b.Click += click; buttons.Add(b);
        return b;
    }
    void Show(string text) { result.Text = (car != null ? "[가상] " : "") + text; }
    void Practice(bool on) {
        passed = untried = false; log.Clear();   // a check of the virtual car never unlocks the installation in a real one, and the other way round
        if (on) {
            car = new VirtualCar(Font, Icon, delegate { passed = false; Start("state", ""); }, delegate { passed = false; Start("reset", ""); });
            var area = Screen.FromControl(this).WorkingArea;
            if (area.Width >= Width + car.Width) { Left = Math.Min(Left, area.Right - Width - car.Width); Left = Math.Max(Left, area.Left); }
            car.Location = new Point(Math.Min(Right, area.Right - car.Width), Math.Max(area.Top, Math.Min(Top, area.Bottom - car.Height)));
            car.FormClosing += (s, e) => { if (e.CloseReason == CloseReason.UserClosing) { e.Cancel = true; if (running == null) practice.Checked = false; } };
            car.Show(this);
            result.BackColor = Color.FromArgb(255, 239, 204);
            Start("state", "");
        } else {
            var old = car; car = null; old.Dispose();
            result.BackColor = Color.FromArgb(232, 238, 246);
            SetBusy(false); Show("가상 테스트를 끝냈습니다. 이제 버튼은 실제 차에 작동합니다.");
        }
    }
    void SetBusy(bool on) {
        foreach (var b in buttons) b.Enabled = !on;
        install.Enabled = !on && passed;
        frame.Enabled = show.Enabled = practice.Enabled = !on; password.Enabled = !on && car == null;
        if (car != null) car.SetBusy(on);
        busy.Style = on ? ProgressBarStyle.Marquee : ProgressBarStyle.Blocks;
    }
    bool HasPassword() {
        if (car != null || password.TextLength > 0) return true;
        Show("헤드유닛 비밀번호를 먼저 입력하세요."); password.Focus();
        return false;
    }
    bool Ask(string text, MessageBoxIcon icon) {
        return MessageBox.Show(this, text, AppName, MessageBoxButtons.YesNo, icon, MessageBoxDefaultButton.Button2) == DialogResult.Yes;
    }

    void Install() {
        if (!HasPassword()) return;
        if (car != null) { if (Ask("가상 차량에 설치합니다. 실제 차에는 아무것도 하지 않습니다.\n\n지금 해 볼까요?", MessageBoxIcon.Question)) Start("install", ""); return; }
        string note = untried ? "주의: 이 차의 파일 조합은 실제 차에서 시험한 기록이 없습니다.\n\n" : "";
        if (Ask(note + "차에 설치하고 헤드유닛을 다시 시작합니다. 몇 분 걸립니다.\n\n주차했고, 시동이 켜져 있고, 기어가 P에 있나요?\n설치 중에는 케이블을 뽑거나 시동을 끄지 마세요.\n\n지금 설치할까요?", MessageBoxIcon.Warning))
            Start("install", "");
    }
    void Remove() {
        if (!HasPassword()) return;
        if (car != null) { if (Ask("가상 차량을 원래대로 복구합니다. 실제 차에는 아무것도 하지 않습니다.\n\n지금 해 볼까요?", MessageBoxIcon.Question)) Start("remove", ""); return; }
        if (Ask("설치한 화살표, 지도, 설정을 모두 지우고 헤드유닛을 다시 시작합니다.\n끝나면 원래 상태인지 확인합니다. 몇 분 걸립니다.\n\n주차했고, 시동이 켜져 있고, 기어가 P에 있나요?\n끝날 때까지 케이블을 뽑거나 시동을 끄지 마세요.\n\n지금 복구할까요?", MessageBoxIcon.Warning)) Start("remove", "");
    }
    void Diagnose() {
        if (!HasPassword()) return;
        if (car != null) { Start("diagnose", "가상 앱\n"); return; }   // never the name of a real app: this says nothing about it
        using (var ask = new AppNameDialog(Font)) if (ask.ShowDialog(this) == DialogResult.OK) Start("diagnose", ask.AppNameText + "\n");
    }

    static ProcessStartInfo Wsl(string arguments) {
        var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "wsl.exe"), arguments) {
            UseShellExecute = false, CreateNoWindow = true, RedirectStandardInput = true, RedirectStandardOutput = true,
            RedirectStandardError = true, StandardOutputEncoding = Encoding.UTF8, StandardErrorEncoding = Encoding.UTF8
        };
        info.EnvironmentVariables["WSL_UTF8"] = "1";
        return info;
    }
    // "CarPlay" if it exists, then Ubuntu, then the default distro; "" when none starts
    static string FindDistro() {
        if (!File.Exists(Path.Combine(Environment.SystemDirectory, "wsl.exe"))) return "";
        foreach (string d in new[] { "-d CarPlay ", "-d Ubuntu ", " " })
            try {
                using (var p = Process.Start(Wsl(d + "-u root -- true"))) {
                    p.StandardInput.Close(); p.OutputDataReceived += delegate { }; p.ErrorDataReceived += delegate { };
                    p.BeginOutputReadLine(); p.BeginErrorReadLine();
                    if (!p.WaitForExit(60000)) { p.Kill(); continue; }
                    if (p.ExitCode == 0) return d;
                }
            } catch (System.ComponentModel.Win32Exception) { }
        return "";
    }

    void Start(string what, string input) {
        if (running != null) return;
        action = what; log.Clear(); SetBusy(true); Show("작업 중입니다...");
        string secret = car != null ? "" : password.Text, script = car != null ? "./virtual.sh " + car.Arguments + " " : "./gui.sh ";
        ThreadPool.QueueUserWorkItem(delegate {
            try {
                if (string.IsNullOrEmpty(distro)) distro = FindDistro();
                if (distro == "") { BeginInvoke((Action)OfferWsl); return; }
                var p = new Process { StartInfo = Wsl(distro + "-u root --cd \"" + Payload.Dir + "\" -- sh " + script + what), EnableRaisingEvents = true };
                p.OutputDataReceived += (s, e) => Line(e.Data);
                p.ErrorDataReceived += (s, e) => Line(e.Data);
                p.Start(); running = p;
                p.BeginOutputReadLine(); p.BeginErrorReadLine();
                Send(secret + "\n" + input);
                p.WaitForExit();
                int code = p.ExitCode;
                BeginInvoke((Action)(() => Finished(code)));
            } catch (Exception e) {
                string message = e.Message;
                if (IsHandleCreated) BeginInvoke((Action)(() => { running = null; SetBusy(false); Show("실행하지 못했습니다: " + message); }));
            }
        });
    }
    void Send(string text) {  // raw bytes: no byte order mark, no CR
        byte[] b = new UTF8Encoding(false).GetBytes(text);
        try { running.StandardInput.BaseStream.Write(b, 0, b.Length); running.StandardInput.BaseStream.Flush(); }
        catch (IOException) { }  // the script already ended; Finished() reports it
    }
    void Line(string line) {
        if (line == null || !IsHandleCreated) return;
        line = Regex.Replace(line, "\x1b\\[[0-9;?]*[A-Za-z]", "").Replace("\0", "");
        try {
            BeginInvoke((Action)(() => {
                if (line.StartsWith("VSTATE ")) { if (car != null) car.SetState(line); return; }
                log.AppendText(line + "\r\n");
                int at = line.IndexOf("결과: ", StringComparison.Ordinal);
                if (at >= 0) Show(line.Substring(at + 4));
                if (action == "diagnose" && line.StartsWith("2) ")) DiagnoseSteps();
            }));
        } catch (InvalidOperationException) { }  // window already closed
    }
    void DiagnoseSteps() {
        if (car == null) MessageBox.Show(this, "아이폰에서 다른 지도 앱을 종료하고, 시험할 앱으로 길 안내를 시작하세요.\n\n30초쯤 기다린 뒤 확인을 누르세요.", AppName);
        bool seen = Ask(car != null ? "가상 차량 창의 계기판이나 HUD에 지도가 보입니까?" : "계기판이나 HUD에 그 앱의 지도가 보입니까?", MessageBoxIcon.Question);
        Send("\n" + (seen ? "y" : "n") + "\n\n");
    }
    void Finished(int code) {
        running.Dispose(); running = null;
        if (action == "check") { passed = code == 0; untried = result.Text.Contains("실차 시험 기록이 없습니다"); }
        SetBusy(false);
        if (result.Text.EndsWith("작업 중입니다...")) Show(code == 0 ? "끝났습니다." : "끝까지 되지 않았습니다. 아래 내용을 확인하세요.");
        if (action == "check" && code == 1 && Ask("이 차의 버전은 아직 지원하지 않습니다.\n\n분석에 필요한 파일 2개를 이 노트북으로 복사할까요?\n차에는 쓰지 않습니다.", MessageBoxIcon.Question)) Start("fetch", "");
    }
    void OfferWsl() {
        SetBusy(false);
        Show("노트북에 WSL(Ubuntu)이 필요합니다.");
        if (!Ask("이 프로그램에는 Windows의 WSL과 Ubuntu가 필요합니다.\n인터넷에서 받아 설치하며, 관리자 승인을 묻습니다.\n\n지금 설치할까요?", MessageBoxIcon.Question)) return;
        try {
            Process.Start(new ProcessStartInfo("wsl.exe", "--install -d Ubuntu") { Verb = "runas", UseShellExecute = true });
            Show("설치 창의 안내를 따르고, Windows를 다시 시작한 뒤 1번을 누르세요.");
        } catch (System.ComponentModel.Win32Exception) { Show("WSL 설치를 취소했습니다."); }
    }
    void OnClosing(object sender, FormClosingEventArgs e) {
        if (running == null) return;
        if (car == null && (action == "install" || action == "remove")) {
            e.Cancel = true;
            MessageBox.Show(this, "차에 쓰는 중이라 지금은 닫을 수 없습니다. 끝날 때까지 기다려 주세요.", AppName, MessageBoxButtons.OK, MessageBoxIcon.Warning);
        } else try { running.Kill(); } catch (InvalidOperationException) { }
    }
}

class AppNameDialog : Form {
    readonly ComboBox name = new ComboBox { Dock = DockStyle.Fill, AccessibleName = "지도 앱 이름" };
    public string AppNameText { get { return name.Text.Replace("\n", " ").Trim(); } }
    public AppNameDialog(Font font) {
        Text = "지도 앱 진단"; Font = font; FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = MinimizeBox = false;
        AutoScaleDimensions = new SizeF(96F, 96F); AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(360, 130); StartPosition = FormStartPosition.CenterParent; BackColor = Color.White;
        name.Items.AddRange(new object[] { "티맵", "네이버지도", "카카오내비", "카카오맵", "애플 지도", "구글 지도" }); name.SelectedIndex = 0;
        var grid = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(16), ColumnCount = 1 };
        grid.Controls.Add(new Label { Text = "시험할 앱을 고르거나 이름을 입력하세요.", AutoSize = true });
        grid.Controls.Add(name);
        var ok = new Button { Text = "시작", DialogResult = DialogResult.OK, Anchor = AnchorStyles.Right, Width = 90, Height = 32 };
        grid.Controls.Add(ok); Controls.Add(grid); AcceptButton = ok;
        FormClosing += (s, e) => { if (DialogResult == DialogResult.OK && AppNameText == "") e.Cancel = true; };
    }
}
