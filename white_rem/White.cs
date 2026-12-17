using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;

// "Rem the White" recolor.
// cloth : royal blue -> ivory white, gold -> rich pale gold, red -> gold, pale blue -> silver-grey
// wand  : wooden shaft -> white ivory, iridescent star tips -> warm white-gold (they glow)
// fur   : dark charcoal fur -> deep purple keeping detail, blue markings -> lilac glow
// eyes  : flat deep crimson (the eye material is self-illuminated)
// Alpha (metalness / masks) is kept untouched.
public static class White {
  static double SStep(double a, double b, double x) { double t = Math.Max(0, Math.Min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
  static double Clamp(double x, double a, double b) { return x < a ? a : (x > b ? b : x); }
  static double Lerp(double a, double b, double t) { return a + (b - a) * t; }
  static double HueDist(double h, double c) { double d = Math.Abs(h - c) % 360; return d > 180 ? 360 - d : d; }
  static void ToHsv(double r, double g, double b, out double h, out double s, out double v) {
    double mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b)), d = mx - mn; v = mx; s = mx <= 0 ? 0 : d / mx;
    if (d <= 1e-6) h = 0; else if (mx == r) h = 60 * (((g - b) / d) % 6); else if (mx == g) h = 60 * ((b - r) / d + 2); else h = 60 * ((r - g) / d + 4);
    if (h < 0) h += 360;
  }

  static readonly double[] Ivory  = { 0.96, 0.94, 0.89 };
  static readonly double[] Gold   = { 0.88, 0.71, 0.38 };
  static readonly double[] Silver = { 0.78, 0.80, 0.85 };
  static readonly double[] Glow   = { 1.00, 0.92, 0.66 };
  static readonly double[] Champagne = { 0.95, 0.88, 0.70 };
  static readonly double[] Moon   = { 1.00, 0.97, 0.88 };
  static readonly double[] Crimson = { 0.66, 0.03, 0.10 };
  static readonly double[] FurPurple = { 0.24, 0.10, 0.36 };
  static readonly double[] Lilac    = { 0.80, 0.64, 1.00 };
  static readonly double[] Lavender = { 0.88, 0.82, 1.00 };

  public static void Run(string inPng, string outPng, string mode) {
    var bmp = new Bitmap(inPng); int W = bmp.Width, H = bmp.Height;
    var bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[bd.Stride * H]; Marshal.Copy(bd.Scan0, px, 0, px.Length);
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y * bd.Stride + x * 4;
      double b = px[i] / 255.0, g = px[i + 1] / 255.0, r = px[i + 2] / 255.0, h, s, v; ToHsv(r, g, b, out h, out s, out v);
      double o0 = r, o1 = g, o2 = b;
      if (mode == "eyes") {
        // eye material is self-illuminated: a flat deep crimson
        o0 = Crimson[0]; o1 = Crimson[1]; o2 = Crimson[2];
      } else if (mode == "fur") {
        // charcoal fur -> deep purple keeping fur detail; blue markings -> lilac glow; pale cyan patches -> pale lavender
        double wBlue = (1 - SStep(25, 45, HueDist(h, 232))) * SStep(0.18, 0.35, s);
        double lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        double shade = Clamp(1.0 + (lum - 0.20) * 2.4, 0.40, 1.65);     // 0.20 charcoal -> base purple, detail kept
        shade *= Lerp(0.75, 1.0, SStep(0.02, 0.08, lum));               // keep the very darkest creases darker
        double f0 = FurPurple[0] * shade, f1 = FurPurple[1] * shade, f2 = FurPurple[2] * shade;
        double light = SStep(0.75, 0.88, v) * (1 - SStep(0.25, 0.40, s));
        double gw = Clamp(0.85 + v * 0.4, 0.85, 1.03);
        o0 = Lerp(Lerp(f0, Lilac[0] * gw, wBlue), Lavender[0], light); o1 = Lerp(Lerp(f1, Lilac[1] * gw, wBlue), Lavender[1], light); o2 = Lerp(Lerp(f2, Lilac[2] * gw, wBlue), Lavender[2], light);
        o0 = Clamp(o0, 0, 1); o1 = Clamp(o1, 0, 1); o2 = Clamp(o2, 0, 1);
      } else {
        bool wand = mode == "wand";
        double satW = SStep(0.22, 0.38, s);
        double wBlue = (1 - SStep(25, 40, HueDist(h, 225))) * satW;
        double wGold = (1 - SStep(14, 24, HueDist(h, 34))) * satW;
        double wRed = (1 - SStep(10, 18, HueDist(h, 2))) * SStep(0.4, 0.55, s);
        double wPastel = wand ? SStep(0.70, 0.80, v) * (1 - SStep(0.30, 0.42, s)) * (1 - wGold) : 0;
        double light = SStep(0.58, 0.72, v) * (1 - SStep(0.55, 0.70, s));
        double total = wBlue + wGold + wRed + wPastel;
        if (total > 0.001) {
          double s0 = 0, s1 = 0, s2 = 0;
          if (wBlue > 0) { // ivory cloth, shading from original value (navy ~0.5)
            double sh = Clamp(0.95 + 0.30 * (v / 0.50 - 1), 0.62, 1.03);
            double ls = Clamp(v / 0.74, 0.6, 1.1);
            s0 += wBlue * Lerp(Ivory[0] * sh, Silver[0] * ls, light); s1 += wBlue * Lerp(Ivory[1] * sh, Silver[1] * ls, light); s2 += wBlue * Lerp(Ivory[2] * sh, Silver[2] * ls, light);
          }
          if (wGold > 0) {
            if (wand) { double ls = Clamp(0.86 + 0.3 * (v / 0.84 - 1), 0.6, 1.0); s0 += wGold * Ivory[0] * ls; s1 += wGold * Ivory[1] * ls; s2 += wGold * Ivory[2] * ls; }
            else { double ls = Clamp(Math.Pow(v / 0.84, 0.8), 0.5, 1.05); var gc = mode == "hat" ? Champagne : Gold; s0 += wGold * gc[0] * ls; s1 += wGold * gc[1] * ls; s2 += wGold * gc[2] * ls; }
          }
          if (wRed > 0) { double ls = Clamp(v / 0.70, 0.6, 1.1); s0 += wRed * Gold[0] * ls; s1 += wRed * Gold[1] * ls; s2 += wRed * Gold[2] * ls; }
          if (wPastel > 0) { double t = 0.5 + 0.5 * Math.Sin(h * Math.PI / 90.0); s0 += wPastel * 1.0 * v; s1 += wPastel * Lerp(0.97, 0.86, t) * v; s2 += wPastel * Lerp(0.88, 0.58, t) * v; }
          double keep = Math.Max(0, 1 - total), norm = Math.Max(1, total);
          o0 = r * keep + s0 / norm; o1 = g * keep + s1 / norm; o2 = b * keep + s2 / norm;
        }
      }
      px[i] = (byte)Clamp(o2 * 255 + 0.5, 0, 255); px[i + 1] = (byte)Clamp(o1 * 255 + 0.5, 0, 255); px[i + 2] = (byte)Clamp(o0 * 255 + 0.5, 0, 255);
    }
    Marshal.Copy(px, 0, bd.Scan0, px.Length); bmp.UnlockBits(bd); bmp.Save(outPng, ImageFormat.Png); bmp.Dispose();
  }
}

