using System.Drawing.Drawing2D;
using static Gessy.Native;

namespace Gessy;

static class Program
{
    static IntPtr mouseHook; static LowLevelProc? hookProc;

    [STAThread]
    static void Main(string[] args)
    {
        using var mutex = new Mutex(true, "Gessy.SingleInstance", out bool first);
        var show = new EventWaitHandle(false, EventResetMode.AutoReset, "Gessy.ShowSettings");
        if (!first) { show.Set(); return; }   // already running: just open its settings window

        ApplicationConfiguration.Initialize();
        var engine = new Engine();
        var pad = new TouchpadReader();
        engine.SecondsSinceKey = () => (Environment.TickCount64 - pad.LastKeyTick) / 1000.0;
        pad.Frame += engine.OnFrame;

        if (args.Contains("--check"))
        {
            MessageBox.Show($"Precision touchpads: {pad.DeviceCount} (listed after first touch)\nVolume: {Controls.GetVolume()?.ToString("P0") ?? "n/a"}\nBrightness: {Controls.GetBrightness()?.ToString("P0") ?? "n/a"}\nASUS keyboard backlight: {(AsusKeyboard.Available ? "found, level " + AsusKeyboard.GetLevel() : "NOT found (win32 error " + AsusKeyboard.OpenError + ")")}\nTop swipe mode: {Engine.TopMode}\nConfig: {Config.FilePath}", "Gessy check");
        }

        // swallow the tap-to-click that a corner tap generates
        hookProc = (code, w, l) =>
        {
            int msg = (int)w;
            if (code >= 0 && (msg == 0x201 || msg == 0x202 || msg == 0x204 || msg == 0x205) && Environment.TickCount64 / 1000.0 < Engine.SuppressClicksUntil)
                return (IntPtr)1;
            return CallNextHookEx(mouseHook, code, w, l);
        };
        mouseHook = SetWindowsHookEx(14, hookProc, GetModuleHandle(null), 0);

        if (AppCatalog.NeedsRefresh) Task.Run(AppCatalog.Refresh);   // so app names resolve and the picker opens instantly

        var menu = new ContextMenuStrip();
        menu.Items.Add("Settings...", null, (_, _) => SettingsForm.ShowSingle());
        var enabled = new ToolStripMenuItem("Enabled") { Checked = true, CheckOnClick = true };
        enabled.CheckedChanged += (_, _) => engine.Enabled = enabled.Checked;
        menu.Items.Add(enabled);
        menu.Items.Add("Open config file", null, (_, _) => { Config.Current.Save(); System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(Config.FilePath) { UseShellExecute = true }); });
        menu.Items.Add("Reload config", null, (_, _) => Config.Reload());
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("Quit Gessy", null, (_, _) => Application.Exit());

        Icon appIcon;
        try { appIcon = Icon.ExtractAssociatedIcon(Environment.ProcessPath!) ?? MakeIcon(); } catch { appIcon = MakeIcon(); }
        var tray = new NotifyIcon { Icon = appIcon, Text = "Gessy", Visible = true, ContextMenuStrip = menu };
        tray.DoubleClick += (_, _) => SettingsForm.ShowSingle();

        var ui = new System.Windows.Forms.Timer { Interval = 100 };   // wakes only to check the "open settings" signal
        ui.Tick += (_, _) => { if (show.WaitOne(0)) SettingsForm.ShowSingle(); };
        ui.Start();

        Application.ApplicationExit += (_, _) => { engine.End(); tray.Visible = false; if (mouseHook != IntPtr.Zero) UnhookWindowsHookEx(mouseHook); };
        Application.Run();
    }

    static Icon MakeIcon()
    {
        using var bmp = new Bitmap(32, 32);
        using (var g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using var bg = new LinearGradientBrush(new Rectangle(1, 1, 30, 30), Color.FromArgb(90, 90, 90), Color.Black, 90f);
            g.FillEllipse(bg, 1, 1, 30, 30); g.DrawEllipse(Pens.White, 1, 1, 30, 30);
            g.FillEllipse(Brushes.White, 11, 6, 10, 6);
            g.FillEllipse(Brushes.Silver, 12, 17, 8, 8);
        }
        return Icon.FromHandle(bmp.GetHicon());
    }
}
