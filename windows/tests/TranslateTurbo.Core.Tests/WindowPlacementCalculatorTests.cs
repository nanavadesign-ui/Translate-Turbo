using TranslateTurbo.Core.Models;
using TranslateTurbo.Core.Services;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class WindowPlacementCalculatorTests
{
    private static readonly ScreenRect WorkArea = new(0, 0, 1920, 1040);

    [Fact]
    public void NearSelectionPlacesBelowSelectionWhenSpaceExists()
    {
        var selection = new ScreenRect(200, 180, 320, 24);
        var result = WindowPlacementCalculator.ComputePlacement(
            WindowPlacementMode.NearSelection,
            new ScreenSize(340, 110),
            WorkArea,
            new ScreenPoint(500, 190),
            selection,
            edgeMargin: 14,
            selectionGap: 10);

        Assert.Equal(VerticalAnchor.TopFixed, result.VerticalAnchor);
        Assert.True(result.Origin.Y >= selection.Bottom);
        Assert.Equal(200, result.Origin.X);
    }

    [Fact]
    public void NearSelectionFlipsAboveWhenSelectionIsNearBottom()
    {
        var selection = new ScreenRect(200, 960, 320, 24);
        var result = WindowPlacementCalculator.ComputePlacement(
            WindowPlacementMode.NearSelection,
            new ScreenSize(340, 110),
            WorkArea,
            new ScreenPoint(500, 970),
            selection,
            edgeMargin: 14,
            selectionGap: 10);

        Assert.Equal(VerticalAnchor.BottomFixed, result.VerticalAnchor);
        Assert.True(result.Origin.Y + 110 <= selection.Top);
    }

    [Fact]
    public void SmartSideDocksOppositeCursor()
    {
        var right = WindowPlacementCalculator.ComputePlacement(
            WindowPlacementMode.SmartSide,
            new ScreenSize(360, 120),
            WorkArea,
            new ScreenPoint(250, 300),
            edgeMargin: 20);
        Assert.Equal(1920 - 360 - 20, right.Origin.X);

        var left = WindowPlacementCalculator.ComputePlacement(
            WindowPlacementMode.SmartSide,
            new ScreenSize(360, 120),
            WorkArea,
            new ScreenPoint(1650, 300),
            edgeMargin: 20);
        Assert.Equal(20, left.Origin.X);
    }
}
