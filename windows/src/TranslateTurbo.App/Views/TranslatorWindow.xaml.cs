using System;
using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using TranslateTurbo.App.Native;
using TranslateTurbo.App.ViewModels;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.App.Views;

public partial class TranslatorWindow : Window
{
    private readonly TranslatorViewModel _viewModel;
    private readonly SpeechService _speechService;
    private readonly GlobalHotkeyService _hotkeyService;

    private IntPtr _previousWindow;
    private bool _suppressTextChange;
    private bool _allowRealClose;

    public event Action? OpenSettingsRequested;
    public event Action? CollapseToCompactRequested;
    public event Action? QuitCompletelyRequested;

    public TranslatorWindow(
        TranslatorViewModel viewModel,
        SpeechService speechService,
        GlobalHotkeyService hotkeyService)
    {
        _viewModel = viewModel;
        _speechService = speechService;
        _hotkeyService = hotkeyService;

        InitializeComponent();
        _viewModel.PropertyChanged += OnViewModelPropertyChanged;
        SyncFromViewModel();
    }

    public void ShowForManualUse(IntPtr previousWindow)
    {
        _previousWindow = previousWindow;
        ShowAndAnimate();
        Dispatcher.BeginInvoke(() =>
        {
            SourceTextBox.Focus();
            SourceTextBox.SelectAll();
        });
    }

    public void ShowAfterExpand(IntPtr previousWindow)
    {
        _previousWindow = previousWindow;
        ShowAndAnimate();
        Dispatcher.BeginInvoke(() => SourceTextBox.Focus());
    }

    public void ForceCloseForExit()
    {
        _allowRealClose = true;
        Close();
    }

