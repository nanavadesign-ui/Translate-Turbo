using System;
using System.ComponentModel;
using System.Globalization;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using TranslateTurbo.App.Native;
using TranslateTurbo.App.ViewModels;
using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;

namespace TranslateTurbo.App.Views;

public partial class CompactCardWindow : Window
{
    private readonly TranslatorViewModel _viewModel;
    private readonly SpeechService _speechService;
    private readonly GlobalHotkeyService _hotkeyService;

    private IntPtr _previousWindow;
    private CancellationTokenSource? _presentCts;
    private long _dismissGeneration;
    private VerticalAnchor _verticalAnchor = VerticalAnchor.TopFixed;

    public event Action<IntPtr>? ExpandRequested;
    public event Action? QuitCompletelyRequested;

    public CompactCardWindow(
        TranslatorViewModel viewModel,
        SpeechService speechService,
        GlobalHotkeyService hotkeyService)
    {
        _viewModel = viewModel;
        _speechService = speechService;
        _hotkeyService = hotkeyService;

        InitializeComponent();
        _viewModel.PropertyChanged += OnViewModelPropertyChanged;
    }

    public void PrewarmHierarchy()
    {
        Measure(new Size(320, 120));
        UpdateLayout();
    }

    public async Task ShowCapturedAsync(string text, IntPtr previousWindow)
    {
        _presentCts?.Cancel();
        _presentCts?.Dispose();
        var cts = new CancellationTokenSource();
        _presentCts = cts;
        var token = cts.Token;

        _previousWindow = previousWindow;

        if (!Win32Interop.GetCursorPos(out var pt))
            pt = new Win32Interop.POINT { X = 600, Y = 400 };
        var (workArea, cursorDip, scaleX, scaleY) = Win32Interop.GetMonitorMetricsAtPoint(pt.X, pt.Y);
        var selectionRect = GlobalHotkeyService.TryGetSelectionRectDip(scaleX, scaleY);

        _viewModel.TranslateCapturedText(text);

        if (string.IsNullOrEmpty(_viewModel.PrimaryTranslation)
            && _viewModel.ErrorMessage is null
            && _viewModel.MissingPackPair is null)
        {
            await _viewModel.WaitForCurrentTranslationAsync(42).ConfigureAwait(true);
            if (token.IsCancellationRequested)
                return;
        }

        SyncContentFromViewModel();
        var desiredSize = ComputeDesiredSize(workArea);
        var placement = WindowPlacementCalculator.ComputePlacement(
            _viewModel.Settings.WindowPlacement,
            new ScreenSize(desiredSize.Width, desiredSize.Height),
            workArea,
            cursorDip,
            selectionRect,
            edgeMargin: 14,
            selectionGap: 10);

        _verticalAnchor = placement.VerticalAnchor;
        AnimateIn(placement.Origin, desiredSize);
    }

