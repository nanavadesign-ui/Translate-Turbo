using System;
using System.Drawing;
using System.IO;
using System.Linq;
using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using WinForms = System.Windows.Forms;

namespace TranslateTurbo.App.Native;

public sealed class TrayIconService : IDisposable
{
    private readonly TranslationHistoryStore _history;
    private readonly AppSettings _settings;
    private readonly WinForms.NotifyIcon _notifyIcon;
    private readonly WinForms.ContextMenuStrip _menu;

    public event Action? OpenTranslatorRequested;
    public event Action? TranslateClipboardRequested;
    public event Action<TranslationHistoryItem>? HistoryItemRequested;
    public event Action? OpenOnboardingRequested;
    public event Action? OpenAboutRequested;
    public event Action? OpenSettingsRequested;
    public event Action? QuitCompletelyRequested;

    public Func<bool>? IsCaptureActive { get; set; }

    public TrayIconService(TranslationHistoryStore history, AppSettings settings)
    {
        _history = history;
        _settings = settings;

        _menu = new WinForms.ContextMenuStrip
        {
            ShowImageMargin = false,
            Renderer = new DarkMenuRenderer(),
            ForeColor = Color.FromArgb(242, 243, 247),
            BackColor = Color.FromArgb(26, 27, 31)
        };
        _menu.Opening += (_, _) => RebuildMenu();

        _notifyIcon = new WinForms.NotifyIcon
        {
            Icon = LoadTrayIcon(),
            Text = "Translate Turbo — Ctrl+C × 2",
            ContextMenuStrip = _menu,
            Visible = true
        };

        _notifyIcon.MouseClick += (_, e) =>
        {
            if (e.Button == WinForms.MouseButtons.Left)
                OpenTranslatorRequested?.Invoke();
        };
        _notifyIcon.DoubleClick += (_, _) => OpenTranslatorRequested?.Invoke();
    }

    private void RebuildMenu()
    {
        _menu.Items.Clear();

        var openItem = new WinForms.ToolStripMenuItem("Open Translator  (Alt+Space)");
        openItem.Click += (_, _) => OpenTranslatorRequested?.Invoke();
        _menu.Items.Add(openItem);

        var clipItem = new WinForms.ToolStripMenuItem("Translate Clipboard");
        clipItem.Click += (_, _) => TranslateClipboardRequested?.Invoke();
        _menu.Items.Add(clipItem);

        _menu.Items.Add(new WinForms.ToolStripSeparator());

        var active = IsCaptureActive?.Invoke() ?? false;
        var statusItem = new WinForms.ToolStripMenuItem(
            active ? "✓ Background Active (Ctrl+C × 2)" : "⏳ Shortcut Hook Starting...")
        {
            Enabled = false
        };
        _menu.Items.Add(statusItem);

        _menu.Items.Add(new WinForms.ToolStripSeparator());

        var historyRoot = new WinForms.ToolStripMenuItem("Recent Translations");
        var items = _history.Items.Take(15).ToList();
        if (items.Count == 0)
        {
            historyRoot.DropDownItems.Add(new WinForms.ToolStripMenuItem("Empty") { Enabled = false });
        }
        else
        {
            foreach (var entry in items)
            {
                var srcPreview = entry.SourceText.Length > 26 ? entry.SourceText[..26] + "…" : entry.SourceText;
                var trgPreview = entry.PrimaryTranslation.Length > 26 ? entry.PrimaryTranslation[..26] + "…" : entry.PrimaryTranslation;
                var row = new WinForms.ToolStripMenuItem($"{srcPreview.Replace('\n', ' ')} → {trgPreview.Replace('\n', ' ')}");
                var captured = entry;
                row.Click += (_, _) => HistoryItemRequested?.Invoke(captured);
                historyRoot.DropDownItems.Add(row);
            }
        }
        _menu.Items.Add(historyRoot);

        _menu.Items.Add(new WinForms.ToolStripSeparator());

        var guideItem = new WinForms.ToolStripMenuItem("Setup Guide...");
        guideItem.Click += (_, _) => OpenOnboardingRequested?.Invoke();
        _menu.Items.Add(guideItem);

        var aboutItem = new WinForms.ToolStripMenuItem("About Translate Turbo");
        aboutItem.Click += (_, _) => OpenAboutRequested?.Invoke();
        _menu.Items.Add(aboutItem);

        var settingsItem = new WinForms.ToolStripMenuItem("Settings...");
        settingsItem.Click += (_, _) => OpenSettingsRequested?.Invoke();
        _menu.Items.Add(settingsItem);

        _menu.Items.Add(new WinForms.ToolStripSeparator());

        var quitTitle = _settings.KeepRunningInBackground
            ? "Quit Completely  (Ctrl+Alt+Q)"
            : "Quit Translate Turbo";
        var quitItem = new WinForms.ToolStripMenuItem(quitTitle);
        quitItem.Click += (_, _) => QuitCompletelyRequested?.Invoke();
        _menu.Items.Add(quitItem);
    }

    private static Icon LoadTrayIcon()
    {
        try
        {
            var filePath = Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.ico");
            if (File.Exists(filePath))
                return new Icon(filePath, new Size(32, 32));

            var streamInfo = System.Windows.Application.GetResourceStream(
                new Uri("pack://application:,,,/Assets/AppIcon.ico"));
            if (streamInfo?.Stream is not null)
                return new Icon(streamInfo.Stream, new Size(32, 32));
        }
        catch
        {
            // Fall back to system application icon
        }

        return SystemIcons.Application;
    }

    public void Dispose()
    {
        _notifyIcon.Visible = false;
        _notifyIcon.Dispose();
        _menu.Dispose();
    }

    private sealed class DarkMenuRenderer : WinForms.ToolStripProfessionalRenderer
    {
        public DarkMenuRenderer() : base(new DarkColorTable()) { }

        protected override void OnRenderItemText(WinForms.ToolStripItemTextRenderEventArgs e)
        {
            e.TextColor = e.Item.Enabled
                ? Color.FromArgb(242, 243, 247)
                : Color.FromArgb(130, 134, 146);
            base.OnRenderItemText(e);
        }

        protected override void OnRenderSeparator(WinForms.ToolStripSeparatorRenderEventArgs e)
        {
            int y = e.Item.Height / 2;
            using var pen = new Pen(Color.FromArgb(45, 255, 255, 255));
            e.Graphics.DrawLine(pen, 8, y, e.Item.Width - 8, y);
        }
    }

    private sealed class DarkColorTable : WinForms.ProfessionalColorTable
    {
        private static readonly Color Bg = Color.FromArgb(26, 27, 31);
        private static readonly Color Hover = Color.FromArgb(52, 54, 64);
        private static readonly Color Border = Color.FromArgb(56, 58, 66);

        public override Color ToolStripDropDownBackground => Bg;
        public override Color MenuBorder => Border;
        public override Color MenuItemBorder => Color.Transparent;
        public override Color MenuItemSelected => Hover;
        public override Color MenuItemSelectedGradientBegin => Hover;
        public override Color MenuItemSelectedGradientEnd => Hover;
        public override Color ImageMarginGradientBegin => Bg;
        public override Color ImageMarginGradientMiddle => Bg;
        public override Color ImageMarginGradientEnd => Bg;
    }
}
