using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using TranslateTurbo.App.Controls;
using TranslateTurbo.App.Native;
using TranslateTurbo.App.ViewModels;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.App.Views;

public partial class OnboardingWindow : Window
{
    private readonly TranslatorViewModel _viewModel;
    private int _step;
    private bool _suppressUiEvents;
    private bool _allowCloseForExit;

    public event Action? Finished;

    public OnboardingWindow(TranslatorViewModel viewModel)
    {
        _viewModel = viewModel;
        InitializeComponent();
        SourceInitialized += (_, _) => Win32Interop.ApplyDarkTitleAndRoundedCorners(this);
        _viewModel.PropertyChanged += OnViewModelPropertyChanged;

        PopulateCombos();
        OnlineFallbackCheck.IsChecked = _viewModel.Settings.AllowOnlineFallback;
        UpdatePlacementCards();
        RenderStep(0);
    }

    public void ForceCloseForExit()
    {
        _allowCloseForExit = true;
        Close();
    }

    private void OnWindowClosing(object? sender, CancelEventArgs e)
    {
        if (_allowCloseForExit) return;
        e.Cancel = true;
        Hide();
    }

    private void OnViewModelPropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName is nameof(TranslatorViewModel.PackStatuses)
            or nameof(TranslatorViewModel.IsDownloadingPack)
            or nameof(TranslatorViewModel.DownloadProgress))
        {
            if (_step == 1)
                RebuildPackRows();
        }
    }

    private void PopulateCombos()
    {
        _suppressUiEvents = true;
        NativeCombo.Items.Clear();
        foreach (var lang in AppLanguage.PopularLanguages)
            NativeCombo.Items.Add(lang);
        SelectLanguageInCombo(NativeCombo, _viewModel.Settings.NativeLanguage);
        RebuildTargetCombos();
        UpdateRoutingSummary();
        _suppressUiEvents = false;
    }

    private void RebuildTargetCombos()
    {
        var native = _viewModel.Settings.NativeLanguage;
        var primary = _viewModel.Settings.PrimaryTargetLanguage;
        var secondary = _viewModel.Settings.SecondaryTargetLanguage;

        PrimaryCombo.Items.Clear();
        foreach (var lang in AppLanguage.PopularLanguages.Where(l => l.Code != native.Code))
            PrimaryCombo.Items.Add(lang);
        SelectLanguageInCombo(PrimaryCombo, primary);

        SecondaryCombo.Items.Clear();
        SecondaryCombo.Items.Add("None (2-language mode)");
        foreach (var lang in AppLanguage.PopularLanguages.Where(l => l.Code != native.Code && l.Code != primary.Code))
            SecondaryCombo.Items.Add(lang);

        if (secondary is null)
            SecondaryCombo.SelectedIndex = 0;
        else
            SelectLanguageInCombo(SecondaryCombo, secondary);
    }

    private static void SelectLanguageInCombo(ComboBox combo, AppLanguage target)
    {
        for (int i = 0; i < combo.Items.Count; i++)
        {
            if (combo.Items[i] is AppLanguage lang && lang.Code == target.Code)
            {
                combo.SelectedIndex = i;
                return;
            }
        }
        if (combo.Items.Count > 0)
            combo.SelectedIndex = 0;
    }

    private void OnLanguageSelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressUiEvents) return;
        _suppressUiEvents = true;

        if (sender == NativeCombo && NativeCombo.SelectedItem is AppLanguage newNative)
            _viewModel.Settings.NativeLanguage = newNative;
        else if (sender == PrimaryCombo && PrimaryCombo.SelectedItem is AppLanguage newPrimary)
            _viewModel.Settings.PrimaryTargetLanguage = newPrimary;
        else if (sender == SecondaryCombo)
            _viewModel.Settings.SecondaryTargetLanguage = SecondaryCombo.SelectedItem as AppLanguage;

        RebuildTargetCombos();
        UpdateRoutingSummary();
        _suppressUiEvents = false;
        _viewModel.ApplyLanguageProfileChange();
    }

    private void UpdateRoutingSummary()
    {
        var n = _viewModel.Settings.NativeLanguage.ShortBadge;
        var p = _viewModel.Settings.PrimaryTargetLanguage.ShortBadge;
        var s = _viewModel.Settings.SecondaryTargetLanguage?.ShortBadge;
        RoutingSummaryText.Text = s is null
            ? $"Any → {n}  ·  {n} → {p}"
            : $"Any → {n}  ·  {n} → {p} + {s}";
    }

    private void RenderStep(int step)
    {
        _step = Math.Clamp(step, 0, 2);

        Step1Panel.Visibility = _step == 0 ? Visibility.Visible : Visibility.Collapsed;
        Step2Panel.Visibility = _step == 1 ? Visibility.Visible : Visibility.Collapsed;
        Step3Panel.Visibility = _step == 2 ? Visibility.Visible : Visibility.Collapsed;

        var activeBrush = (Brush)FindResource("PrimaryTextBrush");
        var mutedBrush = (Brush)FindResource("SecondaryTextBrush");
        var violetBrush = (Brush)FindResource("VioletAccentBrush");

        StepTab0Text.Foreground = _step == 0 ? activeBrush : mutedBrush;
        StepTab1Text.Foreground = _step == 1 ? activeBrush : mutedBrush;
        StepTab2Text.Foreground = _step == 2 ? activeBrush : mutedBrush;

        StepTab0Bar.Fill = _step == 0 ? violetBrush : Brushes.Transparent;
        StepTab1Bar.Fill = _step == 1 ? violetBrush : Brushes.Transparent;
        StepTab2Bar.Fill = _step == 2 ? violetBrush : Brushes.Transparent;

        LeftNavBtn.Content = _step == 0 ? "Skip" : "Back";
        RightNavBtn.Content = _step < 2 ? "Continue" : "Finish";

        if (_step == 1)
        {
            _ = _viewModel.RefreshPackStatusesAsync();
            RebuildPackRows();
        }
    }

    private void RebuildPackRows()
    {
        PackListStack.Children.Clear();
        var pairs = _viewModel.Settings.TrackedLanguagePairs;
        var hairline = (Brush)FindResource("HairlineBrush");
        var primaryBrush = (Brush)FindResource("PrimaryTextBrush");
        var secondaryBrush = (Brush)FindResource("SecondaryTextBrush");
        var greenBrush = (Brush)FindResource("SuccessGreenBrush");

        for (int i = 0; i < pairs.Count; i++)
        {
            var pair = pairs[i];
            if (i > 0)
            {
                PackListStack.Children.Add(new Rectangle { Height = 1, Fill = hairline });
            }

            var row = new DockPanel { Margin = new Thickness(14, 9, 14, 9) };
            var left = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            left.Children.Add(new LanguageFlagControl { LanguageCode = pair.SourceCode, Width = 15, Height = 11, VerticalAlignment = VerticalAlignment.Center });
            left.Children.Add(new TextBlock
            {
                Text = $"{pair.Source.ShortBadge} → ",
                FontFamily = new FontFamily("Consolas"),
                FontSize = 12,
                Foreground = primaryBrush,
                Margin = new Thickness(7, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            });
            left.Children.Add(new LanguageFlagControl { LanguageCode = pair.TargetCode, Width = 15, Height = 11, VerticalAlignment = VerticalAlignment.Center });
            left.Children.Add(new TextBlock
            {
                Text = pair.Target.ShortBadge,
                FontFamily = new FontFamily("Consolas"),
                FontSize = 12,
                Foreground = primaryBrush,
                Margin = new Thickness(7, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            });
            DockPanel.SetDock(left, Dock.Left);
            row.Children.Add(left);

            var status = _viewModel.PackStatuses.TryGetValue(pair, out var st) ? st : LanguagePackStatus.NeedsDownload;
            if (status == LanguagePackStatus.Installed)
            {
                var readyLabel = new TextBlock
                {
                    Text = "✓ Ready",
                    FontSize = 11.5,
                    FontWeight = FontWeights.Medium,
                    Foreground = greenBrush,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center
                };
                DockPanel.SetDock(readyLabel, Dock.Right);
                row.Children.Add(readyLabel);
            }
            else if (status == LanguagePackStatus.Unsupported)
            {
                var unavail = new TextBlock
                {
                    Text = "Online only",
                    FontSize = 11,
                    Foreground = secondaryBrush,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center
                };
                DockPanel.SetDock(unavail, Dock.Right);
                row.Children.Add(unavail);
            }
            else
            {
                var dlBtn = new Button
                {
                    Content = _viewModel.IsDownloadingPack ? "Working…" : "Download",
                    Style = (Style)FindResource("HairlineOutlineButtonStyle"),
                    Padding = new Thickness(9, 3, 9, 3),
                    FontSize = 11,
                    IsEnabled = !_viewModel.IsDownloadingPack,
                    HorizontalAlignment = HorizontalAlignment.Right
                };
                var capturedPair = pair;
                dlBtn.Click += (_, _) => _ = _viewModel.DownloadPackAsync(capturedPair);
                DockPanel.SetDock(dlBtn, Dock.Right);
                row.Children.Add(dlBtn);
            }

            PackListStack.Children.Add(row);
        }
    }

    private void OnOnlineFallbackChanged(object sender, RoutedEventArgs e)
    {
        _viewModel.Settings.AllowOnlineFallback = OnlineFallbackCheck.IsChecked == true;
    }

    private void UpdatePlacementCards()
    {
        var selected = _viewModel.Settings.WindowPlacement;
        StylePlacementCard(PlaceCardNear, selected == WindowPlacementMode.NearSelection);
        StylePlacementCard(PlaceCardSide, selected == WindowPlacementMode.SmartSide);
        StylePlacementCard(PlaceCardTopRight, selected == WindowPlacementMode.TopRight);
        StylePlacementCard(PlaceCardCenter, selected == WindowPlacementMode.Center);
    }

    private void StylePlacementCard(Border card, bool active)
    {
        card.Background = active ? (Brush)FindResource("VioletTintBrush") : (Brush)FindResource("SubtleFillBrush");
        card.BorderBrush = active ? (Brush)FindResource("VioletAccentBrush") : (Brush)FindResource("HairlineBrush");
    }

    private void OnPlaceNearClick(object sender, MouseButtonEventArgs e) { _viewModel.Settings.WindowPlacement = WindowPlacementMode.NearSelection; UpdatePlacementCards(); }
    private void OnPlaceSideClick(object sender, MouseButtonEventArgs e) { _viewModel.Settings.WindowPlacement = WindowPlacementMode.SmartSide; UpdatePlacementCards(); }
    private void OnPlaceTopRightClick(object sender, MouseButtonEventArgs e) { _viewModel.Settings.WindowPlacement = WindowPlacementMode.TopRight; UpdatePlacementCards(); }
    private void OnPlaceCenterClick(object sender, MouseButtonEventArgs e) { _viewModel.Settings.WindowPlacement = WindowPlacementMode.Center; UpdatePlacementCards(); }

    private void OnLeftNavClick(object sender, RoutedEventArgs e)
    {
        if (_step == 0)
            CompleteOnboarding();
        else
            RenderStep(_step - 1);
    }

    private void OnRightNavClick(object sender, RoutedEventArgs e)
    {
        if (_step < 2)
            RenderStep(_step + 1);
        else
            CompleteOnboarding();
    }

    private void CompleteOnboarding()
    {
        _viewModel.Settings.HasCompletedOnboarding = true;
        _viewModel.ApplyLanguageProfileChange();
        Hide();
        Finished?.Invoke();
    }
}
