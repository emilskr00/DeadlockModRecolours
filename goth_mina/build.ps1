# Builds "Goth Mina" on top of the Schoolgirl Mina mod (Deadlock Mod Manager id 647462), two palettes.
param(
  [string]$Addons = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons",
  [string]$BaseModVpk   # optional: path to the schoolgirl mod VPK; found through the mod manager's .dmm.json if omitted
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
if (-not $BaseModVpk) {
  $m = (Get-Content (Join-Path $Addons ".dmm.json") -Raw | ConvertFrom-Json).mods.'647462'
  $name = @($m.currentVpks) + @($m.disabledVpks) | Where-Object { $_ } | Select-Object -First 1
  if (-not $name) { throw "Schoolgirl Mina (mod 647462) not found in the mod manager; pass -BaseModVpk" }
  $BaseModVpk = Join-Path $Addons $name
}
$mat = 'models/heroes_wip/vampirebat/materials'
$common = @(
  @{ Path = "$mat/mina_schoolgirl_color_png_e3c76144.vtex_c";   Mode = 'uniform' }
  @{ Path = "$mat/mina_head_material__color_png_773431d1.vtex_c"; Mode = 'face' }
  @{ Path = "$mat/mina_head_ui_color_png_9615a3cb.vtex_c";      Mode = 'face' }    # portrait / UI head
  @{ Path = "$mat/mina_hair_color_png_bde4fc33.vtex_c";         Mode = 'hair' }
  @{ Path = "$mat/mina_upper_color_png_1cfc9956.vtex_c";        Mode = 'upper' }
  @{ Path = "$mat/mina_umbrella_color_png_49e73a75.vtex_c";     Mode = 'umbrella' }
  @{ Path = "$mat/mina_umbrella_color_png_77272406.vtex_c";     Mode = 'umbrella' }
)
$violetOnly = @(
  @{ Path = "$mat/vampire_bat_eye_color_png_a9a68f0e.vtex_c";   Mode = 'hueshift' }
  @{ Path = "$mat/mina_gun_vial_color_png_58082d37.vtex_c";     Mode = 'hueshift' }
)
# The schoolgirl mod ships vampirebat.vnmskel_c, an AG2 skeleton from before a game update reordered Mina's bones.
# Shipping it overrides the game's and tears the mesh apart in-game, so it is excluded.
# The mod's own model predates a game update too (missing camera attachments): compile-models.ps1 (CS2 Workshop Tools)
# rebuilds it into compiled-short/ and compiled-longhair/. Without compiled-short/ the mod's original model is kept.
$longJob = @{ Path = 'models/heroes_wip/vampirebat/longhair/mina_hair_color_tga_776ce20d_png_8f51398e.vtex_c'; Mode = 'hair' }
foreach ($pal in 'crimson', 'violet') {
  foreach ($len in 'short', 'long') {
    $extra = Join-Path $here "compiled-$(if ($len -eq 'long') { 'longhair' } else { 'short' })"
    if (-not (Test-Path $extra)) {
      if ($len -eq 'long') { Write-Warning "skipping $pal-long: run compile-models.ps1 first"; continue }
      Write-Warning "$pal-short uses the mod's original model: run compile-models.ps1 to fix the camera"; $extra = $null
    }
    $jobs = @($common); if ($pal -eq 'violet') { $jobs += $violetOnly }; if ($len -eq 'long') { $jobs += $longJob }
    $jobs = $jobs | ForEach-Object { @{ Path = $_.Path; Mode = "$($_.Mode):$pal" } }
    & (Join-Path $here "..\tools\build-skin.ps1") -BaseModVpk $BaseModVpk `
      -RecolorSource (Join-Path $here "Goth.cs") -RecolorClass Goth -Jobs $jobs -ExtraDir $extra `
      -Exclude 'vampirebat\.vnmskel_c$' `
      -OutVpk (Join-Path $here "release\$pal-$len\pak05_dir.vpk")
  }
}
