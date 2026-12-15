# Builds "Nebula Archmage" on top of the Wizard Rem mod (GameBanana 706878), both variants.
param([string]$Addons = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons")
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$mat = 'models/heroes_wip/familiar/materials'
$jobs = @(
  @{ Path = "$mat/robe_texture_png_4d64602b.vtex_c"; Mode = 'cloth' }
  @{ Path = "$mat/hat_png_a0bdde07.vtex_c";          Mode = 'cloth' }
  @{ Path = "$mat/book_color_png_c2e4cbc9.vtex_c";   Mode = 'cloth' }
  @{ Path = "$mat/wand_color_png_1767f65f.vtex_c";   Mode = 'wand' }
  @{ Path = 'models/abilities/familiar/materials/wizard_familiar_helper_color_png_b60bd246.vtex_c'; Mode = 'cloth' }
)
$variants = @{
  'mustache'    = '706878_pak06-wizard-rem-mustache-port_dir.vpk'
  'no-mustache' = '706878_pak06-wizard-rem-no-mustache-port_dir.vpk'
}
foreach ($v in $variants.GetEnumerator()) {
  & (Join-Path $here "..\tools\build-skin.ps1") -BaseModVpk (Join-Path $Addons $v.Value) `
    -RecolorSource (Join-Path $here "Nebula.cs") -RecolorClass Nebula -Jobs $jobs `
    -OutVpk (Join-Path $here "release\$($v.Key)\pak04_dir.vpk")
}
