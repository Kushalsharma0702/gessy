using System.Drawing.Drawing2D;

namespace Gessy;

/// Black, 3D settings window: pick a corner / edge / finger-tap node, assign 1x/2x/3x/hold actions.
sealed class SettingsForm : Form
{
    static SettingsForm? instance;
    public static void ShowSingle()
    {
        if (instance == null || instance.IsDisposed) instance = new SettingsForm();
        instance.Show(); instance.Activate(); instance.WindowState = FormWindowState.Normal;
    }

    static readonly string[] Corners = { "topLeft", "topRight", "bottomLeft", "bottomRight" };
    static readonly string[] Edges = { "edgeTop", "edgeBottom", "edgeLeft", "edgeRight" };
    static readonly Dictionary<string, string> Names = new()
    {
        ["topLeft"] = "TOP LEFT", ["topRight"] = "TOP RIGHT", ["bottomLeft"] = "BOTTOM LEFT", ["bottomRight"] = "BOTTOM RIGHT",
        ["edgeTop"] = "TOP EDGE", ["edgeBottom"] = "BOTTOM EDGE", ["edgeLeft"] = "LEFT EDGE", ["edgeRight"] = "RIGHT EDGE",
        ["threeFinger"] = "3-FINGER TAP", ["fourFinger"] = "4-FINGER TAP",
    };
    static readonly string[] RowNames = { "1x TAP  //  SINGLE", "2x TAP  //  DOUBLE", "3x TAP  //  TRIPLE", "HOLD  //  PRESS & HOLD" };
    static readonly string?[] Types = { null, "app", "url", "shell" };

    string selected = "topRight";
    readonly Pad pad;
    readonly Label heading = new();
    readonly ComboBox[] combos = new ComboBox[4];
    readonly TextBox[] boxes = new TextBox[4];
    readonly Button[] browses = new Button[4];
    readonly Control[][] rowControls = new Control[4][];
    readonly Button[] fingerBtns = new Button[2];
    bool loading;

