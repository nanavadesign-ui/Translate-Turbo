using System;
using System.Diagnostics;
using System.Windows;
using TranslateTurbo.App.Native;

namespace TranslateTurbo.App.Views;

public partial class AboutWindow : Window
{
    private readonly Action _openSettings;

    public AboutWindow(Action openSettings)
    {
        _openSettings = openSettings;
        InitializeComponent();
        SourceInitialized += (_, _) => Win32Interop.ApplyDarkTitleAndRoundedCorners(this);
    }

    private void OnGitHubClick(object sender, RoutedEventArgs e)
    {
        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = "https://github.com/nanavadesign-ui/Translate-Turbo",
                UseShellExecute = true
            });
        }
        catch
        {
            // Ignore shell open failures
        }
    }

    private void OnSettingsClick(object sender, RoutedEventArgs e)
    {
        Hide();
        _openSettings();
    }
}
