using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Runtime.InteropServices;

namespace Gessy;

// ---------- design tokens + drawing helpers ----------
static class Ui
{
    public static readonly Color Bg = Color.FromArgb(10, 10, 11), Panel = Color.FromArgb(16, 16, 17), Cream = Color.FromArgb(235, 221, 204),
        Text = Color.FromArgb(236, 236, 236), Dim = Color.FromArgb(107, 107, 108), Line = Color.FromArgb(38, 38, 39), Green = Color.FromArgb(51, 214, 74);
    public static Font Mono(float pt, FontStyle st = FontStyle.Regular) => new("Consolas", pt, st);
    public static Font Sans(float pt, FontStyle st = FontStyle.Regular) => new("Segoe UI", pt, st);
    public static Font Glyph(float pt) => new("Segoe MDL2 Assets", pt);

    public static GraphicsPath Round(RectangleF r, float rad)
    {
        var p = new GraphicsPath(); float d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
    public static void Smooth(Graphics g) { g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit; }

    /// Text with manual letter-spacing (GDI+ has no kerning control).
    public static float Tracked(Graphics g, string t, Font f, Color c, float x, float y, float spacing)
    {
        using var br = new SolidBrush(c);
        foreach (var ch in t)
        {
            g.DrawString(ch.ToString(), f, br, x, y, StringFormat.GenericTypographic);
            x += g.MeasureString(ch.ToString(), f, 1000, StringFormat.GenericTypographic).Width + spacing;
            if (ch == ' ') x += 2;
        }
        return x;
    }
    public static float TrackedWidth(Graphics g, string t, Font f, float spacing)
    {
        float w = 0; foreach (var ch in t) w += g.MeasureString(ch.ToString(), f, 1000, StringFormat.GenericTypographic).Width + spacing + (ch == ' ' ? 2 : 0);
        return w;
    }
    public static void DrawGlyph(Graphics g, string glyph, float pt, Color c, RectangleF box)
    {
        using var f = Glyph(pt); using var br = new SolidBrush(c);
        var sz = g.MeasureString(glyph, f, 1000, StringFormat.GenericTypographic);
        g.DrawString(glyph, f, br, box.X + (box.Width - sz.Width) / 2, box.Y + (box.Height - sz.Height) / 2, StringFormat.GenericTypographic);
    }
}

abstract class Flat : Control
{
    protected Flat() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true); BackColor = Ui.Bg; }
}

sealed class TrackedLabel : Flat
{
    public string Caption = ""; public Font Fnt = Ui.Mono(10); public Color Color = Ui.Text; public float Spacing; public bool Italic;
    protected override void OnPaint(PaintEventArgs e)
    {
        Ui.Smooth(e.Graphics);
        var f = Italic ? new Font(Fnt, Fnt.Style | FontStyle.Italic) : Fnt;
        Ui.Tracked(e.Graphics, Caption, f, Color, 0, 0, Spacing);
        if (Italic) f.Dispose();
    }
}

sealed class Rule : Flat { protected override void OnPaint(PaintEventArgs e) { using var b = new SolidBrush(Ui.Line); e.Graphics.FillRectangle(b, ClientRectangle); } }

sealed class Header : Flat
{
    public Color Dot = Ui.Green;
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        using var title = Ui.Mono(19, FontStyle.Bold);
        Ui.Tracked(g, "GESSY", title, Ui.Text, 54, 36, 11);
        using var div = new Pen(Ui.Line); g.DrawLine(div, 218, 38, 218, 72);
        using var sub = new Font("Consolas", 10.5f, FontStyle.Italic);
        Ui.Tracked(g, "Trackpad Gesture Matrix", sub, Ui.Dim, 240, 46, 2.6f);
        using var dot = new SolidBrush(Dot); g.FillEllipse(dot, 866, 50, 9, 9);
        using var st = Ui.Mono(10.5f);
        Ui.Tracked(g, "Auto-Sync Active", st, Ui.Text, 886, 45, 1.2f);
        g.DrawLine(div, 1082, 40, 1082, 68);
    }
}

