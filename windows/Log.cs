namespace Gessy;

/// Optional diagnostics: set "debug": true in config.json, reproduce the problem, then read %APPDATA%\Gessy\gessy.log
static class Log
{
    static readonly string File_ = Path.Combine(Config.Dir, "gessy.log");
    public static void Write(string msg)
    {
        if (!Config.Current.Debug) return;
        try
        {
            Directory.CreateDirectory(Config.Dir);
            var fi = new FileInfo(File_); if (fi.Exists && fi.Length > 1_000_000) fi.Delete();
            File.AppendAllText(File_, $"{DateTime.Now:HH:mm:ss.fff}  {msg}\n");
        }
        catch { }
    }
}
