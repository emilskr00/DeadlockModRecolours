using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
// Writes a downscaled, fully opaque preview (alpha in these textures is metalness, not transparency).
public static class Preview {
  public static void Make(string src, string dst, int size) {
    var bmp = new Bitmap(src); var r = new Rectangle(0, 0, bmp.Width, bmp.Height);
    var bd = bmp.LockBits(r, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[bd.Stride * bmp.Height]; Marshal.Copy(bd.Scan0, px, 0, px.Length);
    for (int i = 3; i < px.Length; i += 4) px[i] = 255;
    Marshal.Copy(px, 0, bd.Scan0, px.Length); bmp.UnlockBits(bd);
    var o = new Bitmap(size, size); var g = Graphics.FromImage(o);
    g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic; g.DrawImage(bmp, 0, 0, size, size);
    o.Save(dst, ImageFormat.Png); g.Dispose(); o.Dispose(); bmp.Dispose();
  }
}
