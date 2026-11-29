using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows.Forms;

internal static class SetupProgram
{
    [STAThread]
    private static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--verify-package")
        {
            try { if (!SetupFiles.Supported()) return 3; SetupFiles.VerifyPackage(); return 0; }
            catch { return 2; }
        }
        if (args.Length != 0) return Configure(args);
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        using (var form = new SetupForm()) Application.Run(form);
        return 0;
    }
    private static int Configure(string[] args)
    {
        if (args.Length < 2 || args.Length > 6 || args.Length % 2 != 0) return 64;
        string action, component, apps = "Keep", palette = "Dark";
        switch (args[0].ToLowerInvariant())
        {
            case "--install": action = "Install"; break;
            case "--restore": action = "Restore"; break;
            case "--reset": action = "Reset"; break;
            default: return 64;
        }
        switch (args[1].ToLowerInvariant())
        {
            case "codex": component = "Codex"; break;
            case "windows": component = "Windows"; break;
            case "both": component = "Both"; break;
            default: return 64;
        }
        bool hasApps = false, hasPalette = false;
        for (int i = 2; i < args.Length; i += 2)
        {
            string value = args[i + 1].ToLowerInvariant();
            if (action == "Restore") return 64;
            switch (args[i].ToLowerInvariant())
            {
                case "--apps":
                    if (hasApps || component == "Codex" || (value != "keep" && value != "dark" && value != "light")) return 64;
                    apps = CultureInfo.InvariantCulture.TextInfo.ToTitleCase(value);
                    hasApps = true;
                    break;
                case "--palette":
                    if (hasPalette || component == "Windows" || (value != "light" && value != "dark")) return 64;
                    palette = value == "light" ? "Light" : "Dark";
                    hasPalette = true;
                    break;
                default: return 64;
            }
        }
        if (!SetupFiles.Supported()) return 3;
        try
        {
            var result = SetupFiles.Configure(action, component, apps, palette, delegate { });
            Report(action + " " + component + (result == "manual-theme"
                ? ". Import the palette from %LOCALAPPDATA%\\Sorvelune\\WindowsKit\\themes\\theme-gallery.html." : ". OK."));
            return 0;
        }
        catch (Exception error) { Report(error.Message); return 1; }
    }

    private static void Report(string message)
    {
        Console.Error.WriteLine(message);
        try
        {
            string folder = Directory.GetParent(SetupFiles.Home).FullName;
            Directory.CreateDirectory(folder);
            File.WriteAllText(Path.Combine(folder, "setup-result.txt"), message + Environment.NewLine);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
}

internal sealed class SetupForm : Form
{
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);

    private static readonly Color Surface = Color.FromArgb(33, 28, 38);
    private static readonly Color Paper = Color.FromArgb(242, 230, 221);
    private static readonly Color Rose = Color.FromArgb(229, 166, 180);
    private static readonly Color Gold = Color.FromArgb(217, 192, 147);

    private readonly Button install, restore, video, css, reset, themes, language;
    private readonly Label status, heading, detail;
    private readonly CheckBox windows, codex;
    private readonly ComboBox appsMode, palette;
    private readonly Panel hero = new Panel { Dock = DockStyle.Fill };
    private readonly Bitmap artwork;
    private bool russian = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "ru";
    private bool busy;

    internal SetupForm()
    {
        Text = "Sorvelune / Krul Tepes";
        StartPosition = FormStartPosition.CenterScreen;
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(760, 573);
        MinimumSize = new Size(624, 566);
        BackColor = Surface;
        ForeColor = Paper;
        Font = new Font("Segoe UI", 10.5f);
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("Sorvelune.Hero"))
        using (var image = Image.FromStream(stream))
            artwork = new Bitmap(image);
        hero.Paint += PaintHero;

        heading = new Label {
            AutoSize = true, Location = new Point(25, 40), BackColor = Color.Transparent,
            ForeColor = Paper, Font = new Font("Georgia", 34, FontStyle.Regular)
        };
        heading.Text = "Krul Tepes";
        heading.Parent = hero;
        detail = new Label {
            AutoSize = true, Location = new Point(30, 107), BackColor = Color.Transparent,
            ForeColor = Gold
        };
        detail.Parent = hero;

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 4, Margin = Padding.Empty };
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 92));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 158));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 60));
        layout.Controls.Add(hero, 0, 0);

        var targets = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 2,
            Padding = new Padding(27, 6, 27, 3), Margin = Padding.Empty
        };
        targets.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        targets.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        targets.RowStyles.Add(new RowStyle(SizeType.Percent, 50));
        targets.RowStyles.Add(new RowStyle(SizeType.Percent, 50));
        windows = AddTarget(targets, 0);
        codex = AddTarget(targets, 1);
        appsMode = AddChoice(targets, 0);
        palette = AddChoice(targets, 1);
        layout.Controls.Add(targets, 0, 1);
        var actions = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 3, Padding = new Padding(23, 10, 23, 1), Margin = Padding.Empty
        };
        for (int column = 0; column < 2; column++) actions.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        for (int row = 0; row < 3; row++) actions.RowStyles.Add(new RowStyle(SizeType.Percent, 33.33f));
        install = MakeButton(actions, 0, 0, true);
        restore = MakeButton(actions, 1, 0);
        video = MakeButton(actions, 0, 1);
        css = MakeButton(actions, 1, 1);
        reset = MakeButton(actions, 0, 2);
        themes = MakeButton(actions, 1, 2);
        layout.Controls.Add(actions, 0, 2);

        var footer = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, Padding = new Padding(27, 4, 27, 9) };
        footer.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        footer.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 61));
        status = new Label { Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft, AutoEllipsis = true, ForeColor = Gold };
        footer.Controls.Add(status, 0, 0);
        language = MakeButton(footer, 1, 0);
        layout.Controls.Add(footer, 0, 3);
        Controls.Add(layout);

        windows.CheckedChanged += delegate { EnableButtons(); ShowRuntime(); };
        codex.CheckedChanged += delegate { EnableButtons(); ShowRuntime(); };
        install.Click += async delegate { await Configure("Install"); };
        restore.Click += async delegate { await Configure("Restore"); };
        video.Click += async delegate {
            using (var picker = new OpenFileDialog {
                Filter = T("Видео|*.mp4;*.webm", "Video|*.mp4;*.webm"),
                CheckFileExists = true, Multiselect = false, RestoreDirectory = true
            })
            {
                if (picker.ShowDialog(this) == DialogResult.OK)
                    await Work(() => SetupFiles.SetVideo(picker.FileName),
                        T("Видео выбрано. Оно появится при следующем запуске Codex.", "Video selected for the next Codex launch."));
            }
        };
        css.Click += async delegate { await Work(SetupFiles.OpenStyle, T("Сохраните CSS и снова откройте ярлык.", "Save the CSS and launch Codex again.")); };
        reset.Click += async delegate { await Configure("Reset"); };
        themes.Click += async delegate {
            await Work(() => Process.Start(new ProcessStartInfo(Path.Combine(SetupFiles.Home, "themes", "theme-gallery.html")) { UseShellExecute = true }),
                T("Выберите палитру для импорта в Codex.", "Choose a theme to import into Codex."));
        };
        language.Click += delegate { russian = !russian; Translate(); ShowRuntime(); };
        Translate();
        ShowRuntime();
        EnableButtons();
    }

    private CheckBox AddTarget(TableLayoutPanel parent, int column)
    {
        var box = new CheckBox { Dock = DockStyle.Fill, AutoSize = true, Checked = true, ForeColor = Paper };
        parent.Controls.Add(box, column, 0);
        return box;
    }

    private ComboBox AddChoice(TableLayoutPanel parent, int column)
    {
        var box = new ComboBox {
            Dock = DockStyle.Top, Margin = new Padding(0, 1, 8, 0), DropDownStyle = ComboBoxStyle.DropDownList,
            FlatStyle = FlatStyle.Flat, ForeColor = Paper, BackColor = Color.FromArgb(53, 41, 56)
        };
        parent.Controls.Add(box, column, 1);
        return box;
    }

    private async Task Configure(string action)
    {
        string component = windows.Checked && codex.Checked ? "Both" : windows.Checked ? "Windows" : "Codex";
        string mode = new[] { "Keep", "Dark", "Light" }[appsMode.SelectedIndex];
        string paletteName = palette.SelectedIndex == 1 ? "Light" : "Dark";
        string result = null;
        string finished = action == "Restore" ? T("Прежнее оформление возвращено.", "Previous appearance restored.") :
            action == "Reset" ? T("Для выбранных компонентов возвращена тема Krul Tepes.", "Krul Tepes defaults restored for your selection.") :
            component == "Windows" ? T("Тема Windows применена.", "Windows theme applied.") :
            T("Готово. Откройте на рабочем столе «Codex - Krul Tepes».", "Ready. Open Codex - Krul Tepes on the desktop.");
        await Work(() => result = SetupFiles.Configure(action, component, mode, paletteName,
            step => BeginInvoke(new Action(() => status.Text = Progress(step)))), finished);
        if (result == "manual-theme")
            status.Text = T("Ярлык готов. Откройте «Палитры Codex» и импортируйте тему.", "Shortcut ready. Use Codex palettes to import the theme.");
    }

    private string T(string ru, string en) { return russian ? ru : en; }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        int dark = 1;
        DwmSetWindowAttribute(Handle, 20, ref dark, sizeof(int));
    }

    private Button MakeButton(TableLayoutPanel parent, int column, int row, bool primary = false)
    {
        var button = new Button {
            Dock = DockStyle.Fill, FlatStyle = FlatStyle.Flat, Margin = new Padding(4),
            ForeColor = primary ? Surface : Paper,
            BackColor = primary ? Rose : Color.FromArgb(53, 41, 56),
            UseVisualStyleBackColor = false, Cursor = Cursors.Hand
        };
        button.FlatAppearance.BorderSize = 1;
        button.FlatAppearance.BorderColor = primary ? Rose : Color.FromArgb(124, 91, 104);
        parent.Controls.Add(button, column, row);
        return button;
    }

    private void Translate()
    {
        detail.Text = T("Sorvelune  /  Windows и Codex", "Sorvelune  /  Windows and Codex");
        windows.Text = T("Оформить Windows", "Style Windows");
        codex.Text = T("Создать ярлык Codex с темой", "Create themed Codex shortcut");
        int appIndex = Math.Max(0, appsMode.SelectedIndex), paletteIndex = Math.Max(0, palette.SelectedIndex);
        appsMode.Items.Clear();
        appsMode.Items.AddRange(new string[] {
            T("Сохранить режим приложений", "Keep current app mode"),
            T("Тёмный режим приложений", "Dark app mode"), T("Светлый режим приложений", "Light app mode")
        });
        appsMode.SelectedIndex = appIndex;
        appsMode.AccessibleName = T("Цветовой режим приложений Windows", "Windows app color mode");
        palette.Items.Clear();
        palette.Items.AddRange(new string[] { T("Бархат · тёмная палитра", "Velvet · dark palette"), T("Бумага · светлая палитра", "Paper · light palette") });
        palette.SelectedIndex = paletteIndex;
        palette.AccessibleName = T("Палитра Codex", "Codex palette");
        install.Text = T("Применить выбранное", "Apply selection");
        restore.Text = T("Вернуть прежнее оформление", "Restore previous appearance");
        video.Text = T("Выбрать видео заставки", "Choose intro video");
        css.Text = T("Изменить CSS заставки", "Edit intro CSS");
        reset.Text = T("Сбросить к Krul Tepes", "Reset to Krul Tepes");
        themes.Text = T("Палитры Codex", "Codex palettes");
        language.Text = T("EN", "RU");
        language.AccessibleName = T("Переключить на английский", "Switch to Russian");
    }

    private void EnableButtons()
    {
        bool selected = windows.Checked || codex.Checked;
        windows.Enabled = codex.Enabled = !busy;
        appsMode.Enabled = windows.Enabled && windows.Checked;
        palette.Enabled = codex.Enabled && codex.Checked;
        install.Enabled = reset.Enabled = !busy && selected && SetupFiles.Supported();
        restore.Enabled = !busy && selected && SetupFiles.IsInstalled;
        video.Enabled = css.Enabled = !busy && codex.Checked;
        themes.Enabled = !busy && codex.Checked && File.Exists(Path.Combine(SetupFiles.Home, "themes", "theme-gallery.html"));
        language.Enabled = !busy;
        UseWaitCursor = busy;
    }

    private void ShowRuntime()
    {
        if (!codex.Checked) {
            status.Text = windows.Checked ? T("Windows сохранит прежние цвета, значки и обои для возврата.", "Your current Windows appearance will be saved for restore.") :
                T("Выберите Windows, Codex или оба компонента.", "Select Windows, Codex or both.");
            return;
        }
        status.Text = SetupFiles.HasRuntime() ?
            T("WebView2 уже установлен.", "WebView2 is installed.") :
            T("Для установки WebView2 потребуется интернет.", "WebView2 installation needs an internet connection.");
    }

    private string Progress(string step)
    {
        switch (step)
        {
            case "runtime": return T("Устанавливаю WebView2 от Microsoft…", "Installing WebView2 from Microsoft…");
            case "extract": return T("Распаковываю файлы оформления…", "Extracting appearance files…");
            default: return T("Применяю настройки…", "Applying settings…");
        }
    }

    private async Task Work(Action action, string finished)
    {
        if (busy) return;
        busy = true;
        EnableButtons();
        status.Text = T("Выполняю…", "Working…");
        try
        {
            await Task.Run(action);
            status.Text = finished;
        }
        catch (Exception error)
        {
            status.Text = T("Операция прервалась.", "The operation stopped.");
            MessageBox.Show(this, error.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
        finally
        {
            busy = false;
            EnableButtons();
        }
    }

    protected override void OnFormClosing(FormClosingEventArgs e)
    {
        if (busy) e.Cancel = true;
        base.OnFormClosing(e);
    }

    private void PaintHero(object sender, PaintEventArgs e)
    {
        Rectangle region = hero.ClientRectangle;
        if (region.Width == 0 || region.Height == 0) return;
        float scale = Math.Max(region.Width / (float)artwork.Width, region.Height / (float)artwork.Height);
        float w = artwork.Width * scale, h = artwork.Height * scale;
        e.Graphics.InterpolationMode = InterpolationMode.HighQualityBicubic;
        e.Graphics.DrawImage(artwork, region.Width - w, (region.Height - h) * .29f, w, h);
        using (var shade = new LinearGradientBrush(region, Color.FromArgb(251, 33, 28, 38),
            Color.FromArgb(12, 33, 28, 38), LinearGradientMode.Horizontal))
            e.Graphics.FillRectangle(shade, region);
        using (var rule = new Pen(Color.FromArgb(126, 96, 110)))
            e.Graphics.DrawLine(rule, 0, region.Bottom - 1, region.Right, region.Bottom - 1);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing && artwork != null) artwork.Dispose();
        base.Dispose(disposing);
    }
}
