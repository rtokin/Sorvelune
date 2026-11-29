using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Text;

internal static class WindowsApi
{
    internal const int ExStyle = -20;
    internal const long Layered = 0x80000;
    internal const string Marker = "Sorvelune.Wallpaper.Owner.v1";

    [StructLayout(LayoutKind.Sequential)]
    internal struct Bounds
    {
        internal int Left, Top, Right, Bottom;
        internal Rectangle Rectangle { get { return Rectangle.FromLTRB(Left, Top, Right, Bottom); } }
    }

    internal delegate bool WindowCallback(IntPtr window, IntPtr parameter);
    internal delegate void EventCallback(IntPtr hook, uint evt, IntPtr hwnd, int obj, int child, uint thread, uint time);

    [DllImport("user32")] internal static extern bool EnumWindows(WindowCallback callback, IntPtr parameter);
    [DllImport("user32")] internal static extern IntPtr GetWindow(IntPtr h, int relation);
    [DllImport("user32")] internal static extern IntPtr GetForegroundWindow();
    [DllImport("user32")] internal static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32")] internal static extern bool IsIconic(IntPtr h);
    [DllImport("user32")] internal static extern bool IsZoomed(IntPtr h);
    [DllImport("user32")] internal static extern uint GetDpiForWindow(IntPtr h);
    [DllImport("user32")] internal static extern bool IsWindow(IntPtr h);
    [DllImport("user32")] internal static extern bool GetWindowRect(IntPtr h, out Bounds r);
    [DllImport("user32", CharSet=CharSet.Unicode)] internal static extern int GetClassName(IntPtr h, StringBuilder name, int size);
    [DllImport("user32")] internal static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32", EntryPoint="GetWindowLongPtrW")] internal static extern IntPtr GetStyle(IntPtr h, int field);
    [DllImport("user32", EntryPoint="SetWindowLongPtrW")] internal static extern IntPtr SetStyle(IntPtr h, int field, IntPtr value);
    [DllImport("user32", CharSet=CharSet.Unicode)] internal static extern bool SetProp(IntPtr h, string key, IntPtr value);
    [DllImport("user32", CharSet=CharSet.Unicode)] internal static extern IntPtr GetProp(IntPtr h, string key);
    [DllImport("user32", CharSet=CharSet.Unicode)] internal static extern IntPtr RemoveProp(IntPtr h, string key);
    [DllImport("user32")] internal static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
    [DllImport("user32")] internal static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int height, uint flags);
    [DllImport("user32")] internal static extern bool ShowWindow(IntPtr h, int command);
    [DllImport("user32")] internal static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("dwmapi")] internal static extern int DwmGetWindowAttribute(IntPtr h, int attr, out int value, int size);
    [DllImport("dwmapi")] internal static extern int DwmGetWindowAttribute(IntPtr h, int attr, out Bounds value, int size);
    [DllImport("kernel32")] internal static extern IntPtr OpenProcess(uint flags, bool inherit, uint id);
    [DllImport("kernel32")] internal static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32", CharSet=CharSet.Unicode)] internal static extern int GetApplicationUserModelId(IntPtr p, ref uint size, StringBuilder name);
    [DllImport("user32")] internal static extern IntPtr SetWinEventHook(uint first, uint last, IntPtr dll, EventCallback cb, uint pid, uint tid, uint flags);
    [DllImport("user32")] internal static extern bool UnhookWinEvent(IntPtr hook);

    internal static bool IsOfficialWindow(IntPtr window)
    {
        if (window == IntPtr.Zero || GetWindow(window,4) != IntPtr.Zero) return false;
        var name = new StringBuilder(256);
        if (GetClassName(window,name,name.Capacity) == 0 || name.ToString() != "Chrome_WidgetWin_1") return false;
        // Main app windows have a resize border; tool windows and popups do not qualify.
        if ((GetStyle(window,-16).ToInt64() & 0x40000) == 0) return false;
        uint id;
        GetWindowThreadProcessId(window,out id);
        IntPtr p = OpenProcess(0x1000,false,id);
        if (p == IntPtr.Zero) return false;
        try {
            uint size = 256;
            name.Clear();
            return GetApplicationUserModelId(p,ref size,name) == 0 && name.ToString() == "OpenAI.Codex_2p2nqsd0c76g0!App";
        }
        finally { CloseHandle(p); }
    }

    internal static void Restore(IntPtr h, IntPtr owner)
    {
        if (h == IntPtr.Zero || GetProp(h,Marker) != owner) return;
        long style = GetStyle(h,ExStyle).ToInt64();
        if ((style & Layered) != 0) {
            SetLayeredWindowAttributes(h,0,255,2);
            SetStyle(h,ExStyle,new IntPtr(style & ~Layered));
            if ((GetStyle(h,ExStyle).ToInt64() & Layered) != 0) return;
        }
        RemoveProp(h,Marker);
    }

    internal static void RestoreAll(IntPtr owner)
    {
        EnumWindows(delegate(IntPtr h, IntPtr unused) {
            if (GetProp(h,Marker) == owner && IsOfficialWindow(h)) Restore(h,owner);
            return true;
        },IntPtr.Zero);
    }
}
