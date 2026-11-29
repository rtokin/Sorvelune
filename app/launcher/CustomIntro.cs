using System.Text.Json;

internal static class CustomIntro
{
    internal static string Folder => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Sorvelune", "WindowsKit", "custom");

    internal static string? Video()
    {
        try
        {
            var marker = new FileInfo(Path.Combine(Folder, "video.txt"));
            if (!marker.Exists || marker.Length > 16) return null;
            var extension = File.ReadAllText(marker.FullName).Trim();
            if (extension is not ("mp4" or "webm")) return null;
            var video = new FileInfo(Path.Combine(Folder, "intro." + extension));
            return video.Exists && video.Length is > 0 and <= 134217728 ? video.Name : null;
        }
        catch (IOException) { return null; }
        catch (UnauthorizedAccessException) { return null; }
    }

    internal static string? StyleScript()
    {
        try
        {
            var info = new FileInfo(Path.Combine(Folder, "theme.css"));
            if (!info.Exists || info.Length is 0 or > 65536) return null;
            var css = JsonSerializer.Serialize(File.ReadAllText(info.FullName));
            return "document.addEventListener('DOMContentLoaded', () => {" +
                "const sheet = document.createElement('style'); sheet.textContent = " + css +
                "; document.head.appendChild(sheet); });";
        }
        catch (IOException) { return null; }
        catch (UnauthorizedAccessException) { return null; }
    }
}
