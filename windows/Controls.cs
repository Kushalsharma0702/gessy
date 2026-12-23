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
        }
        catch { }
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

    // ---- run an action ----
    public static void Run(CornerAction a)
    {
        try
        {
            switch (a.Type)
            {
                case "app":
                case "url": Process.Start(new ProcessStartInfo(a.Value) { UseShellExecute = true }); break;
                case "shell": Process.Start(new ProcessStartInfo("cmd.exe", "/c " + a.Value) { CreateNoWindow = true, UseShellExecute = false }); break;
            }
        }
        catch { }
    }
}
