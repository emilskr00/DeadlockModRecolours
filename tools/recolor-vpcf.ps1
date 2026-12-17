<#
Hue-shifts the colors in decompiled particle systems (.vpcf text): every integer color array on a key containing
"Color" (m_ConstantColor, m_ColorMin/Max, m_ColorFade, m_LiteralColor, gradient stop m_Color, ...) whose hue is near
-FromHue and is saturated gets -ToHue, keeping saturation and value. Greys/whites/blacks are left alone.
#>
param(
  [Parameter(Mandatory)][string]$Dir,
  [double]$FromHue = 355, [double]$HueRange = 40, [double]$ToHue = 278,
  [double]$MinSat = 0.20, [double]$ValueScale = 1.0
)
$ErrorActionPreference = 'Stop'
function Convert-Color([int]$r, [int]$g, [int]$b) {
  $R = $r / 255.0; $G = $g / 255.0; $B = $b / 255.0
  $mx = [Math]::Max($R, [Math]::Max($G, $B)); $mn = [Math]::Min($R, [Math]::Min($G, $B)); $d = $mx - $mn
  $s = if ($mx -le 0) { 0 } else { $d / $mx }; $v = $mx
  if ($d -le 1e-6) { return $null }
  if ($mx -eq $R) { $h = 60 * ((($G - $B) / $d) % 6) } elseif ($mx -eq $G) { $h = 60 * (($B - $R) / $d + 2) } else { $h = 60 * (($R - $G) / $d + 4) }
  if ($h -lt 0) { $h += 360 }
  $hd = [Math]::Abs($h - $FromHue) % 360; if ($hd -gt 180) { $hd = 360 - $hd }
  if ($hd -gt $HueRange -or $s -lt $MinSat) { return $null }
  $v = [Math]::Min(1, $v * $ValueScale)
  $c = $v * $s; $x = $c * (1 - [Math]::Abs((($ToHue / 60) % 2) - 1)); $m = $v - $c; $k = [int][Math]::Floor($ToHue / 60) % 6
  switch ($k) { 0 { $o = $c, $x, 0 } 1 { $o = $x, $c, 0 } 2 { $o = 0, $c, $x } 3 { $o = 0, $x, $c } 4 { $o = $x, 0, $c } default { $o = $c, 0, $x } }
  return @([int][Math]::Round(($o[0] + $m) * 255), [int][Math]::Round(($o[1] + $m) * 255), [int][Math]::Round(($o[2] + $m) * 255))
}
$rx = [regex]'(?m)^(\s*m_\w*Colou?r\w*\s*=\s*\[\s*)(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(\s*(,\s*\d+\s*)?\])'
$total = 0; $files = 0
foreach ($f in Get-ChildItem $Dir -Recurse -Filter *.vpcf) {
  $t = [IO.File]::ReadAllText($f.FullName); $n = 0
  $t2 = $rx.Replace($t, { param($m)
      $c = Convert-Color ([int]$m.Groups[2].Value) ([int]$m.Groups[3].Value) ([int]$m.Groups[4].Value)
      if ($c) { $script:n++; "$($m.Groups[1].Value)$($c[0]), $($c[1]), $($c[2])$($m.Groups[5].Value)" } else { $m.Value } })
  if ($n -gt 0) { [IO.File]::WriteAllText($f.FullName, $t2); $files++; $total += $n }
}
Write-Output "recolored $total colors in $files particle files"