// ---------- controls ----------
sealed class IconButton : Flat
{
    public string Glyph = ""; public bool Boxed = true; public float Pt = 12;
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        if (Boxed)
        {
            using var p = Ui.Round(new RectangleF(.5f, .5f, Width - 1, Height - 1), 10);
            using var fill = new SolidBrush(Color.FromArgb(14, 255, 255, 255)); g.FillPath(fill, p);
            using var pen = new Pen(Ui.Line); g.DrawPath(pen, p);
        }
        Ui.DrawGlyph(g, Glyph, Pt, Ui.Text, new RectangleF(0, 0, Width, Height));
    }
    protected override void OnMouseEnter(EventArgs e) { Cursor = Cursors.Hand; base.OnMouseEnter(e); }
}

sealed class Pill : Flat
{
    public string Caption = ""; bool sel; public bool Selected { get => sel; set { sel = value; Invalidate(); } }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        using var p = Ui.Round(new RectangleF(.5f, .5f, Width - 1, Height - 1), 13);
        using var fill = new SolidBrush(sel ? Ui.Cream : Color.FromArgb(16, 255, 255, 255)); g.FillPath(fill, p);
        if (!sel) { using var pen = new Pen(Ui.Line); g.DrawPath(pen, p); }
        using var f = Ui.Sans(10.5f, FontStyle.Bold); using var br = new SolidBrush(sel ? Color.FromArgb(20, 20, 20) : Ui.Text);
        g.DrawString(Caption, f, br, new RectangleF(0, 0, Width, Height), new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center });
    }
    protected override void OnMouseEnter(EventArgs e) { Cursor = Cursors.Hand; base.OnMouseEnter(e); }
}

sealed class Segmented : Flat
{
    public (string title, string key)[] Items = Array.Empty<(string, string)>();
    string? key; public string? SelectedKey { get => key; set { key = value; Invalidate(); } }
    public event Action<string>? Picked;
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        using var p = Ui.Round(new RectangleF(.5f, .5f, Width - 1, Height - 1), 14);
        using var fill = new SolidBrush(Color.FromArgb(9, 255, 255, 255)); g.FillPath(fill, p);
        using var pen = new Pen(Ui.Line); g.DrawPath(pen, p);
        float w = Width / (float)Items.Length;
        using var f = Ui.Sans(11f, FontStyle.Bold);
        for (int i = 0; i < Items.Length; i++)
        {
            var cell = new RectangleF(i * w, 0, w, Height); bool sel = Items[i].key == key;
            if (sel) { using var sp = Ui.Round(new RectangleF(cell.X + 4, 4, cell.Width - 8, Height - 8), 11); using var cb = new SolidBrush(Ui.Cream); g.FillPath(cb, sp); }
            else if (i > 0 && Items[i - 1].key != key) g.DrawLine(pen, cell.X, 12, cell.X, Height - 12);
            using var br = new SolidBrush(sel ? Color.FromArgb(20, 20, 20) : Ui.Text);
            g.DrawString(Items[i].title, f, br, cell, new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center });
        }
    }
    protected override void OnMouseDown(MouseEventArgs e)
    {
        int i = Math.Clamp((int)(e.X / (Width / (float)Items.Length)), 0, Items.Length - 1);
        key = Items[i].key; Invalidate(); Picked?.Invoke(key);
    }
    protected override void OnMouseEnter(EventArgs e) { Cursor = Cursors.Hand; base.OnMouseEnter(e); }
}