    private void ShowAndAnimate()
    {
        if (!IsVisible)
        {
            RootBorder.Opacity = 0;
            WindowScaleTransform.ScaleX = 0.98;
            WindowScaleTransform.ScaleY = 0.98;
            Show();

            var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            var dur = TimeSpan.FromMilliseconds(140);
            RootBorder.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, dur) { EasingFunction = ease });
            WindowScaleTransform.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.98, 1.0, dur) { EasingFunction = ease });
            WindowScaleTransform.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(0.98, 1.0, dur) { EasingFunction = ease });
        }
        Activate();
        Topmost = _viewModel.IsPinned;
    }

    private void HideToBackground()
    {
        _speechService.Stop();
        Hide();
    }

    private void OnWindowClosing(object? sender, CancelEventArgs e)
    {
        if (_allowRealClose)
            return;

        if (_viewModel.Settings.KeepRunningInBackground)
        {
            e.Cancel = true;
            HideToBackground();
        }
    }

    private void OnViewModelPropertyChanged(object? sender, PropertyChangedEventArgs e) =>
        SyncFromViewModel();

    private void SyncFromViewModel()
    {
        if (SourceTextBox.Text != _viewModel.SourceText)
        {
            _suppressTextChange = true;
            SourceTextBox.Text = _viewModel.SourceText;
            SourceTextBox.CaretIndex = SourceTextBox.Text.Length;
            _suppressTextChange = false;
        }
        SourcePlaceholder.Visibility = string.IsNullOrEmpty(SourceTextBox.Text)
            ? Visibility.Visible
            : Visibility.Collapsed;

        SourceFlag.LanguageCode = _viewModel.SourceLanguage.Code;
        SourceLabel.Text = _viewModel.IsAutoDetectSource
            ? $"Auto · {_viewModel.SourceLanguage.ShortBadge}"
            : _viewModel.SourceLanguage.ShortBadge;

        // Segmented target buttons
        var native = _viewModel.Settings.NativeLanguage;
        var primary = _viewModel.Settings.PrimaryTargetLanguage;
        var secondary = _viewModel.Settings.SecondaryTargetLanguage;

        AppLanguage slot1 = _viewModel.SourceLanguage.Code == native.Code ? primary : native;
        AppLanguage? slot2 = _viewModel.SourceLanguage.Code == native.Code
            ? secondary
            : (secondary is not null && secondary.Code != _viewModel.SourceLanguage.Code ? secondary : primary);
        if (slot2?.Code == slot1.Code)
            slot2 = null;

        SegPrimaryFlag.LanguageCode = slot1.Code;
        SegPrimaryText.Text = slot1.ShortBadge;
        SegmentPrimaryBtn.Tag = slot1;
        bool seg1Active = !_viewModel.IsDualMode && _viewModel.PrimaryTarget.Code == slot1.Code;
        UpdateSegmentStyle(SegmentPrimaryBtn, SegPrimaryText, seg1Active);

        if (slot2 is not null)
        {
            SegmentSecondaryBtn.Visibility = Visibility.Visible;
            SegDiv1.Visibility = Visibility.Visible;
            SegSecondaryFlag.LanguageCode = slot2.Code;
            SegSecondaryText.Text = slot2.ShortBadge;
            SegmentSecondaryBtn.Tag = slot2;
            bool seg2Active = !_viewModel.IsDualMode && _viewModel.PrimaryTarget.Code == slot2.Code;
            UpdateSegmentStyle(SegmentSecondaryBtn, SegSecondaryText, seg2Active);

            SegmentBothBtn.Visibility = Visibility.Visible;
            SegDiv2.Visibility = Visibility.Visible;
            SegBothText.Text = $"{slot1.ShortBadge} + {slot2.ShortBadge}";
            UpdateSegmentStyle(SegmentBothBtn, SegBothText, _viewModel.IsDualMode);
        }
        else
        {
            SegmentSecondaryBtn.Visibility = Visibility.Collapsed;
            SegDiv1.Visibility = Visibility.Collapsed;
            SegmentBothBtn.Visibility = Visibility.Collapsed;
            SegDiv2.Visibility = Visibility.Collapsed;
        }

        // Pin & Toast
        PinGlyph.Opacity = _viewModel.IsPinned ? 1.0 : 0.45;
        Topmost = _viewModel.IsPinned;
        if (!string.IsNullOrEmpty(_viewModel.ToastMessage))
        {
            ToastLabel.Text = _viewModel.ToastMessage;
            ToastLabel.Visibility = Visibility.Visible;
        }
        else
        {
            ToastLabel.Visibility = Visibility.Collapsed;
        }

        // Missing Pack Banner
        if (_viewModel.MissingPackPair is { } missing)
        {
            MissingPackLabel.Text = _viewModel.IsDownloadingPack
                ? $"Downloading {missing.Source.ShortBadge} → {missing.Target.ShortBadge} ({(int)(_viewModel.DownloadProgress * 100)}%)…"
                : $"Offline pack {missing.Source.ShortBadge} → {missing.Target.ShortBadge} is not installed.";
            DownloadBannerBtn.IsEnabled = !_viewModel.IsDownloadingPack;
            MissingPackBanner.Visibility = Visibility.Visible;
        }
        else
        {
            MissingPackBanner.Visibility = Visibility.Collapsed;
        }

        // Body panes
        PasteBackBtn.Visibility = _previousWindow != IntPtr.Zero ? Visibility.Visible : Visibility.Collapsed;
        if (_viewModel.IsDualMode && _viewModel.SecondaryTarget is { } secTarget)
        {
            SingleTranslationPane.Visibility = Visibility.Collapsed;
            DualTranslationPane.Visibility = Visibility.Visible;

            DualPanePrimaryFlag.LanguageCode = _viewModel.PrimaryTarget.Code;
            DualPanePrimaryLabel.Text = _viewModel.PrimaryTarget.DisplayName;
            DualPanePrimaryBox.Text = !string.IsNullOrEmpty(_viewModel.PrimaryTranslation)
                ? _viewModel.PrimaryTranslation
                : (_viewModel.ErrorMessage ?? (_viewModel.IsTranslating ? "Translating…" : string.Empty));

            DualPaneSecondaryFlag.LanguageCode = secTarget.Code;
            DualPaneSecondaryLabel.Text = secTarget.DisplayName;
            DualPaneSecondaryBox.Text = _viewModel.SecondaryTranslation;
        }
        else
        {
            DualTranslationPane.Visibility = Visibility.Collapsed;
            SingleTranslationPane.Visibility = Visibility.Visible;

            SingleTargetFlag.LanguageCode = _viewModel.PrimaryTarget.Code;
            SingleTargetLabel.Text = _viewModel.PrimaryTarget.DisplayName;
            SingleTranslationBox.Text = !string.IsNullOrEmpty(_viewModel.PrimaryTranslation)
                ? _viewModel.PrimaryTranslation
                : (_viewModel.ErrorMessage ?? (_viewModel.IsTranslating ? "Translating…" : string.Empty));
        }

        // Status Telemetry
        int chars = _viewModel.SourceText.Length;
        string modeStr = _viewModel.WasCacheHit ? "Cache" : _viewModel.EngineLabel;
        string msStr = _viewModel.LastLatencyMs is { } ms ? $" · {ms} ms" : string.Empty;
        StatusTelemetryText.Text = $"{chars} chars · {modeStr}{msStr}";
    }

    private void UpdateSegmentStyle(Button btn, TextBlock text, bool active)
    {
        if (active)
        {
            btn.Background = (Brush)FindResource("VioletTintBrush");
            text.Foreground = (Brush)FindResource("VioletBrightBrush");
        }
        else
        {
            btn.Background = Brushes.Transparent;
            text.Foreground = (Brush)FindResource("SecondaryTextBrush");
        }
    }

    private void OnHeaderMouseDown(object sender, MouseButtonEventArgs e)
    {
        if (e.LeftButton == MouseButtonState.Pressed)
            DragMove();
    }

    private void OnSourceTextChanged(object sender, TextChangedEventArgs e)
    {
        if (_suppressTextChange) return;
        SourcePlaceholder.Visibility = string.IsNullOrEmpty(SourceTextBox.Text)
            ? Visibility.Visible
            : Visibility.Collapsed;
        _viewModel.UpdateSourceTextFromEditor(SourceTextBox.Text);
    }

    private void OnSourcePickerClick(object sender, RoutedEventArgs e)
    {
        var menu = new ContextMenu();
        var autoItem = new MenuItem { Header = "Auto-Detect" };
        autoItem.Click += (_, _) => _viewModel.SelectSourceLanguage(null);
        menu.Items.Add(autoItem);
        menu.Items.Add(new Separator());

        foreach (var lang in AppLanguage.PopularLanguages)
        {
            var item = new MenuItem { Header = $"{lang.DisplayName} ({lang.ShortBadge})" };
            var captured = lang;
            item.Click += (_, _) => _viewModel.SelectSourceLanguage(captured);
            menu.Items.Add(item);
        }
        menu.PlacementTarget = SourcePickerButton;
        menu.IsOpen = true;
    }

    private void OnOtherLanguageClick(object sender, RoutedEventArgs e)
    {
        var menu = new ContextMenu();
        foreach (var lang in AppLanguage.PopularLanguages)
        {
            if (lang.Code == _viewModel.SourceLanguage.Code)
                continue;
            var item = new MenuItem { Header = $"{lang.DisplayName} ({lang.ShortBadge})" };
            var captured = lang;
            item.Click += (_, _) => _viewModel.SelectSingleTarget(captured);
            menu.Items.Add(item);
        }
        menu.PlacementTarget = OtherLanguageBtn;
        menu.IsOpen = true;
    }

    private void OnSwapClick(object sender, RoutedEventArgs e) => _viewModel.SwapLanguages();

    private void OnSegmentPrimaryClick(object sender, RoutedEventArgs e)
    {
        if (SegmentPrimaryBtn.Tag is AppLanguage lang)
            _viewModel.SelectSingleTarget(lang);
    }

    private void OnSegmentSecondaryClick(object sender, RoutedEventArgs e)
    {
        if (SegmentSecondaryBtn.Tag is AppLanguage lang)
            _viewModel.SelectSingleTarget(lang);
    }

    private void OnSegmentBothClick(object sender, RoutedEventArgs e)
    {
        if (!_viewModel.IsDualMode)
            _viewModel.ToggleDualMode();
    }

    private void OnPinClick(object sender, RoutedEventArgs e) =>
        _viewModel.IsPinned = !_viewModel.IsPinned;

    private void OnSettingsClick(object sender, RoutedEventArgs e) =>
        OpenSettingsRequested?.Invoke();

    private void OnCollapseClick(object sender, RoutedEventArgs e)
    {
        HideToBackground();
        CollapseToCompactRequested?.Invoke();
    }

    private void OnCloseClick(object sender, RoutedEventArgs e)
    {
        if (_viewModel.Settings.KeepRunningInBackground)
            HideToBackground();
        else
            QuitCompletelyRequested?.Invoke();
    }

    private void OnDownloadMissingPackClick(object sender, RoutedEventArgs e)
    {
        if (_viewModel.MissingPackPair is { } pair)
            _ = _viewModel.DownloadPackAsync(pair);
    }

    private void OnSpeakSourceClick(object sender, RoutedEventArgs e) =>
        _speechService.ToggleSpeak(_viewModel.SourceText, _viewModel.SourceLanguage, "editor-source");

    private void OnClearSourceClick(object sender, RoutedEventArgs e)
    {
        SourceTextBox.Text = string.Empty;
        _viewModel.UpdateSourceTextFromEditor(string.Empty);
    }

    private void OnSpeakPrimaryClick(object sender, RoutedEventArgs e) =>
        _speechService.ToggleSpeak(_viewModel.PrimaryTranslation, _viewModel.PrimaryTarget, "editor-primary");

    private void OnSpeakSecondaryClick(object sender, RoutedEventArgs e)
    {
        if (_viewModel.SecondaryTarget is { } sec)
            _speechService.ToggleSpeak(_viewModel.SecondaryTranslation, sec, "editor-secondary");
    }

    private void OnCopyPrimaryClick(object sender, RoutedEventArgs e) => CopyText(_viewModel.PrimaryTranslation, "Copied");

    private void OnCopySecondaryClick(object sender, RoutedEventArgs e) => CopyText(_viewModel.SecondaryTranslation, "Copied 2nd");

    private void OnPastePrimaryClick(object sender, RoutedEventArgs e) => PasteBack(_viewModel.PrimaryTranslation);

    private void OnPasteSecondaryClick(object sender, RoutedEventArgs e) => PasteBack(_viewModel.SecondaryTranslation);

    private void CopyText(string text, string toast)
    {
        var trimmed = text.Trim();
        if (string.IsNullOrEmpty(trimmed)) return;
        try { Clipboard.SetText(trimmed); } catch { return; }
        _viewModel.RecordCurrentInHistoryIfNeeded();
        _viewModel.ShowToast(toast);
    }

    private void PasteBack(string text)
    {
        var trimmed = text.Trim();
        if (string.IsNullOrEmpty(trimmed)) return;
        _viewModel.RecordCurrentInHistoryIfNeeded();
        var target = _previousWindow;
        HideToBackground();
        _ = _hotkeyService.PasteIntoPreviousWindowAsync(trimmed, target);
    }

    private void OnWindowPreviewKeyDown(object sender, KeyEventArgs e)
    {
        var mods = Keyboard.Modifiers;
        bool editing = SourceTextBox.IsKeyboardFocused;

        switch (e.Key)
        {
            case Key.Escape:
                HideToBackground();
                e.Handled = true;
                break;
            case Key.W when mods == ModifierKeys.Control:
                HideToBackground();
                e.Handled = true;
                break;
            case Key.Q when mods == ModifierKeys.Control:
                if (_viewModel.Settings.KeepRunningInBackground)
                    HideToBackground();
                else
                    QuitCompletelyRequested?.Invoke();
                e.Handled = true;
                break;
            case Key.Q when mods == (ModifierKeys.Control | ModifierKeys.Alt):
                QuitCompletelyRequested?.Invoke();
                e.Handled = true;
                break;
            case Key.E when mods == ModifierKeys.Control:
                HideToBackground();
                CollapseToCompactRequested?.Invoke();
                e.Handled = true;
                break;
            case Key.D when mods == ModifierKeys.Control:
                _viewModel.ToggleDualMode();
                e.Handled = true;
                break;
            case Key.S when mods == ModifierKeys.Control:
                _viewModel.SwapLanguages();
                e.Handled = true;
                break;
            case Key.D1 when mods == ModifierKeys.Control:
                CopyText(_viewModel.PrimaryTranslation, "Copied");
                e.Handled = true;
                break;
            case Key.D2 when mods == ModifierKeys.Control && _viewModel.IsDualMode:
                CopyText(_viewModel.SecondaryTranslation, "Copied 2nd");
                e.Handled = true;
                break;
            case Key.Enter when mods == ModifierKeys.Control:
                PasteBack(_viewModel.PrimaryTranslation);
                e.Handled = true;
                break;
            case Key.Enter when mods == ModifierKeys.None && !editing:
                CopyText(_viewModel.PrimaryTranslation, "Copied");
                HideToBackground();
                e.Handled = true;
                break;
            case Key.Tab when !editing:
                _viewModel.CycleQuickTarget();
                e.Handled = true;
                break;
            case Key.OemComma when mods == ModifierKeys.Control:
                OpenSettingsRequested?.Invoke();
                e.Handled = true;
                break;
        }
    }
}
