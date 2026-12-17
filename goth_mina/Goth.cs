using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;

// "Goth Mina" recolor of the Schoolgirl Mina skin. Mode is "<part>:<palette>", palette = crimson | violet.
// uniform  : white blouse -> black, red tartan -> black/deep-accent tartan, pale pinstripes -> bright accent, black tie -> accent
// face     : blush removed, skin a touch paler, dark lipstick, smoky eyeshadow (face layout is fixed, so lips/eyes use UV ellipses)
// hair     : navy/charcoal -> soft black, red streaks -> accent
// umbrella : red canopy -> near-black accent, navy -> black
// upper    : navy jacket/body cloth -> black, red bat emblem -> accent (skin untouched)
// hueshift : saturated reds -> accent hue (eyes, vial; only used for violet)
// Alpha is kept untouched.
public static class Goth {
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

  class Pal { public double[] Deep, Mid, Bright, Lip, Shadow; public double Hue; }
  static Pal GetPal(string name) {
    if (name == "violet") return new Pal {
      Deep = new[] { 0.17, 0.05, 0.26 }, Mid = new[] { 0.36, 0.12, 0.54 }, Bright = new[] { 0.64, 0.40, 0.90 },
      Lip = new[] { 0.20, 0.05, 0.25 }, Shadow = new[] { 0.22, 0.12, 0.30 }, Hue = 282 };
    return new Pal {
      Deep = new[] { 0.26, 0.012, 0.045 }, Mid = new[] { 0.48, 0.02, 0.07 }, Bright = new[] { 0.78, 0.09, 0.15 },
      Lip = new[] { 0.28, 0.02, 0.06 }, Shadow = new[] { 0.26, 0.09, 0.12 }, Hue = 355 };
  }
  static readonly double[] Black = { 0.105, 0.098, 0.112 };

