using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Windows.Forms;

internal static class WallpaperProgram
{
    private const string MutexName = @"Local\Sorvelune.Wallpaper.v1";
    private const string StopEventName = @"Local\Sorvelune.Wallpaper.Stop.v1";

    [STAThread]
    private static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--stop") {
            try { using (var stop = EventWaitHandle.OpenExisting(StopEventName)) stop.Set(); }
            catch (WaitHandleCannotBeOpenedException) { }
            return 0;
        }
        if (args.Length == 2 && args[0] == "--guard") return WatchOwner(args[1]);
        if (args.Length != 0 && !(args.Length == 1 && args[0] == "--attach")) return 64;

        // Both releases can be installed. Only one of their helpers should control window opacity.
        bool first, firstKrul;
        using (var mutex = new Mutex(true,MutexName,out first))
        using (var krul = new Mutex(true,@"Local\KrulTepes.Wallpaper.v1",out firstKrul)) {
            if (!first || !firstKrul) return 0;
            try {
                string media = Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"wallpaper");
                if (!Directory.Exists(media)) return 2;
                WindowsApi.SetProcessDpiAwarenessContext(new IntPtr(-4));
                Application.SetUnhandledExceptionMode(UnhandledExceptionMode.ThrowException);
                using (var stop = new EventWaitHandle(false,EventResetMode.ManualReset,StopEventName))
                using (var layer = Backdrop.OpenArtwork(media))
                using (var manager = new Tracker(layer,stop)) {
                    // The guard removes our window style even if this process is killed.
                    using (var guard = Process.Start(new ProcessStartInfo {
                        FileName = Application.ExecutablePath,
                        Arguments = "--guard " + Process.GetCurrentProcess().Id,
                        UseShellExecute = false, CreateNoWindow = true
                    })) {
                        if (guard == null) return 3;
                        manager.Start();
                        Application.Run();
                    }
                }
                return 0;
            }
            catch (Exception) { return 3; }
        }
    }

    private static int WatchOwner(string value)
    {
        int pid;
        if (!int.TryParse(value,out pid) || pid <= 0) return 64;
        try {
            using (var owner = Process.GetProcessById(pid)) {
                if (!String.Equals(owner.MainModule.FileName,Application.ExecutablePath,StringComparison.OrdinalIgnoreCase)) return 65;
                owner.WaitForExit();
            }
        }
        catch (ArgumentException) { } // The owner already exited.
        catch (InvalidOperationException) { }
        WindowsApi.RestoreAll(new IntPtr(pid));
        return 0;
    }
}

internal sealed class Tracker : IDisposable
{
    private readonly Backdrop layer;
    private readonly EventWaitHandle stop;
    private readonly WallpaperTone tone = new WallpaperTone();
    private byte appliedOpacity;
    private readonly IntPtr owner = new IntPtr(Process.GetCurrentProcess().Id);
    private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    private readonly WindowsApi.EventCallback callback;
    private readonly List<IntPtr> hooks = new List<IntPtr>();
    private IntPtr target;
    private uint targetPid;
    private IntPtr active;
    private IntPtr geometryHook;
    private DateTime lastSeen = DateTime.UtcNow;
    private bool busy;

    internal Tracker(Backdrop layer,EventWaitHandle stop)
    {
        this.layer=layer;
        this.stop=stop;
        callback=Changed;
        timer.Interval=250;
        timer.Tick+=delegate { Update(); };
    }

    internal void Start()
    {
        // Out-of-context notifications are delivered in this process on its message loop.
        hooks.Add(WindowsApi.SetWinEventHook(3,3,IntPtr.Zero,callback,0,0,2));
        hooks.Add(WindowsApi.SetWinEventHook(0x16,0x17,IntPtr.Zero,callback,0,0,2));
        timer.Start();
    }

    private void Changed(IntPtr hook,uint type,IntPtr h,int obj,int child,uint thread,uint time)
    {
        if (type == 0x800b && (h != target || obj != 0 || child != 0)) return;
        Update();
    }