sealed class DarkColors : ProfessionalColorTable
{
    public override Color ToolStripDropDownBackground => Color.FromArgb(22, 22, 23);
    public override Color ImageMarginGradientBegin => Color.FromArgb(22, 22, 23);
    public override Color ImageMarginGradientMiddle => Color.FromArgb(22, 22, 23);
    public override Color ImageMarginGradientEnd => Color.FromArgb(22, 22, 23);
    public override Color MenuBorder => Color.FromArgb(60, 60, 62);
    public override Color MenuItemBorder => Color.FromArgb(70, 70, 72);
    public override Color MenuItemSelected => Color.FromArgb(48, 48, 50);
    public override Color MenuItemSelectedGradientBegin => Color.FromArgb(48, 48, 50);
    public override Color MenuItemSelectedGradientEnd => Color.FromArgb(48, 48, 50);
}

sealed class Dropdown : Flat
{
    public (string title, string glyph)[] Items = Array.Empty<(string, string)>();
    int sel; public int Selected { get => sel; set { sel = value; Invalidate(); } }
    public event Action<int>? Changed;
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        using var p = Ui.Round(new RectangleF(.5f, .5f, Width - 1, Height - 1), 10);
        using var fill = new SolidBrush(Color.FromArgb(10, 255, 255, 255)); g.FillPath(fill, p);
        using var pen = new Pen(Ui.Line); g.DrawPath(pen, p);
        if (sel >= Items.Length) return;
        Ui.DrawGlyph(g, Items[sel].glyph, 11, Ui.Text, new RectangleF(8, 0, 24, Height));
        using var f = Ui.Mono(11, FontStyle.Bold); using var br = new SolidBrush(Ui.Text);
        g.DrawString(Items[sel].title, f, br, 38, (Height - f.Height) / 2f);
        Ui.DrawGlyph(g, "\uE70D", 7, Ui.Dim, new RectangleF(Width - 28, 0, 20, Height));
    }
    protected override void OnMouseDown(MouseEventArgs e)
    {
        var m = new ContextMenuStrip { Renderer = new ToolStripProfessionalRenderer(new DarkColors()), ForeColor = Ui.Text, Font = Ui.Mono(11), ShowImageMargin = false };
        for (int i = 0; i < Items.Length; i++) { int idx = i; var it = new ToolStripMenuItem(Items[i].title) { Checked = i == sel }; it.Click += (_, _) => { Selected = idx; Changed?.Invoke(idx); }; m.Items.Add(it); }
        m.Show(this, new Point(0, Height + 4));
    }
    protected override void OnMouseEnter(EventArgs e) { Cursor = Cursors.Hand; base.OnMouseEnter(e); }
}

sealed class FieldBox : Flat
{
    public readonly TextBox Box = new() { BorderStyle = BorderStyle.None, BackColor = Color.FromArgb(14, 14, 15), ForeColor = Ui.Text, Font = Ui.Mono(11) };
    public string Glyph = ""; public Image? Icon;
    public FieldBox() { Controls.Add(Box); }
    protected override void OnResize(EventArgs e) { base.OnResize(e); Box.SetBounds(40, (Height - Box.Height) / 2, Width - 50, Box.Height); }
    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        using var p = Ui.Round(new RectangleF(.5f, .5f, Width - 1, Height - 1), 10);
        using var fill = new SolidBrush(Color.FromArgb(14, 14, 15)); g.FillPath(fill, p);
        using var pen = new Pen(Ui.Line); g.DrawPath(pen, p);
        if (Icon != null) g.DrawImage(Icon, 11, (Height - 20) / 2, 20, 20);
        else if (Glyph.Length > 0) Ui.DrawGlyph(g, Glyph, 11, Ui.Text, new RectangleF(8, 0, 26, Height));
        if (!Box.Enabled || Box.Text.Length == 0)
        {
            using var f = Ui.Mono(11); using var br = new SolidBrush(Ui.Dim);
            g.DrawString(Box.Enabled ? Placeholder : "No action assigned", f, br, 40, (Height - f.Height) / 2f);
        }
    }
    public string Placeholder = "";
}

