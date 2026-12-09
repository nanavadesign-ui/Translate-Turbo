using System;
using System.Linq;
using System.Windows;
using TranslateTurbo.App.Native;
using TranslateTurbo.App.ViewModels;
using TranslateTurbo.App.Views;
using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using TranslateTurbo.Core.Translation;

namespace TranslateTurbo.App;

public partial class App : Application
{
    private SingleInstanceService? _singleInstance;
    private AppSettings? _settings;
    private TranslationHistoryStore? _history;
    private HybridTranslationEngine? _engine;
    private TranslatorViewModel? _viewModel;
    private GlobalHotkeyService? _hotkeyService;
    private TrayIconService? _trayService;
    private SpeechService? _speechService;

    private CompactCardWindow? _compactCard;
    private TranslatorWindow? _translatorWindow;
    private OnboardingWindow? _onboardingWindow;
    private SettingsWindow? _settingsWindow;
    private AboutWindow? _aboutWindow;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        bool launchedInBackground = e.Args.Any(a => string.Equals(a, "--background", StringComparison.OrdinalIgnoreCase));
        _singleInstance = new SingleInstanceService();
        if (!_singleInstance.AcquireOrNotifyExisting(signalReopen: !launchedInBackground))
        {
            Shutdown();
            return;
        }

        _settings = new AppSettings();
        _history = new TranslationHistoryStore();
        _engine = new HybridTranslationEngine(_settings);
        _viewModel = new TranslatorViewModel(_settings, _history, _engine);
        _speechService = new SpeechService();
        _hotkeyService = new GlobalHotkeyService(_settings, Dispatcher);

        _compactCard = new CompactCardWindow(_viewModel, _speechService, _hotkeyService);
        _translatorWindow = new TranslatorWindow(_viewModel, _speechService, _hotkeyService);

        WireEvents();

        _hotkeyService.IsOwnWindowFocused = () =>
            (_compactCard?.IsActive ?? false)
            || (_translatorWindow?.IsActive ?? false)
            || (_settingsWindow?.IsActive ?? false)
            || (_onboardingWindow?.IsActive ?? false)
            || (_aboutWindow?.IsActive ?? false);

        _trayService = new TrayIconService(_history, _settings)
        {
            IsCaptureActive = () => _hotkeyService?.IsActive ?? false
        };
        WireTrayEvents();

        _hotkeyService.Start();
        StartupManager.SetEnabled(_settings.StartAtLogin);
        _singleInstance.StartListeningForReopen(Dispatcher, HandleReopen);

        SessionEnding += (_, _) => _viewModel.FlushPersistence();

        Dispatcher.BeginInvoke(() => _compactCard.PrewarmHierarchy());
        _ = _viewModel.BootstrapAsync();

        if (!_settings.HasCompletedOnboarding)
        {
            OpenOnboarding();
        }
        else if (!launchedInBackground)
        {
            _translatorWindow.ShowForManualUse(IntPtr.Zero);
        }
    }

    private void WireEvents()
    {
        if (_hotkeyService is null || _compactCard is null || _translatorWindow is null || _viewModel is null)
            return;

        _hotkeyService.DoubleCopyCaptured += (text, prevHwnd) =>
        {
            if (_translatorWindow.IsVisible && _viewModel.IsPinned)
            {
                _viewModel.TranslateCapturedText(text);
                _translatorWindow.ShowForManualUse(prevHwnd);
                return;
            }

            if (_viewModel.Settings.QuickTranslateStyle == QuickTranslateStyle.CompactCard)
            {
                _ = _compactCard.ShowCapturedAsync(text, prevHwnd);
            }
            else
            {
                _viewModel.TranslateCapturedText(text);
                _translatorWindow.ShowForManualUse(prevHwnd);
            }
        };

        _hotkeyService.OpenTranslatorRequested += prevHwnd =>
        {
            _compactCard.Dismiss(animated: false);
            _translatorWindow.ShowForManualUse(prevHwnd);
        };

        _compactCard.ExpandRequested += prevHwnd => _translatorWindow.ShowAfterExpand(prevHwnd);
        _compactCard.QuitCompletelyRequested += QuitCompletely;

        _translatorWindow.OpenSettingsRequested += OpenSettings;
        _translatorWindow.CollapseToCompactRequested += () => _ = _compactCard.ShowCapturedAsync(_viewModel.SourceText, IntPtr.Zero);
        _translatorWindow.QuitCompletelyRequested += QuitCompletely;
    }

    private void WireTrayEvents()
    {
        if (_trayService is null || _translatorWindow is null || _compactCard is null || _viewModel is null)
            return;

        _trayService.OpenTranslatorRequested += HandleReopen;
        _trayService.TranslateClipboardRequested += () =>
        {
            try
            {
                if (Clipboard.ContainsText())
                {
                    var text = Clipboard.GetText();
                    if (!string.IsNullOrWhiteSpace(text))
                    {
                        _ = _compactCard.ShowCapturedAsync(text, Win32Interop.GetForegroundWindow());
                        return;
                    }
                }
            }
            catch
            {
                // Fallback to manual window
            }
            _translatorWindow.ShowForManualUse(IntPtr.Zero);
        };

        _trayService.HistoryItemRequested += item =>
        {
            _viewModel.OpenHistoryItem(item);
            _translatorWindow.ShowForManualUse(IntPtr.Zero);
        };
        _trayService.OpenOnboardingRequested += OpenOnboarding;
        _trayService.OpenAboutRequested += OpenAbout;
        _trayService.OpenSettingsRequested += OpenSettings;
        _trayService.QuitCompletelyRequested += QuitCompletely;
    }

    private void HandleReopen()
    {
        if (_settings is null || _translatorWindow is null)
            return;

        if (!_settings.HasCompletedOnboarding)
            OpenOnboarding();
        else
            _translatorWindow.ShowForManualUse(IntPtr.Zero);
    }

    private void OpenOnboarding()
    {
        if (_viewModel is null) return;
        if (_onboardingWindow is null)
        {
            _onboardingWindow = new OnboardingWindow(_viewModel);
            _onboardingWindow.Finished += () => _translatorWindow?.ShowForManualUse(IntPtr.Zero);
        }
        _onboardingWindow.Show();
        _onboardingWindow.Activate();
    }

    private void OpenSettings()
    {
        if (_viewModel is null) return;
        if (_settingsWindow is null)
        {
            _settingsWindow = new SettingsWindow(_viewModel);
            _settingsWindow.OpenOnboardingRequested += OpenOnboarding;
            _settingsWindow.OpenHistoryItemRequested += item =>
            {
                _settingsWindow.Hide();
                _viewModel.OpenHistoryItem(item);
                _translatorWindow?.ShowForManualUse(IntPtr.Zero);
            };
        }
        _settingsWindow.RefreshBeforeShow();
        _settingsWindow.Show();
        _settingsWindow.Activate();
    }

    private void OpenAbout()
    {
        _aboutWindow ??= new AboutWindow(OpenSettings);
        _aboutWindow.Show();
        _aboutWindow.Activate();
    }

    private void QuitCompletely()
    {
        _viewModel?.FlushPersistence();
        _translatorWindow?.ForceCloseForExit();
        _onboardingWindow?.ForceCloseForExit();
        _settingsWindow?.ForceCloseForExit();
        _aboutWindow?.Close();
        _compactCard?.Close();
        Shutdown();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _viewModel?.FlushPersistence();
        _hotkeyService?.Dispose();
        _trayService?.Dispose();
        _speechService?.Dispose();
        _viewModel?.Dispose();
        _engine?.Dispose();
        _singleInstance?.Dispose();
        base.OnExit(e);
    }
}
