using TranslateTurbo.Core.Models;

namespace TranslateTurbo.Core.Services;

public readonly record struct ScreenPoint(double X, double Y);

public readonly record struct ScreenSize(double Width, double Height);

public readonly record struct ScreenRect(double Left, double Top, double Width, double Height)
{
    public double Right => Left + Width;
    public double Bottom => Top + Height;
    public double MidX => Left + Width * 0.5;
    public double MidY => Top + Height * 0.5;

    public bool Intersects(ScreenRect other) =>
        Left < other.Right && Right > other.Left && Top < other.Bottom && Bottom > other.Top;
}

public enum VerticalAnchor
{
    /// <summary>Top edge stays anchored below selection (growing taller expands downward).</summary>
    TopFixed,
    /// <summary>Bottom edge stays anchored above selection (growing taller expands upward).</summary>
    BottomFixed
}

public readonly record struct PlacementResult(ScreenPoint Origin, VerticalAnchor VerticalAnchor);

/// <summary>
/// Computes floating panel coordinates using Windows top-left origin coordinates (Y grows downward).
/// </summary>
public static class WindowPlacementCalculator
{
    public static PlacementResult ComputePlacement(
        WindowPlacementMode placement,
        ScreenSize panelSize,
        ScreenRect workArea,
        ScreenPoint cursorLocation,
        ScreenRect? selectionRect = null,
        double edgeMargin = 20,
        double selectionGap = 10)
    {
        var minX = workArea.Left + edgeMargin;
        var maxX = Math.Max(minX, workArea.Right - panelSize.Width - edgeMargin);
        var minY = workArea.Top + edgeMargin;
        var maxY = Math.Max(minY, workArea.Bottom - panelSize.Height - edgeMargin);

        double rawX;
        double rawY;
        var anchor = VerticalAnchor.TopFixed;

        switch (placement)
        {
            case WindowPlacementMode.NearSelection:
            {
                var anchorRect = ResolveAnchorRect(selectionRect, cursorLocation, workArea);

                if (anchorRect.Height > 150)
                {
                    var spaceRight = (workArea.Right - edgeMargin) - (anchorRect.Right + selectionGap);
                    var spaceLeft = (anchorRect.Left - selectionGap) - (workArea.Left + edgeMargin);
                    if (spaceRight >= panelSize.Width)
                    {
                        rawX = anchorRect.Right + selectionGap;
                        rawY = anchorRect.Top;
                        anchor = VerticalAnchor.TopFixed;
                        break;
                    }
                    if (spaceLeft >= panelSize.Width)
                    {
                        rawX = anchorRect.Left - selectionGap - panelSize.Width;
                        rawY = anchorRect.Top;
                        anchor = VerticalAnchor.TopFixed;
                        break;
                    }
                }

                rawX = anchorRect.Left;
                var spaceBelow = (workArea.Bottom - edgeMargin) - (anchorRect.Bottom + selectionGap);
                var spaceAbove = (anchorRect.Top - selectionGap) - minY;

                if (spaceBelow >= panelSize.Height)
                {
                    rawY = anchorRect.Bottom + selectionGap;
                    anchor = VerticalAnchor.TopFixed;
                }
                else if (spaceAbove >= panelSize.Height || spaceAbove > spaceBelow)
                {
                    rawY = anchorRect.Top - selectionGap - panelSize.Height;
                    anchor = VerticalAnchor.BottomFixed;
                }
                else
                {
                    rawY = anchorRect.Bottom + selectionGap;
                    anchor = VerticalAnchor.TopFixed;
                }
                break;
            }

            case WindowPlacementMode.SmartSide:
            {
                var placeOnRight = cursorLocation.X <= workArea.MidX;
                rawX = placeOnRight ? maxX : minX;
                rawY = cursorLocation.Y - panelSize.Height * 0.45;
                anchor = VerticalAnchor.TopFixed;
                break;
            }

            case WindowPlacementMode.TopRight:
            {
                rawX = maxX;
                rawY = minY;
                anchor = VerticalAnchor.TopFixed;
                break;
            }

            case WindowPlacementMode.Center:
            default:
            {
                rawX = workArea.Left + workArea.Width * 0.5 - panelSize.Width * 0.5;
                rawY = workArea.Top + workArea.Height * 0.18;
                anchor = VerticalAnchor.TopFixed;
                break;
            }
        }

        var clampedX = Math.Round(Math.Clamp(rawX, minX, maxX));
        var clampedY = Math.Round(Math.Clamp(rawY, minY, maxY));
        return new PlacementResult(new ScreenPoint(clampedX, clampedY), anchor);
    }

    private static ScreenRect ResolveAnchorRect(ScreenRect? selectionRect, ScreenPoint cursor, ScreenRect workArea)
    {
        if (selectionRect is { } rect
            && rect.Width >= 0
            && rect.Height >= 0
            && (rect.Width > 0 || rect.Height > 0))
        {
            var expanded = new ScreenRect(
                workArea.Left - 40,
                workArea.Top - 40,
                workArea.Width + 80,
                workArea.Height + 80);
            if (rect.Intersects(expanded))
                return rect;
        }

        return new ScreenRect(cursor.X - 4, cursor.Y - 10, 8, 20);
    }
}
