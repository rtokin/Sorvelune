using System;
using System.IO;
using System.Security;
using System.Text.RegularExpressions;
using Microsoft.Win32;

internal sealed class WallpaperTone
{
    internal const byte Dark = 218;
    internal const byte Light = 234;
    private readonly string file;
    private DateTime nextCheck;
    private DateTime lastWrite;
    private long length = -1;
    private string mode;
    private byte opacity = Light;

    internal WallpaperTone()
    {
        string home = Environment.GetEnvironmentVariable("CODEX_HOME");
        if (String.IsNullOrWhiteSpace(home))
            home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),".codex");
        file = Path.Combine(home,"config.toml");
    }

    internal byte Current()
    {
        DateTime now = DateTime.UtcNow;
        if (now < nextCheck) return opacity;
        nextCheck = now.AddSeconds(1);
        try {
            var info = new FileInfo(file);
            if (!info.Exists || info.Length > 2 * 1024 * 1024) return opacity = Light;
            if (info.LastWriteTimeUtc != lastWrite || info.Length != length) {
                using (var f = new FileStream(file,FileMode.Open,FileAccess.Read,FileShare.ReadWrite | FileShare.Delete))
                using (var reader = new StreamReader(f)) mode = ReadMode(reader);
                lastWrite = info.LastWriteTimeUtc;
                length = info.Length;
            }
            if (mode != "system") return opacity = Resolve(mode,null);
            object value = Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize","AppsUseLightTheme",null);
            return opacity = Resolve(mode,value is int ? (int?)value : null);
        }
        catch (IOException) { return opacity = Light; }
        catch (UnauthorizedAccessException) { return opacity = Light; }
        catch (SecurityException) { return opacity = Light; }
    }

    internal static byte Resolve(string mode, int? appsUseLightTheme)
    {
        return mode == "dark" || (mode == "system" && appsUseLightTheme == 0) ? Dark : Light;
    }

    private static readonly Regex Header = new Regex(@"^\[\s*(desktop|'desktop'|""desktop"")\s*\]$");
    private static readonly Regex Setting = new Regex(@"^(?:(desktop|'desktop'|""desktop"")\s*\.\s*)?(appearanceTheme|'appearanceTheme'|""appearanceTheme"")\s*=\s*(.*)$");

    internal static string ReadMode(TextReader reader)
    {
        char multiline = '\0';
        bool top = true, desktop = false;
        string line;
        while ((line = reader.ReadLine()) != null) {
            string text = Content(line,ref multiline).Trim();
            if (text.Length == 0) continue;
            if (text[0] == '[') {
                top = false; desktop = Header.IsMatch(text);
                continue;
            }
            if (!desktop && !top) continue;
            var setting = Setting.Match(text);
            if (!setting.Success || setting.Groups[1].Success != top) continue;
            string value = setting.Groups[3].Value.Trim();
            foreach (string name in new[] { "dark", "light", "system" })
                if (value == "\"" + name + "\"" || value == "'" + name + "'") return name;
            return null;
        }
        return "system"; // Codex's default when its desktop preference is absent.
    }

    // Only return single-line TOML content. A quoted multiline prompt can contain
    // example settings that must never influence the live appearance.
    private static string Content(string s, ref char multiline)
    {
        char quote = '\0';
        int start = 0;
        for (int i=0; i<s.Length; i++) {
            char c = s[i];
            if ((multiline == '"' || quote == '"') && c == '\\') { i++; continue; }
            bool triple = (c == '"' || c == '\'') && i+2 < s.Length && s[i+1] == c && s[i+2] == c;
            if (multiline != '\0') {
                if (c == multiline && triple) { i+=2; multiline='\0'; start=i+1; }
                continue;
            }
            if (quote != '\0') { if (c == quote) quote='\0'; continue; }
            if (c == '#') return s.Substring(start,i-start);
            if (triple) { multiline=c; i+=2; continue; }
            if (c == '"' || c == '\'') quote=c;
        }
        return multiline == '\0' ? s.Substring(start) : String.Empty;
    }
}
