using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Text;
using System.Windows.Threading;
using TranslateTurbo.Core.Services;

namespace TranslateTurbo.App.Native;

public sealed class GlobalHotkeyService : IDisposable
{
    private readonly AppSettings _settings;
    private readonly Dispatcher _dispatcher;
    private readonly DoubleTapDetector _detector = new();
    private readonly Win32Interop.LowLevelKeyboardProc _hookProc;

    private IntPtr _hookHandle = IntPtr.Zero;
    private bool _cKeyDown;
    private uint _seqAtFirstCopy;
    private CancellationTokenSource? _captureCts;

    public Func<bool>? IsOwnWindowFocused { get; set; }
    public event Action<string, IntPtr>? DoubleCopyCaptured;
    public event Action<IntPtr>? OpenTranslatorRequested;

    public bool IsActive => _hookHandle != IntPtr.Zero;

    public GlobalHotkeyService(AppSettings settings, Dispatcher dispatcher)
    {
        _settings = settings;
        _dispatcher = dispatcher;
        _hookProc = HookCallback;
    }

    public void Start()
    {
        if (_hookHandle != IntPtr.Zero)
            return;

        using var process = Process.GetCurrentProcess();
        var moduleName = process.MainModule?.ModuleName;
        var moduleHandle = Win32Interop.GetModuleHandleW(moduleName);
        _hookHandle = Win32Interop.SetWindowsHookExW(Win32Interop.WhKeyboardLl, _hookProc, moduleHandle, 0);
        if (_hookHandle == IntPtr.Zero)
        {
            _hookHandle = Win32Interop.SetWindowsHookExW(Win32Interop.WhKeyboardLl, _hookProc, IntPtr.Zero, 0);
        }
    }

    public void Stop()
    {
        _captureCts?.Cancel();
        _captureCts?.Dispose();
        _captureCts = null;

        if (_hookHandle != IntPtr.Zero)
        {
            Win32Interop.UnhookWindowsHookEx(_hookHandle);
            _hookHandle = IntPtr.Zero;
        }
    }

    public async Task PasteIntoPreviousWindowAsync(string text, IntPtr targetWindow)
    {
        if (string.IsNullOrEmpty(text))
            return;

        _detector.Reset();
        try
        {
            Clipboard.SetText(text);
        }
        catch
        {
            return;
        }

        if (targetWindow != IntPtr.Zero && Win32Interop.IsWindow(targetWindow))
        {
            Win32Interop.SetForegroundWindow(targetWindow);
        }

        await Task.Delay(70).ConfigureAwait(true);
        Win32Interop.SendCtrlV();
    }

    public static ScreenRect? TryGetSelectionRectDip(double scaleX, double scaleY)
    {
        try
        {
            var focused = AutomationElement.FocusedElement;
            if (focused is null)
                return null;

            if (!focused.TryGetCurrentPattern(TextPattern.Pattern, out var patternObj)
                || patternObj is not TextPattern textPattern)
            {
                return null;
            }

            var ranges = textPattern.GetSelection();
            if (ranges is null || ranges.Length == 0)
                return null;

            var rects = ranges[0].GetBoundingRectangles();
            if (rects is null || rects.Length == 0)
                return null;

            double minLeft = double.MaxValue, minTop = double.MaxValue;
            double maxRight = double.MinValue, maxBottom = double.MinValue;
            bool any = false;

            foreach (var r in rects)
            {
                if (r.IsEmpty || double.IsInfinity(r.Width) || double.IsInfinity(r.Height))
                    continue;
                if (r.Width <= 0 && r.Height <= 0)
                    continue;
                any = true;
                minLeft = Math.Min(minLeft, r.Left);
                minTop = Math.Min(minTop, r.Top);
                maxRight = Math.Max(maxRight, r.Right);
                maxBottom = Math.Max(maxBottom, r.Bottom);
            }

            if (!any || maxRight <= minLeft)
                return null;

            return new ScreenRect(
                minLeft / scaleX,
                minTop / scaleY,
                (maxRight - minLeft) / scaleX,
                (maxBottom - minTop) / scaleY);
        }
        catch
        {
            return null;
        }
    }

