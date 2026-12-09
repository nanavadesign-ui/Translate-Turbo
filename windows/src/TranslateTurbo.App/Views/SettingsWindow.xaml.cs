using System;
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

public partial class SettingsWindow : Window
{
    private readonly TranslatorViewModel _viewModel;
    private bool _suppressEvents;
    private bool _allowCloseForExit;
    private int _activeTab;

    public event Action? OpenOnboardingRequested;
    public event Action<TranslationHistoryItem>? OpenHistoryItemRequested;

    public SettingsWindow(TranslatorViewModel viewModel)
    {
        _viewModel = viewModel;
        InitializeComponent();
        SourceInitialized += (_, _) => Win32Interop.ApplyDarkTitleAndRoundedCorners(this);
        _viewModel.PropertyChanged += OnViewModelPropertyChanged;
        LoadFromSettings();
        SelectTab(0);
    }

    public void RefreshBeforeShow()
    {
        LoadFromSettings();
        if (_activeTab == 1)
            RebuildPackRows();
        else if (_activeTab == 2)
            RebuildHistoryRows();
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
            if (_activeTab == 1)
                RebuildPackRows();
        }
    }

    private void LoadFromSettings()
    {
        _suppressEvents = true;

        DoubleCopyCheck.IsChecked = _viewModel.Settings.EnableDoubleCopy;
        DoubleTapSlider.Value = _viewModel.Settings.DoubleTapWindowMs;
        DoubleTapValueText.Text = $"{_viewModel.Settings.DoubleTapWindowMs} ms";
        AltSpaceCheck.IsChecked = _viewModel.Settings.EnableAltSpaceShortcut;
        KeepBackgroundCheck.IsChecked = _viewModel.Settings.KeepRunningInBackground;
        StartAtLoginCheck.IsChecked = _viewModel.Settings.StartAtLogin;
        SettingsOnlineFallbackCheck.IsChecked = _viewModel.Settings.AllowOnlineFallback;

        PopupStyleCombo.Items.Clear();
        PopupStyleCombo.Items.Add("Compact Card (Translation Only)");
        PopupStyleCombo.Items.Add("Full Translator Window");
        PopupStyleCombo.SelectedIndex = _viewModel.Settings.QuickTranslateStyle == QuickTranslateStyle.CompactCard ? 0 : 1;

        PlacementCombo.Items.Clear();
        PlacementCombo.Items.Add("Near Text (Recommended)");
        PlacementCombo.Items.Add("Smart Side");
        PlacementCombo.Items.Add("Top-Right Corner");
        PlacementCombo.Items.Add("Center");
        PlacementCombo.SelectedIndex = (int)_viewModel.Settings.WindowPlacement;

        SettingsNativeCombo.Items.Clear();
        foreach (var lang in AppLanguage.PopularLanguages)
            SettingsNativeCombo.Items.Add(lang);
        SelectLanguageInCombo(SettingsNativeCombo, _viewModel.Settings.NativeLanguage);
        RebuildTargetLanguageCombos();

        _suppressEvents = false;
    }

    private void RebuildTargetLanguageCombos()
    {
        var native = _viewModel.Settings.NativeLanguage;
        var primary = _viewModel.Settings.PrimaryTargetLanguage;
        var secondary = _viewModel.Settings.SecondaryTargetLanguage;

        SettingsPrimaryCombo.Items.Clear();
        foreach (var lang in AppLanguage.PopularLanguages.Where(l => l.Code != native.Code))
            SettingsPrimaryCombo.Items.Add(lang);
        SelectLanguageInCombo(SettingsPrimaryCombo, primary);

        SettingsSecondaryCombo.Items.Clear();
        SettingsSecondaryCombo.Items.Add("None (2-language mode)");
        foreach (var lang in AppLanguage.PopularLanguages.Where(l => l.Code != native.Code && l.Code != primary.Code))
            SettingsSecondaryCombo.Items.Add(lang);
        if (secondary is null)
            SettingsSecondaryCombo.SelectedIndex = 0;
        else
            SelectLanguageInCombo(SettingsSecondaryCombo, secondary);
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

    private void SelectTab(int index)
    {
        _activeTab = index;
        TabGeneralPanel.Visibility = index == 0 ? Visibility.Visible : Visibility.Collapsed;
        TabLanguagesPanel.Visibility = index == 1 ? Visibility.Visible : Visibility.Collapsed;
        TabHistoryPanel.Visibility = index == 2 ? Visibility.Visible : Visibility.Collapsed;

        var active = (Brush)FindResource("PrimaryTextBrush");
        var muted = (Brush)FindResource("SecondaryTextBrush");
        var violet = (Brush)FindResource("VioletAccentBrush");

        Tab0Text.Foreground = index == 0 ? active : muted;
        Tab1Text.Foreground = index == 1 ? active : muted;
        Tab2Text.Foreground = index == 2 ? active : muted;

        Tab0Bar.Fill = index == 0 ? violet : Brushes.Transparent;
        Tab1Bar.Fill = index == 1 ? violet : Brushes.Transparent;
        Tab2Bar.Fill = index == 2 ? violet : Brushes.Transparent;

        if (index == 1)
        {
            _ = _viewModel.RefreshPackStatusesAsync();
            RebuildPackRows();
        }
        else if (index == 2)
        {
            RebuildHistoryRows();
        }
    }

    private void RebuildPackRows()
    {
        SettingsPackListStack.Children.Clear();
        var pairs = _viewModel.Settings.TrackedLanguagePairs;
        var hairline = (Brush)FindResource("HairlineBrush");
        var primary = (Brush)FindResource("PrimaryTextBrush");
        var secondary = (Brush)FindResource("SecondaryTextBrush");
        var green = (Brush)FindResource("SuccessGreenBrush");

        for (int i = 0; i < pairs.Count; i++)
        {
            var pair = pairs[i];
            if (i > 0)
                SettingsPackListStack.Children.Add(new Rectangle { Height = 1, Fill = hairline });

            var row = new DockPanel { Margin = new Thickness(12, 8, 12, 8) };
            var left = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            left.Children.Add(new LanguageFlagControl { LanguageCode = pair.SourceCode, Width = 15, Height = 11, VerticalAlignment = VerticalAlignment.Center });
            left.Children.Add(new TextBlock
            {
                Text = $"{pair.Source.ShortBadge} → ",
                FontFamily = new FontFamily("Consolas"),
                FontSize = 12,
                Foreground = primary,
                Margin = new Thickness(6, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            });
            left.Children.Add(new LanguageFlagControl { LanguageCode = pair.TargetCode, Width = 15, Height = 11, VerticalAlignment = VerticalAlignment.Center });
            left.Children.Add(new TextBlock
            {
                Text = pair.Target.ShortBadge,
                FontFamily = new FontFamily("Consolas"),
                FontSize = 12,
                Foreground = primary,
                Margin = new Thickness(6, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            });
            DockPanel.SetDock(left, Dock.Left);
            row.Children.Add(left);

            var status = _viewModel.PackStatuses.TryGetValue(pair, out var st) ? st : LanguagePackStatus.NeedsDownload;
            if (status == LanguagePackStatus.Installed)
            {
                var right = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
                right.Children.Add(new TextBlock
                {
                    Text = "✓ Ready",
                    FontSize = 11.5,
                    FontWeight = FontWeights.Medium,
                    Foreground = green,
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(0, 0, 8, 0)
                });
                var removeBtn = new Button
                {
                    Content = "✕",
                    Style = (Style)FindResource("FlatIconButtonStyle"),
                    Width = 20,
                    Height = 20,
                    ToolTip = "Delete downloaded model"
                };
                var captured = pair;
                removeBtn.Click += (_, _) => _viewModel.DeletePack(captured);
                right.Children.Add(removeBtn);
                DockPanel.SetDock(right, Dock.Right);
                row.Children.Add(right);
            }
            else if (status == LanguagePackStatus.Unsupported)
            {
                var unavail = new TextBlock
                {
                    Text = "Online only",
                    FontSize = 11,
                    Foreground = secondary,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center
                };
                DockPanel.SetDock(unavail, Dock.Right);
                row.Children.Add(unavail);
            }
            else
            {
                var btn = new Button
                {
                    Content = _viewModel.IsDownloadingPack
                        ? $"Downloading ({(int)(_viewModel.DownloadProgress * 100)}%)"
                        : "Download",
                    Style = (Style)FindResource("HairlineOutlineButtonStyle"),
                    Padding = new Thickness(9, 3, 9, 3),
                    FontSize = 11,
                    IsEnabled = !_viewModel.IsDownloadingPack,
                    HorizontalAlignment = HorizontalAlignment.Right
                };
                var captured = pair;
                btn.Click += (_, _) => _ = _viewModel.DownloadPackAsync(captured);
                DockPanel.SetDock(btn, Dock.Right);
                row.Children.Add(btn);
            }

            SettingsPackListStack.Children.Add(row);
        }
    }

    private void RebuildHistoryRows()
    {
        HistoryListStack.Children.Clear();
        var items = _viewModel.History.Items;
        HistoryCountText.Text = $"Saved: {items.Count}";

        var hairline = (Brush)FindResource("HairlineBrush");
        var primary = (Brush)FindResource("PrimaryTextBrush");
        var secondary = (Brush)FindResource("SecondaryTextBrush");

        if (items.Count == 0)
        {
            HistoryListStack.Children.Add(new TextBlock
            {
                Text = "No saved translations yet.",
                FontSize = 12,
                Foreground = secondary,
                Margin = new Thickness(14, 14, 14, 14)
            });
            return;
        }

        for (int i = 0; i < items.Count; i++)
        {
            var entry = items[i];
            if (i > 0)
                HistoryListStack.Children.Add(new Rectangle { Height = 1, Fill = hairline });

            var container = new StackPanel
            {
                Margin = new Thickness(12, 8, 12, 8),
                Cursor = Cursors.Hand,
                Background = Brushes.Transparent
            };
            container.Children.Add(new TextBlock
            {
                Text = entry.SourceText.Replace('\n', ' '),
                FontSize = 12,
                Foreground = primary,
                TextTrimming = TextTrimming.CharacterEllipsis
            });
            container.Children.Add(new TextBlock
            {
                Text = $"{entry.SourceCode.ToUpperInvariant()} → {entry.PrimaryTargetCode.ToUpperInvariant()}: {entry.PrimaryTranslation.Replace('\n', ' ')}",
                FontSize = 11,
                Foreground = secondary,
                TextTrimming = TextTrimming.CharacterEllipsis,
                Margin = new Thickness(0, 2, 0, 0)
            });

            var captured = entry;
            container.MouseLeftButtonDown += (_, _) => OpenHistoryItemRequested?.Invoke(captured);
            HistoryListStack.Children.Add(container);
        }
    }

    private void OnTabGeneralClick(object sender, MouseButtonEventArgs e) => SelectTab(0);
    private void OnTabLanguagesClick(object sender, MouseButtonEventArgs e) => SelectTab(1);
    private void OnTabHistoryClick(object sender, MouseButtonEventArgs e) => SelectTab(2);

    private void OnGeneralSettingChanged(object sender, RoutedEventArgs e)
    {
        if (_suppressEvents) return;
        _viewModel.Settings.EnableDoubleCopy = DoubleCopyCheck.IsChecked == true;
        _viewModel.Settings.EnableAltSpaceShortcut = AltSpaceCheck.IsChecked == true;
        _viewModel.Settings.KeepRunningInBackground = KeepBackgroundCheck.IsChecked == true;
    }

    private void OnDoubleTapSliderChanged(object sender, RoutedPropertyChangedEventArgs<double> e)
    {
        if (_suppressEvents) return;
        int val = (int)Math.Round(DoubleTapSlider.Value);
        _viewModel.Settings.DoubleTapWindowMs = val;
        DoubleTapValueText.Text = $"{val} ms";
    }

    private void OnPopupStyleChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressEvents) return;
        _viewModel.Settings.QuickTranslateStyle = PopupStyleCombo.SelectedIndex == 0
            ? QuickTranslateStyle.CompactCard
            : QuickTranslateStyle.FullWindow;
    }

    private void OnPlacementChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressEvents || PlacementCombo.SelectedIndex < 0) return;
        _viewModel.Settings.WindowPlacement = (WindowPlacementMode)PlacementCombo.SelectedIndex;
    }

    private void OnStartAtLoginChanged(object sender, RoutedEventArgs e)
    {
        if (_suppressEvents) return;
        bool enabled = StartAtLoginCheck.IsChecked == true;
        _viewModel.Settings.StartAtLogin = enabled;
        StartupManager.SetEnabled(enabled);
    }

    private void OnOpenOnboardingClick(object sender, RoutedEventArgs e)
    {
        Hide();
        OpenOnboardingRequested?.Invoke();
    }

    private void OnSettingsLanguageChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressEvents) return;
        _suppressEvents = true;

        if (sender == SettingsNativeCombo && SettingsNativeCombo.SelectedItem is AppLanguage newNative)
            _viewModel.Settings.NativeLanguage = newNative;
        else if (sender == SettingsPrimaryCombo && SettingsPrimaryCombo.SelectedItem is AppLanguage newPrimary)
            _viewModel.Settings.PrimaryTargetLanguage = newPrimary;
        else if (sender == SettingsSecondaryCombo)
            _viewModel.Settings.SecondaryTargetLanguage = SettingsSecondaryCombo.SelectedItem as AppLanguage;

        RebuildTargetLanguageCombos();
        _suppressEvents = false;
        _viewModel.ApplyLanguageProfileChange();
        RebuildPackRows();
    }

    private void OnSettingsOnlineFallbackChanged(object sender, RoutedEventArgs e)
    {
        if (_suppressEvents) return;
        _viewModel.Settings.AllowOnlineFallback = SettingsOnlineFallbackCheck.IsChecked == true;
    }

    private void OnClearHistoryClick(object sender, RoutedEventArgs e)
    {
        _viewModel.History.Clear();
        RebuildHistoryRows();
    }
}
