using System;
using System.Globalization;
using System.Linq;
using System.Speech.Synthesis;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.App.Native;

public sealed class SpeechService : IDisposable
{
    private readonly SpeechSynthesizer _synthesizer = new();
    private readonly object _lock = new();
    private string? _activeTag;

    public string? SpeakingTag
    {
        get
        {
            lock (_lock)
                return _activeTag;
        }
    }

    public event Action? StateChanged;

    public SpeechService()
    {
        _synthesizer.SpeakCompleted += (_, _) =>
        {
            lock (_lock)
                _activeTag = null;
            StateChanged?.Invoke();
        };
    }

    public void ToggleSpeak(string text, AppLanguage language, string tag)
    {
        if (string.IsNullOrWhiteSpace(text))
            return;

        lock (_lock)
        {
            if (_activeTag == tag)
            {
                StopInternal();
                return;
            }

            StopInternal();
            _activeTag = tag;
        }

        StateChanged?.Invoke();

        try
        {
            var targetCulture = CultureInfo.GetCultureInfo(language.SpeechLocale);
            var voice = _synthesizer.GetInstalledVoices(targetCulture)
                .FirstOrDefault(v => v.Enabled)?.VoiceInfo;
            if (voice is not null)
            {
                _synthesizer.SelectVoice(voice.Name);
            }
            _synthesizer.Rate = 1;
            _synthesizer.SpeakAsync(text);
        }
        catch
        {
            lock (_lock)
                _activeTag = null;
            StateChanged?.Invoke();
        }
    }

    public void Stop()
    {
        lock (_lock)
            StopInternal();
        StateChanged?.Invoke();
    }

    private void StopInternal()
    {
        _activeTag = null;
        try
        {
            _synthesizer.SpeakAsyncCancelAll();
        }
        catch
        {
            // Ignore audio device errors
        }
    }

    public void Dispose()
    {
        Stop();
        _synthesizer.Dispose();
    }
}