    private IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode < 0)
            return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);

        var msg = wParam.ToInt32();
        var info = Marshal.PtrToStructure<Win32Interop.KBDLLHOOKSTRUCT>(lParam);

        // Ignore our own injected Ctrl+V strokes
        if ((info.flags & Win32Interop.LlkhfInjected) != 0
            && info.dwExtraInfo == Win32Interop.SyntheticExtraInfo)
        {
            return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);
        }

        int vk = (int)info.vkCode;
        if (msg is Win32Interop.WmKeyUp or Win32Interop.WmSysKeyUp)
        {
            if (vk == Win32Interop.VkC)
                _cKeyDown = false;
            return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);
        }

        if (msg is not (Win32Interop.WmKeyDown or Win32Interop.WmSysKeyDown))
            return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);

        bool isAutoRepeat = false;
        if (vk == Win32Interop.VkC)
        {
            isAutoRepeat = _cKeyDown;
            _cKeyDown = true;
        }

        bool ctrl = Win32Interop.IsKeyPressed(Win32Interop.VkControl);
        bool alt = Win32Interop.IsKeyPressed(Win32Interop.VkMenu);
        bool shift = Win32Interop.IsKeyPressed(Win32Interop.VkShift);
        bool win = Win32Interop.IsKeyPressed(Win32Interop.VkLWin) || Win32Interop.IsKeyPressed(Win32Interop.VkRWin);

        bool ctrlOnly = ctrl && !alt && !shift && !win;
        bool altOnly = alt && !ctrl && !shift && !win;

        if (_settings.EnableAltSpaceShortcut && vk == Win32Interop.VkSpace && altOnly)
        {
            _detector.Reset();
            var hwnd = Win32Interop.GetForegroundWindow();
            _dispatcher.BeginInvoke(() => OpenTranslatorRequested?.Invoke(hwnd));
            return new IntPtr(1);
        }

        if (!_settings.EnableDoubleCopy)
        {
            _detector.Reset();
            return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);
        }

        if (IsOwnWindowFocused?.Invoke() == true)
        {
            _detector.Reset();
            return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);
        }

        _detector.WindowSeconds = _settings.DoubleTapWindowMs / 1000.0;
        double timestampSec = Environment.TickCount64 / 1000.0;
        var action = _detector.Process(vk, ctrlOnly, isAutoRepeat, timestampSec);

        switch (action)
        {
            case DoubleTapAction.FirstCopy:
                _seqAtFirstCopy = Win32Interop.GetClipboardSequenceNumber();
                break;

            case DoubleTapAction.TriggerDoubleCopy:
            {
                var hwnd = Win32Interop.GetForegroundWindow();
                var baseline = _seqAtFirstCopy;
                _dispatcher.BeginInvoke(() => _ = CaptureClipboardAndTriggerAsync(baseline, hwnd));
                break;
            }
        }

        return Win32Interop.CallNextHookEx(_hookHandle, nCode, wParam, lParam);
    }

    private async Task CaptureClipboardAndTriggerAsync(uint baselineSequence, IntPtr previousWindow)
    {
        _captureCts?.Cancel();
        _captureCts?.Dispose();
        var cts = new CancellationTokenSource();
        _captureCts = cts;
        var token = cts.Token;

        try
        {
            if (Win32Interop.GetClipboardSequenceNumber() == baselineSequence)
            {
                foreach (var delayMs in new[] { 3, 4, 6, 8, 10, 14, 18, 22 })
                {
                    await Task.Delay(delayMs, token).ConfigureAwait(true);
                    if (Win32Interop.GetClipboardSequenceNumber() != baselineSequence)
                        break;
                }
            }

            if (token.IsCancellationRequested)
                return;

            string? text = null;
            for (int attempt = 0; attempt < 3; attempt++)
            {
                try
                {
                    if (Clipboard.ContainsText())
                    {
                        text = Clipboard.GetText();
                        break;
                    }
                }
                catch
                {
                    await Task.Delay(8, token).ConfigureAwait(true);
                }
            }

            if (!string.IsNullOrWhiteSpace(text))
            {
                DoubleCopyCaptured?.Invoke(text, previousWindow);
            }
            else
            {
                OpenTranslatorRequested?.Invoke(previousWindow);
            }
        }
        catch (OperationCanceledException)
        {
            // Newer copy replaced this capture
        }
    }

    public void Dispose() => Stop();
}
