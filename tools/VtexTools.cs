using System; using System.IO; using System.Text;

// Minimal reader/patcher for Source 2 compiled textures (.vtex_c) whose pixel data is
// stored uncompressed after the resource blocks (smallest mip first, as Valve stores it).
public static class VtexTools {
  public class Info {
    public int HeaderSize, Width, Height, Depth, Format, Mips, ExtraCount;
    public long DataBytes, ExpectedBytes; public bool CompressedMips;
    public override string ToString() {
      return string.Format("{0}x{1} fmt={2} mips={3} data={4} expected={5} extra={6} compressedMips={7}",
        Width, Height, Format, Mips, DataBytes, ExpectedBytes, ExtraCount, CompressedMips);
    }
  }
  static int BytesPerBlockOrPixel(int fmt, out bool block) {
    block = true;
    switch (fmt) { case 1: case 27: return 8; case 2: case 19: case 20: case 21: return 16;
      case 4: case 28: block = false; return 4; default: return -1; }
  }
  public static Info Read(string path) {
    var b = File.ReadAllBytes(path);
    var i = new Info();
    i.HeaderSize = BitConverter.ToInt32(b, 0);
    int blockOff = 8 + BitConverter.ToInt32(b, 8), blockCount = BitConverter.ToInt32(b, 12);
    int dataOff = -1;
    for (int k = 0; k < blockCount; k++) {
      int p = blockOff + k * 12;
      string tag = Encoding.ASCII.GetString(b, p, 4);
      if (tag == "DATA") dataOff = p + 4 + BitConverter.ToInt32(b, p + 4);
    }
    int d = dataOff;
    // version u16, flags u16, reflectivity 4xf32, width u16, height u16, depth u16, format u8, mips u8, picmip u32, extraOff u32, extraCount u32
    i.Width = BitConverter.ToUInt16(b, d + 20); i.Height = BitConverter.ToUInt16(b, d + 22); i.Depth = BitConverter.ToUInt16(b, d + 24);
    i.Format = b[d + 26]; i.Mips = b[d + 27];
    int extraOffPos = d + 32; int extraOff = extraOffPos + BitConverter.ToInt32(b, extraOffPos);
    i.ExtraCount = BitConverter.ToInt32(b, d + 36);
    for (int k = 0; k < i.ExtraCount; k++) {
      int e = extraOff + k * 12;
      if (BitConverter.ToInt32(b, e) == 4) i.CompressedMips = true; // VTEX_EXTRA_DATA_COMPRESSED_MIP_SIZE
    }
    i.DataBytes = b.Length - i.HeaderSize;
    bool block; int bpp = BytesPerBlockOrPixel(i.Format, out block);
    long tot = 0; int w = i.Width, h = i.Height;
    for (int m = 0; m < i.Mips; m++) {
      if (block) tot += (long)Math.Max(1, (w + 3) / 4) * Math.Max(1, (h + 3) / 4) * bpp; else tot += (long)w * h * bpp;
      w = Math.Max(1, w / 2); h = Math.Max(1, h / 2);
    }
    i.ExpectedBytes = bpp > 0 ? tot : -1;
    return i;
  }
  // Builds a DX10 DDS header for a BC7 sRGB texture (DXGI 99) so decoding needs no template file.
  public static byte[] Bc7DdsHeader(int w, int h, int mips) {
    var hd = new byte[148]; Encoding.ASCII.GetBytes("DDS ").CopyTo(hd, 0);
    Action<int, int> put = (o, v) => BitConverter.GetBytes(v).CopyTo(hd, o);
    put(4, 124); put(8, 0x1 | 0x2 | 0x4 | 0x1000 | 0x20000 | 0x80000); put(12, h); put(16, w);
    put(20, Math.Max(1, (w + 3) / 4) * 16); put(28, mips);
    put(76, 32); put(80, 0x4); Encoding.ASCII.GetBytes("DX10").CopyTo(hd, 84);
    put(108, 0x1000 | 0x400000 | 0x8);
    put(128, 99); put(132, 3); put(136, 0); put(140, 1); put(144, 0);
    return hd;
  }
  public static void ToDds(string vtexIn, string ddsOut) {
    var info = Read(vtexIn); if (info.Format != 20) throw new Exception("Only BC7 supported: " + info);
    string tmp = ddsOut + ".hdr"; File.WriteAllBytes(tmp, Bc7DdsHeader(info.Width, info.Height, info.Mips));
    ExtractToDds(vtexIn, tmp, ddsOut); File.Delete(tmp);
  }
  // Inverse of Patch: writes the vtex pixel data as a DDS (header borrowed from a DDS of the same size/format).
  public static void ExtractToDds(string vtexIn, string templateDds, string ddsOut) {
    var info = Read(vtexIn); var v = File.ReadAllBytes(vtexIn); var t = File.ReadAllBytes(templateDds);
    int ddsHeader = 4 + 124; if (Encoding.ASCII.GetString(t, 84, 4) == "DX10") ddsHeader += 20;
    bool block; int bpp = BytesPerBlockOrPixel(info.Format, out block);
    var o = new byte[ddsHeader + info.DataBytes]; Array.Copy(t, o, ddsHeader);
    BitConverter.GetBytes(info.Mips).CopyTo(o, 28);
    int w = info.Width, h = info.Height; long src = v.Length, dst = ddsHeader;
    for (int m = 0; m < info.Mips; m++) {
      long sz = block ? (long)Math.Max(1, (w + 3) / 4) * Math.Max(1, (h + 3) / 4) * bpp : (long)w * h * bpp;
      src -= sz; Array.Copy(v, src, o, dst, sz); dst += sz;
      w = Math.Max(1, w / 2); h = Math.Max(1, h / 2);
    }
    File.WriteAllBytes(ddsOut, o);
  }
  // Replace pixel data with the mip chain from a DDS (largest first, DX10 or legacy header), reordered smallest-first.
  public static void Patch(string vtexIn, string dds, string vtexOut) {
    var info = Read(vtexIn);
    if (info.CompressedMips || info.ExpectedBytes != info.DataBytes) throw new Exception("Unsupported layout: " + info);
    var v = File.ReadAllBytes(vtexIn); var s = File.ReadAllBytes(dds);
    int ddsHeader = 4 + 124; if (Encoding.ASCII.GetString(s, 84, 4) == "DX10") ddsHeader += 20;
    bool block; int bpp = BytesPerBlockOrPixel(info.Format, out block);
    var outBytes = new byte[v.Length];
    Array.Copy(v, outBytes, info.HeaderSize);
    // mip sizes largest-first
    var sizes = new long[info.Mips]; int w = info.Width, h = info.Height;
    for (int m = 0; m < info.Mips; m++) {
      sizes[m] = block ? (long)Math.Max(1, (w + 3) / 4) * Math.Max(1, (h + 3) / 4) * bpp : (long)w * h * bpp;
      w = Math.Max(1, w / 2); h = Math.Max(1, h / 2);
    }
    long src = ddsHeader, dst = v.Length;
    for (int m = 0; m < info.Mips; m++) {
      dst -= sizes[m];
      if (src + sizes[m] > s.Length) throw new Exception("DDS too small at mip " + m);
      Array.Copy(s, src, outBytes, dst, sizes[m]);
      src += sizes[m];
    }
    if (dst != info.HeaderSize) throw new Exception("Size mismatch");
    File.WriteAllBytes(vtexOut, outBytes);
  }
}
