namespace TranslateTurbo.Core.Services;

public static class CompactCardSizingCalculator
{
    public const double HeaderHeight = 32;
    public const double BannerHeight = 30;
    public const double HorizontalPadding = 32;
    public const double VerticalBodyPadding = 20;
    public const double SingleMinWidth = 260;
    public const double SingleMinHeight = 88;
    public const double DualMinWidth = 280;
    public const double DualMinHeight = 132;

    public static double PreferredWidth(
        double singleLineWidth,
        int textLength,
        bool containsNewline,
        bool isDualMode,
        ScreenRect workArea)
    {
        var screenCap = Math.Max(320, workArea.Width * 0.46);
        if (isDualMode)
        {
            var adaptiveMax = Math.Min(540, screenCap);
            return Math.Round(Math.Min(adaptiveMax, Math.Max(DualMinWidth, Math.Ceiling(singleLineWidth) + HorizontalPadding + 10)));
        }

        double maxAllowed = textLength <= 90 && !containsNewline
            ? Math.Min(430, screenCap)
            : textLength <= 240
                ? Math.Min(500, screenCap)
                : Math.Min(560, screenCap);

        return Math.Round(Math.Min(maxAllowed, Math.Max(SingleMinWidth, Math.Ceiling(singleLineWidth) + HorizontalPadding + 10)));
    }

    public static double MaxHeight(bool isDualMode, ScreenRect workArea) =>
        isDualMode
            ? Math.Round(Math.Min(560, Math.Max(280, workArea.Height * 0.65)))
            : Math.Round(Math.Min(460, Math.Max(260, workArea.Height * 0.60)));

    public static double ComputeHeight(
        double bodyContentHeight,
        bool isDualMode,
        bool hasBanner,
        ScreenRect workArea)
    {
        var minH = isDualMode ? DualMinHeight : SingleMinHeight;
        var maxH = MaxHeight(isDualMode, workArea);
        var total = HeaderHeight + (hasBanner ? BannerHeight : 0) + Math.Ceiling(bodyContentHeight) + 8;
        return Math.Round(Math.Min(maxH, Math.Max(minH, total)));
    }
}
