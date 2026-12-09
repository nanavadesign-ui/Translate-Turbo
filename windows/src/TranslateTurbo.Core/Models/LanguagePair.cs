namespace TranslateTurbo.Core.Models;

public readonly record struct LanguagePair(string SourceCode, string TargetCode)
{
    public string Id => $"{SourceCode}->{TargetCode}";

    public AppLanguage Source => AppLanguage.FromCode(SourceCode);
    public AppLanguage Target => AppLanguage.FromCode(TargetCode);
}

public enum LanguagePackStatus
{
    Installed,
    NeedsDownload,
    Unsupported
}
