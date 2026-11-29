using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using Microsoft.Win32;

internal static class SetupFiles
{
    internal static readonly string Home = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Sorvelune", "WindowsKit");
    internal static readonly string Custom = Path.Combine(Home, "custom");
    private const string BootstrapName = "EdgeWebView2Setup.exe";
    private const string WebViewKey = @"SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}";

    internal static bool Supported()
    {
        var architecture = Environment.GetEnvironmentVariable("PROCESSOR_ARCHITEW6432")
            ?? Environment.GetEnvironmentVariable("PROCESSOR_ARCHITECTURE");
        return Environment.OSVersion.Version.Build >= 19041 &&
            (architecture == "AMD64" || architecture == "ARM64");
    }

    internal static bool IsInstalled
    {
        get { return File.Exists(Path.Combine(Home, "installation.json")); }
    }

    internal static bool HasRuntime()
    {
        foreach (RegistryHive hive in new[] { RegistryHive.LocalMachine, RegistryHive.CurrentUser })
        foreach (RegistryView view in new[] { RegistryView.Registry32, RegistryView.Registry64 })
        {
            using (var root = RegistryKey.OpenBaseKey(hive, view))
            using (var key = root.OpenSubKey(WebViewKey))
            {
                Version version;
                if (key != null && Version.TryParse(key.GetValue("pv") as string, out version)
                    && version > new Version(0, 0, 0, 0))
                    return true;
            }
        }
        return false;
    }

    internal static string Configure(string action, string component, string apps, string palette, Action<string> progress)
    {
        if (!Supported()) throw new InvalidOperationException("Windows 10 (19041+) or Windows 11, x64 or ARM64.");
        string stage = CreateStage();
        try
        {
            if (action != "Restore" && component != "Windows" && !HasRuntime())
            {
                progress("runtime");
                string boot = Path.Combine(stage, BootstrapName);
                WriteResource("Sorvelune.WebView2", boot);
                RunSignedBootstrapper(boot);
                if (!HasRuntime()) throw new InvalidOperationException("WebView2 Runtime is still unavailable.");
            }

            progress("extract");
            Extract(stage, action, component);
            progress("apply");
            var script = Path.Combine(stage, "Setup.ps1");
            var info = PowerShell("-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File \"" +
                script + "\" -Action " + action + " -Component " + component + " -AppsMode " + apps + " -Palette " + palette);
            string output = Run(info, 300000);
            return output.Contains("SORVELUNE_MANUAL_THEME") ? "manual-theme" : "ok";
        }
        finally { DeleteStage(stage); }
    }
    internal static void SetVideo(string selected)
    {
        string ext = Path.GetExtension(selected).ToLowerInvariant();
        if (ext != ".mp4" && ext != ".webm") throw new InvalidDataException("Choose an MP4 or WebM file.");
        var source = new FileInfo(selected);
        if (source.Length < 1 || source.Length > 128 * 1024 * 1024)
            throw new InvalidDataException("The video must be 128 MB or smaller.");
        Directory.CreateDirectory(Custom);
        string clip = Path.Combine(Custom, "intro" + ext);
        string marker = Path.Combine(Custom, "video.txt");
        if (!String.Equals(source.FullName, clip, StringComparison.OrdinalIgnoreCase))
            PutFile(source.FullName, clip);
        WriteText(marker, ext.Substring(1) + Environment.NewLine);
    }