    private void FindTarget(IntPtr fg)
    {
        uint pid;
        // Keep the same main window when a secondary ChatGPT window receives focus.
        if (target != IntPtr.Zero && WindowsApi.IsWindow(target) &&
            WindowsApi.GetWindowThreadProcessId(target,out pid) != 0 && pid == targetPid &&
            (WindowsApi.IsWindowVisible(target) || WindowsApi.IsIconic(target))) {
            lastSeen=DateTime.UtcNow;
            return;
        }
        Detach();
        if (geometryHook != IntPtr.Zero) WindowsApi.UnhookWinEvent(geometryHook);
        geometryHook=IntPtr.Zero; target=IntPtr.Zero; targetPid=0;
        if (WindowsApi.IsOfficialWindow(fg)) target=fg;
        else WindowsApi.EnumWindows(delegate(IntPtr h,IntPtr unused) {
            if (!WindowsApi.IsWindowVisible(h) || !WindowsApi.IsOfficialWindow(h)) return true;
            target=h;
            return false;
        },IntPtr.Zero);
        if (target != IntPtr.Zero) {
            lastSeen=DateTime.UtcNow;
            WindowsApi.GetWindowThreadProcessId(target,out targetPid);
            geometryHook=WindowsApi.SetWinEventHook(0x800b,0x800b,IntPtr.Zero,callback,targetPid,0,2);
        }
    }

    private void Update()
    {
        if (busy || !Application.MessageLoop) return;
        busy=true;
        try {
            if (stop.WaitOne(0)) { timer.Stop(); Detach(); Application.ExitThread(); return; }
            IntPtr fg=WindowsApi.GetForegroundWindow();
            FindTarget(fg);
            if (target == IntPtr.Zero) {
                if ((DateTime.UtcNow-lastSeen).TotalSeconds > 15) Application.ExitThread();
                return;
            }
            int cloaked;
            if (fg != target || !WindowsApi.IsWindowVisible(target) || WindowsApi.IsIconic(target)
                || (WindowsApi.DwmGetWindowAttribute(target,14,out cloaked,4)==0 && cloaked!=0)) {
                Detach();
                return;
            }
            WindowsApi.Bounds box;
            if (WindowsApi.DwmGetWindowAttribute(target,9,out box,16)!=0 && !WindowsApi.GetWindowRect(target,out box)) {
                Detach(); return;
            }
            long style=WindowsApi.GetStyle(target,WindowsApi.ExStyle).ToInt64();
            if (active == IntPtr.Zero && ((style & WindowsApi.Layered) != 0 || WindowsApi.GetProp(target,WindowsApi.Marker) != IntPtr.Zero)) return;
            if (box.Right-box.Left < 10 || box.Bottom-box.Top < 10 || !layer.Place(target,box.Rectangle)) {
                Detach(); return;
            }
            byte opacity = tone.Current();
            if (active == target) {
                if (opacity != appliedOpacity) {
                    if (WindowsApi.SetLayeredWindowAttributes(target,0,opacity,2)) appliedOpacity=opacity;
                    else Detach();
                }
                return;
            }
            if (!WindowsApi.IsOfficialWindow(target)) { layer.Park(); return; }
            if (!WindowsApi.SetProp(target,WindowsApi.Marker,owner)) { layer.Park(); return; }
            active=target;
            appliedOpacity=opacity;
            WindowsApi.SetStyle(target,WindowsApi.ExStyle,new IntPtr(style|WindowsApi.Layered));
            if ((WindowsApi.GetStyle(target,WindowsApi.ExStyle).ToInt64() & WindowsApi.Layered) == 0 ||
                !WindowsApi.SetLayeredWindowAttributes(target,0,opacity,2)) Detach();
        }
        finally { busy=false; }
    }

    private void Detach()
    {
        if (active != IntPtr.Zero) WindowsApi.Restore(active,owner);
        active=IntPtr.Zero;
        layer.Park();
    }

    public void Dispose()
    {
        timer.Stop(); timer.Dispose();
        if (geometryHook != IntPtr.Zero) WindowsApi.UnhookWinEvent(geometryHook);
        foreach (var hook in hooks) if (hook != IntPtr.Zero) WindowsApi.UnhookWinEvent(hook);
        Detach();
    }
}
