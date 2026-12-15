using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;

// "Nebula Archmage" recolor for the wizard Rem skin.
// Royal-blue cloth -> painted nebula with tiny stars, gold -> moonlit silver, red -> cyan.
// Alpha (metalness) is kept untouched.
public static class Nebula {
  // ---------- noise ----------
  static uint Hash(int x, int y, int s) { unchecked { uint h = (uint)(x * 374761393 + y * 668265263 + s * 982451653); h = (h ^ (h >> 13)) * 1274126177u; return h ^ (h >> 16); } }
  static double R(int x, int y, int s) { return (Hash(x, y, s) & 0xFFFFFF) / 16777216.0; }
  static double Fade(double t) { return t * t * (3 - 2 * t); }
  static double Value(double x, double y, int s) {
    int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y); double xf = Fade(x - xi), yf = Fade(y - yi);
    double a = R(xi, yi, s), b = R(xi + 1, yi, s), c = R(xi, yi + 1, s), d = R(xi + 1, yi + 1, s);
    return (a + (b - a) * xf) + ((c + (d - c) * xf) - (a + (b - a) * xf)) * yf;
  }
  static double Fbm(double x, double y, int s) { double v = 0, amp = 0.5, f = 1, norm = 0; for (int o = 0; o < 5; o++) { v += amp * Value(x * f, y * f, s + o * 17); norm += amp; amp *= 0.5; f *= 2.03; } return v / norm; }
  static double SStep(double a, double b, double x) { double t = Math.Max(0, Math.Min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
  static double Clamp(double x, double a, double b) { return x < a ? a : (x > b ? b : x); }
  static double Lerp(double a, double b, double t) { return a + (b - a) * t; }
  static double HueDist(double h, double c) { double d = Math.Abs(h - c) % 360; return d > 180 ? 360 - d : d; }

  // ---------- palette ----------
  static readonly double[] DeepViolet = { 0.10, 0.04, 0.24 };
  static readonly double[] Magenta    = { 0.46, 0.10, 0.50 };
  static readonly double[] Teal       = { 0.04, 0.32, 0.42 };
  static readonly double[] Lilac      = { 0.74, 0.64, 0.92 };
  static readonly double[] Silver     = { 0.84, 0.83, 0.95 };
  static readonly double[] Cyan       = { 0.18, 0.92, 0.98 };
  static readonly double[] Ebony      = { 0.17, 0.11, 0.22 };

  static void NebulaColor(int x, int y, int W, double[] o) {
    double sc = 6.0 / W;
    double n1 = Fbm(x * sc, y * sc, 11), n2 = Fbm(x * sc * 1.7 + 50, y * sc * 1.7 + 20, 29), n3 = Fbm(x * sc * 3, y * sc * 3, 47);
    double tm = SStep(0.40, 0.70, n1), tt = SStep(0.50, 0.75, n2) * 0.7;
    for (int k = 0; k < 3; k++) { o[k] = Lerp(Lerp(DeepViolet[k], Magenta[k], tm), Teal[k], tt); o[k] *= 0.85 + 0.3 * n3; }
    // stars: one candidate per cell
    int cell = Math.Max(8, W / 128); int cx = x / cell, cy = y / cell; double star = 0;
    for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
      int gx = cx + dx, gy = cy + dy; double p = R(gx, gy, 101); if (p > 0.38) continue;
      double sx = (gx + R(gx, gy, 102)) * cell, sy = (gy + R(gx, gy, 103)) * cell;
      double r = W / 2048.0 * (0.8 + 1.6 * R(gx, gy, 104)); double ddx = x - sx, ddy = y - sy; double d2 = ddx * ddx + ddy * ddy;
      double s = Math.Exp(-d2 / (r * r)) * (0.5 + 0.5 * R(gx, gy, 105));
      if (p < 0.025) { // rare four-point sparkle
        double len = r * 7; double ax = Math.Abs(ddx), ay = Math.Abs(ddy);
        s += Math.Max(0, 1 - ax / len) * Math.Exp(-ay * ay / (r * r * 0.15)) * 0.8 + Math.Max(0, 1 - ay / len) * Math.Exp(-ax * ax / (r * r * 0.15)) * 0.8;
      }
      star = Math.Max(star, s);
    }
    star = Clamp(star, 0, 1);
    o[0] = Lerp(o[0], 0.97, star); o[1] = Lerp(o[1], 0.94, star); o[2] = Lerp(o[2], 1.00, star);
  }

  static void ToHsv(double r, double g, double b, out double h, out double s, out double v) {
    double mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b)), d = mx - mn; v = mx; s = mx <= 0 ? 0 : d / mx;
    if (d <= 1e-6) h = 0; else if (mx == r) h = 60 * (((g - b) / d) % 6); else if (mx == g) h = 60 * ((b - r) / d + 2); else h = 60 * ((r - g) / d + 4);
    if (h < 0) h += 360;
  }

  // mode: "cloth" (robe/hat/book/helper) or "wand"
  public static void Run(string inPng, string outPng, string mode) {
    var bmp = new Bitmap(inPng); int W = bmp.Width, H = bmp.Height;
    var rect = new Rectangle(0, 0, W, H);
    var bd = bmp.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[bd.Stride * H]; Marshal.Copy(bd.Scan0, px, 0, px.Length);
    var neb = new double[3]; var outc = new double[3];
    bool wand = mode == "wand";
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y * bd.Stride + x * 4;
      double b = px[i] / 255.0, g = px[i + 1] / 255.0, r = px[i + 2] / 255.0;
      double h, s, v; ToHsv(r, g, b, out h, out s, out v);
      double satW = SStep(0.22, 0.38, s);
      double wBlue = (1 - SStep(25, 40, HueDist(h, 225))) * satW;
      double wGold = (1 - SStep(14, 24, HueDist(h, 34))) * satW;
      double wRed  = (1 - SStep(10, 18, HueDist(h, 2))) * SStep(0.4, 0.55, s);
      double light = SStep(0.58, 0.72, v) * (1 - SStep(0.55, 0.70, s)); // pale blue lining
      double wPastel = 0;
      if (wand) wPastel = SStep(0.70, 0.80, v) * (1 - SStep(0.30, 0.42, s)) * (1 - wGold);
      for (int k = 0; k < 3; k++) outc[k] = new[] { r, g, b }[k];
      double total = wBlue + wGold + wRed + wPastel;
      if (total > 0.001) {
        double sum0 = 0, sum1 = 0, sum2 = 0;
        if (wBlue > 0) {
          double shade = Clamp(v / 0.50, 0.45, 1.6);
          NebulaColor(x, y, W, neb);
          double[] dark = { neb[0] * shade, neb[1] * shade, neb[2] * shade };
          double ls = Clamp(v / 0.74, 0.5, 1.3);
          sum0 += wBlue * Lerp(dark[0], Lilac[0] * ls, light); sum1 += wBlue * Lerp(dark[1], Lilac[1] * ls, light); sum2 += wBlue * Lerp(dark[2], Lilac[2] * ls, light);
        }
        if (wGold > 0) {
          double[] t = wand ? Ebony : Silver; double ls = wand ? Clamp(v / 0.84, 0.5, 1.5) : Clamp(Math.Pow(v / 0.84, 0.8), 0.45, 1.0);
          sum0 += wGold * t[0] * ls; sum1 += wGold * t[1] * ls; sum2 += wGold * t[2] * ls;
        }
        if (wRed > 0) { double ls = Clamp(v / 0.75, 0.5, 1.3); sum0 += wRed * Cyan[0] * ls; sum1 += wRed * Cyan[1] * ls; sum2 += wRed * Cyan[2] * ls; }
        if (wPastel > 0) { // iridescent star tips -> vivid violet/cyan swirl keyed off original hue
          double t = 0.5 + 0.5 * Math.Sin(h * Math.PI / 90.0);
          double[] c = { Lerp(0.30, 0.78, t), Lerp(0.95, 0.38, t), 1.0 };
          sum0 += wPastel * c[0] * v; sum1 += wPastel * c[1] * v; sum2 += wPastel * c[2] * v;
        }
        double keep = Math.Max(0, 1 - total), norm = Math.Max(1, total);
        outc[0] = r * keep + sum0 / norm; outc[1] = g * keep + sum1 / norm; outc[2] = b * keep + sum2 / norm;
      }
      px[i] = (byte)Clamp(outc[2] * 255 + 0.5, 0, 255); px[i + 1] = (byte)Clamp(outc[1] * 255 + 0.5, 0, 255); px[i + 2] = (byte)Clamp(outc[0] * 255 + 0.5, 0, 255);
    }
    Marshal.Copy(px, 0, bd.Scan0, px.Length); bmp.UnlockBits(bd);
    bmp.Save(outPng, ImageFormat.Png); bmp.Dispose();
  }
}
