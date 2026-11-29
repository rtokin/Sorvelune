using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace Sorvelune.Desktop
{
    [StructLayout(LayoutKind.Sequential)]
    internal struct Rect { internal int Left, Top, Right, Bottom; }

    [ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IDesktopWallpaper
    {
        void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorId, [MarshalAs(UnmanagedType.LPWStr)] string file);
        void GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorId, [MarshalAs(UnmanagedType.LPWStr)] out string file);
        void GetMonitorDevicePathAt(uint index, [MarshalAs(UnmanagedType.LPWStr)] out string id);
        void GetMonitorDevicePathCount(out uint count);
        [PreserveSig] int GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string id, out Rect rect);
        void SetBackgroundColor(uint color);
        void GetBackgroundColor(out uint color);
        void SetPosition(int position);
        void GetPosition(out int position);
        void SetSlideshow(IntPtr items);
        void GetSlideshow(out IntPtr items);
        void SetSlideshowOptions(uint options, uint tick);
        void GetSlideshowOptions(out uint options, out uint tick);
        void AdvanceSlideshow([MarshalAs(UnmanagedType.LPWStr)] string monitorId, int direction);
        void GetStatus(out uint status);
        void Enable([MarshalAs(UnmanagedType.Bool)] bool enable);
    }

    public sealed class ScreenWallpaper
    {
        public string Id, File;
        public int X, Y, Width, Height;
    }

    public sealed class Wallpaper : IDisposable
    {
        private IDesktopWallpaper shell;
        public Wallpaper()
        {
            var cls = Type.GetTypeFromCLSID(new Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD"), true);
            shell = (IDesktopWallpaper)Activator.CreateInstance(cls);
        }

        public ScreenWallpaper[] Screens()
        {
            uint count;
            shell.GetMonitorDevicePathCount(out count);
            var result = new List<ScreenWallpaper>();
            for (uint i = 0; i < count; i++)
            {
                string id, file;
                Rect rect;
                shell.GetMonitorDevicePathAt(i, out id);
                int hr = shell.GetMonitorRECT(id, out rect);
                // The Shell retains unplugged monitors and returns E_FAIL for their rectangle.
                if (hr == unchecked((int)0x80004005)) continue;
                Marshal.ThrowExceptionForHR(hr);
                if (hr == 1 || rect.Right <= rect.Left || rect.Bottom <= rect.Top) continue;
                shell.GetWallpaper(id, out file);
                result.Add(new ScreenWallpaper { Id = id, File = file, X = rect.Left, Y = rect.Top,
                    Width = rect.Right - rect.Left, Height = rect.Bottom - rect.Top });
            }
            return result.ToArray();
        }
        public int Position { get { int value; shell.GetPosition(out value); return value; } set { shell.SetPosition(value); } }
        public uint Color { get { uint value; shell.GetBackgroundColor(out value); return value; } }
        public uint Status { get { uint value; shell.GetStatus(out value); return value; } }
        public void Set(string id, string path) { shell.SetWallpaper(id, path); }
        public void Dispose()
        {
            if (shell != null) Marshal.FinalReleaseComObject(shell);
            shell = null;
        }
    }
}