// ---------- trackpad schematic ----------
sealed class PadView : Flat
{
    public static readonly string[] Corners = { "topLeft", "topRight", "bottomLeft", "bottomRight" };
    public static readonly string[] Edges = { "edgeTop", "edgeBottom", "edgeLeft", "edgeRight" };
    string selected = "topRight"; public string Selected { get => selected; set { selected = value; Invalidate(); } }
    public event Action<string>? Picked;

    PointF C(string k)
    {
        float w = Width, h = Height;
        return k switch
        {
            "topLeft" => new(w * .16f, h * .23f), "topRight" => new(w * .84f, h * .23f), "bottomLeft" => new(w * .16f, h * .78f), "bottomRight" => new(w * .84f, h * .78f),
            "edgeTop" => new(w * .5f, h * .22f), "edgeBottom" => new(w * .5f, h * .80f), "edgeLeft" => new(w * .075f, h * .52f), _ => new(w * .925f, h * .52f),
        };
    }

    void Node(Graphics g, PointF c, float r, bool sel, bool[] dots)
    {
        var rect = new RectangleF(c.X - r, c.Y - r, 2 * r, 2 * r);
        if (sel) for (int i = 6; i >= 1; i--) { using var gl = new Pen(Color.FromArgb(10 + (6 - i) * 4, Ui.Cream), i * 3); g.DrawEllipse(gl, rect); }
        using (var fill = new SolidBrush(sel ? Color.FromArgb(30, 29, 27) : Color.FromArgb(22, 22, 23))) g.FillEllipse(fill, rect);
        using (var pen = new Pen(sel ? Ui.Cream : Color.FromArgb(82, 255, 255, 255), sel ? 2f : 1.2f)) g.DrawEllipse(pen, rect);
        float gap = 11, total = gap * (dots.Length - 1);
        for (int i = 0; i < dots.Length; i++)
        {
            var d = new RectangleF(c.X - total / 2 + i * gap - 3, c.Y - 3, 6, 6); var ink = sel ? Ui.Cream : Color.White;
            if (dots[i]) { using var b = new SolidBrush(ink); g.FillEllipse(b, d); } else { using var pn = new Pen(Color.FromArgb(140, ink)); g.DrawEllipse(pn, d); }
        }
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; Ui.Smooth(g);
        using var p = Ui.Round(new RectangleF(.5f, .5f, Width - 1, Height - 1), 26);
        using (var fill = new SolidBrush(Ui.Panel)) g.FillPath(fill, p);
        var clip = g.Clip; g.SetClip(p, CombineMode.Intersect);
        using (var grid = new Pen(Color.FromArgb(9, 255, 255, 255)))
        { for (int x = 0; x < Width; x += 30) g.DrawLine(grid, x, 0, x, Height); for (int y = 0; y < Height; y += 30) g.DrawLine(grid, 0, y, Width, y); }
        g.Clip = clip;
        using (var pen = new Pen(Ui.Line)) g.DrawPath(pen, p);

        using (var ln = new Pen(Color.FromArgb(50, 255, 255, 255)))
        {
            void Seg(string a, string b) => g.DrawLine(ln, C(a), C(b));
            Seg("topLeft", "bottomLeft"); Seg("topRight", "bottomRight"); Seg("edgeTop", "edgeBottom"); Seg("edgeLeft", "edgeRight");
        }
        var mid = new PointF(Width / 2f, C("edgeLeft").Y);
        using (var pl = new Pen(Color.FromArgb(150, 255, 255, 255))) { g.DrawLine(pl, mid.X - 6, mid.Y, mid.X + 6, mid.Y); g.DrawLine(pl, mid.X, mid.Y - 6, mid.X, mid.Y + 6); }

        // labels
        var pill = new RectangleF(Width / 2f - 90, Height * .045f, 180, 32);
        using (var pp = Ui.Round(pill, 12)) { using var pf = new SolidBrush(Color.FromArgb(10, 255, 255, 255)); g.FillPath(pf, pp); using var pe = new Pen(Ui.Line); g.DrawPath(pe, pp); }
        Ui.DrawGlyph(g, "\uE765", 11, Ui.Text, new RectangleF(pill.X + 10, pill.Y, 28, pill.Height));
        using var f = Ui.Mono(10.5f, FontStyle.Bold); using var small = Ui.Mono(8); using var dim = new SolidBrush(Ui.Dim); using var txt = new SolidBrush(Ui.Text);
        g.DrawString(Engine.TopMode == "keyboard" ? "Keyboard" : "Tracks", f, txt, pill.X + 44, pill.Y + 7);
        g.DrawString("\u25C0  \u25B6", small, dim, pill.Right - 46, pill.Y + 10);
        var ctr = new StringFormat { Alignment = StringAlignment.Center };
        g.DrawString("VOL", f, dim, C("edgeLeft").X + 12, C("edgeLeft").Y - 62, ctr); g.DrawString("\u25B2 \u25BC", small, dim, C("edgeLeft").X + 12, C("edgeLeft").Y - 44, ctr);
        g.DrawString("BRIGHT", f, dim, C("edgeRight").X - 12, C("edgeRight").Y - 62, ctr); g.DrawString("\u25B2 \u25BC", small, dim, C("edgeRight").X - 12, C("edgeRight").Y - 44, ctr);
        g.DrawString("DESKTOPS  \u25C0 \u25B6", f, dim, Width / 2f, Height * .90f, ctr);

        foreach (var k in Edges) { Config.Current.Corners.TryGetValue(k, out var a); Node(g, C(k), 12, k == selected, new[] { (a?.MaxLevel ?? 0) > 0 || a?.Hold != null }); }
        foreach (var k in Corners) { Config.Current.Corners.TryGetValue(k, out var a); Node(g, C(k), 29, k == selected, new[] { a?.Single != null, a?.Double != null, a?.Triple != null, a?.Hold != null }); }
    }

