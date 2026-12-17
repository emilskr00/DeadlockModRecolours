# Builds "Violet Mina": the Long Hair Mina mod (GameBanana 657299, original Mina with longer hair) with a violet color scheme.
# Run compile-model.ps1 (the mod's own model predates a game update and zooms the camera in) and compile-fx.ps1 (violet abilities)
# first; both need CS2 Workshop Tools.
param([string]$Addons = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons")
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$m = (Get-Content (Join-Path $Addons ".dmm.json") -Raw | ConvertFrom-Json).mods.'657299'
$base = @($m.currentVpks) + @($m.disabledVpks) | Where-Object { $_ -and $_ -match 'longhairmina' } | Select-Object -First 1
if (-not $base) { throw "Long Hair Mina (mod 657299) not found in the mod manager" }
$compiled = Join-Path $here "compiled"
if (-not (Test-Path $compiled)) { throw "run compile-model.ps1 first" }
$fx = Join-Path $here "compiled-fx"   # ability effects, from compile-fx.ps1
if (-not (Test-Path $fx)) { Write-Warning "no compiled-fx: abilities keep their red colors (run compile-fx.ps1)" }

$mat = 'models/heroes_wip/vampirebat/materials'
$jobs = @(   # all but the long hair come from the base game
  @{ Path = "$mat/mina_upper_color_tga_1cf2c09c.vtex_c";         Mode = 'full' }   # jacket, gloves, bat emblem
  @{ Path = "$mat/mina_umbrella_color_tga_198fc582.vtex_c";      Mode = 'full' }
  @{ Path = "$mat/mina_bag_color_tga_4c770cbe.vtex_c";           Mode = 'red' }
  @{ Path = "$mat/mina_charm_color_png_984ee5d6.vtex_c";         Mode = 'red' }
  @{ Path = "$mat/mina_gun_vial_color_png_66d5a18e.vtex_c";      Mode = 'red' }
  @{ Path = "$mat/vampire_bat_eye_color_psd_e6346769.vtex_c";    Mode = 'red' }
  @{ Path = "$mat/mina_head_material__color_png_77d536c8.vtex_c"; Mode = 'face' }
  @{ Path = "$mat/mina_head_ui_color_psd_39ae3313.vtex_c";       Mode = 'face' }
  @{ Path = "$mat/mina_hair_color_tga_776ce20d.vtex_c";          Mode = 'hair' }   # fringe
  @{ Path = 'models/heroes_wip/vampirebat/longhair/mina_hair_color_tga_776ce20d_png_8f51398e.vtex_c'; Mode = 'hair' }
)
& (Join-Path $here "..\tools\build-skin.ps1") -BaseModVpk (Join-Path $Addons $base) `
  -RecolorSource (Join-Path $here "Violet.cs") -RecolorClass Violet -Jobs $jobs -ExtraDir $compiled, $fx `
  -OutVpk (Join-Path $here "release\pak06_dir.vpk")
