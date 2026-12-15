using System; using System.IO; using System.Text; using System.Collections.Generic; using System.Text.RegularExpressions;

// Reads Valve VPK v1/v2 directories, including multi-part archives (pak01_dir.vpk + pak01_000.vpk ...).
public static class Vpk {
  public class Entry { public string Path; public ushort Archive; public uint Offset, Length; public byte[] Preload; }
  static string CStr(BinaryReader r) { var sb = new StringBuilder(); byte b; while ((b = r.ReadByte()) != 0) sb.Append((char)b); return sb.ToString(); }
  public static List<Entry> List(string dirVpk, out long dataStart) {
    var list = new List<Entry>();
    using (var r = new BinaryReader(File.OpenRead(dirVpk))) {
      if (r.ReadUInt32() != 0x55AA1234) throw new Exception("Not a VPK");
      uint ver = r.ReadUInt32(), tree = r.ReadUInt32(); int hdr = 12; if (ver == 2) { r.ReadBytes(16); hdr = 28; }
      dataStart = hdr + tree;
      while (true) { string ext = CStr(r); if (ext == "") break;
        while (true) { string path = CStr(r); if (path == "") break;
          while (true) { string name = CStr(r); if (name == "") break;
            r.ReadUInt32(); ushort pre = r.ReadUInt16(); var e = new Entry(); e.Archive = r.ReadUInt16(); e.Offset = r.ReadUInt32(); e.Length = r.ReadUInt32(); r.ReadUInt16();
            e.Preload = r.ReadBytes(pre);
            e.Path = (path == " " ? "" : path + "/") + name + (ext == " " ? "" : "." + ext);
            list.Add(e); } } }
    }
    return list;
  }
  public static int Extract(string dirVpk, string pattern, string outDir) {
    long dataStart; var entries = List(dirVpk, out dataStart); var rx = new Regex(pattern); int n = 0;
    string prefix = dirVpk.Substring(0, dirVpk.Length - "dir.vpk".Length);
    foreach (var e in entries) {
      if (!rx.IsMatch(e.Path)) continue;
      string src = e.Archive == 0x7FFF ? dirVpk : prefix + e.Archive.ToString("000") + ".vpk";
      long off = e.Archive == 0x7FFF ? dataStart + e.Offset : e.Offset;
      var data = new byte[e.Preload.Length + e.Length]; Array.Copy(e.Preload, data, e.Preload.Length);
      if (e.Length > 0) using (var f = File.OpenRead(src)) { f.Seek(off, SeekOrigin.Begin); int got = 0; while (got < e.Length) got += f.Read(data, e.Preload.Length + got, (int)e.Length - got); }
      string dest = Path.Combine(outDir, e.Path.Replace('/', '\\'));
      Directory.CreateDirectory(Path.GetDirectoryName(dest)); File.WriteAllBytes(dest, data); n++;
    }
    return n;
  }
}
