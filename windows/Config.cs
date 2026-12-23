using System.Text.Json;
using System.Text.Json.Serialization;

namespace Gessy;

public class CornerAction { public string Type { get; set; } = ""; public string Value { get; set; } = ""; }

/// What a spot on the trackpad does on 1, 2, 3 taps or a press-and-hold.
public class CornerActions
{
    public CornerAction? Single { get; set; }
    public CornerAction? Double { get; set; }
    public CornerAction? Triple { get; set; }
    public CornerAction? Hold { get; set; }
    public CornerAction? Action(int taps) => taps switch { 1 => Single, 2 => Double, 3 => Triple, _ => null };
    [JsonIgnore] public int MaxLevel => Triple != null ? 3 : Double != null ? 2 : Single != null ? 1 : 0;
}

public class Config
{
    public double EdgeWidth { get; set; } = 0.10;
    public double CornerSize { get; set; } = 0.18;
    public double DoubleTapInterval { get; set; } = 0.45;
    public double VolumeGain { get; set; } = 1.4;
    public double BrightnessGain { get; set; } = 1.4;
    public double HoldTime { get; set; } = 0.6;
    public double TypingGuard { get; set; } = 1.0;
    public double KeyboardGain { get; set; } = 1.4;
    public string TopSwipe { get; set; } = "auto";        // "auto" (keyboard backlight on ASUS, else media tracks) | "keyboard" | "media" | "none"
    public string BottomSwipe { get; set; } = "desktops"; // "desktops" | "none"
    public bool SuppressCornerClicks { get; set; } = true;
    public bool PalmByConfidence { get; set; } = false;   // treat Windows "low confidence" contacts as palms (can swallow genuine edge touches)
    public bool Debug { get; set; } = false;               // write %APPDATA%\Gessy\gessy.log
    public Dictionary<string, CornerActions> Corners { get; set; } = new()
    {
        ["topLeft"]     = new() { Double = new() { Type = "app", Value = "msedge" } },
        ["topRight"]    = new() { Double = new() { Type = "url", Value = "outlookcal:" } },
        ["bottomLeft"]  = new() { Double = new() { Type = "app", Value = "wt" } },
        ["bottomRight"] = new() { Double = new() { Type = "url", Value = "ms-settings:" } },
    };

    static readonly JsonSerializerOptions Opts = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true,
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };

    public static string Dir => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Gessy");
    public static string FilePath => Path.Combine(Dir, "config.json");
    public static Config Current { get; private set; } = Load();

    public static Config Load()
    {
        try { if (File.Exists(FilePath)) return JsonSerializer.Deserialize<Config>(File.ReadAllText(FilePath), Opts) ?? new Config(); }
        catch { /* corrupt file: fall back to defaults without overwriting it */ return new Config(); }
        var c = new Config(); c.Save(); return c;
    }
    public static void Reload() => Current = Load();
    public void Save()
    {
        Directory.CreateDirectory(Dir);
        File.WriteAllText(FilePath, JsonSerializer.Serialize(this, Opts));
    }
}
