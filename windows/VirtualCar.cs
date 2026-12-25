// The practice window: a drawn cluster and HUD that follow the state of the virtual car (last line of virtual.sh: VSTATE ...).
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

class VirtualCar : Form {
    static readonly string[] CarNames = { "ID5_2307 (시험된 버전)", "ID5_2403 (실차 기록 없음)", "ID5_1903 (지원 안 함)" }, CarIds = { "ok", "untried", "old" };
    static readonly string[] PhoneNames = { "지도를 보냄", "지도를 안 보냄" }, PhoneIds = { "map", "nomap" };
    static readonly Color Blue = Color.FromArgb(47, 134, 255), Soft = Color.FromArgb(160, 168, 178);
    readonly ComboBox car = List(CarNames, "가상 차량 버전"), phone = List(PhoneNames, "가상 아이폰 지도 앱"), hud = List(new[] { "켬", "끔" }, "HUD 내비게이션 표시");
    readonly Button renew = new Button { Text = "새 차로 되돌리기", AutoSize = true, Height = 32, Margin = new Padding(8, 21, 0, 0) };
    readonly Canvas view = new Canvas { Dock = DockStyle.Fill, BackColor = Color.Black, Margin = new Padding(0, 10, 0, 8), AccessibleName = "가상 계기판과 HUD" };
    readonly Label note = new Label { AutoSize = true, Dock = DockStyle.Fill, Margin = new Padding(0) };
    Dictionary<string, string> state = new Dictionary<string, string>();
    readonly Timer drive = new Timer { Interval = 100 };  // a pretended drive for the moving ID7 frame
    float kph = 60, rpm = 1650; int ticks;
    class Canvas : Panel { public Canvas() { DoubleBuffered = true; ResizeRedraw = true; } }

