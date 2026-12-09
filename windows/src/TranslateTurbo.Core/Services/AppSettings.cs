using System.Text.Json;
using System.Text.Json.Serialization;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Services;

public sealed class AppSettingsData
{
    public bool HasCompletedOnboarding { get; set; }
    public string NativeLanguageCode { get; set; } = AppLanguage.SuggestedNativeLanguage().Code;
    public string PrimaryTargetLanguageCode { get; set; } = string.Empty;
    public string? SecondaryTargetLanguageCode { get; set; }
    public bool AutoDualForShortNative { get; set; } = true;
    public int ShortTextThreshold { get; set; } = 120;
    public WindowPlacementMode WindowPlacement { get; set; } = WindowPlacementMode.NearSelection;
    public QuickTranslateStyle QuickTranslateStyle { get; set; } = QuickTranslateStyle.CompactCard;
    public bool EnableDoubleCopy { get; set; } = true;
    public int DoubleTapWindowMs { get; set; } = 400;
    public bool EnableAltSpaceShortcut { get; set; } = true;
    public bool KeepRunningInBackground { get; set; } = true;
    public bool StartAtLogin { get; set; } = true;
    public bool AllowOnlineFallback { get; set; } = true;
}

public sealed class AppSettings
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() }
    };

    private readonly string _filePath;
    private readonly AppSettingsData _data;

    public AppSettings(string? filePath = null)
    {
        _filePath = filePath ?? GetDefaultPath();
        _data = Load(_filePath);
        NormalizeLanguages();
    }

    public static string GetDefaultPath()
    {
        var dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
            "TranslateTurbo");
        return Path.Combine(dir, "settings.json");
    }

    public bool HasCompletedOnboarding
    {
        get => _data.HasCompletedOnboarding;
        set { _data.HasCompletedOnboarding = value; Save(); }
    }

    public string NativeLanguageCode
    {
        get => _data.NativeLanguageCode;
        set { _data.NativeLanguageCode = AppLanguage.FromCode(value).Code; NormalizeLanguages(); Save(); }
    }

    public string PrimaryTargetLanguageCode
    {
        get => _data.PrimaryTargetLanguageCode;
        set { _data.PrimaryTargetLanguageCode = AppLanguage.FromCode(value).Code; NormalizeLanguages(); Save(); }
    }

    public string? SecondaryTargetLanguageCode
    {
        get => _data.SecondaryTargetLanguageCode;
        set { _data.SecondaryTargetLanguageCode = string.IsNullOrWhiteSpace(value) ? null : AppLanguage.FromCode(value).Code; NormalizeLanguages(); Save(); }
    }

    public bool AutoDualForShortNative
    {
        get => _data.AutoDualForShortNative;
        set { _data.AutoDualForShortNative = value; Save(); }
    }

    public int ShortTextThreshold
    {
        get => _data.ShortTextThreshold;
        set { _data.ShortTextThreshold = Math.Clamp(value, 40, 300); Save(); }
    }

    public WindowPlacementMode WindowPlacement
    {
        get => _data.WindowPlacement;
        set { _data.WindowPlacement = value; Save(); }
    }

    public QuickTranslateStyle QuickTranslateStyle
    {
        get => _data.QuickTranslateStyle;
        set { _data.QuickTranslateStyle = value; Save(); }
    }

    public bool EnableDoubleCopy
    {
        get => _data.EnableDoubleCopy;
        set { _data.EnableDoubleCopy = value; Save(); }
    }

    public int DoubleTapWindowMs
    {
        get => _data.DoubleTapWindowMs;
        set { _data.DoubleTapWindowMs = Math.Clamp(value, 250, 650); Save(); }
    }

    public bool EnableAltSpaceShortcut
    {
        get => _data.EnableAltSpaceShortcut;
        set { _data.EnableAltSpaceShortcut = value; Save(); }
    }

    public bool KeepRunningInBackground
    {
        get => _data.KeepRunningInBackground;
        set { _data.KeepRunningInBackground = value; Save(); }
    }

    public bool StartAtLogin
    {
        get => _data.StartAtLogin;
        set { _data.StartAtLogin = value; Save(); }
    }

    public bool AllowOnlineFallback
    {
        get => _data.AllowOnlineFallback;
        set { _data.AllowOnlineFallback = value; Save(); }
    }

    public AppLanguage NativeLanguage
    {
        get => AppLanguage.FromCode(_data.NativeLanguageCode);
        set => NativeLanguageCode = value.Code;
    }

    public AppLanguage PrimaryTargetLanguage
    {
        get => AppLanguage.FromCode(_data.PrimaryTargetLanguageCode);
        set => PrimaryTargetLanguageCode = value.Code;
    }

    public AppLanguage? SecondaryTargetLanguage
    {
        get => string.IsNullOrWhiteSpace(_data.SecondaryTargetLanguageCode)
            ? null
            : AppLanguage.FromCode(_data.SecondaryTargetLanguageCode);
        set => SecondaryTargetLanguageCode = value?.Code;
    }

    public LanguageProfile LanguageProfile =>
        new(NativeLanguage, PrimaryTargetLanguage, SecondaryTargetLanguage);

    public IReadOnlyList<AppLanguage> PreferredLanguages
    {
        get
        {
            var list = new List<AppLanguage> { NativeLanguage, PrimaryTargetLanguage };
            var sec = SecondaryTargetLanguage;
            if (sec is not null && !list.Contains(sec))
                list.Add(sec);
            return list;
        }
    }

    public IReadOnlyList<LanguagePair> TrackedLanguagePairs
    {
        get
        {
            var native = NativeLanguage;
            var primary = PrimaryTargetLanguage;
            var pairs = new List<LanguagePair>
            {
                new(primary.Code, native.Code),
                new(native.Code, primary.Code)
            };

            if (SecondaryTargetLanguage is { } sec)
            {
                pairs.Add(new(sec.Code, native.Code));
                pairs.Add(new(native.Code, sec.Code));
                pairs.Add(new(primary.Code, sec.Code));
                pairs.Add(new(sec.Code, primary.Code));
            }
            return pairs;
        }
    }

    private void NormalizeLanguages()
    {
        var native = AppLanguage.FromCode(_data.NativeLanguageCode);
        _data.NativeLanguageCode = native.Code;

        var primary = string.IsNullOrWhiteSpace(_data.PrimaryTargetLanguageCode)
            ? AppLanguage.SuggestedPrimaryTarget(native)
            : AppLanguage.FromCode(_data.PrimaryTargetLanguageCode);
        if (primary.Code == native.Code)
            primary = AppLanguage.SuggestedPrimaryTarget(native);
        _data.PrimaryTargetLanguageCode = primary.Code;

        if (!string.IsNullOrWhiteSpace(_data.SecondaryTargetLanguageCode))
        {
            var sec = AppLanguage.FromCode(_data.SecondaryTargetLanguageCode);
            _data.SecondaryTargetLanguageCode =
                (sec.Code == native.Code || sec.Code == primary.Code) ? null : sec.Code;
        }

        _data.ShortTextThreshold = Math.Clamp(_data.ShortTextThreshold, 40, 300);
        _data.DoubleTapWindowMs = Math.Clamp(_data.DoubleTapWindowMs, 250, 650);
    }

    private static AppSettingsData Load(string path)
    {
        try
        {
            if (File.Exists(path))
            {
                var json = File.ReadAllText(path);
                return JsonSerializer.Deserialize<AppSettingsData>(json, JsonOptions) ?? new AppSettingsData();
            }
        }
        catch
        {
            // Ignore malformed settings file and fall back to defaults.
        }
        return new AppSettingsData();
    }

    private void Save()
    {
        try
        {
            var parent = Path.GetDirectoryName(_filePath);
            if (!string.IsNullOrEmpty(parent))
                Directory.CreateDirectory(parent);
            var json = JsonSerializer.Serialize(_data, JsonOptions);
            File.WriteAllText(_filePath, json);
        }
        catch
        {
            // Ignore non-fatal persistence errors.
        }
    }
}
