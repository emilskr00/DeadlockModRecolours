<#
Copies the AttachmentList and GameDataList nodes of the game's current hero model into an older (mod) model's
decompiled .vmdl. Game updates add attachments the camera and UI depend on (camera previews, portrait camera,
health bar); a mod model compiled before the update lacks them, which e.g. zooms the camera into the hero.
#>
param(
  [Parameter(Mandatory)][string]$Vmdl,       # decompiled mod model, edited in place
  [Parameter(Mandatory)][string]$GameVmdl,   # decompiled current game model
  [string[]]$Nodes = @('AttachmentList', 'GameDataList')
)
$ErrorActionPreference = 'Stop'
function Get-Indent([string]$l) { $l.Length - $l.TrimStart("`t").Length }
function Get-NodeRange([System.Collections.Generic.List[string]]$L, [string]$class) {
  $at = -1; for ($i = 0; $i -lt $L.Count; $i++) { if ($L[$i].Trim() -eq "_class = `"$class`"") { $at = $i; break } }
  if ($at -lt 0) { return $null }
  $s = $at; while (-not ($L[$s].Trim() -eq '{' -and (Get-Indent $L[$s]) -lt (Get-Indent $L[$at]))) { $s-- }
  $e = $s + 1; while (-not (($L[$e].Trim() -eq '},' -or $L[$e].Trim() -eq '}') -and (Get-Indent $L[$e]) -eq (Get-Indent $L[$s]))) { $e++ }
  , @($s, $e)
}
$M = [Collections.Generic.List[string]](Get-Content $Vmdl)
$G = [Collections.Generic.List[string]](Get-Content $GameVmdl)
foreach ($n in $Nodes) {
  $gr = Get-NodeRange $G $n; if (-not $gr) { Write-Warning "$n not in game model"; continue }
  $blk = $G.GetRange($gr[0], $gr[1] - $gr[0] + 1)
  $mr = Get-NodeRange $M $n
  if ($mr) {
    $delta = (Get-Indent $M[$mr[0]]) - (Get-Indent $blk[0])
    $M.RemoveRange($mr[0], $mr[1] - $mr[0] + 1); $at = $mr[0]
  } else {
    $r = Get-NodeRange $M 'RenderMeshList'; $delta = (Get-Indent $M[$r[0]]) - (Get-Indent $blk[0]); $at = $r[1] + 1
  }
  $blk = $blk | ForEach-Object { if ($delta -ge 0) { ("`t" * $delta) + $_ } else { $_.Substring([Math]::Min(-$delta, (Get-Indent $_))) } }
  $M.InsertRange($at, [string[]]$blk)
  Write-Output "synced $n from game ($($blk.Count) lines)"
}
[IO.File]::WriteAllText($Vmdl, ($M -join "`r`n"))
