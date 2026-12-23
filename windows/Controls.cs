using System.Diagnostics;
using System.Management;
using System.Runtime.InteropServices;

namespace Gessy;

[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorCom { }

[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator
{
    int EnumAudioEndpoints(int dataFlow, int mask, out IntPtr devices);
    int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
}

[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice
{
    int Activate(ref Guid iid, int clsCtx, IntPtr activationParams, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
}

[ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume
{
    int RegisterControlChangeNotify(IntPtr n);
    int UnregisterControlChangeNotify(IntPtr n);
    int GetChannelCount(out uint c);
    int SetMasterVolumeLevel(float level, ref Guid ctx);
    int SetMasterVolumeLevelScalar(float level, ref Guid ctx);
    int GetMasterVolumeLevel(out float level);
    int GetMasterVolumeLevelScalar(out float level);
    int SetChannelVolumeLevel(uint ch, float level, ref Guid ctx);
    int SetChannelVolumeLevelScalar(uint ch, float level, ref Guid ctx);
    int GetChannelVolumeLevel(uint ch, out float level);
    int GetChannelVolumeLevelScalar(uint ch, out float level);
    int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute, ref Guid ctx);
    int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
}

/// ASUS keyboard backlight through the ASUS System Control Interface driver (\\.\ATKACPI).
/// Present on ASUS Vivobook/Zenbook/TUF/ROG with the ASUS driver installed; levels are 0..3.
static class AsusKeyboard
{
    [System.Runtime.InteropServices.DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sec, uint disp, uint flags, IntPtr tmpl);
    [System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(Microsoft.Win32.SafeHandles.SafeFileHandle h, uint code, byte[] inBuf, int inLen, byte[] outBuf, int outLen, out int returned, IntPtr ov);

    const uint IOCTL = 0x0022240C, DSTS = 0x53545344, DEVS = 0x53564544, KB_BACKLIGHT = 0x00050021;
    static Microsoft.Win32.SafeHandles.SafeFileHandle? handle;
    static bool tried;
    public static int OpenError;
    public static bool Available { get { Open(); return handle is { IsInvalid: false }; } }

    static void Open()
    {
        if (tried) return; tried = true;
        try
        {
            handle = CreateFile(@"\\.\ATKACPI", 0xC0000000, 3, IntPtr.Zero, 3, 0x80, IntPtr.Zero);
            OpenError = handle.IsInvalid ? System.Runtime.InteropServices.Marshal.GetLastWin32Error() : 0;
        }
        catch { }
        Log.Write($"ATKACPI open: {(handle is { IsInvalid: false } ? "ok" : "failed, win32 error " + OpenError)}");
    }
    static byte[]? Call(uint method, byte[] args)
    {
        if (!Available) return null;
        var buf = new byte[8 + args.Length];
        BitConverter.GetBytes(method).CopyTo(buf, 0);
        BitConverter.GetBytes((uint)args.Length).CopyTo(buf, 4);
        args.CopyTo(buf, 8);
        var o = new byte[16];
        bool ok = DeviceIoControl(handle!, IOCTL, buf, buf.Length, o, o.Length, out _, IntPtr.Zero);
        Log.Write($"ATKACPI method {method:X8} ok={ok} out={BitConverter.ToString(o, 0, 8)}");
        return ok ? o : null;
    }
    public static int? GetLevel()
    {
        var o = Call(DSTS, BitConverter.GetBytes(KB_BACKLIGHT));
        return o == null ? null : Math.Clamp(BitConverter.ToInt32(o, 0) & 0x7F, 0, 3);
    }
    public static void SetLevel(int level)
    {
        var a = new byte[8];
        BitConverter.GetBytes(KB_BACKLIGHT).CopyTo(a, 0);
        BitConverter.GetBytes((uint)(0x80 | Math.Clamp(level, 0, 3))).CopyTo(a, 4);
        Call(DEVS, a);
    }
}

/// Installed apps (Start menu list), cached so we can launch by friendly name.
static class AppCatalog
{
    public record Entry(string Name, string Id);
    static string CacheFile => Path.Combine(Config.Dir, "apps.json");
    static List<Entry>? cache;

    public static List<Entry> Cached()
    {
        if (cache != null) return cache;
        try { cache = System.Text.Json.JsonSerializer.Deserialize<List<Entry>>(File.ReadAllText(CacheFile)) ?? new(); }
        catch { cache = new(); }
        return cache;
    }
    public static bool NeedsRefresh => !File.Exists(CacheFile) || DateTime.UtcNow - File.GetLastWriteTimeUtc(CacheFile) > TimeSpan.FromDays(3);

    /// Runs PowerShell's Get-StartApps (1-2 s) — call off the UI thread.
    public static List<Entry> Refresh()
    {
        var list = new List<Entry>();
        try
        {
            var psi = new ProcessStartInfo("powershell.exe", "-NoProfile -NonInteractive -Command \"Get-StartApps | ConvertTo-Json -Compress\"")
            { RedirectStandardOutput = true, UseShellExecute = false, CreateNoWindow = true, StandardOutputEncoding = System.Text.Encoding.UTF8 };
            using var p = Process.Start(psi)!;
            var json = p.StandardOutput.ReadToEnd(); p.WaitForExit();
            using var doc = System.Text.Json.JsonDocument.Parse(json);
            var items = doc.RootElement.ValueKind == System.Text.Json.JsonValueKind.Array ? doc.RootElement.EnumerateArray().ToArray() : new[] { doc.RootElement };
            foreach (var e in items)
                if (e.TryGetProperty("Name", out var n) && e.TryGetProperty("AppID", out var id) && n.GetString() is { Length: > 0 } nm && id.GetString() is { Length: > 0 } ids)
                    list.Add(new Entry(nm, ids));
            list = list.GroupBy(x => x.Name, StringComparer.OrdinalIgnoreCase).Select(g => g.First()).OrderBy(x => x.Name, StringComparer.OrdinalIgnoreCase).ToList();
            Directory.CreateDirectory(Config.Dir);
            File.WriteAllText(CacheFile, System.Text.Json.JsonSerializer.Serialize(list));
            cache = list;
        }
        catch { }
        return list;
    }
    public static string? Find(string name) =>
        Cached().FirstOrDefault(e => e.Name.Equals(name, StringComparison.OrdinalIgnoreCase))?.Id;
}

static class Controls
{
    // ---- volume (Core Audio) ----
    static IAudioEndpointVolume? vol;
    static Guid noCtx = Guid.Empty;

    public static void RefreshAudio()
    {
        try
        {
            var en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCom();
            en.GetDefaultAudioEndpoint(0, 1, out var dev);
            var iid = typeof(IAudioEndpointVolume).GUID;
            dev.Activate(ref iid, 23, IntPtr.Zero, out var o);
            vol = (IAudioEndpointVolume)o;
        }
        catch { vol = null; }
    }
    public static double? GetVolume()
    {
        RefreshAudio();
        if (vol == null) return null;
        vol.GetMasterVolumeLevelScalar(out var v);
        return v;
    }
    public static void SetVolume(double level)
    {
        if (vol == null) return;
        level = Math.Clamp(level, 0, 1);
        vol.SetMasterVolumeLevelScalar((float)level, ref noCtx);
        vol.SetMute(level <= 0, ref noCtx);
    }

    // ---- display brightness (WMI, laptop panels) — applied on a worker so the UI never stalls ----
    static int pendingBrightness = -1; static int brightnessBusy;
    public static double? GetBrightness()
    {
        try
        {
            using var s = new ManagementObjectSearcher(@"root\WMI", "SELECT CurrentBrightness FROM WmiMonitorBrightness");
            foreach (ManagementObject o in s.Get()) return Convert.ToInt32(o["CurrentBrightness"]) / 100.0;
            Log.Write("WMI brightness: no panel reported (external monitor / unsupported)");
        }
        catch (Exception ex) { Log.Write("WMI brightness read failed: " + ex.Message); }
        return null;
    }
    public static void SetBrightness(double level)
    {
        Interlocked.Exchange(ref pendingBrightness, (int)Math.Round(Math.Clamp(level, 0, 1) * 100));
        if (Interlocked.Exchange(ref brightnessBusy, 1) == 1) return;
        Task.Run(() =>
        {
            try
            {
                int last = -1;
                while (true)
                {
                    int want = Interlocked.Exchange(ref pendingBrightness, -1);
                    if (want < 0) break;
                    if (want == last) continue;
                    using var s = new ManagementObjectSearcher(@"root\WMI", "SELECT * FROM WmiMonitorBrightnessMethods");
                    foreach (ManagementObject o in s.Get()) o.InvokeMethod("WmiSetBrightness", new object[] { (uint)1, (byte)want });
                    last = want;
                }
            }
            catch { }
            finally { Interlocked.Exchange(ref brightnessBusy, 0); }
        });
    }

    // ---- keys ----
    public static void Chord(params byte[] keys)
    {
        foreach (var k in keys) Native.keybd_event(k, 0, 0, UIntPtr.Zero);
        foreach (var k in keys.Reverse()) Native.keybd_event(k, 0, 2, UIntPtr.Zero);
    }
    public static void Desktop(bool right) => Chord(0x11, 0x5B, right ? (byte)0x27 : (byte)0x25);   // Ctrl+Win+←/→
    public static void Track(bool next) => Chord(next ? (byte)0xB0 : (byte)0xB1);                     // media next / prev

    static void LaunchApp(string v)
    {
        bool direct = v.StartsWith("shell:", StringComparison.OrdinalIgnoreCase) || v.Contains('\\') || v.Contains(':') || v.EndsWith(".exe", StringComparison.OrdinalIgnoreCase);
        var id = direct ? null : AppCatalog.Find(v);
        if (id != null) Process.Start(new ProcessStartInfo("explorer.exe", "shell:AppsFolder\\" + id) { UseShellExecute = true });
        else Process.Start(new ProcessStartInfo(v) { UseShellExecute = true });
    }

    // ---- run an action ----
    public static void Run(CornerAction a)
    {
        try
        {
            switch (a.Type)
            {
                case "app": LaunchApp(a.Value); break;
                case "url": Process.Start(new ProcessStartInfo(a.Value) { UseShellExecute = true }); break;
                case "shell": Process.Start(new ProcessStartInfo("cmd.exe", "/c " + a.Value) { CreateNoWindow = true, UseShellExecute = false }); break;
            }
        }
        catch { }
    }
}
