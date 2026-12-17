<#
Rem's eye glow is not a texture: it's g_vSelfIllumTint1 inside familiar_eyes.vmat_c (the material
ignores albedo for its glow). This rebuilds that material with a new tint:

  1. pulls familiar_eyes.vmat_c from the game and decompiles it with Source 2 Viewer CLI
  2. swaps the self-illum tint
  3. compiles it with CS2 Workshop Tools' resourcecompiler, using Deadlock's own pbr shader files
     copied into a CS2 addon (CS2 doesn't ship Deadlock's pbr.vfx)
  4. copies the compiled .vmat_c and its generated textures to ./compiled, which build.ps1 packs in
#>
param(
  [string]$Tint = "0.5 0.02 0.07",   # deep crimson (linear RGB); the material scales it by 2.6
  [string]$Cs2 = "C:\Program Files (x86)\Steam\steamapps\common\Counter-Strike Global Offensive",
  [string]$Deadlock = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel"
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot; $tools = Join-Path $here "..\tools"
$vrf = Join-Path $tools "vrf\Source2Viewer-CLI.exe"
$rc = Join-Path $Cs2 "game\bin\win64\resourcecompiler.exe"
foreach ($p in $vrf, $rc) { if (-not (Test-Path $p)) { throw "Missing $p" } }
Add-Type -Path (Join-Path $tools "Vpk.cs")

$work = Join-Path $env:TEMP "deadlock-eyes"; Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
$mat = 'models/heroes_wip/familiar/materials'
[void][Vpk]::Extract("$Deadlock\pak01_dir.vpk", "^$mat/familiar_eyes\.vmat_c$", "$work\in")
& $vrf -i "$work\in\$($mat -replace '/','\')\familiar_eyes.vmat_c" -o "$work\out" -d | Out-Null

$content = "$Cs2\content\csgo_addons\deadlock_rem"; $game = "$Cs2\game\csgo_addons\deadlock_rem"
Remove-Item $content, "$game\models", "$game\materials" -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item "$work\out" $content -Recurse
$vmatPath = Get-ChildItem $content -Recurse -Filter familiar_eyes.vmat | Select-Object -First 1
$target = Join-Path $content ($mat -replace '/','\')
New-Item -ItemType Directory -Force $target | Out-Null
$v = Get-Content $vmatPath.FullName -Raw
$v2 = [regex]::Replace($v, '("g_vSelfIllumTint1"\s+)"\[[^\]]*\]"', ('$1"[' + $Tint + ' 1.0]"'))
if ($v2 -eq $v) { throw "g_vSelfIllumTint1 not found in decompiled material" }
Remove-Item $vmatPath.FullName; [IO.File]::WriteAllText("$target\familiar_eyes.vmat", $v2)

if (-not (Test-Path "$game\shaders\vfx\pbr_pc_50_features.vcs")) {
  [void][Vpk]::Extract("$Deadlock\shaders_pc_dir.vpk", '^shaders/vfx/pbr_', $game)
  [void][Vpk]::Extract("$Deadlock\shaders_vulkan_dir.vpk", '^shaders/vfx/pbr_', $game)
}
Push-Location (Split-Path $rc)
try { & $rc -i "$target\familiar_eyes.vmat" | Select-String 'compiled|ERROR' } finally { Pop-Location }

$out = Join-Path $here "compiled"; Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue
foreach ($d in "models", "materials") { if (Test-Path "$game\$d") { Copy-Item "$game\$d" "$out\$d" -Recurse -Force } }
Get-ChildItem $out -Recurse -File | ForEach-Object { $_.FullName.Substring($out.Length + 1) }