  // box blur of a float map (integral image)
  static float[] Blur(float[] m, int W, int H, int rad) {
    var I = new double[(W + 1) * (H + 1)];
    for (int y = 0; y < H; y++) { double row = 0; for (int x = 0; x < W; x++) { row += m[y * W + x]; I[(y + 1) * (W + 1) + x + 1] = I[y * (W + 1) + x + 1] + row; } }
    var o = new float[W * H];
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int x0 = Math.Max(0, x - rad), x1 = Math.Min(W, x + rad + 1), y0 = Math.Max(0, y - rad), y1 = Math.Min(H, y + rad + 1);
      double s = I[y1 * (W + 1) + x1] - I[y0 * (W + 1) + x1] - I[y1 * (W + 1) + x0] + I[y0 * (W + 1) + x0];
      o[y * W + x] = (float)(s / ((x1 - x0) * (y1 - y0)));
    }
    return o;
  }
  static double Ellipse(double u, double v, double cx, double cy, double rx, double ry) {
    double d = (u - cx) * (u - cx) / (rx * rx) + (v - cy) * (v - cy) / (ry * ry); return 1 - SStep(0.55, 1.0, d);
  }

  public static void Run(string inPng, string outPng, string mode) {
    var parts = mode.Split(':'); string part = parts[0]; var P = GetPal(parts.Length > 1 ? parts[1] : "crimson");
    var bmp = new Bitmap(inPng); int W = bmp.Width, H = bmp.Height;
    var bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[bd.Stride * H]; Marshal.Copy(bd.Scan0, px, 0, px.Length);

    float[] nearRed = null;
    if (part == "uniform") {
      var red = new float[W * H];
      for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        int i = y * bd.Stride + x * 4; double h, s, v; ToHsv(px[i + 2] / 255.0, px[i + 1] / 255.0, px[i] / 255.0, out h, out s, out v);
        red[y * W + x] = (float)((1 - SStep(15, 30, HueDist(h, 355))) * SStep(0.30, 0.45, s) * SStep(0.10, 0.18, v));
      }
      nearRed = Blur(red, W, H, Math.Max(2, W / 200));
    }

    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y * bd.Stride + x * 4;
      double b = px[i] / 255.0, g = px[i + 1] / 255.0, r = px[i + 2] / 255.0, h, s, v; ToHsv(r, g, b, out h, out s, out v);
      double u = (x + 0.5) / W, t = (y + 0.5) / H;
      double lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
      double o0 = r, o1 = g, o2 = b;

      if (part == "uniform") {
        double wRed = (1 - SStep(15, 30, HueDist(h, 355))) * SStep(0.30, 0.45, s) * SStep(0.10, 0.18, v);
        double nr = SStep(0.12, 0.30, nearRed[y * W + x]);
        double pale = SStep(0.35, 0.55, v) * (1 - SStep(0.18, 0.32, s)) * (1 - wRed);
        double wPin = pale * nr, wShirt = pale * (1 - nr);
        double wDarkStripe = (1 - wRed) * (1 - pale) * nr * SStep(0.03, 0.08, v);         // navy/black tartan stripes
        double wTie = (u > 0.77 && u < 0.93 && t < 0.52 ? 1 : 0) * SStep(0.035, 0.07, v) * (1 - pale) * (1 - wRed);
        double shirtSh = Clamp(0.62 + (v - 0.75) * 1.5, 0.40, 1.05);
        double redSh = Clamp(v / 0.42, 0.35, 1.5);
        double pinSh = Clamp(v / 0.85, 0.6, 1.1);
        double tieSh = Clamp(v / 0.12, 0.5, 1.6);
        double darkL = lum * 0.55;
        double sum = wRed + wPin + wShirt + wDarkStripe + wTie;
        if (sum > 0.001) {
          double a0 = 0, a1 = 0, a2 = 0;
          a0 += wRed * P.Deep[0] * redSh; a1 += wRed * P.Deep[1] * redSh; a2 += wRed * P.Deep[2] * redSh;
          a0 += wPin * P.Bright[0] * pinSh; a1 += wPin * P.Bright[1] * pinSh; a2 += wPin * P.Bright[2] * pinSh;
          a0 += wShirt * Black[0] * shirtSh; a1 += wShirt * Black[1] * shirtSh; a2 += wShirt * Black[2] * shirtSh;
          a0 += wDarkStripe * darkL; a1 += wDarkStripe * darkL; a2 += wDarkStripe * darkL * 1.08;
          a0 += wTie * P.Mid[0] * tieSh; a1 += wTie * P.Mid[1] * tieSh; a2 += wTie * P.Mid[2] * tieSh;
          double k = Math.Min(1, sum); a0 /= sum; a1 /= sum; a2 /= sum;
          o0 = Lerp(r, a0, k); o1 = Lerp(g, a1, k); o2 = Lerp(b, a2, k);
        }
      } else if (part == "face") {
        {
          // skin + blush (low/mid saturation) everywhere; strongly saturated patches (lips, blood, trims) only via the masks
          double wSkin = (1 - SStep(35, 55, HueDist(h, 8))) * (1 - SStep(0.36, 0.44, s));
          // remove blush: clamp saturation, lift slightly towards porcelain
          double ns = Math.Min(s, 0.09), nv = Math.Min(1, v * 0.97 + 0.04);
          double sr, sg, sb; FromHsv(h, ns, nv, out sr, out sg, out sb);
          sb = Math.Min(1, sb + 0.012);
          double lipM = Ellipse(u, t, 0.500, 0.487, 0.060, 0.045) * SStep(0.22, 0.36, s);
          double eyeM = Math.Max(Ellipse(u, t, 0.400, 0.305, 0.075, 0.062), Ellipse(u, t, 0.600, 0.305, 0.075, 0.062));
          double eyeW = eyeM * SStep(0.16, 0.34, s);
          double f0 = Lerp(r, sr, wSkin), f1 = Lerp(g, sg, wSkin), f2 = Lerp(b, sb, wSkin);
          double esh = Clamp(0.55 + v * 0.55, 0.5, 1.05);
          f0 = Lerp(f0, P.Shadow[0] * esh, eyeW * 0.9); f1 = Lerp(f1, P.Shadow[1] * esh, eyeW * 0.9); f2 = Lerp(f2, P.Shadow[2] * esh, eyeW * 0.9);
          double lsh = Clamp(0.45 + v * 0.75, 0.45, 1.25);
          f0 = Lerp(f0, P.Lip[0] * lsh, lipM); f1 = Lerp(f1, P.Lip[1] * lsh, lipM); f2 = Lerp(f2, P.Lip[2] * lsh, lipM);
          o0 = f0; o1 = f1; o2 = f2;
        }
      } else if (part == "hair") {
        double wRed = (1 - SStep(25, 45, HueDist(h, 355))) * SStep(0.18, 0.32, s);
        double sh = Clamp(v / 0.40, 0.4, 1.2) * 0.9;
        double k0 = lum * 0.62 + 0.01, k1 = lum * 0.60 + 0.01, k2 = lum * 0.66 + 0.012;   // soft cool black
        wRed *= 0.85;
        o0 = Lerp(k0, P.Deep[0] * sh, wRed); o1 = Lerp(k1, P.Deep[1] * sh, wRed); o2 = Lerp(k2, P.Deep[2] * sh, wRed);
      } else if (part == "umbrella") {
        double wRed = (1 - SStep(20, 35, HueDist(h, 0))) * SStep(0.40, 0.55, s);
        double wNavy = (1 - SStep(30, 50, HueDist(h, 222))) * SStep(0.12, 0.25, s) * (1 - wRed);
        double sh = Clamp(v / 0.80, 0.3, 1.2);
        double nk = lum * 0.55;
        o0 = Lerp(Lerp(r, nk, wNavy), P.Deep[0] * sh, wRed); o1 = Lerp(Lerp(g, nk, wNavy), P.Deep[1] * sh, wRed); o2 = Lerp(Lerp(b, nk * 1.08, wNavy), P.Deep[2] * sh, wRed);
      } else if (part == "upper") {
        double wRed = (1 - SStep(15, 28, HueDist(h, 358))) * SStep(0.55, 0.70, s);
        double wNavy = (1 - SStep(30, 50, HueDist(h, 222))) * SStep(0.10, 0.22, s) * (1 - wRed);
        double sh = Clamp(v / 0.60, 0.3, 1.3);
        double nk = lum * 0.60;
        o0 = Lerp(Lerp(r, nk, wNavy), P.Mid[0] * sh, wRed); o1 = Lerp(Lerp(g, nk, wNavy), P.Mid[1] * sh, wRed); o2 = Lerp(Lerp(b, nk * 1.08, wNavy), P.Mid[2] * sh, wRed);
      } else if (part == "hueshift") {
        double w = (1 - SStep(25, 45, HueDist(h, 0))) * SStep(0.35, 0.50, s);
        double nr, ng, nb; FromHsv(P.Hue, s, v, out nr, out ng, out nb);
        o0 = Lerp(r, nr, w); o1 = Lerp(g, ng, w); o2 = Lerp(b, nb, w);
      }

      px[i + 2] = (byte)Math.Round(Clamp(o0, 0, 1) * 255); px[i + 1] = (byte)Math.Round(Clamp(o1, 0, 1) * 255); px[i] = (byte)Math.Round(Clamp(o2, 0, 1) * 255);
    }
    Marshal.Copy(px, 0, bd.Scan0, px.Length); bmp.UnlockBits(bd); bmp.Save(outPng, ImageFormat.Png); bmp.Dispose();
  }
}
