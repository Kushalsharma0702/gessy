using static Gessy.Native;

namespace Gessy;

enum Mode { Idle, Pending, Volume, Brightness, Top, Bottom, Dead }

/// Gesture state machine — same behaviour as the macOS build.
sealed class Engine
{
    public bool Enabled = true;
    public Func<double> SecondsSinceKey = () => 999;
    public static double SuppressClicksUntil;
    static double Now => Environment.TickCount64 / 1000.0;
    static Config C => Config.Current;
    static double Hyp(double a, double b) => Math.Sqrt(a * a + b * b);

    Mode mode = Mode.Idle;
    double startX, startY, startT, baseX, baseY, startLevel, maxMove;
    bool frozen;
    int prevCount, mfMax; double touchStart, mfX, mfY, mfMove; bool mfBad;
    string? tapTarget; int tapCount; int startKb, lastKb;
    public static string TopMode => C.TopSwipe == "auto" ? (AsusKeyboard.Available ? "keyboard" : "media") : C.TopSwipe;
    System.Windows.Forms.Timer? tapTimer, holdTimer;

    string? Corner(double x, double y)
    {
        double c = C.CornerSize;
        string? h = x < c ? "Left" : x > 1 - c ? "Right" : null;
        string? v = y > 1 - c ? "top" : y < c ? "bottom" : null;
        return h != null && v != null ? v + h : null;
    }
    string? EdgeTarget(double x, double y)
    {
        double e = C.EdgeWidth;
        if (x < e) return "edgeLeft"; if (x > 1 - e) return "edgeRight";
        if (y > 1 - e) return "edgeTop"; if (y < e) return "edgeBottom";
        return null;
    }
    string? Target(double x, double y) => Corner(x, y) ?? EdgeTarget(x, y);

    void Freeze(bool on)
    {
        if (on == frozen) return;
        frozen = on;
        if (on) { GetCursorPos(out var p); var r = new RECT { Left = p.X, Top = p.Y, Right = p.X + 1, Bottom = p.Y + 1 }; ClipCursor(ref r); }
        else ClipCursor(IntPtr.Zero);
    }
    public void End() { StopTimer(ref holdTimer); Freeze(false); mode = Mode.Idle; }

    static void StopTimer(ref System.Windows.Forms.Timer? t) { t?.Stop(); t?.Dispose(); t = null; }

    public void OnFrame(int count, double x, double y, bool palm)
    {
        if (!Enabled) { if (mode != Mode.Idle) End(); return; }
        double now = Now;

        if (count == 0)
        {
            if (mode == Mode.Pending) HandleTap(now);
            else if (mfMax >= 3 && !mfBad && now - touchStart < 0.35 && mfMove < 0.06) RegisterTap(mfMax >= 4 ? "fourFinger" : "threeFinger");
            mfMax = 0; mfMove = 0; mfBad = false; prevCount = 0;
            End(); return;
        }
        if (prevCount == 0) touchStart = now;
        prevCount = count;
        if (palm) { if (mode != Mode.Dead) { Log.Write("palm -> ignored"); Freeze(false); mode = Mode.Dead; } return; }

        double sinceKey = SecondsSinceKey();
        if (mode == Mode.Idle && sinceKey < C.TypingGuard) { Log.Write($"typing guard ({sinceKey:F1}s since key) -> ignored"); mode = Mode.Dead; return; }
        if (mode != Mode.Idle && mode != Mode.Dead && sinceKey < 0.25) { Freeze(false); mode = Mode.Dead; return; }
        if (count >= 3)
        {
            if (mfMax == 0) { mfX = x; mfY = y; mfBad = sinceKey < C.TypingGuard; }
            mfMax = Math.Max(mfMax, count); mfMove = Math.Max(mfMove, Hyp(x - mfX, y - mfY));
        }
        if (count >= 2) { if (mode != Mode.Dead) { Freeze(false); mode = Mode.Dead; } return; }
        if (mode == Mode.Dead) return;

        switch (mode)
        {
            case Mode.Idle:
                startX = x; startY = y; startT = now; maxMove = 0; mode = Mode.Pending;
                Log.Write($"touch start x={x:F2} y={y:F2} target={Target(x, y) ?? "-"}");
                StopTimer(ref holdTimer);
                var t = Target(x, y);
                if (t != null && C.Corners.TryGetValue(t, out var ca) && ca.Hold != null)
                {
                    holdTimer = new() { Interval = Math.Max(100, (int)(C.HoldTime * 1000)) };
                    holdTimer.Tick += (_, _) => { StopTimer(ref holdTimer); HoldFired(t); };
                    holdTimer.Start();
                }
                break;
            case Mode.Pending:
                double dx = x - startX, dy = y - startY;
                maxMove = Math.Max(maxMove, Hyp(dx, dy));
                if (maxMove > 0.03) BeginDrag(x, y, dx, dy);
                break;
            case Mode.Volume:
            {
                double l = Math.Clamp(startLevel + (y - baseY) * C.VolumeGain, 0, 1);
                Controls.SetVolume(l); Hud.Show(l <= 0 ? "Volume - muted" : "Volume", l); break;
            }
            case Mode.Brightness:
            {
                double l = Math.Clamp(startLevel + (y - baseY) * C.BrightnessGain, 0, 1);
                Controls.SetBrightness(l); Hud.Show("Brightness", l); break;
            }
            case Mode.Top when TopMode == "keyboard":
            {
                int lv = (int)Math.Round(Math.Clamp(startKb + (x - baseX) * C.KeyboardGain * 3, 0, 3));
                if (lv != lastKb) { lastKb = lv; AsusKeyboard.SetLevel(lv); }
                Hud.Show("Keyboard backlight", lv / 3.0); break;
            }
            case Mode.Top:
                if (TopMode == "media" && Math.Abs(x - baseX) > 0.25)
                { bool next = x > baseX; Controls.Track(next); Hud.Show(next ? "Next track  >" : "<  Previous track", null); baseX = x; }
                break;
            case Mode.Bottom:
                if (C.BottomSwipe == "desktops" && Math.Abs(x - baseX) > 0.25)
                { bool right = x > baseX; Controls.Desktop(right); Hud.Show(right ? "Next desktop  >" : "<  Previous desktop", null); baseX = x; }
                break;
        }
    }

