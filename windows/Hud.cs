using System.Drawing.Drawing2D;

namespace Gessy;

/// Tiny black on-screen indicator. Created on demand, disposed after it fades.
sealed class Hud : Form
{
    static Hud? current;
    string text = ""; double? level;
    readonly System.Windows.Forms.Timer hide = new() { Interval = 1000 };

    public static void Show(string text, double? level)
    {
        current ??= new Hud();
        current.text = text; current.level = level;
        var wa = Screen.PrimaryScreen!.WorkingArea;
        current.Location = new Point(wa.Left + (wa.Width - current.Width) / 2, wa.Bottom - current.Height - 90);
        current.Invalidate();
        if (!current.Visible) current.Show();
        current.hide.Stop(); current.hide.Start();
    }

    Hud()
    {
        FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; TopMost = true; StartPosition = FormStartPosition.Manual;
        BackColor = Color.Black; Size = new Size(260, 70); DoubleBuffered = true;
        hide.Tick += (_, _) => { hide.Stop(); current = null; Close(); Dispose(); };
    }
    protected override bool ShowWithoutActivation => true;
    protected override CreateParams CreateParams { get { var p = base.CreateParams; p.ExStyle |= 0x08000000 | 0x80 | 0x20; return p; } } // NOACTIVATE|TOOLWINDOW|TRANSPARENT

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        using var path = Round(new Rectangle(0, 0, Width - 1, Height - 1), 16);
        using (var br = new LinearGradientBrush(ClientRectangle, Color.FromArgb(38, 38, 38), Color.FromArgb(6, 6, 6), 90f)) g.FillPath(br, path);
        using (var pen = new Pen(Color.FromArgb(70, 255, 255, 255))) g.DrawPath(pen, path);
        using var f = new Font("Consolas", 10.5f, FontStyle.Bold);
        g.DrawString(text.ToUpperInvariant(), f, Brushes.White, 20, 14);
        if (level is double l)
        {
            var bar = new Rectangle(20, 44, Width - 40, 8);
            using var back = Round(bar, 4); g.FillPath(new SolidBrush(Color.FromArgb(50, 255, 255, 255)), back);
            var fill = new Rectangle(bar.X, bar.Y, Math.Max(8, (int)(bar.Width * Math.Clamp(l, 0, 1))), bar.Height);
            using var fp = Round(fill, 4);
            using var fb = new LinearGradientBrush(fill, Color.White, Color.FromArgb(150, 150, 150), 90f); g.FillPath(fb, fp);
        }
    }
    public static GraphicsPath Round(Rectangle r, int rad)
    {
        var p = new GraphicsPath(); int d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
}
