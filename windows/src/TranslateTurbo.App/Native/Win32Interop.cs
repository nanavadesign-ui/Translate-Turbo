using System;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using TranslateTurbo.Core.Services;

namespace TranslateTurbo.App.Native;

internal static class Win32Interop
{
    public const int WhKeyboardLl = 13;
    public const int WmKeyDown = 0x0100;
    public const int WmKeyUp = 0x0101;
    public const int WmSysKeyDown = 0x0104;
    public const int WmSysKeyUp = 0x0105;

    public const int VkControl = 0x11;
    public const int VkMenu = 0x12; // Alt
    public const int VkShift = 0x10;
    public const int VkLWin = 0x5B;
    public const int VkRWin = 0x5C;
    public const int VkSpace = 0x20;
    public const int VkC = 0x43;
    public const int VkV = 0x56;

    public const uint MonitorDefaultToNearest = 2;
    public const uint InputKeyboard = 1;
    public const uint KeyEventFKeyUp = 0x0002;
    public const uint LlkhfInjected = 0x00000010;

    public static readonly UIntPtr SyntheticExtraInfo = new(0x54545242); // "TTRB"

    public delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct KBDLLHOOKSTRUCT
    {
        public uint vkCode;
        public uint scanCode;
        public uint flags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct MONITORINFO
    {
        public uint cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT
    {
        public uint type;
        public InputUnion U;
    }

    [StructLayout(LayoutKind.Explicit)]
    public struct InputUnion
    {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
        [FieldOffset(0)] public HARDWAREINPUT hi;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT
    {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT
    {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct HARDWAREINPUT
    {
        public uint uMsg;
        public ushort wParamL;
        public ushort wParamH;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr SetWindowsHookExW(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll")]
    public static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr GetModuleHandleW(string? lpModuleName);

    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("user32.dll")]
    public static extern uint GetClipboardSequenceNumber();

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    [DllImport("shcore.dll")]
    private static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

    public static bool IsKeyPressed(int vKey) => (GetAsyncKeyState(vKey) & 0x8000) != 0;

    public static void ApplyDarkTitleAndRoundedCorners(Window window)
    {
        var hwnd = new WindowInteropHelper(window).Handle;
        if (hwnd == IntPtr.Zero) return;

        int useDark = 1;
        _ = DwmSetWindowAttribute(hwnd, 20, ref useDark, sizeof(int));

        int cornerPref = 2; // DWMWCP_ROUND
        _ = DwmSetWindowAttribute(hwnd, 33, ref cornerPref, sizeof(int));
    }

    public static (ScreenRect WorkAreaDip, ScreenPoint CursorDip, double ScaleX, double ScaleY) GetMonitorMetricsAtPoint(int physX, int physY)
    {
        var pt = new POINT { X = physX, Y = physY };
        var monitor = MonitorFromPoint(pt, MonitorDefaultToNearest);

        double scaleX = 1.0;
        double scaleY = 1.0;
        try
        {
            if (monitor != IntPtr.Zero && GetDpiForMonitor(monitor, 0 /* MDT_EFFECTIVE_DPI */, out uint dx, out uint dy) == 0)
            {
                scaleX = Math.Max(0.5, dx / 96.0);
                scaleY = Math.Max(0.5, dy / 96.0);
            }
        }
        catch
        {
            // Shcore fallback on older hosts
        }

        if (monitor != IntPtr.Zero)
        {
            var info = new MONITORINFO { cbSize = (uint)Marshal.SizeOf<MONITORINFO>() };
            if (GetMonitorInfo(monitor, ref info))
            {
                var work = new ScreenRect(
                    info.rcWork.Left / scaleX,
                    info.rcWork.Top / scaleY,
                    (info.rcWork.Right - info.rcWork.Left) / scaleX,
                    (info.rcWork.Bottom - info.rcWork.Top) / scaleY);
                var cursor = new ScreenPoint(physX / scaleX, physY / scaleY);
                return (work, cursor, scaleX, scaleY);
            }
        }

        return (
            new ScreenRect(0, 0, SystemParameters.WorkArea.Width, SystemParameters.WorkArea.Height),
            new ScreenPoint(physX / scaleX, physY / scaleY),
            scaleX,
            scaleY);
    }

    public static void SendCtrlV()
    {
        var inputs = new INPUT[4];
        inputs[0] = MakeKeyInput(VkControl, keyUp: false);
        inputs[1] = MakeKeyInput(VkV, keyUp: false);
        inputs[2] = MakeKeyInput(VkV, keyUp: true);
        inputs[3] = MakeKeyInput(VkControl, keyUp: true);
        _ = SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<INPUT>());
    }

    private static INPUT MakeKeyInput(ushort vk, bool keyUp) =>
        new()
        {
            type = InputKeyboard,
            U = new InputUnion
            {
                ki = new KEYBDINPUT
                {
                    wVk = vk,
                    wScan = 0,
                    dwFlags = keyUp ? KeyEventFKeyUp : 0,
                    time = 0,
                    dwExtraInfo = SyntheticExtraInfo
                }
            }
        };
}
