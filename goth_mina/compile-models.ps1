<#
Rebuilds the Schoolgirl Mina model for the current game, with CS2 Workshop Tools' resourcecompiler:
  1. pulls vampirebat.vmdl_c from the Schoolgirl Mina mod (647462), the Long Hair Mina mod (657299) and the game
  2. decompiles all three with Source2Viewer-CLI (vmdl + dmx meshes)
  3. sync-from-game.ps1: replaces the mod model's attachments and game data with the game's current ones
     (the mod predates a game update; without this the camera zooms into the hero)
  4. compiles it as is -> compiled-short/, and with merge-longhair.ps1's long hair -> compiled-longhair/
     (compiled against the game's own AG2 skeleton, with the mods' compiled materials as dependencies)
build.ps1 packs these in.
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

$mods = (Get-Content (Join-Path $Addons ".dmm.json") -Raw | ConvertFrom-Json).mods
function Find-ModVpk($id, $pattern) {
  $m = $mods.$id; if (-not $m) { throw "mod $id not found in the mod manager" }
  $f = @($m.currentVpks) + @($m.disabledVpks) | Where-Object { $_ -and $_ -match $pattern } | Select-Object -First 1
  if (-not $f) { throw "no VPK matching '$pattern' for mod $id" }; Join-Path $Addons $f
}
$schoolVpk = Find-ModVpk '647462' '.'
$longVpk = Find-ModVpk '657299' 'longhairmina'


$work = Join-Path $env:TEMP "deadlock-mina-longhair"; Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
$vb = 'models/heroes_wip/vampirebat'
$gamePak = Join-Path (Split-Path $Addons) "pak01_dir.vpk"
[void][Vpk]::Extract($schoolVpk, '.', "$work\school")
[void][Vpk]::Extract($longVpk, '.', "$work\long")
[void][Vpk]::Extract($gamePak, '^models/heroes_wip/vampirebat/vampirebat\.(vmdl_c|vnmskel_c)$', "$work\game")
Invoke-Vrf -i "$work\school\$vb\vampirebat.vmdl_c" -o "$work\dec_school" -d
Invoke-Vrf -i "$work\long\$vb\vampirebat.vmdl_c" -o "$work\dec_long" -d
Invoke-Vrf -i "$work\game\$vb\vampirebat.vmdl_c" -o "$work\dec_game" -d
$hair = Get-ChildItem "$work\dec_long" -Filter "vampirebat_hair*.dmx" | Select-Object -First 1
if (-not $hair) { throw "no separate hair mesh in the long-hair model" }

# the schoolgirl model predates a game update: take attachments (camera, portrait, health bar) and game data from the game's model
& (Join-Path $tools "sync-from-game.ps1") -Vmdl "$work\dec_school\vampirebat.vmdl" -GameVmdl "$work\dec_game\vampirebat.vmdl"

$content = Join-Path $CS2 "content\csgo_addons\$Addon\$vb"; $game = Join-Path $CS2 "game\csgo_addons\$Addon"
New-Item -ItemType Directory -Force $content | Out-Null
Copy-Item "$work\dec_school\*.dmx", $hair.FullName $content -Force

# dependencies the compiler must resolve: the mods' compiled materials (+ Deadlock's pbr shaders, see white_rem/compile-eyes.ps1)
Copy-Item "$work\school\models", "$work\long\models" $game -Recurse -Force
# the schoolgirl mod ships an outdated AG2 skeleton (bone order changed in a game update): compile against the game's own
Copy-Item "$work\game\$vb\vampirebat.vnmskel_c" "$game\$vb\" -Force
if (-not (Test-Path "$game\shaders")) { throw "Deadlock shaders missing in $game\shaders - run white_rem\compile-eyes.ps1 once first" }

function Invoke-ModelCompile([string]$vmdlText, [string]$outDir) {
  [IO.File]::WriteAllText("$content\vampirebat.vmdl", $vmdlText)
  Remove-Item "$game\$vb\vampirebat.vmdl_c" -ErrorAction SilentlyContinue
  Push-Location (Split-Path $rc)
  try { & $rc -game (Join-Path $CS2 "game\csgo") -i "$content\vampirebat.vmdl" | Select-String -Pattern 'ERROR|compiled,' | ForEach-Object { $_.Line } }
  finally { Pop-Location }
  if (-not (Test-Path "$game\$vb\vampirebat.vmdl_c")) { throw "model compile failed" }
  Remove-Item $outDir -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force "$outDir\$vb" | Out-Null
  Copy-Item "$game\$vb\vampirebat.vmdl_c" "$outDir\$vb\"
}

# 1. original hair, synced with the game
Invoke-ModelCompile ([IO.File]::ReadAllText("$work\dec_school\vampirebat.vmdl")) (Join-Path $here "compiled-short")
# 2. long hair
$merged = "$work\merged.vmdl"
& (Join-Path $here "merge-longhair.ps1") -SchoolVmdl "$work\dec_school\vampirebat.vmdl" -LongVmdl "$work\dec_long\vampirebat.vmdl" `
  -HairDmx "$vb/$($hair.Name)" -Out $merged
Invoke-ModelCompile ([IO.File]::ReadAllText($merged)) (Join-Path $here "compiled-longhair")
Copy-Item "$work\long\$vb\longhair" (Join-Path $here "compiled-longhair\$vb") -Recurse
Write-Output "models ready in compiled-short and compiled-longhair"
