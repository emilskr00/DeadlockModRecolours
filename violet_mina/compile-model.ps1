<#
Rebuilds the Long Hair Mina model (GameBanana 657299: the original Mina with longer hair) for the current game,
with CS2 Workshop Tools' resourcecompiler:
  1. pulls vampirebat.vmdl_c from the long-hair mod and from the game, decompiles both (Source2Viewer-CLI)
  2. tools/sync-from-game.ps1: takes the game's current attachments and hero game data
     (the mod predates an update that added camera/portrait/health-bar attachments; without them the camera zooms in)
  3. compiles against the game's own AG2 skeleton and materials -> compiled/, which build.ps1 packs in
#>
param(
  [string]$Addons = "C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons",
  [string]$CS2 = "C:\Program Files (x86)\Steam\steamapps\common\Counter-Strike Global Offensive",
  [string]$Addon = "deadlock_rem"
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot; $tools = Join-Path $here "..\tools"
$vrf = Join-Path $tools "vrf\Source2Viewer-CLI.exe"; $rc = Join-Path $CS2 "game\bin\win64\resourcecompiler.exe"
if (-not (Test-Path $rc)) { throw "resourcecompiler.exe not found - install CS2 Workshop Tools" }
Add-Type -Path (Join-Path $tools "Vpk.cs")
# Source2Viewer-CLI logs to stderr; keep that from tripping ErrorActionPreference=Stop
function Invoke-Vrf { $ErrorActionPreference = 'Continue'; & $vrf @args 2>&1 | Out-Null; if ($LASTEXITCODE) { throw "Source2Viewer-CLI failed: $args" } }

$m = (Get-Content (Join-Path $Addons ".dmm.json") -Raw | ConvertFrom-Json).mods.'657299'
$longVpk = @($m.currentVpks) + @($m.disabledVpks) | Where-Object { $_ -and $_ -match 'longhairmina' } | Select-Object -First 1
if (-not $longVpk) { throw "Long Hair Mina (mod 657299) not found in the mod manager" }
$longVpk = Join-Path $Addons $longVpk
$gamePak = Join-Path (Split-Path $Addons) "pak01_dir.vpk"

$work = Join-Path $env:TEMP "deadlock-violet-mina"; Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
$vb = 'models/heroes_wip/vampirebat'
[void][Vpk]::Extract($longVpk, '.', "$work\long")
[void][Vpk]::Extract($gamePak, '^models/heroes_wip/vampirebat/(vampirebat\.(vmdl_c|vnmskel_c)|materials/mina_[a-z_]+\.vmat_c)$', "$work\game")
Invoke-Vrf -i "$work\long\$vb\vampirebat.vmdl_c" -o "$work\dec_long" -d
Invoke-Vrf -i "$work\game\$vb\vampirebat.vmdl_c" -o "$work\dec_game" -d
& (Join-Path $tools "sync-from-game.ps1") -Vmdl "$work\dec_long\vampirebat.vmdl" -GameVmdl "$work\dec_game\vampirebat.vmdl"

$content = Join-Path $CS2 "content\csgo_addons\$Addon\$vb"; $game = Join-Path $CS2 "game\csgo_addons\$Addon"
New-Item -ItemType Directory -Force $content | Out-Null
Get-ChildItem $content -Filter *.dmx | Remove-Item
Copy-Item "$work\dec_long\*.dmx" $content -Force
Copy-Item "$work\dec_long\vampirebat.vmdl" "$content\vampirebat.vmdl" -Force
# dependencies for the compiler: game materials + skeleton, the mod's long-hair material (+ Deadlock's pbr shaders, see white_rem/compile-eyes.ps1)
Copy-Item "$work\game\models", "$work\long\models" $game -Recurse -Force
Remove-Item "$game\$vb\vampirebat.vmdl_c" -ErrorAction SilentlyContinue
if (-not (Test-Path "$game\shaders")) { throw "Deadlock shaders missing in $game\shaders - run white_rem\compile-eyes.ps1 once first" }

Push-Location (Split-Path $rc)
try { & $rc -game (Join-Path $CS2 "game\csgo") -i "$content\vampirebat.vmdl" | Select-String -Pattern 'ERROR|compiled,' | ForEach-Object { $_.Line } }
finally { Pop-Location }
if (-not (Test-Path "$game\$vb\vampirebat.vmdl_c")) { throw "model compile failed" }

$out = Join-Path $here "compiled"; Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$out\$vb" | Out-Null
Copy-Item "$game\$vb\vampirebat.vmdl_c" "$out\$vb\"
Write-Output "model ready in $out"
