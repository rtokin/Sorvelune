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
        if (args.Length != 0) return 64;
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        using (var form = new SetupForm()) Application.Run(form);
        return 0;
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
    private readonly Panel hero = new Panel { Dock = DockStyle.Fill };
    private readonly Bitmap artwork;
    private bool russian = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "ru";
    private bool busy;

    internal SetupForm()
    {
        Text = "Sorvelune";
        StartPosition = FormStartPosition.CenterScreen;
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(680, 420);
        MinimumSize = new Size(546, 434);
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
        heading.Text = "Sorvelune";
        heading.Parent = hero;
        detail = new Label {
            AutoSize = true, Location = new Point(30, 107), BackColor = Color.Transparent,
            ForeColor = Gold
        };
        detail.Parent = hero;

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3, Margin = Padding.Empty };
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 153));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 60));
        layout.Controls.Add(hero, 0, 0);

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
        layout.Controls.Add(actions, 0, 1);

        var footer = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, Padding = new Padding(27, 4, 27, 9) };
        footer.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        footer.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 61));
        status = new Label { Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft, AutoEllipsis = true, ForeColor = Gold };
        footer.Controls.Add(status, 0, 0);
        language = MakeButton(footer, 1, 0);
        layout.Controls.Add(footer, 0, 2);
        Controls.Add(layout);

        install.Click += async delegate {
            await Work(() => SetupFiles.Install(step => BeginInvoke(new Action(() => status.Text = Progress(step)))),
                T("Установлено. Ярлык Codex - Sorvelune на рабочем столе.", "Installed. Use Codex - Sorvelune on the desktop."));
        };
        restore.Click += async delegate {
            await Work(SetupFiles.Restore, T("Прежнее оформление Windows возвращено.", "Previous Windows appearance restored."));
        };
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
        css.Click += async delegate { await Work(SetupFiles.OpenStyle, T("Сохрани CSS и запусти Codex снова.", "Save the CSS and launch Codex again.")); };
        reset.Click += async delegate {
            await Work(SetupFiles.Reset,
                T("Заставка Sorvelune возвращена. Правки сохранены в custom-backups.",
                  "Sorvelune intro restored. Your edits are in custom-backups."));
        };
        themes.Click += async delegate {
            await Work(() => Process.Start(new ProcessStartInfo(Path.Combine(SetupFiles.Home, "themes", "theme-gallery.html")) { UseShellExecute = true }),
                T("Выбери тему для импорта в Codex.", "Choose a theme to import into Codex."));
        };
        language.Click += delegate { russian = !russian; Translate(); ShowRuntime(); };
        Translate();
        ShowRuntime();
        EnableButtons();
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
        detail.Text = T("Оформление Windows и заставка Codex", "Windows appearance and Codex intro");
        install.Text = T("Установить Sorvelune", "Install Sorvelune");
        restore.Text = T("Вернуть прежнее оформление", "Restore previous appearance");
        video.Text = T("Выбрать видео", "Choose a video");
        css.Text = T("Редактировать CSS", "Edit CSS");
        reset.Text = T("Сбросить к Sorvelune", "Reset to Sorvelune");
        themes.Text = T("Темы Codex", "themes");
        language.Text = T("EN", "RU");
        language.AccessibleName = T("Переключить на английский", "Switch to Russian");
    }

    private void EnableButtons()
    {
        install.Enabled = !busy && SetupFiles.Supported();
        restore.Enabled = !busy && SetupFiles.IsInstalled;
        video.Enabled = css.Enabled = reset.Enabled = !busy;
        themes.Enabled = !busy && File.Exists(Path.Combine(SetupFiles.Home, "themes", "theme-gallery.html"));
        language.Enabled = !busy;
        UseWaitCursor = busy;
    }

    private void ShowRuntime()
    {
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
            default: return T("Применяю оформление Windows…", "Applying Windows appearance…");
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
