using System;
using System.Runtime.InteropServices;
using System.Text;
namespace Sorvelune.Colors
{
    public static class DesktopColor
    {
        [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern IntPtr SendMessageTimeout(IntPtr window, uint msg, UIntPtr param,
            string section, uint flags, uint timeout, out UIntPtr result);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
        static extern uint GetPrivateProfileString(string section, string key, string fallback,
            StringBuilder result, uint size, string file);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern bool WritePrivateProfileString(string section, string key, string value, string file);

        public static string ReadField(string path, string key)
        {
            var text = new StringBuilder(128);
            GetPrivateProfileString("VisualStyles", key, "", text, (uint)text.Capacity, path);
            return text.Length == 0 ? null : text.ToString();
        }
        public static void WriteField(string path, string key, string value)
        {
            if (!WritePrivateProfileString("VisualStyles",key,value,path))
                throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        }
        public static void Refresh()
        {
            UIntPtr ignored;
            SendMessageTimeout(new IntPtr(0xffff),0x001a,UIntPtr.Zero,"ImmersiveColorSet",2,200,out ignored);
        }
    }
}