    protected override void OnMouseDown(MouseEventArgs e)
    {
        static double D(Point a, PointF b) => Math.Sqrt((a.X - b.X) * (a.X - b.X) + (a.Y - b.Y) * (a.Y - b.Y));
        foreach (var k in Edges) if (D(e.Location, C(k)) < 20) { selected = k; Invalidate(); Picked?.Invoke(k); return; }
        foreach (var k in Corners) if (D(e.Location, C(k)) < 36) { selected = k; Invalidate(); Picked?.Invoke(k); return; }
    }
}

// ---------- settings window ----------
sealed class SettingsForm : Form
{
    static SettingsForm? instance;
    public static void ShowSingle()
    {
        if (instance == null || instance.IsDisposed) instance = new SettingsForm();
        instance.Show(); instance.Activate(); instance.WindowState = FormWindowState.Normal;
    }

    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
    protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); int on = 1; DwmSetWindowAttribute(Handle, 20, ref on, 4); DwmSetWindowAttribute(Handle, 19, ref on, 4); }

    static readonly Dictionary<string, string> Names = new()
    {
        ["topLeft"] = "TOP LEFT", ["topRight"] = "TOP RIGHT", ["bottomLeft"] = "BOTTOM LEFT", ["bottomRight"] = "BOTTOM RIGHT",
        ["edgeTop"] = "TOP EDGE", ["edgeBottom"] = "BOTTOM EDGE", ["edgeLeft"] = "LEFT EDGE", ["edgeRight"] = "RIGHT EDGE",
        ["threeFinger"] = "3-FINGER TAP", ["fourFinger"] = "4-FINGER TAP",
    };
    static readonly string?[] Types = { null, "app", "url", "shell" };
    static readonly (string, string)[] TypeItems = { ("None", "\uE711"), ("App", "\uE71D"), ("URL", "\uE774"), ("Shell", "\uE756") };
    static readonly (string, string)[] RowTitles = { ("1x Tap", "Single"), ("2x Tap", "Double"), ("3x Tap", "Triple"), ("Hold", "Press & Hold") };

    sealed class Row { public Control[] All = Array.Empty<Control>(); public Dropdown Dd = null!; public FieldBox Box = null!; public IconButton Folder = null!; }

    string selected = "topRight"; bool loading;
    readonly PadView pad = new(); readonly Segmented seg = new(); readonly TrackedLabel subtitle = new(); readonly Header header = new();
    readonly Pill[] fingers = { new(), new() }; readonly Row[] rows = new Row[4];

    SettingsForm()
    {
        try { Icon = Icon.ExtractAssociatedIcon(Environment.ProcessPath!); } catch { }
        Text = "Gessy"; ClientSize = new Size(1180, 620); BackColor = Ui.Bg; ForeColor = Ui.Text;
        StartPosition = FormStartPosition.CenterScreen; FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false; DoubleBuffered = true;

        header.SetBounds(0, 0, 1180, 100); Controls.Add(header);
        var gear = new IconButton { Glyph = "\uE713", Boxed = false, Pt = 14, Bounds = new Rectangle(1098, 38, 36, 36) };
        gear.Click += (_, _) =>
        {
            var m = new ContextMenuStrip { Renderer = new ToolStripProfessionalRenderer(new DarkColors()), ForeColor = Ui.Text, Font = Ui.Mono(11), ShowImageMargin = false };
            m.Items.Add("Open config file", null, (_, _) => { Config.Current.Save(); System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(Config.FilePath) { UseShellExecute = true }); });
            m.Items.Add("Reload config", null, (_, _) => { Config.Reload(); Select(selected); });
            m.Show(gear, new Point(0, gear.Height + 4));
        };
        Controls.Add(gear);

        pad.SetBounds(44, 104, 456, 410); Controls.Add(pad);
        Controls.Add(new TrackedLabel { Caption = "Pick a Node", Fnt = Ui.Mono(10.5f), Color = Color.FromArgb(200, 200, 200), Bounds = new Rectangle(92, 548, 150, 20) });
        for (int i = 0; i < 2; i++)
        {
            int n = i; fingers[i].Caption = i == 0 ? "3-Finger Tap" : "4-Finger Tap"; fingers[i].SetBounds(252 + i * 130, 537, 122, 40);
            fingers[i].Click += (_, _) => Select(n == 0 ? "threeFinger" : "fourFinger"); Controls.Add(fingers[i]);
        }
        Controls.Add(new Rule { Bounds = new Rectangle(524, 108, 1, 460) });

        Controls.Add(new TrackedLabel { Caption = "PROGRAM", Fnt = Ui.Mono(22, FontStyle.Bold), Spacing = 11, Bounds = new Rectangle(552, 98, 420, 40) });
        subtitle.Fnt = Ui.Mono(8.5f); subtitle.Color = Ui.Dim; subtitle.Spacing = 3.6f; subtitle.Bounds = new Rectangle(553, 144, 580, 18); Controls.Add(subtitle);
        Controls.Add(new Rule { Bounds = new Rectangle(552, 176, 576, 1) });
        seg.Items = new[] { ("Top Right", "topRight"), ("Top Left", "topLeft"), ("Bottom Right", "bottomRight"), ("Bottom Left", "bottomLeft") };
        seg.Bounds = new Rectangle(552, 192, 576, 48); Controls.Add(seg);

        pad.Picked += Select; seg.Picked += Select;

        for (int i = 0; i < 4; i++)
        {
            int y = 268 + i * 70, idx = i; var r = new Row();
            var icon = new IconButton { Glyph = "\uE7C9", Pt = 13, Bounds = new Rectangle(552, y + 4, 40, 40), Cursor = Cursors.Default };
            var t1 = new TrackedLabel { Caption = RowTitles[i].Item1, Fnt = Ui.Mono(11.5f, FontStyle.Bold), Bounds = new Rectangle(608, y + 6, 100, 22) };
            var t2 = new TrackedLabel { Caption = RowTitles[i].Item2, Fnt = Ui.Mono(8.5f), Color = Ui.Dim, Spacing = .5f, Bounds = new Rectangle(608, y + 28, 102, 18) };
            var div = new Rule { Bounds = new Rectangle(712, y + 4, 1, 40) };
            r.Dd = new Dropdown { Items = TypeItems, Bounds = new Rectangle(728, y + 2, 124, 44) };
            r.Box = new FieldBox { Bounds = new Rectangle(864, y + 2, 214, 44) };
            r.Folder = new IconButton { Glyph = "\uE838", Pt = 12, Bounds = new Rectangle(1086, y + 2, 42, 44) };
            var hair = new Rule { Bounds = new Rectangle(552, y + 58, 576, 1) };
            r.All = i < 3 ? new Control[] { icon, t1, t2, div, r.Dd, r.Box, r.Folder, hair } : new Control[] { icon, t1, t2, div, r.Dd, r.Box, r.Folder };
            Controls.AddRange(r.All);
            r.Dd.Changed += _ => { Refresh(idx); Commit(); };
            r.Box.Box.TextChanged += (_, _) => { Refresh(idx); Commit(); };
            r.Folder.Click += (_, _) => { using var pick = new AppPicker(); if (pick.ShowDialog(this) == DialogResult.OK && pick.Chosen != null) r.Box.Box.Text = pick.Chosen; };
            rows[i] = r;
        }
        Controls.Add(new Rule { Bounds = new Rectangle(552, 556, 576, 1) });
        Controls.Add(new TrackedLabel { Caption = ">_   app name  \u00B7  link  \u00B7  terminal command", Fnt = Ui.Mono(9.5f), Color = Ui.Dim, Spacing = .8f, Bounds = new Rectangle(556, 574, 560, 18) });
        Select("topRight");
    }

    public void Select(string key)
    {
        loading = true; selected = key; pad.Selected = key;
        seg.SelectedKey = PadView.Corners.Contains(key) ? key : null;
        fingers[0].Selected = key == "threeFinger"; fingers[1].Selected = key == "fourFinger";
        subtitle.Caption = PadView.Corners.Contains(key) ? "ASSIGN ACTIONS TO A TRACKPAD GESTURE" : Names[key] + "  \u00B7  ASSIGN ACTIONS"; subtitle.Invalidate();
        Config.Current.Corners.TryGetValue(key, out var acts);
        bool finger = key.EndsWith("Finger");
        for (int i = 0; i < 4; i++)
        {
            var a = i == 3 ? acts?.Hold : acts?.Action(i + 1);
            rows[i].Dd.Selected = Math.Max(0, Array.IndexOf(Types, a?.Type));
            rows[i].Box.Box.Text = a?.Value ?? "";
            Refresh(i);
        }
        foreach (var c in rows[3].All) c.Visible = !finger;
        loading = false;
        if (!finger) Refresh(3);
    }

    void Refresh(int i)
    {
        var r = rows[i]; var t = Types[r.Dd.Selected];
        r.Box.Box.Enabled = t != null;
        r.Box.Placeholder = t switch { "app" => "App name", "url" => "https://...", "shell" => "command", _ => "" };
        r.Folder.Visible = t == "app" && !(i == 3 && selected.EndsWith("Finger"));
        r.Box.Glyph = t switch { "app" => "\uE71D", "url" => "\uE774", "shell" => "\uE756", _ => "" };
        r.Box.Icon = null;
        if (t == "app" && File.Exists(r.Box.Box.Text)) { try { using var ic = Icon.ExtractAssociatedIcon(r.Box.Box.Text); r.Box.Icon = ic?.ToBitmap(); } catch { } }
        r.Box.Invalidate();
    }

    void Commit()
    {
        if (loading) return;
        var acts = new CornerActions();
        for (int i = 0; i < 4; i++)
        {
            var t = Types[rows[i].Dd.Selected]; var v = rows[i].Box.Box.Text.Trim();
            if (t == null || v.Length == 0) continue;
            var a = new CornerAction { Type = t, Value = v };
            switch (i) { case 0: acts.Single = a; break; case 1: acts.Double = a; break; case 2: acts.Triple = a; break; default: acts.Hold = a; break; }
        }
        Config.Current.Corners[selected] = acts; Config.Current.Save();
        pad.Invalidate(); header.Dot = Ui.Cream; header.Invalidate();
        var t0 = new System.Windows.Forms.Timer { Interval = 600 };
        t0.Tick += (_, _) => { t0.Stop(); t0.Dispose(); header.Dot = Ui.Green; header.Invalidate(); };
        t0.Start();
    }
}