    public void Dismiss(bool animated = true)
    {
        _presentCts?.Cancel();
        _presentCts = null;
        _speechService.Stop();

        if (!IsVisible)
            return;

        var gen = Interlocked.Increment(ref _dismissGeneration);
        if (!animated)
        {
            Hide();
            RootBorder.Opacity = 1;
            return;
        }

        var fadeOut = new DoubleAnimation(RootBorder.Opacity, 0.0, TimeSpan.FromMilliseconds(90))
        {
            EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseIn }
        };
        fadeOut.Completed += (_, _) =>
        {
            if (Interlocked.Read(ref _dismissGeneration) == gen)
            {
                Hide();
                RootBorder.Opacity = 1;
            }
        };
        RootBorder.BeginAnimation(OpacityProperty, fadeOut);
    }

    private void AnimateIn(ScreenPoint targetOrigin, Size targetSize)
    {
        Interlocked.Increment(ref _dismissGeneration);

        bool wasVisible = IsVisible;
        Width = targetSize.Width;
        Height = targetSize.Height;

        if (!wasVisible)
        {
            double startY = _verticalAnchor == VerticalAnchor.BottomFixed
                ? targetOrigin.Y + 6
                : targetOrigin.Y - 6;

            Left = targetOrigin.X;
            Top = startY;
            RootBorder.Opacity = 0;
            CardScaleTransform.ScaleX = 0.965;
            CardScaleTransform.ScaleY = 0.965;

            Show();

            var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            var dur = TimeSpan.FromMilliseconds(150);

            RootBorder.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, dur) { EasingFunction = ease });
            BeginAnimation(TopProperty, new DoubleAnimation(startY, targetOrigin.Y, dur) { EasingFunction = ease });
            CardScaleTransform.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.965, 1.0, dur) { EasingFunction = ease });
            CardScaleTransform.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(0.965, 1.0, dur) { EasingFunction = ease });
        }
        else
        {
            Left = targetOrigin.X;
            Top = targetOrigin.Y;
            RootBorder.Opacity = 1;
        }
    }

    private void OnViewModelPropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName is nameof(TranslatorViewModel.PrimaryTranslation)
            or nameof(TranslatorViewModel.SecondaryTranslation)
            or nameof(TranslatorViewModel.IsDualMode)
            or nameof(TranslatorViewModel.MissingPackPair)
            or nameof(TranslatorViewModel.ErrorMessage)
            or nameof(TranslatorViewModel.ToastMessage)
            or nameof(TranslatorViewModel.IsDownloadingPack)
            or nameof(TranslatorViewModel.DownloadProgress))
        {
            SyncContentFromViewModel();
            if (IsVisible && e.PropertyName is not nameof(TranslatorViewModel.ToastMessage))
                ResizeInPlacePreservingAnchor();
        }
    }

    private void SyncContentFromViewModel()
    {
        if (!string.IsNullOrEmpty(_viewModel.ToastMessage))
        {
            ToastTextBlock.Text = _viewModel.ToastMessage;
            ToastTextBlock.Visibility = Visibility.Visible;
        }
        else
        {
            ToastTextBlock.Visibility = Visibility.Collapsed;
        }

        if (_viewModel.MissingPackPair is { } missing)
        {
            MissingPackText.Text = _viewModel.IsDownloadingPack
                ? $"Downloading {missing.Source.ShortBadge} → {missing.Target.ShortBadge} ({(int)(_viewModel.DownloadProgress * 100)}%)…"
                : $"Pack {missing.Source.ShortBadge} → {missing.Target.ShortBadge} not installed";
            DownloadPackButton.IsEnabled = !_viewModel.IsDownloadingPack;
            MissingPackBanner.Visibility = Visibility.Visible;
        }
        else
        {
            MissingPackBanner.Visibility = Visibility.Collapsed;
        }

        if (_viewModel.IsDualMode && _viewModel.SecondaryTarget is { } sec)
        {
            SingleTranslationText.Visibility = Visibility.Collapsed;
            DualTranslationPanel.Visibility = Visibility.Visible;

            DualPrimaryFlag.LanguageCode = _viewModel.PrimaryTarget.Code;
            DualPrimaryLabel.Text = _viewModel.PrimaryTarget.DisplayName;
            DualPrimaryText.Text = string.IsNullOrEmpty(_viewModel.PrimaryTranslation)
                ? (_viewModel.ErrorMessage ?? "Translating…")
                : _viewModel.PrimaryTranslation;

            DualSecondaryFlag.LanguageCode = sec.Code;
            DualSecondaryLabel.Text = sec.DisplayName;
            DualSecondaryText.Text = string.IsNullOrEmpty(_viewModel.SecondaryTranslation)
                ? "…"
                : _viewModel.SecondaryTranslation;
        }
        else
        {
            DualTranslationPanel.Visibility = Visibility.Collapsed;
            SingleTranslationText.Visibility = Visibility.Visible;

            if (!string.IsNullOrEmpty(_viewModel.PrimaryTranslation))
                SingleTranslationText.Text = _viewModel.PrimaryTranslation;
            else if (!string.IsNullOrEmpty(_viewModel.ErrorMessage))
                SingleTranslationText.Text = _viewModel.ErrorMessage;
            else if (string.IsNullOrWhiteSpace(_viewModel.SourceText))
                SingleTranslationText.Text = "Press Ctrl+E to type or Ctrl+C × 2 anywhere";
            else
                SingleTranslationText.Text = "Translating…";
        }
    }

    private void ResizeInPlacePreservingAnchor()
    {
        if (!Win32Interop.GetCursorPos(out var pt))
            pt = new Win32Interop.POINT { X = (int)Left, Y = (int)Top };
        var (workArea, _, _, _) = Win32Interop.GetMonitorMetricsAtPoint(pt.X, pt.Y);
        var next = ComputeDesiredSize(workArea);

        if (Math.Abs(next.Width - Width) < 2 && Math.Abs(next.Height - Height) < 2)
            return;

        double margin = 14;
        double minX = workArea.Left + margin;
        double maxX = Math.Max(minX, workArea.Right - next.Width - margin);
        double minY = workArea.Top + margin;
        double maxY = Math.Max(minY, workArea.Bottom - next.Height - margin);

        double rawY = _verticalAnchor == VerticalAnchor.BottomFixed
            ? (Top + Height) - next.Height
            : Top;

        double newX = Math.Round(Math.Clamp(Left, minX, maxX));
        double newY = Math.Round(Math.Clamp(rawY, minY, maxY));

        var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
        var dur = TimeSpan.FromMilliseconds(135);
        BeginAnimation(LeftProperty, new DoubleAnimation(Left, newX, dur) { EasingFunction = ease });
        BeginAnimation(TopProperty, new DoubleAnimation(Top, newY, dur) { EasingFunction = ease });
        BeginAnimation(WidthProperty, new DoubleAnimation(Width, next.Width, dur) { EasingFunction = ease });
        BeginAnimation(HeightProperty, new DoubleAnimation(Height, next.Height, dur) { EasingFunction = ease });
    }

    private Size ComputeDesiredSize(ScreenRect workArea)
    {
        bool hasBanner = _viewModel.MissingPackPair is not null;
        if (_viewModel.IsDualMode)
        {
            var p = string.IsNullOrEmpty(_viewModel.PrimaryTranslation) ? _viewModel.SourceText : _viewModel.PrimaryTranslation;
            var s = string.IsNullOrEmpty(_viewModel.SecondaryTranslation) ? _viewModel.SourceText : _viewModel.SecondaryTranslation;
            double maxSingle = Math.Max(MeasureSingleLineWidth(p, 13.5), MeasureSingleLineWidth(s, 13.5));
            double w = CompactCardSizingCalculator.PreferredWidth(
                maxSingle,
                Math.Max(p.Length, s.Length),
                p.Contains('\n') || s.Contains('\n'),
                isDualMode: true,
                workArea);
            double innerW = w - CompactCardSizingCalculator.HorizontalPadding;
            double h1 = Math.Max(20, MeasureWrappedHeight(p, innerW, 13.5, 19.0));
            double h2 = Math.Max(20, MeasureWrappedHeight(s, innerW, 13.5, 19.0));
            double bodyH = h1 + h2 + 44 + CompactCardSizingCalculator.VerticalBodyPadding;
            double h = CompactCardSizingCalculator.ComputeHeight(bodyH, isDualMode: true, hasBanner, workArea);
            return new Size(w, h);
        }

        var sample = !string.IsNullOrEmpty(_viewModel.PrimaryTranslation)
            ? _viewModel.PrimaryTranslation
            : _viewModel.ErrorMessage ?? "Translating…";

        double sw = MeasureSingleLineWidth(sample, 14.5);
        double width = CompactCardSizingCalculator.PreferredWidth(
            sw,
            sample.Length,
            sample.Contains('\n'),
            isDualMode: false,
            workArea);
        double inner = width - CompactCardSizingCalculator.HorizontalPadding;
        double textH = Math.Max(22, MeasureWrappedHeight(sample, inner, 14.5, 20.5));
        double height = CompactCardSizingCalculator.ComputeHeight(
            textH + CompactCardSizingCalculator.VerticalBodyPadding,
            isDualMode: false,
            hasBanner,
            workArea);
        return new Size(width, height);
    }

    private double MeasureSingleLineWidth(string text, double fontSize)
    {
        double maxW = 0;
        var typeface = new Typeface(FontFamily, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal);
        var dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
        foreach (var line in text.Split('\n'))
        {
            var ft = new FormattedText(
                line,
                CultureInfo.CurrentUICulture,
                FlowDirection.LeftToRight,
                typeface,
                fontSize,
                Brushes.White,
                dpi);
            maxW = Math.Max(maxW, ft.WidthIncludingTrailingWhitespace);
        }
        return maxW;
    }

    private double MeasureWrappedHeight(string text, double maxWidth, double fontSize, double lineHeight)
    {
        var typeface = new Typeface(FontFamily, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal);
        var dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
        var ft = new FormattedText(
            string.IsNullOrEmpty(text) ? " " : text,
            CultureInfo.CurrentUICulture,
            FlowDirection.LeftToRight,
            typeface,
            fontSize,
            Brushes.White,
            dpi)
        {
            MaxTextWidth = Math.Max(40, maxWidth),
            LineHeight = lineHeight
        };
        return Math.Ceiling(ft.Height);
    }

    private void OnHeaderMouseDown(object sender, MouseButtonEventArgs e)
    {
        if (e.LeftButton == MouseButtonState.Pressed)
            DragMove();
    }

    private void OnBodyMouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (e.ClickCount == 2)
            CopyAndMaybeClose(closeAfter: false);
    }

    private void OnSpeakClick(object sender, RoutedEventArgs e)
    {
        _speechService.ToggleSpeak(_viewModel.PrimaryTranslation, _viewModel.PrimaryTarget, "compact-primary");
    }

    private void OnCopyClick(object sender, RoutedEventArgs e) => CopyAndMaybeClose(closeAfter: false);

    private void OnExpandClick(object sender, RoutedEventArgs e)
    {
        Dismiss(animated: false);
        ExpandRequested?.Invoke(_previousWindow);
    }

    private void OnCloseClick(object sender, RoutedEventArgs e) => Dismiss();

    private void OnDownloadMissingPackClick(object sender, RoutedEventArgs e)
    {
        if (_viewModel.MissingPackPair is { } pair)
            _ = _viewModel.DownloadPackAsync(pair);
    }

    private void OnWindowPreviewKeyDown(object sender, KeyEventArgs e)
    {
        var mods = Keyboard.Modifiers;
        switch (e.Key)
        {
            case Key.Escape:
                Dismiss();
                e.Handled = true;
                break;
            case Key.W when mods == ModifierKeys.Control:
                Dismiss();
                e.Handled = true;
                break;
            case Key.E when mods == ModifierKeys.Control:
                Dismiss(animated: false);
                ExpandRequested?.Invoke(_previousWindow);
                e.Handled = true;
                break;
            case Key.D when mods == ModifierKeys.Control:
                _viewModel.ToggleDualMode();
                e.Handled = true;
                break;
            case Key.Tab when mods == ModifierKeys.None:
                _viewModel.CycleQuickTarget();
                e.Handled = true;
                break;
            case Key.Enter when mods == ModifierKeys.None:
                CopyAndMaybeClose(closeAfter: true);
                e.Handled = true;
                break;
            case Key.Enter when mods == ModifierKeys.Control:
                PasteBackAndDismiss();
                e.Handled = true;
                break;
            case Key.Q when mods == (ModifierKeys.Control | ModifierKeys.Alt):
                QuitCompletelyRequested?.Invoke();
                e.Handled = true;
                break;
        }
    }

    private void CopyAndMaybeClose(bool closeAfter)
    {
        var text = _viewModel.PrimaryTranslation.Trim();
        if (string.IsNullOrEmpty(text))
            return;

        try { Clipboard.SetText(text); } catch { return; }
        _viewModel.RecordCurrentInHistoryIfNeeded();
        _viewModel.ShowToast("Copied");

        if (closeAfter)
            Dismiss();
    }

    private void PasteBackAndDismiss()
    {
        var text = _viewModel.PrimaryTranslation.Trim();
        if (string.IsNullOrEmpty(text))
            return;
        _viewModel.RecordCurrentInHistoryIfNeeded();
        var target = _previousWindow;
        Dismiss(animated: false);
        _ = _hotkeyService.PasteIntoPreviousWindowAsync(text, target);
    }
}
