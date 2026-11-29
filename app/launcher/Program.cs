using System.Runtime.InteropServices;
using System.Diagnostics;
using System.ComponentModel;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

internal static class Program
{
    [STAThread]
    private static int Main(string[] args)
    {
        if (args is ["--wallpaper-off"] or ["--wallpaper-on"])
            return Wallpaper.SetEnabled(args[0] == "--wallpaper-on");

        var verifyCustom = args is ["--verify-custom"];
        var verify = verifyCustom || args is ["--verify"] or ["--verify-skip"] or ["--verify-system"];
        var animated = verifyCustom || args is ["--animated"] or ["--verify"] or ["--verify-skip"];
        if (args.Length != 0 && !verify && !animated) return 64;

        using var instance = new Mutex(true, @"Local\SorveluneCodexStartup", out bool first);
        if (!first) return verify ? 4 : 0;

        ApplicationConfiguration.Initialize();
        using var window = new StartupWindow(verify, args is ["--verify-skip"], animated, verifyCustom);
        Application.Run(window);
        return window.Result;
    }
}

internal sealed class StartupWindow : Form
{
    private const string Host = "sorvelune-intro.test";
    private const string CustomHost = "sorvelune-media.test";
    private readonly string defaultPage;
    private readonly string? customVideo;
    private string page;

    private readonly WebView2 view = new() { Dock = DockStyle.Fill, AllowExternalDrop = false };
    private readonly System.Windows.Forms.Timer watchdog = new() { Interval = 12000 };
    private readonly bool verify;
    private readonly bool verifySkip;
    private readonly bool attachWallpaper;
    private bool ready;
    private bool finished;
    public int Result { get; private set; } = 1;

    public StartupWindow(bool verify, bool verifySkip, bool animated, bool verifyCustom)
    {
        defaultPage = "https://" + Host + "/index.html" + (animated ? "?motion=full" : "");
        customVideo = !verify || verifyCustom ? CustomIntro.Video() : null;
        page = customVideo == null ? defaultPage :
            "https://" + Host + "/video.html?video=" + Path.GetExtension(customVideo)[1..] +
            (animated ? "&motion=full" : "");
        this.verify = verify;
        this.verifySkip = verifySkip;
        attachWallpaper = animated && !verify;
        Text = "Codex · Krul Tepes";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        var area = Screen.FromPoint(Cursor.Position).WorkingArea;
        var width = Math.Min(1152, Math.Min((int)(area.Width * .80), (int)(area.Height * .80 * 16 / 9)));
        var height = width * 9 / 16;
        Bounds = new Rectangle(area.Left + (area.Width - width) / 2, area.Top + (area.Height - height) / 2, width, height);
        BackColor = Color.FromArgb(22, 17, 26);
        KeyPreview = true;
        view.DefaultBackgroundColor = BackColor;
        Controls.Add(view);
        watchdog.Tick += (_, _) => PlayDefaultOrFinish();
        Shown += StartAnimation;
    }

    protected override bool ProcessCmdKey(ref Message message, Keys keyData)
    {
        if (keyData != Keys.Escape) return base.ProcessCmdKey(ref message, keyData);
        Finish(ready);
        return true;
    }

    private async void StartAnimation(object? sender, EventArgs eventArgs)
    {
        watchdog.Start();
        try
        {
            var content = Path.Combine(AppContext.BaseDirectory, "intro");
            if (!File.Exists(Path.Combine(content, "index.html")))
            {
                Finish(false);
                return;
            }

            // Keep the browser profile inside this installation when the folder is moved.
            var install = new DirectoryInfo(AppContext.BaseDirectory);
            var root = install.Parent?.Name.Equals("dist", StringComparison.OrdinalIgnoreCase) == true
                ? install.Parent.Parent!.FullName : install.FullName;
            var profile = Path.Combine(root, ".build", "windows", "webview-profile");
            var env = await CoreWebView2Environment.CreateAsync(userDataFolder: profile);
            if (finished || IsDisposed) return;
            await view.EnsureCoreWebView2Async(env);
            if (finished || IsDisposed) return;

            var web = view.CoreWebView2;
            web.Settings.AreHostObjectsAllowed = false;
            web.Settings.AreDevToolsEnabled = false;
            web.Settings.AreDefaultContextMenusEnabled = false;
            web.Settings.AreDefaultScriptDialogsEnabled = false;
            web.Settings.AreBrowserAcceleratorKeysEnabled = false;
            web.Settings.IsStatusBarEnabled = false;
            web.Settings.IsZoomControlEnabled = false;
            web.SetVirtualHostNameToFolderMapping(Host, content, CoreWebView2HostResourceAccessKind.Deny);
            if (customVideo != null)
                web.SetVirtualHostNameToFolderMapping(CustomHost, CustomIntro.Folder, CoreWebView2HostResourceAccessKind.DenyCors);
            if ((!verify || customVideo != null) && CustomIntro.StyleScript() is {} styling)
                await web.AddScriptToExecuteOnDocumentCreatedAsync(styling);
            if (finished || IsDisposed) return;
            web.AddWebResourceRequestedFilter("*", CoreWebView2WebResourceContext.All);
            web.WebResourceRequested += (_, request) =>
            {
                if (request.Request.Uri.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) return;
                if (!Uri.TryCreate(request.Request.Uri, UriKind.Absolute, out var uri)
                    || uri.Scheme != Uri.UriSchemeHttps || !uri.IsDefaultPort
                    || (uri.Host != Host && !(uri.Host == CustomHost && customVideo != null && uri.AbsolutePath == "/" + customVideo)))
                    request.Response = env.CreateWebResourceResponse(null, 403, "Forbidden", "");
            };
            web.NavigationStarting += (_, navigation) => navigation.Cancel = navigation.Uri != page;
            web.FrameNavigationStarting += (_, navigation) => navigation.Cancel = true;
            web.NewWindowRequested += (_, request) => request.Handled = true;
            web.DownloadStarting += (_, download) => download.Cancel = true;
            web.PermissionRequested += (_, permission) => permission.State = CoreWebView2PermissionState.Deny;
            web.NavigationCompleted += (_, navigation) =>
            {
                if (!navigation.IsSuccess && navigation.WebErrorStatus != CoreWebView2WebErrorStatus.OperationCanceled)
                    PlayDefaultOrFinish();
            };
            web.ProcessFailed += (_, _) => Finish(false);
            web.WebMessageReceived += OnMessage;
            web.Navigate(page);
        }
        catch (Exception)
        {
            Finish(false);
        }
    }