    void BeginDrag(double x, double y, double dx, double dy)
    {
        double e = C.EdgeWidth; baseX = x; baseY = y;
        Log.Write($"drag begin start=({startX:F2},{startY:F2}) dx={dx:F2} dy={dy:F2} topMode={TopMode}");
        if (Math.Abs(dy) > Math.Abs(dx))
        {
            if (startX < e) { var v = Controls.GetVolume(); if (v != null) { startLevel = v.Value; mode = Mode.Volume; Freeze(true); return; } }
            else if (startX > 1 - e) { var b = Controls.GetBrightness(); if (b != null) { startLevel = b.Value; mode = Mode.Brightness; Freeze(true); return; } }
            Log.Write("vertical drag not on a usable edge (or value unreadable) -> ignored"); mode = Mode.Dead;
        }
        else
        {
            if (startY > 1 - e)
            {
                if (TopMode == "keyboard") { startKb = lastKb = AsusKeyboard.GetLevel() ?? 0; }
                mode = Mode.Top; Freeze(true);
            }
            else if (startY < e) { mode = Mode.Bottom; Freeze(true); }
            else { Log.Write("horizontal drag not on top/bottom edge -> ignored"); mode = Mode.Dead; }
        }
    }

    void HoldFired(string t)
    {
        if (mode != Mode.Pending || maxMove >= 0.03 || !C.Corners.TryGetValue(t, out var ca) || ca.Hold == null) return;
        mode = Mode.Dead;
        SuppressClicksUntil = Now + 0.3;
        Controls.Run(ca.Hold); Hud.Show("Hold: " + ca.Hold.Value, null);
    }

    void HandleTap(double now)
    {
        if (now - startT >= 0.25 || maxMove >= 0.04) return;
        var t = Target(startX, startY);
        if (t == null || !C.Corners.TryGetValue(t, out var ca) || ca.MaxLevel == 0) return;  // unconfigured: let the click through
        if (C.SuppressCornerClicks) SuppressClicksUntil = Now + 0.3;
        RegisterTap(t);
    }

    void RegisterTap(string target)
    {
        if (!C.Corners.TryGetValue(target, out var ca) || ca.MaxLevel == 0) return;
        if (tapTarget != target) { FireTaps(); tapTarget = target; tapCount = 0; }
        tapCount++;
        StopTimer(ref tapTimer);
        if (tapCount >= Math.Min(ca.MaxLevel, 3)) FireTaps();
        else
        {
            tapTimer = new() { Interval = Math.Max(100, (int)(C.DoubleTapInterval * 1000)) };
            tapTimer.Tick += (_, _) => FireTaps();
            tapTimer.Start();
        }
    }

    void FireTaps()
    {
        StopTimer(ref tapTimer);
        var t = tapTarget; int n = tapCount; tapTarget = null; tapCount = 0;
        if (t == null || !C.Corners.TryGetValue(t, out var ca) || ca.Action(n) is not { } a) return;
        Controls.Run(a); Hud.Show($"{n}x {t}: {a.Value}", null);
    }
}
