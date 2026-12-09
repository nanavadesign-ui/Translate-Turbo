namespace TranslateTurbo.Core.Services;

public enum DoubleTapAction
{
    Ignore,
    FirstCopy,
    TriggerDoubleCopy
}

public sealed class DoubleTapDetector
{
    public const int CopyVirtualKeyCode = 0x43; // 'C'

    private double? _lastCopyTimestamp;

    public double WindowSeconds { get; set; }

    public DoubleTapDetector(double windowSeconds = 0.40)
    {
        WindowSeconds = windowSeconds;
    }

    public DoubleTapAction Process(int virtualKeyCode, bool isControlOnly, bool isAutoRepeat, double timestampSeconds)
    {
        if (isAutoRepeat)
            return DoubleTapAction.Ignore;

        if (virtualKeyCode != CopyVirtualKeyCode || !isControlOnly)
        {
            _lastCopyTimestamp = null;
            return DoubleTapAction.Ignore;
        }

        if (_lastCopyTimestamp is { } previous && (timestampSeconds - previous) <= WindowSeconds)
        {
            _lastCopyTimestamp = null;
            return DoubleTapAction.TriggerDoubleCopy;
        }

        _lastCopyTimestamp = timestampSeconds;
        return DoubleTapAction.FirstCopy;
    }

    public void Reset() => _lastCopyTimestamp = null;
}