    public string Arguments { get { return CarIds[car.SelectedIndex] + " " + PhoneIds[phone.SelectedIndex]; } }
    static ComboBox List(string[] names, string title) {
        var c = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Font = new Font("Malgun Gothic", 10F), Width = 235, AccessibleName = title };
        c.Items.AddRange(names); c.SelectedIndex = 0; return c;
    }

    public VirtualCar(Font font, Icon icon, Action carChanged, Action reset) {
        Text = "가상 차량 (실제 차가 아닙니다)"; Font = font; Icon = icon;
        AutoScaleDimensions = new SizeF(96F, 96F); AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(860, 650); MinimumSize = new Size(878, 560); BackColor = Color.White; StartPosition = FormStartPosition.Manual;
        var page = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3, Padding = new Padding(16) };
        page.RowStyles.Add(new RowStyle(SizeType.AutoSize)); page.RowStyles.Add(new RowStyle(SizeType.Percent, 100)); page.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        var top = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, Margin = new Padding(0) };
        hud.Width = 90; phone.Width = 150;
        foreach (var c in new[] { car, phone, hud }) {
            var cell = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, AutoSize = true, WrapContents = false, Margin = new Padding(0, 0, 8, 0) };
            cell.Controls.Add(new Label { Text = c.AccessibleName, AutoSize = true, Margin = new Padding(0, 0, 0, 2) }); c.Margin = new Padding(0); cell.Controls.Add(c);
            top.Controls.Add(cell);
        }
        top.Controls.Add(renew);
        page.Controls.Add(top, 0, 0); page.Controls.Add(view, 0, 1); page.Controls.Add(note, 0, 2); Controls.Add(page);
        car.SelectedIndexChanged += delegate { carChanged(); };
        phone.SelectedIndexChanged += delegate { Redraw(); };
        hud.SelectedIndexChanged += delegate { Redraw(); };
        renew.Click += delegate { reset(); };
        drive.Tick += delegate {
            ticks++; kph = 65 + 60 * (float)Math.Sin(ticks / 45.0); rpm = 1300 + kph % 32 / 32 * 2600; view.Invalidate();
        };
        FormClosed += delegate { drive.Dispose(); };
        view.Paint += (s, e) => Draw(e.Graphics);
        Redraw();
    }
    public void SetBusy(bool on) { car.Enabled = phone.Enabled = renew.Enabled = !on; }
    public void SetState(string line) {
        var next = new Dictionary<string, string>();
        foreach (string part in line.Split(' ')) { int i = part.IndexOf('='); if (i > 0) next[part.Substring(0, i)] = part.Substring(i + 1); }
        state = next; Redraw();
    }
    bool On(string key) { string v; return state.TryGetValue(key, out v) && v == "1"; }
    string Frame { get { string v; return state.TryGetValue("frame", out v) ? v : "off"; } }
    int HudKind { get { string v; return state.TryGetValue("hud", out v) ? Array.IndexOf(HudOrder, v) : -1; } }
    bool Guides { get { return On("arrows") && On("guide"); } }
    bool ShowsMap { get { return Guides && On("running") && On("map") && phone.SelectedIndex == 0; } }
    bool HudOn { get { return hud.SelectedIndex == 0; } }

    void Redraw() {
        string t;
        if (!Guides) t = "설치 전: CarPlay 길 안내가 계기판과 HUD에 나오지 않습니다.";
        else if (ShowsMap) t = (HudOn ? (HudKind == 0 || HudKind == 1 ? "HUD의 지도 칸에 속도와 RPM이 나옵니다." : HudKind == 2 ? "HUD에 지도와 RPM 막대가 나옵니다." : "지도가 HUD에 나옵니다.") + " HUD 내비게이션 표시를 끄면 계기판으로 옮겨집니다." : "지도가 계기판에 나옵니다. 테두리는 계기판에서만 보입니다.");
        else t = (On("map") ? "아이폰이 지도를 보내지 않아 회전 안내가 대신 나옵니다." : "회전 안내 (순정식): 화살표, 차선, 거리, 길 이름이 나옵니다.");
        note.Text = t + "\n그림은 예시입니다. 실제 차의 위치, 크기, 색은 다를 수 있고, 실제 앱이 지도를 보내는지는 알 수 없습니다.";
        drive.Enabled = ShowsMap && (HudOn ? HudKind >= 0 : Frame == "id7live" || Frame == "id7cockpit" || Frame == "id8cockpit");
        if (!drive.Enabled) { kph = 60; rpm = 1650; ticks = 0; }
        view.Invalidate();
    }

    // everything is drawn in a 1200 x 800 space: cluster above, HUD below
    void Draw(Graphics g) {
        float k = Math.Min(view.ClientSize.Width / 1200f, view.ClientSize.Height / 800f);
        if (k <= 0) return;
        g.TranslateTransform((view.ClientSize.Width - 1200 * k) / 2, (view.ClientSize.Height - 800 * k) / 2); g.ScaleTransform(k, k);
        g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAlias;
        Word(g, "계기판", 20, 14, 24, Soft, false);
        Dial(g, 205, 235, ((int)kph).ToString(), "km/h", kph / 260); Dial(g, 995, 235, "D", "x1000 rpm", rpm / 7000);
        if (ShowsMap && !HudOn) { Map(g, new RectangleF(437, 125, 326, 196)); Frames(g); if (On("turns")) Turn(g, 600, 78, 0.55f); }
        else if (Guides && !ShowsMap) Guidance(g, 600, 225, 1f);
        else Word(g, "14:20    21.5 °C", 600, 225, 26, Soft, true);
        using (var sky = new LinearGradientBrush(new Rectangle(0, 460, 1200, 340), Color.FromArgb(52, 66, 84), Color.FromArgb(28, 31, 36), 90f)) g.FillRectangle(sky, 0, 460, 1200, 340);
        using (var road = new SolidBrush(Color.FromArgb(40, 43, 48))) g.FillPolygon(road, new[] { new PointF(540, 560), new PointF(660, 560), new PointF(1000, 800), new PointF(200, 800) });
        Word(g, "HUD (앞 유리)", 20, 474, 24, Color.FromArgb(200, 208, 218), false);
        Word(g, ((int)kph).ToString(), 420, 640, 76, Color.White, true); Word(g, "km/h", 420, 700, 24, Color.White, true);
        if (!HudOn) return;
        if (ShowsMap) { if (HudKind != 0 && HudKind != 1) Map(g, new RectangleF(540, 560, 267, 160)); HudParts(g); if (On("turns")) Turn(g, 673, 530, 0.55f); }
        else if (Guides) Guidance(g, 690, 640, 0.9f);
    }
    static void Word(Graphics g, string text, float x, float y, float size, Color c, bool middle) {
        using (var f = new Font("Malgun Gothic", size, FontStyle.Bold, GraphicsUnit.Pixel)) using (var b = new SolidBrush(c))
        using (var s = new StringFormat { Alignment = middle ? StringAlignment.Center : StringAlignment.Near, LineAlignment = middle ? StringAlignment.Center : StringAlignment.Near })
            g.DrawString(text, f, b, x, y, s);
    }
    static void Dial(Graphics g, float x, float y, string value, string unit, float part) {
        using (var ring = new Pen(Color.FromArgb(90, 98, 108), 3)) g.DrawArc(ring, x - 168, y - 168, 336, 336, 135, 270);
        using (var now = new Pen(Color.FromArgb(220, 224, 230), 8)) g.DrawArc(now, x - 160, y - 160, 320, 320, 135, 270 * part);
        using (var tick = new Pen(Color.White, 3))
            for (int i = 0; i <= 13; i++) {
                double a = (135 + i * 270.0 / 13) * Math.PI / 180;
                g.DrawLine(tick, x + (float)Math.Cos(a) * 168, y + (float)Math.Sin(a) * 168, x + (float)Math.Cos(a) * 150, y + (float)Math.Sin(a) * 150);
            }
        Word(g, value, x, y - 14, 62, Color.White, true); Word(g, unit, x, y + 36, 20, Soft, true);
    }
    static void Map(Graphics g, RectangleF r) {
        var saved = g.Save(); g.SetClip(r); g.TranslateTransform(r.X, r.Y); g.ScaleTransform(r.Width / 326f, r.Height / 196f);
        using (var land = new SolidBrush(Color.FromArgb(36, 40, 46))) g.FillRectangle(land, 0, 0, 326, 196);
        using (var water = new SolidBrush(Color.FromArgb(30, 58, 84))) g.FillPolygon(water, new[] { new PointF(0, 156), new PointF(86, 151), new PointF(100, 196), new PointF(0, 196) });
        using (var road = new Pen(Color.FromArgb(66, 74, 84), 8)) { g.DrawLine(road, 0, 44, 326, 12); g.DrawLine(road, 0, 147, 326, 128); g.DrawLine(road, 62, 0, 98, 196); g.DrawLine(road, 253, 0, 276, 196); }
        using (var route = new Pen(Blue, 8) { LineJoin = LineJoin.Round }) g.DrawLines(route, new[] { new PointF(168, 196), new PointF(165, 138), new PointF(265, 132), new PointF(253, 0) });
        g.FillPolygon(Brushes.White, new[] { new PointF(167, 158), new PointF(177, 182), new PointF(167, 176), new PointF(157, 182) });
        g.Restore(saved);
    }
    // the real pixels of src/ours/m_frame.hpp, drawn by build/make-frame-pictures.sh: both side bars (49 + 49 columns), one design below the other
    static readonly Image FrameBars = Image.FromStream(System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("frames.png"));
    static readonly string[] FrameOrder = { "m", "msport", "toro", "id8", "gold", "pearl", "neon", "aurora", "ambient", "ocean", "sakura", "star", "id7", "id7live" };
    // the real pixels of src/ours/cockpit.hpp, 738 rows for ID7, then for ID8: both instruments dark, both lit, then the characters 0-9 . - in cells of 50 x 56
    static readonly Image CockpitParts = Image.FromStream(System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("cockpit.png"));
    // the real pixels of src/ours/hud.hpp: one column for each kind, one row for every 4 km/h of the pretended drive (5 to 125)
    static readonly Image HudPictures = Image.FromStream(System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("hud.png"));
    static readonly string[] HudOrder = { "id7", "id8", "bar" };
    void HudParts(Graphics g) {
        int kind = HudKind; if (kind < 0) return;
        int row = Math.Max(0, Math.Min(30, (int)Math.Round((kph - 5) / 4))), skip = kind == 2 ? 138 : 0;  // the bar has only the lowest rows
        g.DrawImage(HudPictures, new RectangleF(535, 560 + skip, 276, 159 - skip), new RectangleF(kind * 277, row * 160 + skip, 276, 159 - skip), GraphicsUnit.Pixel);  // one pixel less: nothing of the neighbour shines in
    }
    void Cockpit(Graphics g, int kind) {
        const float k = 388f / 620; const int w = 168; int at0 = kind * 738;
        for (int side = 0; side < 2; side++) {
            float x = 406 + (side == 0 ? 0 : (620 - w) * k), part = Math.Min(1, side == 0 ? kph / 250 : rpm / 7000), edge = 290 - 268 * part;
            g.DrawImage(CockpitParts, new RectangleF(x, 125, w * k, edge * k), new RectangleF(side * w, at0, w, edge), GraphicsUnit.Pixel);
            g.DrawImage(CockpitParts, new RectangleF(x, 125 + edge * k, w * k, (313 - edge) * k), new RectangleF(side * w, at0 + 313 + edge, w, 313 - edge), GraphicsUnit.Pixel);
            float tip = 107 - 52 * (edge - 156) * (edge - 156) / (156 * 156), a = side == 0 ? tip - 24 : w - 1 - tip - 12, b = side == 0 ? tip - 15 : w - 1 - tip - 7, la = 36, lb = 22;
            if (kind == 1) { tip = 4 + Math.Abs(edge - 156) * 62 / 134; la = 56; lb = 52; a = side == 0 ? tip : w - 1 - tip - la; b = side == 0 ? tip : w - 1 - tip - lb; }
            g.FillRectangle(Brushes.White, x + a * k, 125 + edge * k - .5f, la * k, 1); g.FillRectangle(Brushes.White, x + b * k, 125 + (edge - 1) * k - .5f, lb * k, 2);  // the needle
            string text = side == 0 ? ((int)kph).ToString() : (rpm / 1000).ToString("0.0", System.Globalization.CultureInfo.InvariantCulture);
            float width = -5.5f; foreach (char c in text) width += c == '.' ? 8.25f : 27.5f;
            float at = (side == 0 ? (kind == 1 ? 107 : 46) : w - 1 - (kind == 1 ? 107 : 46)) - width / 2;
            foreach (char c in text) {
                int i = "0123456789.-".IndexOf(c);
                g.DrawImage(CockpitParts, new RectangleF(x + (at + (c == '.' ? 1.4f : 11f) - 25) * k, 125 + (156 - 28) * k, 50 * k, 56 * k), new RectangleF(i % 6 * 50, at0 + 626 + i / 6 * 56, 50, 56), GraphicsUnit.Pixel);
                at += c == '.' ? 8.25f : 27.5f;
            }
        }
    }
    void Frames(Graphics g) {
        if (Frame == "id7cockpit" || Frame == "id8cockpit") { Cockpit(g, Frame == "id8cockpit" ? 1 : 0); return; }
        int n = Array.IndexOf(FrameOrder, Frame); if (n < 0) return;
        for (int side = 0; side < 2; side++)
            g.DrawImage(FrameBars, new RectangleF(side == 0 ? 406 : 763, 125, 31, 196), new RectangleF(side * 49, n * 313, 49, 313), GraphicsUnit.Pixel);
        if (Frame != "id7live") return;
        int lit = Array.IndexOf(FrameOrder, "id7");  // the lit part of each blade, from the bottom up, as in m_frame::paint_live
        for (int side = 0; side < 2; side++) {
            float part = Math.Min(1, side == 0 ? kph / 250 : rpm / 7000);
            g.DrawImage(FrameBars, new RectangleF(side == 0 ? 406 : 763, 125 + 196 * (1 - part), 31, 196 * part), new RectangleF(side * 49, lit * 313 + 313 * (1 - part), 49, 313 * part), GraphicsUnit.Pixel);
        }
    }
    static void Arrow(Graphics g, float x, float y, float k) {
        using (var p = new Pen(Color.White, 16 * k) { LineJoin = LineJoin.Miter }) g.DrawLines(p, new[] { new PointF(x - 26 * k, y + 50 * k), new PointF(x - 26 * k, y - 14 * k), new PointF(x + 18 * k, y - 14 * k) });
        g.FillPolygon(Brushes.White, new[] { new PointF(x + 16 * k, y - 42 * k), new PointF(x + 48 * k, y - 14 * k), new PointF(x + 16 * k, y + 14 * k) });
    }
    static void Turn(Graphics g, float x, float y, float k) { Arrow(g, x - 80, y, k); Word(g, "300 m", x + 30, y, 32, Color.White, true); }
    static void Guidance(Graphics g, float x, float y, float k) {
        Arrow(g, x - 80 * k, y - 30 * k, k); Word(g, "300 m", x + 50 * k, y - 30 * k, 44 * k, Color.White, true);
        Word(g, "세종대로", x, y + 48 * k, 30 * k, Color.White, true);
        for (int i = 0; i < 4; i++) using (var p = new Pen(i == 3 ? Color.White : Color.FromArgb(120, 128, 138), 5 * k) { EndCap = LineCap.ArrowAnchor })
            g.DrawLine(p, x + (i * 36 - 54) * k, y + 108 * k, x + (i * 36 - 54) * k, y + 78 * k);
    }
}
