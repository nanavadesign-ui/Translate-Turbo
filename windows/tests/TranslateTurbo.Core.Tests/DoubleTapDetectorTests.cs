using TranslateTurbo.Core.Services;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class DoubleTapDetectorTests
{
    [Fact]
    public void RapidDoubleCopyTriggersAndResetsState()
    {
        var detector = new DoubleTapDetector(windowSeconds: 0.40);

        Assert.Equal(DoubleTapAction.FirstCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 10.0));
        Assert.Equal(DoubleTapAction.TriggerDoubleCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 10.25));
        // Third immediate tap starts fresh as FirstCopy
        Assert.Equal(DoubleTapAction.FirstCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 10.35));
    }

    [Fact]
    public void SlowDoubleCopyDoesNotTrigger()
    {
        var detector = new DoubleTapDetector(windowSeconds: 0.40);

        Assert.Equal(DoubleTapAction.FirstCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 1.0));
        Assert.Equal(DoubleTapAction.FirstCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 1.55));
    }

    [Fact]
    public void AutoRepeatAndInterveningKeysAreHandledCleanly()
    {
        var detector = new DoubleTapDetector(windowSeconds: 0.40);

        Assert.Equal(DoubleTapAction.FirstCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 2.0));
        Assert.Equal(DoubleTapAction.Ignore, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, true, 2.05));
        Assert.Equal(DoubleTapAction.Ignore, detector.Process(0x41 /* A */, false, false, 2.10));
        Assert.Equal(DoubleTapAction.FirstCopy, detector.Process(DoubleTapDetector.CopyVirtualKeyCode, true, false, 2.20));
    }
}
