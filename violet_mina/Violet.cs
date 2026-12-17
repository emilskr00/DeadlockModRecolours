using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;

// "Violet Mina": original Mina recolored to a violet scheme.
// full : red accents -> violet, navy cloth -> deep indigo-violet (skin and greys untouched)
// red  : red accents -> violet only (umbrella, bag, charm, vial, eyes)
// face : only strongly saturated reds (lips, eye rims) -> violet; blush and skin untouched
// hair : navy/charcoal -> soft violet-black, red streaks -> violet
// Hue is replaced, saturation/value (shading) kept. Alpha is untouched.
public static class Violet {
  static double SStep(double a, double b, double x) { double t = Math.Max(0, Math.Min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
  static double Clamp(double x, double a, double b) { return x < a ? a : (x > b ? b : x); }
  static double Lerp(double a, double b, double t) { return a + (b - a) * t; }
  static double HueDist(double h, double c) { double d = Math.Abs(h - c) % 360; return d > 180 ? 360 - d : d; }
  static void ToHsv(double r, double g, double b, out double h, out double s, out double v) {
    double mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b)), d = mx - mn; v = mx; s = mx <= 0 ? 0 : d / mx;
    if (d <= 1e-6) h = 0; else if (mx == r) h = 60 * (((g - b) / d) % 6); else if (mx == g) h = 60 * ((b - r) / d + 2); else h = 60 * ((r - g) / d + 4);
    if (h < 0) h += 360;
  }
  static void FromHsv(double h, double s, double v, out double r, out double g, out double b) {
    double c = v * s, x = c * (1 - Math.Abs((h / 60) % 2 - 1)), m = v - c; int k = (int)(h / 60) % 6;
    r = g = b = 0;
    if (k == 0) { r = c; g = x; } else if (k == 1) { r = x; g = c; } else if (k == 2) { g = c; b = x; }
    else if (k == 3) { g = x; b = c; } else if (k == 4) { r = x; b = c; } else { r = c; b = x; }
    r += m; g += m; b += m;
  }
  const double VioletHue = 278, IndigoHue = 262;

  public static void Run(string inPng, string outPng, string mode) {
    var bmp = new Bitmap(inPng); int W = bmp.Width, H = bmp.Height;
    var bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[bd.Stride * H]; Marshal.Copy(bd.Scan0, px, 0, px.Length);
    for (int i = 0; i < px.Length; i += 4) {
      double b = px[i] / 255.0, g = px[i + 1] / 255.0, r = px[i + 2] / 255.0, h, s, v; ToHsv(r, g, b, out h, out s, out v);
      double sLo = mode == "face" ? 0.38 : mode == "hair" ? 0.10 : 0.28, sHi = mode == "face" ? 0.48 : mode == "hair" ? 0.20 : 0.40;
      double wRed = (1 - SStep(22, 40, HueDist(h, 358))) * SStep(sLo, sHi, s);
      double wNavy = mode == "full" ? (1 - SStep(30, 50, HueDist(h, 222))) * SStep(0.10, 0.22, s) * (1 - wRed)
                   : mode == "hair" ? 1 - wRed : 0;                                  // hair: every dark strand -> violet-black
      double o0 = r, o1 = g, o2 = b, nr, ng, nb;
      if (wRed > 0) {
        // violet reads darker than red at equal value: lift value a little, ease saturation
        double vv, ss;
        if (mode == "hair") { vv = v * 1.05; ss = Math.Min(1, s * 1.6); }            // dull red streaks -> clear violet streaks
        else if (mode == "face") { vv = v * 0.78; ss = Math.Min(1, s * 1.15); }       // deep plum-violet lips
        else { vv = v * 0.92; ss = s * 0.78; }                                       // rich, not neon
        FromHsv(VioletHue, ss, vv, out nr, out ng, out nb);
        o0 = Lerp(o0, nr, wRed); o1 = Lerp(o1, ng, wRed); o2 = Lerp(o2, nb, wRed);
      }
      if (wNavy > 0) {
        double ss = mode == "hair" ? 0.30 : Math.Min(1, s * 1.15), vv = mode == "hair" ? v * 0.78 : v;
        FromHsv(mode == "hair" ? VioletHue : IndigoHue, ss, vv, out nr, out ng, out nb);
        o0 = Lerp(o0, nr, wNavy); o1 = Lerp(o1, ng, wNavy); o2 = Lerp(o2, nb, wNavy);
      }
      px[i + 2] = (byte)Math.Round(Clamp(o0, 0, 1) * 255); px[i + 1] = (byte)Math.Round(Clamp(o1, 0, 1) * 255); px[i] = (byte)Math.Round(Clamp(o2, 0, 1) * 255);
    }
    Marshal.Copy(px, 0, bd.Scan0, px.Length); bmp.UnlockBits(bd); bmp.Save(outPng, ImageFormat.Png); bmp.Dispose();
  }
}
