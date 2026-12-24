# Draws stand-ins for the two menus on many screen shapes and checks that they are recognised, and that other screens aren't.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\ForzaAutoStart.ps1') -LoadOnly
Initialize-Native
$script:failed = 0; $script:count = 0
function Fill($g, $color, $m, $x, $y, $w, $h) {
  $b = New-Object Drawing.SolidBrush $color
  $g.FillRectangle($b, [single]($m.X + $x * $m.SX), [single]($m.Y + $y * $m.SY), [single]($w * $m.SX), [single]($h * $m.SY)); $b.Dispose()
}
function C($r, $g, $b) { [Drawing.Color]::FromArgb($r, $g, $b) }
function New-Screen([int]$w, [int]$h, [string]$kind, [string]$place, [int]$white = 255, [int]$back = 60, [int]$extra = 0, [int]$selected = 0) {
  $bmp = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear((C $back ([int]($back * .8)) ([int]($back * .7))))
  $s = $h / 540; $m = @{ X = 0; Y = 0; SX = $s; SY = $s }
  switch ($place) {
    'middle'  { $m.X = ($w - 960 * $s) / 2 }
    'width'   { $s = $w / 960; $m = @{ X = 0; Y = $h - 540 * $s; SX = $s; SY = $s } }
    'letter'  { $s = $w / 960; $m = @{ X = 0; Y = ($h - 540 * $s) / 2; SX = $s; SY = $s } }
    'stretch' { $m = @{ X = 0; Y = 0; SX = $w / 960; SY = $h / 540 } }
  }
  $wh = C $white $white $white
  if ($kind -eq 'start') {
    foreach ($i in 0..4) { Fill $g $wh $m (72 + $i * 29) 412 18 26 }
    Fill $g (C $white ([int]($white * .25)) ([int]($white * .6))) $m 66 445 150 32
    foreach ($i in 0..7) { Fill $g $wh $m (72 + $i * 18) 449 10 24 }
  }
  if ($kind -eq 'continue') {
    $n = 3 + $extra; $y0 = 419 - 27 * $extra
    foreach ($i in 0..($n - 1)) {
      $y = $y0 + 27 * $i
      if ($i -eq $selected) { Fill $g (C $white $white ([int]($white * .3))) $m 23 ($y - 1) 202 28; Fill $g (C 0 0 0) $m 25 ($y + 1) 198 24; Fill $g $wh $m 100 ($y + 8) 48 10 }
      else { Fill $g $wh $m 25 ($y + 2) 198 24; Fill $g (C 0 0 0) $m 100 ($y + 8) 48 10 }
    }
  }
  $g.Dispose(); $bmp
}
function Check($name, $bmp, $want) {
  $r = [Menu]::Part($bmp.Width, $bmp.Height); $part = $bmp.Clone($r, $bmp.PixelFormat)
  $got = [Menu]::Find($part, $bmp.Width, $bmp.Height); $part.Dispose(); $bmp.Dispose(); $script:count++
  if ($got -ne $want) { $script:failed++; Write-Host "FAIL $name : expected '$want', got '$got'" -ForegroundColor Red }
}
$sizes = @(@(1280, 720), @(1366, 768), @(1600, 900), @(1920, 1080), @(2560, 1440), @(3840, 2160),
  @(1280, 800), @(1920, 1200), @(2560, 1600), @(1280, 1024), @(1024, 768), @(1600, 1200),
  @(2560, 1080), @(3440, 1440), @(3840, 1600), @(5120, 1440), @(1903, 1033))
foreach ($s in $sizes) {
  $shape = $s[0] / $s[1]
  $places = @('left', 'stretch'); if ($shape -gt 1.8) { $places += 'middle' }; if ($shape -lt 1.75) { $places += 'width', 'letter' }
  foreach ($p in $places) { foreach ($k in 'start', 'continue') { Check "$($s -join 'x') $p $k" (New-Screen $s[0] $s[1] $k $p) $k } }
  Check "$($s -join 'x') empty" (New-Screen $s[0] $s[1] 'none' 'left') ''
}
foreach ($k in 'start', 'continue') {
  Check "dimmed $k" (New-Screen 1920 1080 $k 'left' 200) $k
  Check "bright scene $k" (New-Screen 1920 1080 $k 'left' 255 170) $k
  Check "black scene $k" (New-Screen 1920 1080 $k 'left' 255 0) $k
}
Check 'extra menu entry' (New-Screen 1920 1080 'continue' 'left' 255 60 1 0) 'continue'
Check 'Options selected' (New-Screen 1920 1080 'continue' 'left' 255 60 0 1) ''
Check 'Exit selected' (New-Screen 1920 1080 'continue' 'left' 255 60 0 2) ''
Check 'second of four selected' (New-Screen 1920 1080 'continue' 'left' 255 60 1 1) ''
foreach ($v in 0, 255) { $b = New-Object Drawing.Bitmap 1920, 1080; $g = [Drawing.Graphics]::FromImage($b); $g.Clear((C $v $v $v)); $g.Dispose(); Check "plain $v" $b '' }
Write-Host "$($count - $failed) of $count checks passed"
if ($failed) { exit 1 }
