using System;
using System.Windows;
using System.Windows.Media;
using TranslateTurbo.Core.Models;

namespace TranslateTurbo.App.Controls;

/// <summary>
/// Crisp flat vector rounded-rectangle flag renderer for all 20 supported languages.
/// </summary>
public sealed class LanguageFlagControl : FrameworkElement
{
    public static readonly DependencyProperty LanguageCodeProperty =
        DependencyProperty.Register(
            nameof(LanguageCode),
            typeof(string),
            typeof(LanguageFlagControl),
            new FrameworkPropertyMetadata("en", FrameworkPropertyMetadataOptions.AffectsRender));

    public string LanguageCode
    {
        get => (string)GetValue(LanguageCodeProperty);
        set => SetValue(LanguageCodeProperty, value);
    }

    public LanguageFlagControl()
    {
        Width = 16;
        Height = 11.5;
        SnapsToDevicePixels = true;
    }

    protected override void OnRender(DrawingContext dc)
    {
        var w = ActualWidth > 1 ? ActualWidth : 16;
        var h = ActualHeight > 1 ? ActualHeight : 11.5;
        var rect = new Rect(0, 0, w, h);
        var radius = h * 0.24;

        var clip = new RectangleGeometry(rect, radius, radius);
        dc.PushClip(clip);

        var lang = AppLanguage.FromCode(LanguageCode);
        switch (lang.Code)
        {
            case "zh-Hans":
                DrawChina(dc, w, h);
                break;
            case "zh-Hant":
                DrawTaiwan(dc, w, h);
                break;
            default:
                switch (lang.BaseCode)
                {
                    case "en": DrawUk(dc, w, h); break;
                    case "de": DrawHorizontal(dc, w, h, "#1C1F28", "#DE242E", "#F7C419"); break;
                    case "ru": DrawHorizontal(dc, w, h, "#F7FAFC", "#1F57D9", "#E02935"); break;
                    case "es": DrawSpain(dc, w, h); break;
                    case "fr": DrawVertical(dc, w, h, "#1C4FD9", "#F7FAFC", "#E02E38"); break;
                    case "it": DrawVertical(dc, w, h, "#179C57", "#F7FAFC", "#DB2B3B"); break;
                    case "pt": DrawPortugal(dc, w, h); break;
                    case "pl": DrawHorizontal(dc, w, h, "#F7FAFC", "#DB213D"); break;
                    case "uk": DrawHorizontal(dc, w, h, "#1F7DEB", "#F7C71C"); break;
                    case "nl": DrawHorizontal(dc, w, h, "#D42133", "#F7FAFC", "#214FA6"); break;
                    case "tr": DrawTurkey(dc, w, h); break;
                    case "ja": DrawJapan(dc, w, h); break;
                    case "ko": DrawKorea(dc, w, h); break;
                    case "ar": DrawArabic(dc, w, h); break;
                    case "hi": DrawIndia(dc, w, h); break;
                    case "vi": DrawVietnam(dc, w, h); break;
                    case "id": DrawHorizontal(dc, w, h, "#DB212E", "#F7FAFC"); break;
                    case "th": DrawThailand(dc, w, h); break;
                    default: DrawFallback(dc, w, h); break;
                }
                break;
        }

        dc.Pop();

        var rimPen = new Pen(Brush("#618C8C9E"), 0.6);
        dc.DrawRoundedRectangle(null, rimPen, new Rect(0.3, 0.3, Math.Max(0, w - 0.6), Math.Max(0, h - 0.6)), radius, radius);
    }

    private static Brush Brush(string hex)
    {
        var b = (SolidColorBrush)new BrushConverter().ConvertFromString(hex)!;
        b.Freeze();
        return b;
    }

    private static void DrawHorizontal(DrawingContext dc, double w, double h, params string[] colors)
    {
        double sh = h / colors.Length;
        for (int i = 0; i < colors.Length; i++)
            dc.DrawRectangle(Brush(colors[i]), null, new Rect(0, i * sh - 0.2, w, sh + 0.4));
    }

    private static void DrawVertical(DrawingContext dc, double w, double h, params string[] colors)
    {
        double sw = w / colors.Length;
        for (int i = 0; i < colors.Length; i++)
            dc.DrawRectangle(Brush(colors[i]), null, new Rect(i * sw - 0.2, 0, sw + 0.4, h));
    }

    private static void DrawUk(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#173896"), null, new Rect(0, 0, w, h));
        var whitePen = new Pen(Brush("#FAFAFF"), h * 0.22);
        var redPen = new Pen(Brush("#E0263B"), h * 0.10);
        dc.DrawLine(whitePen, new Point(0, 0), new Point(w, h));
        dc.DrawLine(whitePen, new Point(w, 0), new Point(0, h));
        dc.DrawLine(redPen, new Point(0, 0), new Point(w, h));
        dc.DrawLine(redPen, new Point(w, 0), new Point(0, h));

        double cw = h * 0.32;
        dc.DrawRectangle(Brush("#FAFAFF"), null, new Rect(0, (h - cw) * 0.5, w, cw));
        dc.DrawRectangle(Brush("#FAFAFF"), null, new Rect((w - cw) * 0.5, 0, cw, h));
        double icw = h * 0.19;
        dc.DrawRectangle(Brush("#E0263B"), null, new Rect(0, (h - icw) * 0.5, w, icw));
        dc.DrawRectangle(Brush("#E0263B"), null, new Rect((w - icw) * 0.5, 0, icw, h));
    }