    SettingsForm()
    {
        Text = "Gessy"; ClientSize = new Size(920, 560); BackColor = Color.Black; ForeColor = Color.White;
        StartPosition = FormStartPosition.CenterScreen; FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
        Font = new Font("Consolas", 10f); DoubleBuffered = true;

        Controls.Add(new Label { Text = "GESSY", Font = new Font("Consolas", 30f, FontStyle.Bold), AutoSize = true, Location = new Point(34, 20), ForeColor = Color.White });
        Controls.Add(new Label { Text = "TRACKPAD GESTURE MATRIX", AutoSize = true, Location = new Point(40, 78), ForeColor = Color.FromArgb(120, 120, 120) });

        pad = new Pad(this) { Location = new Point(26, 112), Size = new Size(450, 360) };
        Controls.Add(pad);
        Controls.Add(new Label { Text = "> PICK A NODE", AutoSize = true, Location = new Point(38, 500), ForeColor = Color.FromArgb(120, 120, 120) });
        for (int i = 0; i < 2; i++)
        {
            int n = i;
            var b = Flat(i == 0 ? "3-FINGER TAP" : "4-FINGER TAP", new Rectangle(230 + i * 124, 492, 116, 28));
            b.Click += (_, _) => Select(n == 0 ? "threeFinger" : "fourFinger");
            fingerBtns[i] = b; Controls.Add(b);
        }

        var panel = new Panel { Location = new Point(500, 56), Size = new Size(390, 440), BackColor = Color.FromArgb(14, 14, 14) };
        panel.Paint += (_, e) =>
        {
            using var br = new LinearGradientBrush(panel.ClientRectangle, Color.FromArgb(32, 32, 32), Color.FromArgb(6, 6, 6), 90f);
            e.Graphics.FillRectangle(br, panel.ClientRectangle);
            using var pen = new Pen(Color.FromArgb(60, 255, 255, 255)); e.Graphics.DrawRectangle(pen, 0, 0, panel.Width - 1, panel.Height - 1);
            using var hi = new Pen(Color.FromArgb(140, 255, 255, 255)); e.Graphics.DrawLine(hi, 1, 0, panel.Width - 2, 0);
        };
        Controls.Add(panel);
        heading.AutoSize = true; heading.UseMnemonic = false; heading.Font = new Font("Consolas", 12.5f, FontStyle.Bold); heading.Location = new Point(20, 18);
        heading.BackColor = Color.Transparent; panel.Controls.Add(heading);

        for (int i = 0; i < 4; i++)
        {
            int top = 66 + i * 90, row = i;
            var lab = new Label { Text = RowNames[i], UseMnemonic = false, AutoSize = true, Location = new Point(20, top), ForeColor = Color.Silver, BackColor = Color.Transparent };
            var cb = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(24, 24, 24), ForeColor = Color.White, Location = new Point(20, top + 26), Width = 112 };
            cb.Items.AddRange(new object[] { "- NONE", "APP", "URL", "SHELL" });
            var tb = new TextBox { BorderStyle = BorderStyle.FixedSingle, BackColor = Color.Black, ForeColor = Color.White, Location = new Point(140, top + 26), Width = 150, Font = new Font("Consolas", 10f) };
            var br = Flat("APPS", new Rectangle(298, top + 24, 72, 28));
            cb.SelectedIndexChanged += (_, _) => { Refresh(row); Commit(); };
            tb.TextChanged += (_, _) => Commit();
            br.Click += (_, _) =>
            {
                using var pick = new AppPicker();
                if (pick.ShowDialog(this) == DialogResult.OK && pick.Chosen != null) tb.Text = pick.Chosen;
            };
            combos[i] = cb; boxes[i] = tb; browses[i] = br;
            rowControls[i] = new Control[] { lab, cb, tb, br };
            panel.Controls.AddRange(rowControls[i]);
        }
        panel.Controls.Add(new Label { Text = "app / program path  .  link  .  command", AutoSize = true, Location = new Point(20, 418), ForeColor = Color.FromArgb(90, 90, 90), BackColor = Color.Transparent, Font = new Font("Consolas", 8f) });
        Select("topRight");
    }

    static Button Flat(string text, Rectangle r)
    {
        var b = new Button { Text = text, UseMnemonic = false, Bounds = r, FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(30, 30, 30), ForeColor = Color.White, Font = new Font("Consolas", 8.5f, FontStyle.Bold) };
        b.FlatAppearance.BorderColor = Color.FromArgb(110, 110, 110); b.FlatAppearance.MouseOverBackColor = Color.FromArgb(55, 55, 55);
        return b;
    }

    public string Selected => selected;

    public void Select(string key)
    {
        selected = key; pad.Invalidate();
        heading.Text = Names[key] + "  //  PROGRAM";
        loading = true;
        Config.Current.Corners.TryGetValue(key, out var acts);
        for (int i = 0; i < 4; i++)
        {
            var a = i == 3 ? acts?.Hold : acts?.Action(i + 1);
            combos[i].SelectedIndex = Math.Max(0, Array.IndexOf(Types, a?.Type));
            boxes[i].Text = a?.Value ?? "";
            Refresh(i);
        }
        bool finger = key.EndsWith("Finger");
        foreach (var c in rowControls[3]) c.Visible = !finger;
        for (int i = 0; i < 2; i++) fingerBtns[i].FlatAppearance.BorderColor = (i == 0 ? "threeFinger" : "fourFinger") == key ? Color.White : Color.FromArgb(110, 110, 110);
        loading = false;
    }

    void Refresh(int i)
    {
        bool on = Types[combos[i].SelectedIndex] != null;
        boxes[i].Enabled = on; browses[i].Visible = Types[combos[i].SelectedIndex] == "app" && !(i == 3 && selected.EndsWith("Finger"));
    }

    void Commit()
    {
        if (loading) return;
        var acts = new CornerActions();
        for (int i = 0; i < 4; i++)
        {
            var t = Types[combos[i].SelectedIndex]; var v = boxes[i].Text.Trim();
            if (t == null || v.Length == 0) continue;
            var a = new CornerAction { Type = t, Value = v };
            switch (i) { case 0: acts.Single = a; break; case 1: acts.Double = a; break; case 2: acts.Triple = a; break; default: acts.Hold = a; break; }
        }
        Config.Current.Corners[selected] = acts;
        Config.Current.Save();
        pad.Invalidate();
    }

    // ---------- the trackpad schematic ----------
    sealed class Pad : Control
    {
        readonly SettingsForm owner;
        public Pad(SettingsForm o) { owner = o; DoubleBuffered = true; BackColor = Color.Black; }
        Rectangle Slab => new(18, 14, Width - 36, Height - 48);

        PointF Center(string k)
        {
            var p = Slab;
            return k switch
            {
                "edgeTop" => new(p.Left + p.Width / 2f, p.Top + 48),
                "edgeBottom" => new(p.Left + p.Width / 2f, p.Bottom - 48),
                "edgeLeft" => new(p.Left + 30, p.Top + p.Height / 2f + 14),
                "edgeRight" => new(p.Right - 30, p.Top + p.Height / 2f + 14),
                _ => new(k.EndsWith("Left") ? p.Left + 52 : p.Right - 52, k.StartsWith("top") ? p.Top + 52 : p.Bottom - 52),
            };
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            foreach (var k in Edges) if (Dist(e.Location, Center(k)) < 20) { owner.Select(k); return; }
            foreach (var k in Corners) if (Dist(e.Location, Center(k)) < 36) { owner.Select(k); return; }
        }
        static double Dist(Point a, PointF b) => Math.Sqrt((a.X - b.X) * (a.X - b.X) + (a.Y - b.Y) * (a.Y - b.Y));

        void Sphere(Graphics g, PointF c, float r, bool sel)
        {
            var rect = new RectangleF(c.X - r, c.Y - r, 2 * r, 2 * r);
            using (var sh = new SolidBrush(Color.FromArgb(sel ? 90 : 160, sel ? Color.White : Color.Black)))
                g.FillEllipse(sh, rect.X - (sel ? 4 : 0), rect.Y + (sel ? -4 : r * 0.28f), rect.Width + (sel ? 8 : 0), rect.Height + (sel ? 8 : 0));
            using var path = new GraphicsPath(); path.AddEllipse(rect);
            using var pg = new PathGradientBrush(path)
            {
                CenterPoint = new PointF(c.X - r * 0.35f, c.Y - r * 0.4f),
                CenterColor = sel ? Color.White : Color.FromArgb(150, 150, 150),
                SurroundColors = new[] { sel ? Color.FromArgb(70, 70, 70) : Color.FromArgb(6, 6, 6) },
            };
            g.FillPath(pg, path);
            using (var rim = new Pen(Color.FromArgb(60, 255, 255, 255))) g.DrawEllipse(rim, rect);
            using var gloss = new SolidBrush(Color.FromArgb(sel ? 190 : 95, 255, 255, 255));
            g.FillEllipse(gloss, c.X - r * 0.62f, c.Y - r * 0.62f, r * 0.62f, r * 0.34f);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
            var p = Slab; const int depth = 10;
            using (var wall = Round(new Rectangle(p.X, p.Y + depth, p.Width, p.Height), 30))
            {
                using var wb = new LinearGradientBrush(new Rectangle(p.X, p.Y, p.Width, p.Height + depth), Color.FromArgb(26, 26, 26), Color.Black, 90f);
                g.FillPath(wb, wall); using var wp = new Pen(Color.FromArgb(40, 255, 255, 255)); g.DrawPath(wp, wall);
            }
            using var face = Round(p, 30);
            using (var fb = new LinearGradientBrush(p, Color.FromArgb(54, 54, 54), Color.FromArgb(8, 8, 8), 90f)) g.FillPath(fb, face);
            var clip = g.Clip; g.SetClip(face, CombineMode.Intersect);
            using (var grid = new Pen(Color.FromArgb(14, 255, 255, 255)))
            {
                for (int x = p.Left; x < p.Right; x += 28) g.DrawLine(grid, x, p.Top, x, p.Bottom);
                for (int y = p.Top; y < p.Bottom; y += 28) g.DrawLine(grid, p.Left, y, p.Right, y);
            }
            using (var sheen = new LinearGradientBrush(new Rectangle(p.X, p.Y, p.Width, p.Height / 2), Color.FromArgb(28, 255, 255, 255), Color.Transparent, 90f))
                g.FillRectangle(sheen, p.X, p.Y, p.Width, p.Height / 2);
            g.Clip = clip;
            using (var rim = new Pen(Color.FromArgb(50, 255, 255, 255))) g.DrawPath(rim, face);
            g.SetClip(new Rectangle(p.X, p.Y, p.Width, 36));
            using (var hi = Round(new Rectangle(p.X + 1, p.Y + 1, p.Width - 2, p.Height - 2), 29)) using (var hp = new Pen(Color.FromArgb(140, 255, 255, 255), 1.4f)) g.DrawPath(hp, hi);
            g.ResetClip();

            using var f = new Font("Consolas", 8f, FontStyle.Bold); using var tb = new SolidBrush(Color.FromArgb(115, 255, 255, 255));
            var cen = new StringFormat { Alignment = StringAlignment.Center };
            g.DrawString("VOL\n^ v", f, tb, new RectangleF(p.Left + 6, p.Top + p.Height / 2f - 38, 48, 30), cen);
            g.DrawString("BRIGHT\n^ v", f, tb, new RectangleF(p.Right - 58, p.Top + p.Height / 2f - 38, 52, 30), cen);
            g.DrawString(Engine.TopMode == "keyboard" ? "KEYBOARD  < >" : "TRACKS  < >", f, tb, new RectangleF(p.Left + p.Width / 2f - 80, p.Top + 10, 160, 14), cen);
            g.DrawString("DESKTOPS  < >", f, tb, new RectangleF(p.Left + p.Width / 2f - 80, p.Bottom - 26, 160, 14), cen);

            foreach (var k in Edges)
            {
                bool sel = k == owner.selected; var c = Center(k); Sphere(g, c, 13, sel);
                Config.Current.Corners.TryGetValue(k, out var ca);
                Dot(g, c.X, c.Y, (ca?.MaxLevel ?? 0) > 0 || ca?.Hold != null, sel);
            }
            foreach (var k in Corners)
            {
                bool sel = k == owner.selected; var c = Center(k); Sphere(g, c, 26, sel);
                Config.Current.Corners.TryGetValue(k, out var ca);
                for (int i = 1; i <= 4; i++) Dot(g, c.X - 18 + (i - 1) * 11 + 3, c.Y, (i == 4 ? ca?.Hold : ca?.Action(i)) != null, sel);
            }
        }
        static void Dot(Graphics g, float x, float y, bool on, bool sel)
        {
            var ink = sel ? Color.Black : Color.White; var r = new RectangleF(x - 3, y - 3, 6, 6);
            if (on) { using var b = new SolidBrush(Color.FromArgb(220, ink)); g.FillEllipse(b, r); }
            else { using var pn = new Pen(Color.FromArgb(90, ink)); g.DrawEllipse(pn, r); }
        }
        static GraphicsPath Round(Rectangle r, int rad) => Hud.Round(r, rad);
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
