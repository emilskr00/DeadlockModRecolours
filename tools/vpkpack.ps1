param([Parameter(Mandatory)][string]$InDir, [Parameter(Mandatory)][string]$OutVpk)
# Packs every file under $InDir into a single-file Valve VPK v2 (all data embedded in the _dir.vpk),
# the layout Deadlock addons use. Paths inside the VPK are relative to $InDir.
Add-Type -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Linq; using System.Collections.Generic;
public static class VpkPack {
  static uint[] T = Enumerable.Range(0,256).Select(n => { uint c=(uint)n; for(int k=0;k<8;k++) c = (c&1)!=0 ? 0xEDB88320u^(c>>1) : c>>1; return c; }).ToArray();
  static uint Crc(byte[] b){ uint c=0xFFFFFFFFu; foreach(var x in b) c=T[(c^x)&0xFF]^(c>>8); return c^0xFFFFFFFFu; }
  static void Str(BinaryWriter w,string s){ w.Write(Encoding.UTF8.GetBytes(s)); w.Write((byte)0); }
  public static void Pack(string inDir, string outVpk){
    inDir = Path.GetFullPath(inDir).TrimEnd('\\') + "\\";
    var files = Directory.GetFiles(inDir, "*", SearchOption.AllDirectories)
      .Select(f => f.Substring(inDir.Length).Replace('\\','/').ToLowerInvariant().Length > 0 ? f : f).ToList();
    var groups = files.GroupBy(f => { var e = Path.GetExtension(f).TrimStart('.').ToLowerInvariant(); return e==""?" ":e; })
      .ToDictionary(g => g.Key, g => g.GroupBy(f => { var d = Path.GetDirectoryName(f.Substring(inDir.Length)).Replace('\\','/').ToLowerInvariant(); return d==""?" ":d; }).ToList());
    var tree = new MemoryStream(); var tw = new BinaryWriter(tree);
    var data = new MemoryStream();
    foreach (var ext in groups) {
      Str(tw, ext.Key);
      foreach (var dir in ext.Value) {
        Str(tw, dir.Key);
        foreach (var f in dir) {
          var bytes = File.ReadAllBytes(f);
          Str(tw, Path.GetFileNameWithoutExtension(f).ToLowerInvariant());
          tw.Write(Crc(bytes)); tw.Write((ushort)0); tw.Write((ushort)0x7FFF);
          tw.Write((uint)data.Position); tw.Write((uint)bytes.Length); tw.Write((ushort)0xFFFF);
          data.Write(bytes, 0, bytes.Length);
        }
        tw.Write((byte)0);
      }
      tw.Write((byte)0);
    }
    tw.Write((byte)0); tw.Flush();
    using (var o = new BinaryWriter(File.Create(outVpk))) {
      o.Write(0x55AA1234u); o.Write(2u); o.Write((uint)tree.Length);
      o.Write(0u); o.Write(0u); o.Write(0u); o.Write(0u); // no external file data, no MD5/signature sections
      tree.WriteTo(o.BaseStream); data.WriteTo(o.BaseStream);
    }
  }
}
'@
[VpkPack]::Pack($InDir, $OutVpk)
Write-Output "Packed $OutVpk ($((Get-Item $OutVpk).Length) bytes)"