    private static void DrawSpain(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#D92133"), null, new Rect(0, 0, w, h));
        dc.DrawRectangle(Brush("#FAC724"), null, new Rect(0, h * 0.25, w, h * 0.50));
        dc.DrawEllipse(Brush("#AD2B29"), null, new Point(w * 0.30, h * 0.50), w * 0.08, h * 0.13);
    }

    private static void DrawPortugal(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#1A7836"), null, new Rect(0, 0, w * 0.40, h));
        dc.DrawRectangle(Brush("#DE212B"), null, new Rect(w * 0.39, 0, w * 0.61, h));
        dc.DrawEllipse(Brush("#FAD129"), null, new Point(w * 0.39, h * 0.50), h * 0.19, h * 0.19);
    }

    private static void DrawTurkey(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#E01929"), null, new Rect(0, 0, w, h));
        dc.DrawEllipse(Brush("#FFFFFF"), null, new Point(w * 0.40, h * 0.50), h * 0.25, h * 0.25);
        dc.DrawEllipse(Brush("#E01929"), null, new Point(w * 0.46, h * 0.50), h * 0.19, h * 0.19);
        dc.DrawEllipse(Brush("#FFFFFF"), null, new Point(w * 0.65, h * 0.50), h * 0.08, h * 0.08);
    }

    private static void DrawJapan(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#FCFCFC"), null, new Rect(0, 0, w, h));
        dc.DrawEllipse(Brush("#DE1C36"), null, new Point(w * 0.50, h * 0.50), h * 0.28, h * 0.28);
    }

    private static void DrawKorea(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#FCFCFC"), null, new Rect(0, 0, w, h));
        dc.DrawEllipse(Brush("#DB2B38"), null, new Point(w * 0.50, h * 0.43), h * 0.20, h * 0.14);
        dc.DrawEllipse(Brush("#1A4F9E"), null, new Point(w * 0.50, h * 0.57), h * 0.20, h * 0.14);
    }

    private static void DrawChina(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#E02429"), null, new Rect(0, 0, w, h));
        dc.DrawEllipse(Brush("#FAD129"), null, new Point(w * 0.24, h * 0.30), h * 0.13, h * 0.13);
        dc.DrawEllipse(Brush("#FAD129"), null, new Point(w * 0.40, h * 0.18), h * 0.04, h * 0.04);
        dc.DrawEllipse(Brush("#FAD129"), null, new Point(w * 0.44, h * 0.28), h * 0.04, h * 0.04);
        dc.DrawEllipse(Brush("#FAD129"), null, new Point(w * 0.41, h * 0.39), h * 0.04, h * 0.04);
    }

    private static void DrawTaiwan(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#ED242B"), null, new Rect(0, 0, w, h));
        dc.DrawRectangle(Brush("#12368C"), null, new Rect(0, 0, w * 0.50, h * 0.52));
        dc.DrawEllipse(Brush("#FFFFFF"), null, new Point(w * 0.25, h * 0.26), h * 0.14, h * 0.14);
    }

    private static void DrawArabic(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#148540"), null, new Rect(0, 0, w, h));
        dc.DrawRectangle(Brush("#FFFFFF"), null, new Rect(w * 0.25, h * 0.45, w * 0.50, h * 0.11));
    }

    private static void DrawIndia(DrawingContext dc, double w, double h)
    {
        DrawHorizontal(dc, w, h, "#FF9933", "#FFFFFF", "#138808");
        dc.DrawEllipse(null, new Pen(Brush("#1A2E9C"), 1.0), new Point(w * 0.50, h * 0.50), h * 0.12, h * 0.12);
    }

    private static void DrawVietnam(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#DE212B"), null, new Rect(0, 0, w, h));
        dc.DrawEllipse(Brush("#FAD61E"), null, new Point(w * 0.50, h * 0.50), h * 0.18, h * 0.18);
    }

    private static void DrawThailand(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#AD1F29"), null, new Rect(0, 0, w, h));
        dc.DrawRectangle(Brush("#F7FAFC"), null, new Rect(0, h * 0.17, w, h * 0.66));
        dc.DrawRectangle(Brush("#262B6E"), null, new Rect(0, h * 0.34, w, h * 0.32));
    }

    private static void DrawFallback(DrawingContext dc, double w, double h)
    {
        dc.DrawRectangle(Brush("#6C3BFF"), null, new Rect(0, 0, w, h));
    }
}