    private async void OnMessage(object? sender, CoreWebView2WebMessageReceivedEventArgs message)
    {
        if (message.Source != page || finished || IsDisposed) return;
        switch (message.WebMessageAsJson)
        {
            case "\"ready\"" when !ready:
                ready = true;
                watchdog.Stop();
                watchdog.Interval = verifySkip ? 1200 : page == defaultPage ? 8500 : 32000;
                watchdog.Start();
                if (verifySkip)
                {
                    try
                    {
                        await view.CoreWebView2.ExecuteScriptAsync(
                            "document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',code:'Escape',bubbles:true}))");
                    }
                    catch (Exception) { Finish(false); }
                }
                break;
            case "\"complete\"":
                Finish(ready);
                break;
            case "\"assetError\"":
                PlayDefaultOrFinish();
                break;
        }
    }

    private void PlayDefaultOrFinish()
    {
        if (page == defaultPage || verify || view.CoreWebView2 == null)
        {
            Finish(false);
            return;
        }
        ready = false;
        page = defaultPage;
        watchdog.Stop();
        watchdog.Interval = 12000;
        watchdog.Start();
        view.CoreWebView2.Navigate(page);
    }

    private void Finish(bool animationWorked)
    {
        if (finished || IsDisposed) return;
        finished = true;
        watchdog.Stop();
        Result = animationWorked ? 0 : 2;
        if (!verify)
        {
            try
            {
                var manager = (IApplicationActivationManager)new ApplicationActivationManager();
                manager.ActivateApplication("OpenAI.Codex_2p2nqsd0c76g0!App", null, 0, out _);
                if (attachWallpaper) Wallpaper.StartIfEnabled();
            }
            catch (COMException error)
            {
                Result = 3;
                MessageBox.Show(this, $"Windows не удалось открыть приложение Codex. Установите Codex для Windows и снова откройте ярлык. Код ошибки {error.HResult:X8}.",
                    Text, MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }
        Close();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) watchdog.Dispose();
        base.Dispose(disposing);
    }

    [ComImport, Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")]
    private class ApplicationActivationManager;

    [ComImport, Guid("2E941141-7F97-4756-BA1D-9DECDE894A3D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IApplicationActivationManager
    {
        void ActivateApplication([MarshalAs(UnmanagedType.LPWStr)] string appId,
            [MarshalAs(UnmanagedType.LPWStr)] string? arguments, uint options, out uint processId);
    }
}

internal static class Wallpaper
{
    private static readonly string OptOut = Path.Combine(AppContext.BaseDirectory, "wallpaper.disabled");
    private static readonly string Helper = Path.Combine(AppContext.BaseDirectory, "Sorvelune Backdrop.exe");

    public static void StartIfEnabled()
    {
        if (!File.Exists(OptOut) && File.Exists(Helper))
            Run("--attach");
    }

    public static int SetEnabled(bool enabled)
    {
        try
        {
            if (enabled)
            {
                if (!File.Exists(Helper)) throw new FileNotFoundException("Файл Sorvelune Backdrop.exe отсутствует.");
                File.Delete(OptOut);
            }
            else
            {
                File.WriteAllText(OptOut, "off");
            }
            return Run(enabled ? "--attach" : "--stop") ? 0 : 1;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            MessageBox.Show(ex.Message, "Фон Sorvelune", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static bool Run(string command)
    {
        try
        {
            using var process = Process.Start(new ProcessStartInfo(Helper)
            {
                UseShellExecute = false,
                CreateNoWindow = true,
                WorkingDirectory = AppContext.BaseDirectory,
                ArgumentList = { command },
            });
            return process != null;
        }
        catch (Win32Exception)
        {
            return false;
        }
    }
}