/// Searchable list of installed apps (like the Start menu), plus a "browse for file" fallback.
sealed class AppPicker : Form
{
    public string? Chosen;
    readonly ListBox list = new(); readonly TextBox search = new(); List<AppCatalog.Entry> all = new();

    public AppPicker()
    {
        Text = "Pick an app"; ClientSize = new Size(380, 480); BackColor = Color.Black; ForeColor = Color.White;
        StartPosition = FormStartPosition.CenterParent; FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false; MinimizeBox = false;
        Font = new Font("Consolas", 10f);
        search.SetBounds(12, 12, 356, 26); search.BackColor = Color.FromArgb(20, 20, 20); search.ForeColor = Color.White; search.BorderStyle = BorderStyle.FixedSingle;
        list.SetBounds(12, 48, 356, 372); list.BackColor = Color.FromArgb(10, 10, 10); list.ForeColor = Color.White; list.BorderStyle = BorderStyle.FixedSingle;
        var file = new Button { Text = "BROWSE FOR A FILE...", Bounds = new Rectangle(12, 432, 170, 34), FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(30, 30, 30), ForeColor = Color.White };
        var ok = new Button { Text = "SELECT", Bounds = new Rectangle(268, 432, 100, 34), FlatStyle = FlatStyle.Flat, BackColor = Color.White, ForeColor = Color.Black };
        file.FlatAppearance.BorderColor = Color.Gray; ok.FlatAppearance.BorderColor = Color.White;
        Controls.AddRange(new Control[] { search, list, file, ok });
        AcceptButton = ok;

        list.Items.Add("Loading apps...");
        all = AppCatalog.Cached().ToList();
        if (all.Count > 0) Fill();
        if (all.Count == 0 || AppCatalog.NeedsRefresh)
            Task.Run(AppCatalog.Refresh).ContinueWith(t => { if (IsDisposed) return; BeginInvoke(() => { if (t.Result.Count > 0) { all = t.Result; Fill(); } }); });

        search.TextChanged += (_, _) => Fill();
        list.DoubleClick += (_, _) => Pick();
        ok.Click += (_, _) => Pick();
        file.Click += (_, _) =>
        {
            using var dlg = new OpenFileDialog { Filter = "Programs|*.exe;*.lnk;*.bat|All files|*.*" };
            if (dlg.ShowDialog(this) == DialogResult.OK) { Chosen = dlg.FileName; DialogResult = DialogResult.OK; }
        };
        Shown += (_, _) => search.Focus();
    }
    void Fill()
    {
        var q = search.Text.Trim();
        list.BeginUpdate(); list.Items.Clear();
        foreach (var e in all.Where(e => q.Length == 0 || e.Name.Contains(q, StringComparison.OrdinalIgnoreCase))) list.Items.Add(e.Name);
        if (list.Items.Count > 0) list.SelectedIndex = 0;
        list.EndUpdate();
    }
    void Pick()
    {
        if (list.SelectedItem is string name && all.Any(e => e.Name == name)) { Chosen = name; DialogResult = DialogResult.OK; }
    }
}
