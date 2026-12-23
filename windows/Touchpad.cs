using System.Runtime.InteropServices;
using static Gessy.Native;

namespace Gessy;

/// Reads a Windows Precision Touchpad through Raw Input (message-only window, no polling).
sealed class TouchpadReader : NativeWindow
{
    public event Action<int, double, double, bool>? Frame;   // finger count, x, y (0..1, y up), palm
    public long LastKeyTick;                                  // Environment.TickCount64 of the last real key press
    public int DeviceCount => devs.Count(d => d.Value.Ok);

    sealed class Dev
    {
        public IntPtr Pre; public bool Ok, HasConfidence;
        public List<ushort> Links = new();
        public int XMin, XMax, YMin, YMax;
        public int Remaining;
        public List<(double x, double y, bool tip, bool conf)> Cur = new();
    }
    readonly Dictionary<IntPtr, Dev> devs = new();
    IntPtr buf = Marshal.AllocHGlobal(4096); uint bufSize = 4096;
    static readonly uint HeaderSize = (uint)(IntPtr.Size == 8 ? 24 : 16);

    public TouchpadReader()
    {
        CreateHandle(new CreateParams { Parent = new IntPtr(-3) });   // HWND_MESSAGE
        var reg = new[]
        {
            new RAWINPUTDEVICE { UsagePage = 0x0D, Usage = 0x05, Flags = RIDEV_INPUTSINK, Target = Handle },  // touchpad
            new RAWINPUTDEVICE { UsagePage = 0x01, Usage = 0x06, Flags = RIDEV_INPUTSINK, Target = Handle },  // keyboard (typing guard)
        };
        RegisterRawInputDevices(reg, (uint)reg.Length, (uint)Marshal.SizeOf<RAWINPUTDEVICE>());
    }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x00FF) { try { OnInput(m.LParam); } catch { /* never let a bad report kill the loop */ } }
        base.WndProc(ref m);
    }

    void OnInput(IntPtr hRaw)
    {
        uint size = 0;
        GetRawInputData(hRaw, RID_INPUT, IntPtr.Zero, ref size, HeaderSize);
        if (size == 0) return;
        if (size > bufSize) { Marshal.FreeHGlobal(buf); buf = Marshal.AllocHGlobal((int)size); bufSize = size; }
        if (GetRawInputData(hRaw, RID_INPUT, buf, ref size, HeaderSize) == uint.MaxValue) return;

        int type = Marshal.ReadInt32(buf, 0);
        IntPtr dev = Marshal.ReadIntPtr(buf, 8);
        if (type == 1) { if (dev != IntPtr.Zero) LastKeyTick = Environment.TickCount64; return; }  // ignore our own injected keys
        if (type != 2) return;

        int sizeHid = Marshal.ReadInt32(buf, (int)HeaderSize), count = Marshal.ReadInt32(buf, (int)HeaderSize + 4);
        if (sizeHid <= 0) return;
        var d = GetDev(dev);
        if (!d.Ok) return;
        for (int i = 0; i < count; i++)
        {
            var rep = new byte[sizeHid];
            Marshal.Copy(buf + (int)HeaderSize + 8 + i * sizeHid, rep, 0, sizeHid);
            Parse(d, rep);
        }
    }

    Dev GetDev(IntPtr h)
    {
        if (devs.TryGetValue(h, out var d)) return d;
        d = new Dev(); devs[h] = d;
        uint sz = 0;
        GetRawInputDeviceInfo(h, RIDI_PREPARSEDDATA, IntPtr.Zero, ref sz);
        if (sz == 0) return d;
        d.Pre = Marshal.AllocHGlobal((int)sz);   // kept for the life of the app
        if (GetRawInputDeviceInfo(h, RIDI_PREPARSEDDATA, d.Pre, ref sz) == uint.MaxValue) return d;
        if (HidP_GetCaps(d.Pre, out var caps) != HIDP_STATUS_SUCCESS) return d;

        var vc = new HIDP_VALUE_CAPS[caps.NumberInputValueCaps]; ushort vl = (ushort)vc.Length;
        if (vl == 0 || HidP_GetValueCaps(0, vc, ref vl, d.Pre) != HIDP_STATUS_SUCCESS) return d;
        bool haveY = false;
        for (int i = 0; i < vl; i++)
        {
            if (vc[i].UsagePage != 0x01) continue;
            if (vc[i].Usage == 0x30 && !d.Links.Contains(vc[i].LinkCollection)) { d.Links.Add(vc[i].LinkCollection); d.XMin = vc[i].LogicalMin; d.XMax = vc[i].LogicalMax; }
            if (vc[i].Usage == 0x31) { d.YMin = vc[i].LogicalMin; d.YMax = vc[i].LogicalMax; haveY = true; }
        }
        d.Links.Sort();
        if (d.Links.Count == 0 || !haveY || d.XMax <= d.XMin || d.YMax <= d.YMin) return d;

        var bc = new HIDP_VALUE_CAPS[caps.NumberInputButtonCaps]; ushort bl = (ushort)bc.Length;
        if (bl > 0 && HidP_GetButtonCaps(0, bc, ref bl, d.Pre) == HIDP_STATUS_SUCCESS)
            for (int i = 0; i < bl; i++)
                if (bc[i].UsagePage == 0x0D && (bc[i].IsRange != 0 ? bc[i].Usage <= 0x47 && 0x47 <= bc[i].UsageMax : bc[i].Usage == 0x47))
                    d.HasConfidence = true;
        d.Ok = true;
        Log.Write($"touchpad ready: fingerSlots={d.Links.Count} x={d.XMin}..{d.XMax} y={d.YMin}..{d.YMax} confidence={d.HasConfidence}");
        return d;
    }

    void Parse(Dev d, byte[] rep)
    {
        uint len = (uint)rep.Length;
        bool hasCount = HidP_GetUsageValue(0, 0x0D, 0, 0x54, out uint cnt, d.Pre, rep, len) == HIDP_STATUS_SUCCESS;
        if (hasCount && cnt > 0) { d.Remaining = (int)cnt; d.Cur.Clear(); }
        else if (hasCount && cnt == 0 && d.Remaining == 0) { d.Cur.Clear(); Emit(d); return; }

        foreach (var link in d.Links)
        {
            if (d.Remaining <= 0) break;
            if (HidP_GetUsageValue(0, 0x01, link, 0x30, out uint x, d.Pre, rep, len) != HIDP_STATUS_SUCCESS) continue;
            if (HidP_GetUsageValue(0, 0x01, link, 0x31, out uint y, d.Pre, rep, len) != HIDP_STATUS_SUCCESS) continue;
            var usages = new ushort[16]; uint ul = 16;
            HidP_GetUsages(0, 0x0D, link, usages, ref ul, d.Pre, rep, len);
            bool tip = false, conf = !d.HasConfidence;
            for (int i = 0; i < ul; i++) { if (usages[i] == 0x42) tip = true; if (usages[i] == 0x47) conf = true; }
            d.Cur.Add(((x - d.XMin) / (double)(d.XMax - d.XMin), 1.0 - (y - d.YMin) / (double)(d.YMax - d.YMin), tip, conf));
            d.Remaining--;
        }
        if (d.Remaining <= 0) Emit(d);
    }

    void Emit(Dev d)
    {
        int n = 0; double x = 0, y = 0; bool palm = false;
        foreach (var f in d.Cur)
        {
            if (!f.tip) continue;
            if (!f.conf && Config.Current.PalmByConfidence) palm = true;
            if (n == 0) { x = f.x; y = f.y; }
            n++;
        }
        Frame?.Invoke(n, x, y, palm);
    }
}
