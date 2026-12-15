<#
Builds a recolored Deadlock skin mod from an existing skin mod VPK plus base-game textures.

  1. extracts the base mod (all files) and any base-game textures the recolor needs
  2. decodes each target .vtex_c (BC7) to PNG via a generated DDS + texconv
  3. runs the recolor class (C#) on each PNG
  4. re-encodes to BC7 with texconv and splices the pixels back into the original .vtex_c
  5. packs everything into a single-file VPK

Jobs: array of @{ Path = 'models/.../x.vtex_c'; Mode = 'cloth' } - Path is the in-game path; it is
taken from the base mod if present there, otherwise from the game's pak01.
#>
param(
  [Parameter(Mandatory)][string]$BaseModVpk,
  [Parameter(Mandatory)][string]$RecolorSource,   # .cs file
  [Parameter(Mandatory)][string]$RecolorClass,    # static class with Run(inPng, outPng, mode)
  [Parameter(Mandatory)][object[]]$Jobs,
  [Parameter(Mandatory)][string]$OutVpk,
  [string]$WorkDir = (Join-Path $env:TEMP "deadlock-skin-build"),
  [string]$GameDir = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel"
)
$ErrorActionPreference = 'Stop'
$tools = $PSScriptRoot
$texconv = Join-Path $tools "texconv\texconv.exe"
if (-not (Test-Path $texconv)) { throw "texconv.exe not found at $texconv (download it from github.com/microsoft/DirectXTex releases)" }
Add-Type -Path (Join-Path $tools "Vpk.cs")
Add-Type -Path (Join-Path $tools "VtexTools.cs")
if (-not ([System.Management.Automation.PSTypeName]$RecolorClass).Type) { Add-Type -Path $RecolorSource -ReferencedAssemblies System.Drawing }

Remove-Item $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
$mod = Join-Path $WorkDir "mod"; $base = Join-Path $WorkDir "base"; $tmp = Join-Path $WorkDir "tmp"
New-Item -ItemType Directory -Force $mod, $base, $tmp | Out-Null

[void][Vpk]::Extract($BaseModVpk, '.', $mod)
Get-ChildItem $mod -Filter README* | Remove-Item
$missing = $Jobs | Where-Object { -not (Test-Path (Join-Path $mod $_.Path)) } | ForEach-Object { [regex]::Escape($_.Path) }
if ($missing) {
  [void][Vpk]::Extract((Join-Path $GameDir "pak01_dir.vpk"), ('^(' + ($missing -join '|') + ')$'), $base)
  foreach ($p in $missing) { $p = [regex]::Unescape($p); $d = Join-Path $mod $p; New-Item -ItemType Directory -Force (Split-Path $d) | Out-Null; Copy-Item (Join-Path $base $p) $d }
}

foreach ($j in $Jobs) {
  $vt = Join-Path $mod $j.Path; $name = [IO.Path]::GetFileNameWithoutExtension($vt)
  [VtexTools]::ToDds($vt, "$tmp\$name.dds")
  & $texconv -ft png -f B8G8R8A8_UNORM_SRGB -srgb -m 1 -y -nologo -o $tmp "$tmp\$name.dds" | Out-Null
  Invoke-Expression "[$RecolorClass]::Run('$tmp\$name.png', '$tmp\$name.new.png', '$($j.Mode)')"
  Move-Item -Force "$tmp\$name.new.png" "$tmp\${name}_new.png"
  & $texconv -f BC7_UNORM_SRGB -srgb -m 0 -sepalpha -y -nologo -o $tmp "$tmp\${name}_new.png" | Out-Null
  [VtexTools]::Patch($vt, "$tmp\${name}_new.dds", $vt)
  Write-Output ("recolored {0} ({1})" -f $j.Path, $j.Mode)
}

New-Item -ItemType Directory -Force (Split-Path $OutVpk) | Out-Null
& (Join-Path $tools "vpkpack.ps1") -InDir $mod -OutVpk $OutVpk
