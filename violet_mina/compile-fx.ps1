<#
Recolors Mina's ability effects from red to violet, with CS2 Workshop Tools' resourcecompiler:
  1. particles (particles/abilities|weapon_fx/vampirebat, status_fx_vampirebat_*): decompiled with Source2Viewer-CLI,
     red colors hue-shifted by tools/recolor-vpcf.ps1, recompiled (only files that changed are shipped)
  2. bat materials (summoned bats, bat swarm): red tints hue-shifted in the decompiled .vmat, the small solid-color
     textures they reference re-decoded from the game and recolored, then recompiled
Output: compiled-fx/, which build.ps1 packs in.
#>
param(
  [string]$Game = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel",
  [string]$CS2 = "C:\Program Files (x86)\Steam\steamapps\common\Counter-Strike Global Offensive",
  [string]$Addon = "deadlock_rem",
  [double]$ToHue = 278
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot; $tools = Join-Path $here "..\tools"
$vrf = Join-Path $tools "vrf\Source2Viewer-CLI.exe"; $rc = Join-Path $CS2 "game\bin\win64\resourcecompiler.exe"; $texconv = Join-Path $tools "texconv\texconv.exe"
if (-not (Test-Path $rc)) { throw "resourcecompiler.exe not found - install CS2 Workshop Tools" }
Add-Type -Path (Join-Path $tools "Vpk.cs")
# Source2Viewer-CLI logs to stderr; keep that from tripping ErrorActionPreference=Stop
function Invoke-Vrf { $ErrorActionPreference = 'Continue'; & $vrf @args 2>&1 | Out-Null; if ($LASTEXITCODE) { throw "Source2Viewer-CLI failed: $args" } }; Add-Type -Path (Join-Path $tools "VtexTools.cs")
if (-not ([System.Management.Automation.PSTypeName]'Violet').Type) { Add-Type -Path (Join-Path $here "Violet.cs") -ReferencedAssemblies System.Drawing }
$pak = Join-Path $Game "pak01_dir.vpk"
$content = Join-Path $CS2 "content\csgo_addons\$Addon"; $gameAddon = Join-Path $CS2 "game\csgo_addons\$Addon"
if (-not (Test-Path "$gameAddon\shaders")) { throw "Deadlock shaders missing in $gameAddon\shaders - run white_rem\compile-eyes.ps1 once first" }
$work = Join-Path $env:TEMP "deadlock-violet-fx"; Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
$sources = @()   # content files to compile

# 1. particles
[void][Vpk]::Extract($pak, '^particles/(abilities/vampirebat/|weapon_fx/vampirebat/|status_fx/status_fx_vampirebat).*\.vpcf_c$', "$work\pc")
Invoke-Vrf -i "$work\pc" -o "$work\psrc" -d --recursive
Copy-Item "$work\psrc" "$work\pedit" -Recurse
& (Join-Path $tools "recolor-vpcf.ps1") -Dir "$work\pedit" -ToHue $ToHue
foreach ($f in Get-ChildItem "$work\pedit" -Recurse -Filter *.vpcf) {
  $rel = $f.FullName.Substring("$work\pedit\".Length)
  if ([IO.File]::ReadAllText($f.FullName) -eq [IO.File]::ReadAllText("$work\psrc\$rel")) { continue }
  $dst = Join-Path $content $rel; New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
  Copy-Item $f.FullName $dst -Force; $sources += $dst
}
$nParticles = $sources.Count

# 2. bat materials
$mats = 'models/abilities/materials/vampirebat_bat', 'models/abilities/materials/vampirebat_batsmall',
        'models/particle/materials/vampirebat_bat', 'models/particle/materials/vampirebat_bat_ui'
[void][Vpk]::Extract($pak, '^(' + (($mats | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')\.vmat_c$', "$work\mc")
Invoke-Vrf -i "$work\mc" -o "$work\msrc" -d --recursive
$floatRx = [regex]'"(g_v\w*(Tint|Color)\w*|TextureColor\w*)"(\s+)"\[\s*([\d\.]+)\s+([\d\.]+)\s+([\d\.]+)\s+([\d\.]+)\s*\]"'
foreach ($m in $mats) {
  $src = Join-Path "$work\msrc" ($m + ".vmat"); if (-not (Test-Path $src)) { Write-Warning "no decompiled $m"; continue }
  $t = [IO.File]::ReadAllText($src)
  $t = $floatRx.Replace($t, { param($x)
      $r = [double]$x.Groups[4].Value; $g = [double]$x.Groups[5].Value; $b = [double]$x.Groups[6].Value
      $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
      if ($mx -le 0 -or ($mx - $mn) / $mx -lt 0.25 -or $r -lt $mx) { return $x.Value }     # only saturated reds
      $tmp = [IO.Path]::GetTempFileName()
      $c = [System.Drawing.Color]::FromArgb(255, [int]($r * 255), [int]($g * 255), [int]($b * 255))
      $bmp = New-Object System.Drawing.Bitmap 1, 1; $bmp.SetPixel(0, 0, $c); $bmp.Save("$tmp.png"); $bmp.Dispose()
      [Violet]::Run("$tmp.png", "$tmp.out.png", 'red'); $o = New-Object System.Drawing.Bitmap "$tmp.out.png"; $p = $o.GetPixel(0, 0); $o.Dispose()
      Remove-Item "$tmp*" -Force
      '"{0}"{1}"[{2:0.######} {3:0.######} {4:0.######} {5}]"' -f $x.Groups[1].Value, $x.Groups[3].Value, ($p.R / 255), ($p.G / 255), ($p.B / 255), $x.Groups[7].Value })
  $dst = Join-Path $content ($m + ".vmat"); New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
  [IO.File]::WriteAllText($dst, $t); $sources += $dst
  # textures it references: use the decompiler's PNG if it wrote one, else decode the game's .vtex_c; recolor color maps
  foreach ($png in [regex]::Matches($t, '"([^"]+\.png)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique) {
    $out = Join-Path $content $png; New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
    $have = Join-Path "$work\msrc" $png
    if (-not (Test-Path $have)) {
      $vt = ($png -replace '_[A-Za-z]+\d?\.png$', '.vtex_c')
      [void][Vpk]::Extract($pak, '^' + [regex]::Escape($vt) + '$', "$work\tex")
      $vtf = Join-Path "$work\tex" $vt
      if (-not (Test-Path $vtf) -or [VtexTools]::Read($vtf).Format -ne 20) { Write-Warning "cannot provide $png"; continue }
      $dds = "$work\tmp.dds"; [VtexTools]::ToDds($vtf, $dds)
      & $texconv -nologo -y -ft png -f B8G8R8A8_UNORM_SRGB -srgb -m 1 -o "$work" $dds | Out-Null
      $have = "$work\tmp.png"
    }
    if ($png -match '_Color\d?\.png$') { [Violet]::Run($have, $out, 'red') } else { Copy-Item $have $out -Force }
  }
}

# compile
$list = "$work\list.txt"; $sources | Set-Content $list
$start = Get-Date
Push-Location (Split-Path $rc)
try { & $rc -f -game (Join-Path $CS2 "game\csgo") -filelist $list | Select-String -Pattern 'ERROR|compiled,' | ForEach-Object { $_.Line } }
finally { Pop-Location }
foreach ($s in $sources) { $rel = $s.Substring($content.Length + 1) + "_c"; if (-not (Test-Path (Join-Path $gameAddon $rel))) { throw "missing compiled $rel" } }
# ship everything this compile wrote: the particles, materials and the textures generated for the materials
$out = Join-Path $here "compiled-fx"; Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue
$written = Get-ChildItem $gameAddon -Recurse -File | Where-Object { $_.LastWriteTime -ge $start.AddSeconds(-1) -and $_.FullName -notmatch '\\shaders\\' }
foreach ($f in $written) { $d = Join-Path $out $f.FullName.Substring($gameAddon.Length + 1); New-Item -ItemType Directory -Force (Split-Path $d) | Out-Null; Copy-Item $f.FullName $d }
Write-Output "compiled $nParticles particle systems and $($sources.Count - $nParticles) materials ($($written.Count) files) into $out"