    internal static void OpenStyle()
    {
        Directory.CreateDirectory(Custom);
        string style = Path.Combine(Custom, "theme.css");
        if (!File.Exists(style))
            File.WriteAllText(style,
                "/* Save this file, then launch Codex again. */\n" +
                "/* :root { --intro-fit: cover; --intro-background: #211c26; } */\n" +
                "/* #name i { color: #e5a6b4; } */\n", new UTF8Encoding(false));
        Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "notepad.exe"),
            "\"" + style + "\"") { UseShellExecute = true });
    }

    internal static string VerifyPackage()
    {
        string stage = CreateStage();
        try
        {
            Extract(stage, null, null);
            string boot = Path.Combine(stage, BootstrapName);
            WriteResource("Sorvelune.WebView2", boot);
            VerifySignature(boot, false);
            foreach (string file in new[] { "Setup.ps1", @"payload\win-x64\Sorvelune Launcher.exe",
                @"payload\win-arm64\Sorvelune Launcher.exe", @"themes\theme-gallery.html", @"themes\codex-appearance.ps1", @"payload\common\desktop\desktop-wallpaper.png", @"payload\win-x64\wallpaper\chat-backdrop.jpg" })
                if (!File.Exists(Path.Combine(stage, file))) throw new InvalidDataException(file);
            return HasRuntime() ? "WebView2 already installed" : "WebView2 bootstrapper ready";
        }
        finally { DeleteStage(stage); }
    }

    private static string CreateStage()
    {
        string root = Path.Combine(Home, ".staging");
        Directory.CreateDirectory(root);
        string stage = Path.Combine(root, Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(stage);
        return stage;
    }

    private static void DeleteStage(string stage)
    {
        try { Directory.Delete(stage, true); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private static void Extract(string stage, string action, string component)
    {
        string prefix = Path.GetFullPath(stage) + Path.DirectorySeparatorChar;
        using (var stream = Resource("Sorvelune.Payload"))
        using (var archive = new ZipArchive(stream, ZipArchiveMode.Read))
        {
            foreach (var entry in archive.Entries)
            {
                string name = entry.FullName.Replace('\\', '/');
                if (action == "Restore" && name != "Setup.ps1") continue;
                if (component == "Windows" && (name.StartsWith("payload/win-") || name.StartsWith("themes/"))) continue;
                if (action != null && name.StartsWith("payload/win-"))
                {
                    string arch = Environment.GetEnvironmentVariable("PROCESSOR_ARCHITEW6432") ??
                        Environment.GetEnvironmentVariable("PROCESSOR_ARCHITECTURE");
                    string native = arch == "ARM64" ? "payload/win-arm64/" : "payload/win-x64/";
                    if (!name.StartsWith(native, StringComparison.OrdinalIgnoreCase)) continue;
                }
                string target = Path.GetFullPath(Path.Combine(stage, entry.FullName));
                if (!target.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) || entry.FullName.IndexOf(':') >= 0)
                    throw new InvalidDataException("Invalid archive path.");
                if (String.IsNullOrEmpty(entry.Name))
                {
                    Directory.CreateDirectory(target);
                    continue;
                }
                Directory.CreateDirectory(Path.GetDirectoryName(target));
                using (var input = entry.Open())
                using (var output = new FileStream(target, FileMode.CreateNew))
                    input.CopyTo(output);
            }
        }
    }

    private static void PutFile(string source, string target)
    {
        string temporary = target + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.Copy(source, temporary);
            ReplaceFile(temporary, target);
        }
        finally { File.Delete(temporary); }
    }

    private static void WriteText(string target, string text)
    {
        string temporary = target + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.WriteAllText(temporary, text, new UTF8Encoding(false));
            ReplaceFile(temporary, target);
        }
        finally { File.Delete(temporary); }
    }

    private static void ReplaceFile(string from, string to)
    {
        if (File.Exists(to)) File.Replace(from, to, null);
        else File.Move(from, to);
    }

    private static Stream Resource(string name)
    {
        Stream data = Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
        if (data == null) throw new InvalidDataException("Missing installer resource: " + name);
        return data;
    }

    private static void WriteResource(string name, string path)
    {
        using (var input = Resource(name))
        using (var output = new FileStream(path, FileMode.CreateNew))
            input.CopyTo(output);
    }

    private static ProcessStartInfo PowerShell(string arguments)
    {
        string shell = Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0");
        var start = new ProcessStartInfo(Path.Combine(shell, "powershell.exe"), arguments)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        start.EnvironmentVariables["PSModulePath"] = Path.Combine(shell, "Modules");
        return start;
    }

    private static void RunSignedBootstrapper(string path) { VerifySignature(path, true); }

    private static void VerifySignature(string path, bool install)
    {
        const string script = "$s=Get-AuthenticodeSignature -FilePath $env:SORVELUNE_BOOTSTRAPPER_FILE; " +
            "if ($s.Status -ne 'Valid' -or !$s.SignerCertificate -or " +
            "$s.SignerCertificate.GetNameInfo('SimpleName',$false) -ne 'Microsoft Corporation') { exit 65 }; ";
        var info = PowerShell("-NoLogo -NoProfile -NonInteractive -Command \"" + script +
            (install ? "$p=Start-Process -FilePath $env:SORVELUNE_BOOTSTRAPPER_FILE -ArgumentList '/silent','/install' -WindowStyle Hidden -Wait -PassThru; exit $p.ExitCode" : "exit 0") + "\"");
        info.EnvironmentVariables["SORVELUNE_BOOTSTRAPPER_FILE"] = path;
        Run(info, install ? 600000 : 30000);
    }

    private static string Run(ProcessStartInfo info, int timeout)
    {
        using (var process = Process.Start(info))
        {
            if (process == null) throw new IOException("Could not start Windows setup.");
            var output = process.StandardOutput.ReadToEndAsync();
            var errors = process.StandardError.ReadToEndAsync();
            if (!process.WaitForExit(timeout))
            {
                process.Kill();
                throw new TimeoutException("The Windows setup process timed out.");
            }
            if (process.ExitCode != 0)
            {
                string detail = errors.GetAwaiter().GetResult().Trim();
                if (detail.Length == 0) detail = output.GetAwaiter().GetResult().Trim();
                if (detail.Length > 1200) detail = detail.Substring(0, 1200);
                throw new InvalidOperationException("Setup returned " + process.ExitCode + ". " + detail);
            }
            return output.GetAwaiter().GetResult();
        }
    }
}
