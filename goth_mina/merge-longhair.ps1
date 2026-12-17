<#
Merges the separate long-hair mesh from a decompiled "long hair Mina" model into a decompiled Schoolgirl Mina model:
  - copies the extra hair bones (backhair_*, ShoulderHair_*) into the skeleton under the same parent bone
  - copies the Softbody (cloth) node that animates them
  - adds the hair render mesh and shows it with both head bodygroup choices
Inputs are .vmdl files written by Source2Viewer-CLI -d. Writes the merged .vmdl to -Out.
#>
param(
  [Parameter(Mandatory)][string]$SchoolVmdl,
  [Parameter(Mandatory)][string]$LongVmdl,
  [Parameter(Mandatory)][string]$HairDmx,     # in-game path of the hair mesh, e.g. models/heroes_wip/vampirebat/vampirebat_hair4.dmx
  [Parameter(Mandatory)][string]$Out
)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Linq;
public static class KvText {
  static int Indent(string l) { int n = 0; while (n < l.Length && l[n] == '\t') n++; return n; }
  // start/end line indexes of the { ... } block that contains line `at`
  public static int[] Block(List<string> L, int at) {
    int ind = Indent(L[at]), s = at;
    while (!(L[s].Trim() == "{" && Indent(L[s]) < ind)) s--;
    int bi = Indent(L[s]), e = s + 1;
    while (!((L[e].Trim() == "}," || L[e].Trim() == "}") && Indent(L[e]) == bi)) e++;
    return new[] { s, e };
  }
  public static int FindBone(List<string> L, string name, int from) {
    for (int i = from; i < L.Count - 1; i++) if (L[i].Trim() == "_class = \"Bone\"" && L[i + 1].Trim() == "name = \"" + name + "\"") return i + 1;
    return -1;
  }
  public static int FindLine(List<string> L, string trimmed) { for (int i = 0; i < L.Count; i++) if (L[i].Trim() == trimmed) return i; return -1; }
  public static List<string> Reindent(List<string> src, int delta) {
    return src.Select(l => delta >= 0 ? new string('\t', delta) + l : l.Substring(Math.Min(-delta, Indent(l)))).ToList();
  }
  public static string BoneName(List<string> L, int blockStart) {
    for (int i = blockStart; i < L.Count; i++) { var t = L[i].Trim(); if (t.StartsWith("name = \"")) return t.Substring(8, t.Length - 9); }
    return null;
  }
}
'@
$S = [Collections.Generic.List[string]](Get-Content $SchoolVmdl)
$Lg = [Collections.Generic.List[string]](Get-Content $LongVmdl)

# 1. bones
foreach ($root in 'backhair_0', 'ShoulderHair_0') {
  if ([KvText]::FindBone($S, $root, 0) -ge 0) { Write-Output "bone $root already present"; continue }
  $ln = [KvText]::FindBone($Lg, $root, 0); if ($ln -lt 0) { throw "bone $root not in long-hair model" }
  $b = [KvText]::Block($Lg, $ln); $blk = $Lg.GetRange($b[0], $b[1] - $b[0] + 1)
  $p = [KvText]::Block($Lg, $b[0] - 1)                       # children list item enclosing -> parent bone block
  # the parent bone block is the one whose 'children = [' contains our block; walk outwards until a Bone is found
  while ($Lg[$p[0] + 1].Trim() -ne '_class = "Bone"') { $p = [KvText]::Block($Lg, $p[0] - 1) }
  $parent = [KvText]::BoneName($Lg, $p[0])
  $sp = [KvText]::FindBone($S, $parent, 0); if ($sp -lt 0) { throw "parent bone $parent not in schoolgirl model" }
  $spb = [KvText]::Block($S, $sp)
  $ci = -1; for ($i = $spb[0]; $i -le $spb[1]; $i++) { if ($S[$i].Trim() -eq 'children =' -and ($S[$i].Length - $S[$i].TrimStart("`t").Length) -eq ($S[$spb[0]].Length - $S[$spb[0]].TrimStart("`t").Length) + 1) { $ci = $i; break } }
  if ($ci -lt 0) { throw "parent bone $parent has no children list in schoolgirl model" }
  $delta = (($S[$ci + 1].Length - $S[$ci + 1].TrimStart("`t").Length) + 1) - ($blk[0].Length - $blk[0].TrimStart("`t").Length)
  $S.InsertRange($ci + 2, [KvText]::Reindent($blk, $delta))
  Write-Output "added bone chain $root under $parent"
}

# 2. softbody
if ([KvText]::FindLine($S, '_class = "Softbody"') -lt 0) {
  $ln = [KvText]::FindLine($Lg, '_class = "Softbody"'); $b = [KvText]::Block($Lg, $ln); $blk = $Lg.GetRange($b[0], $b[1] - $b[0] + 1)
  $rm = [KvText]::FindLine($S, '_class = "RenderMeshList"'); $rb = [KvText]::Block($S, $rm)
  $delta = ($S[$rb[0]].Length - $S[$rb[0]].TrimStart("`t").Length) - ($blk[0].Length - $blk[0].TrimStart("`t").Length)
  $S.InsertRange($rb[1] + 1, [KvText]::Reindent($blk, $delta))
  Write-Output "added Softbody ($($blk.Count) lines)"
}

# 3. render mesh + bodygroups
$text = ($S -join "`r`n")
if ($text -notmatch [regex]::Escape($HairDmx)) {
  $rm = [KvText]::FindLine($S, '_class = "RenderMeshList"'); $rb = [KvText]::Block($S, $rm)
  $close = $rb[1] - 1                                                       # the ']' closing the mesh list
  $t = $S[$close].Substring(0, $S[$close].Length - $S[$close].TrimStart("`t").Length) + "`t"
  $S.InsertRange($close, [string[]]@("$t{", "$t`t_class = `"RenderMeshFile`"", "$t`tname = `"longhair`"", "$t`tfilename = `"$HairDmx`"", "$t},"))
  $text = ($S -join "`r`n")
  # every choice of the "head" bodygroup that shows a head mesh also shows the hair
  $text = [regex]::Replace($text, '(meshes = \s*\[\s*)("(?:head|mina_head_ui)",)', '$1$2' + "`r`n`t`t`t`t`t`t`t`t`t" + '"longhair",')
  Write-Output "added render mesh longhair -> $HairDmx"
}
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
[IO.File]::WriteAllText($Out, $text)
Write-Output "wrote $Out"
