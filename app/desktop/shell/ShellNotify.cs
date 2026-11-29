using System;
using System.Runtime.InteropServices;

public static class SorveluneShellIcons
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct FileInfo {
        public IntPtr icon;
        public int iconIndex;
        public uint attributes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string display;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)] public string type;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SHParseDisplayName(string name, IntPtr context, out IntPtr pidl,
                                                   uint attributes, IntPtr result);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SHGetFileInfoW(IntPtr pidl, uint attrs, out FileInfo info, uint size, uint flags);
    [DllImport("shell32.dll")]
    private static extern void SHChangeNotify(int eventId, uint flags, IntPtr first, IntPtr second);
    private const string Bin = "::{645FF040-5081-101B-9F08-00AA002F954E}";

    public static string IconLocation(string shellItem)
    {
        IntPtr pidl;
        Marshal.ThrowExceptionForHR(SHParseDisplayName(shellItem,IntPtr.Zero,out pidl,0,IntPtr.Zero));
        try {
            FileInfo info;
            if (SHGetFileInfoW(pidl,0,out info,(uint)Marshal.SizeOf(typeof(FileInfo)),0x1000 | 0x8) == IntPtr.Zero)
                return null;
            return info.display + "," + info.iconIndex;
        }
        finally { Marshal.FreeCoTaskMem(pidl); }
    }


    public static void Notify(string shortcut)
    {
        SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);
        foreach (string name in new string[] { Bin, shortcut }) {
            if (String.IsNullOrEmpty(name)) continue;
            IntPtr pidl;
            if (SHParseDisplayName(name, IntPtr.Zero, out pidl, 0, IntPtr.Zero) < 0) continue;
            try { SHChangeNotify(0x2000,0x1000,pidl,IntPtr.Zero); }
            finally { Marshal.FreeCoTaskMem(pidl); }
        }
    }
}
