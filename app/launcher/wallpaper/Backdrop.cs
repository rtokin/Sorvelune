using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Windows.Forms;

internal sealed class Backdrop : Form
{
    private readonly Image artwork;
    private readonly bool composed;
    private readonly Color field = Color.FromArgb(33,28,38);
    private Rectangle last;
    private uint lastDpi;
    private bool maximized, shown;
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams
    {
        get {
            var p = base.CreateParams;
            p.ExStyle |= 0x08000000 | 0x80 | 0x20; // no activation, tool window, transparent to painting order
            return p;
        }
    }

    internal Backdrop(string path)
    {
        using (var original = Image.FromFile(path)) artwork = new Bitmap(original);
        composed = String.Equals(Path.GetFileName(path), "chat-backdrop.jpg", StringComparison.OrdinalIgnoreCase);
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        AutoScaleMode = AutoScaleMode.None;
        DoubleBuffered = true;
        BackColor = field;
        Text = "Sorvelune Backdrop";
    }

    internal static Backdrop OpenArtwork(string directory)
    {
        string prepared = Path.Combine(directory,"chat-backdrop.jpg");
        if (File.Exists(prepared)) {
            try { return new Backdrop(prepared); }
            catch (ArgumentException) { }
            catch (System.Runtime.InteropServices.ExternalException) { }
            catch (IOException) { }
            // GDI+ also uses OutOfMemoryException for an unsupported image format.
            catch (OutOfMemoryException) { }
        }
        return new Backdrop(Path.Combine(directory,"main-scene.jpg"));
    }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x84) { m.Result = new IntPtr(-1); return; } // HTTRANSPARENT
        base.WndProc(ref m);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        Rectangle bounds = ClientRectangle;
        if (bounds.Width <= 0 || bounds.Height <= 0) return;
        var g = e.Graphics;
        g.Clear(field);
        g.InterpolationMode = InterpolationMode.HighQualityBilinear;
        int left = composed ? 0 : (int)(bounds.Width * .15);
        var viewport = new Rectangle(left,0,bounds.Width-left,bounds.Height);
        float heightScale = bounds.Height/(float)artwork.Height;
        float factor = composed ? Math.Min(heightScale,viewport.Width/(artwork.Width*.38f))
                                : Math.Max(viewport.Width/(float)artwork.Width,heightScale);
        float w = artwork.Width*factor, h = artwork.Height*factor;
        float x = viewport.Left+(viewport.Width-w)*.43f;
        if (composed) {
            // A wide window extends the painted left margin; a narrow one crops around the face.
            float free = viewport.Width-w;
            float anchor = viewport.Width*.73f-w*.774f;
            float leftLimit = viewport.Width*.045f-w*.575f;
            float rightLimit = viewport.Width*.955f-w*.92f;
            anchor = Math.Max(leftLimit,Math.Min(rightLimit,anchor));
            x = free >= 0 ? free : Math.Max(free,Math.Min(0,anchor));
        }
        float y = composed ? bounds.Height-h : (bounds.Height-h)*.36f;
        var clip = g.Save();
        g.SetClip(viewport);
        if (composed && y > .5f) {
            // Continue the quiet upper edge when a tall window would cut off the ribbon tips.
            g.DrawImage(artwork,new RectangleF(x,0,w,y+1),new RectangleF(0,0,artwork.Width,2),GraphicsUnit.Pixel);
        }
        g.DrawImage(artwork,x,y,w,h);
        g.Restore(clip);
        if (!composed || x > 0) {
            int fade = Math.Max(2,(int)(composed ? w*.12f : bounds.Width*.16f));
            var feather = new Rectangle(composed ? (int)x : left,0,fade,bounds.Height);
            using (var grad = new LinearGradientBrush(feather,field,Color.FromArgb(0,field),0f))
                g.FillRectangle(grad,feather);
        }
        if (!composed) {
            int cap = Math.Max(2,Math.Min(50,bounds.Height/15));
            var header = new Rectangle(0,0,bounds.Width,cap);
            using (var grad = new LinearGradientBrush(header,field,Color.FromArgb(0,field),90f))
                g.FillRectangle(grad,header);
        }
    }

    public bool Place(IntPtr target, Rectangle box)
    {
        bool isMax = WindowsApi.IsZoomed(target);
        uint dpi = WindowsApi.GetDpiForWindow(target);
        bool resized = last.Size != box.Size || isMax != maximized || dpi != lastDpi;
        if (resized) {
            var old = Region;
            if (isMax) Region = null;
            else {
                int d = Math.Min((int)Math.Round(18 * Math.Max(96u,dpi)/96.0),Math.Min(box.Width,box.Height));
                using (var p = new GraphicsPath()) {
                    p.AddArc(0,0,d,d,180,90);
                    p.AddArc(box.Width-d,0,d,d,270,90);
                    p.AddArc(box.Width-d,box.Height-d,d,d,0,90);
                    p.AddArc(0,box.Height-d,d,d,90,90);
                    p.CloseFigure();
                    Region = new Region(p);
                }
            }
            if (old != null) old.Dispose();
        }
        if (!shown || last != box || WindowsApi.GetWindow(target,2) != Handle) {
            if (!WindowsApi.SetWindowPos(Handle,target,box.X,box.Y,box.Width,box.Height,0x10|0x40)) return false;
        }
        if (!shown || resized) Refresh();
        last = box;
        maximized = isMax;
        lastDpi = dpi;
        shown = true;
        return true;
    }

    public void Park()
    {
        if (!shown) return;
        WindowsApi.ShowWindow(Handle,0);
        shown = false;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) artwork.Dispose();
        base.Dispose(disposing);
    }
}
