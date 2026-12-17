# Builds "Rem the White" on top of the Wizard Rem mod (GameBanana 706878), both variants.
param([string]$Addons = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons")
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$mat = 'models/heroes_wip/familiar/materials'
$jobs = @(
  @{ Path = "$mat/robe_texture_png_4d64602b.vtex_c"; Mode = 'cloth' }
  @{ Path = "$mat/hat_png_a0bdde07.vtex_c";          Mode = 'hat' }
  @{ Path = "$mat/book_color_png_c2e4cbc9.vtex_c";   Mode = 'cloth' }   # also the pillow ability (uses the book material)
  @{ Path = "$mat/wand_color_png_1767f65f.vtex_c";   Mode = 'wand' }
  @{ Path = 'models/abilities/familiar/materials/wizard_familiar_helper_color_png_b60bd246.vtex_c'; Mode = 'cloth' }
  @{ Path = "$mat/familiar_body_color_png_58cc2b30.vtex_c"; Mode = 'fur' }   # base game
  @{ Path = "$mat/familiar_head_color_png_c35239ee.vtex_c"; Mode = 'fur' }   # base game
  @{ Path = "$mat/rebuild/familiar_body_color_png_795e520b.vtex_c"; Mode = 'fur' }  # base game, newer body set
  @{ Path = "$mat/rebuild/familiar_head_color_png_885e204.vtex_c";  Mode = 'fur' }  # base game, newer head set
)
# Eye glow color lives in the eye material, not a texture: run compile-eyes.ps1 first (needs CS2 Workshop Tools).
$variants = @{
  'mustache'    = '706878_pak06-wizard-rem-mustache-port_dir.vpk'
  'no-mustache' = '706878_pak06-wizard-rem-no-mustache-port_dir.vpk'
}
foreach ($v in $variants.GetEnumerator()) {
  & (Join-Path $here "..\tools\build-skin.ps1") -BaseModVpk (Join-Path $Addons $v.Value) `
    -RecolorSource (Join-Path $here "White.cs") -RecolorClass White -Jobs $jobs -ExtraDir (Join-Path $here "compiled") `
    -OutVpk (Join-Path $here "release\$($v.Key)\pak04_dir.vpk")
}
