using System.Drawing; using System.Drawing.Imaging; using System.IO;
// Contact sheet: each PNG drawn opaque (RGB) and, if wanted, its alpha channel next to it, with the file name.
public static class Sheet {
  public static void Make(string[] files, string outPng, int tile, int cols, bool withAlpha) {
    int per = withAlpha ? 2 : 1; int rows = (files.Length + cols - 1) / cols;
    var o = new Bitmap(cols * tile * per, rows * (tile + 14)); var g = Graphics.FromImage(o); g.Clear(Color.FromArgb(40, 40, 40));
    var font = new Font("Arial", 8);
    for (int i = 0; i < files.Length; i++) {
      var b = new Bitmap(files[i]); int x = (i % cols) * tile * per, y = (i / cols) * (tile + 14);
      var rgb = new Bitmap(b.Width, b.Height, PixelFormat.Format24bppRgb); var a = new Bitmap(b.Width, b.Height, PixelFormat.Format24bppRgb);
      var bd = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
      var px = new byte[bd.Stride * b.Height]; System.Runtime.InteropServices.Marshal.Copy(bd.Scan0, px, 0, px.Length); b.UnlockBits(bd);
      var rd = rgb.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
      var ad = a.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
      var rp = new byte[rd.Stride * b.Height]; var ap = new byte[ad.Stride * b.Height];
      for (int yy = 0; yy < b.Height; yy++) for (int xx = 0; xx < b.Width; xx++) {
        int si = yy * bd.Stride + xx * 4, di = yy * rd.Stride + xx * 3;
        rp[di] = px[si]; rp[di + 1] = px[si + 1]; rp[di + 2] = px[si + 2]; ap[di] = ap[di + 1] = ap[di + 2] = px[si + 3]; }
      System.Runtime.InteropServices.Marshal.Copy(rp, 0, rd.Scan0, rp.Length); System.Runtime.InteropServices.Marshal.Copy(ap, 0, ad.Scan0, ap.Length);
      rgb.UnlockBits(rd); a.UnlockBits(ad);
      g.DrawImage(rgb, x, y, tile, tile); if (withAlpha) g.DrawImage(a, x + tile, y, tile, tile);
      g.DrawString(Path.GetFileNameWithoutExtension(files[i]).Replace("familiar_", ""), font, Brushes.White, x, y + tile);
      b.Dispose(); rgb.Dispose(); a.Dispose();
    }
    o.Save(outPng, ImageFormat.Png); g.Dispose(); o.Dispose();
  }
}
