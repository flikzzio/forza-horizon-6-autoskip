# Starts Forza Horizon 6 through Steam and presses Enter on "Start Game" and then "Continue".
# From Steam's Launch Options, %command% passes in the game's own command line.
[CmdletBinding(PositionalBinding = $false)]
param(
  [int]$MaxSeconds = 240,
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$GameCommand
)
# Start the game before anything else, so a problem below can never stop it launching.
$game = $null
if ($GameCommand) {
  $start = @{ FilePath = $GameCommand[0]; PassThru = $true }
  if ($GameCommand.Count -gt 1) { $start.ArgumentList = $GameCommand[1..($GameCommand.Count - 1)] | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } } }
  $game = Start-Process @start
}
$ErrorActionPreference = 'Stop'
$logFile = Join-Path $PSScriptRoot 'last-launch.log'
Set-Content $logFile "$(Get-Date) launcher started"
function Log($m) { Add-Content $logFile "$(Get-Date -Format HH:mm:ss) $m" }
$first = $false
$mutex = New-Object Threading.Mutex($true, 'ForzaAutoStart', [ref]$first)
if (-not $first) { if ($game) { $game.WaitForExit() }; exit }
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
}
"@
[Win]::SetProcessDPIAware() | Out-Null

# Names the screen shown in the lower left of the window: 'start', 'continue' or ''.
# $bmp covers 2%-25% of the window width and 76%-92% of its height.
function Get-ScreenKind($bmp) {
  $px = { param($fx, $fy) $bmp.GetPixel([int](($fx - .02) / .23 * ($bmp.Width - 1)), [int](($fy - .76) / .16 * ($bmp.Height - 1))) }
  $n = 0; $pink = 0; $white = 0
  for ($y = .80; $y -lt .90; $y += .004) { for ($x = .05; $x -lt .24; $x += .004) {
    $c = & $px $x $y; $n++
    if ($c.R -gt 200 -and $c.G -lt 130 -and $c.B -gt 80 -and $c.B -gt $c.G) { $pink++ }
    if ($c.R -gt 225 -and $c.G -gt 225 -and $c.B -gt 225) { $white++ }
  } }
  if (($pink / $n) -gt .06 -and ($white / $n) -gt .12) { return 'start' }
  # Continue highlighted (black, yellow edge) above Options and Exit (white)
  foreach ($x in .04, .055, .07, .085, .19, .21) {
    $k = & $px $x .80; if ($k.R -gt 40 -or $k.G -gt 40 -or $k.B -gt 40) { return '' }
    foreach ($y in .85, .90) { $k = & $px $x $y; if ($k.R -lt 225 -or $k.G -lt 225 -or $k.B -lt 225) { return '' } }
  }
  for ($y = .765; $y -lt .785; $y += .0005) { $k = & $px .06 $y; if ($k.R -gt 180 -and $k.G -gt 170 -and $k.B -lt 140) { return 'continue' } }
  return ''
}

function Get-GameScreen($h) {
  $r = New-Object Win+RECT
  if (-not [Win]::GetWindowRect($h, [ref]$r)) { return '' }
  $w = $r.R - $r.L; $t = $r.B - $r.T
  if ($w -lt 1000) { return '' }
  $bmp = New-Object Drawing.Bitmap ([int]($w * .23)), ([int]($t * .16))
  $g = [Drawing.Graphics]::FromImage($bmp)
  try {
    $g.CopyFromScreen($r.L + [int]($w * .02), $r.T + [int]($t * .76), 0, 0, $bmp.Size)
    return (Get-ScreenKind $bmp)
  } catch { return '' } finally { $g.Dispose(); $bmp.Dispose() }
}

try {
  if ($game) { Log "started by Steam: $($GameCommand -join ' ')" }
  elseif (-not (Get-Process forzahorizon6 -ErrorAction SilentlyContinue)) {
    Start-Process (Get-ItemProperty 'HKCU:\Software\Valve\Steam').SteamExe -ArgumentList '-applaunch 2483190'
    Log 'asked Steam to start the game'
  } else { Log 'game was already running' }
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $seen = $false; $activated = $false; $presses = 0; $hits = 0; $last = ''; $continued = $false
  while ($sw.Elapsed.TotalSeconds -lt $MaxSeconds) {
    Start-Sleep -Milliseconds 500
    $p = Get-Process forzahorizon6 -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) { if ($seen) { Log 'game closed'; break } else { continue } }
    if (-not $seen) { $seen = $true; Log "game process running, started $($p.StartTime)" }
    $h = $p.MainWindowHandle
    if ($h -eq [IntPtr]::Zero) { continue }
    if ([Win]::GetForegroundWindow() -ne $h) {
      # bring the game forward once; after that, leave the user's focus alone
      if (-not $activated) {
        $r = New-Object Win+RECT
        if ([Win]::GetWindowRect($h, [ref]$r) -and ($r.R - $r.L) -ge 1000) {
          $activated = $true
          try { (New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null } catch {}
          [Win]::SetForegroundWindow($h) | Out-Null
        }
      }
      $hits = 0; continue
    }
    $kind = Get-GameScreen $h
    if ($kind -and $kind -eq $last) { $hits++ } else { $hits = [int][bool]$kind }
    $last = $kind
    if (-not $kind -and $continued) { Log 'loading into the game'; break }
    if ($hits -ge 2 -and [Win]::GetForegroundWindow() -eq $h) {
      if ($presses -ge 12) { Log 'gave up after 12 presses'; break }
      [Win]::keybd_event(0x0D, 0x1C, 0, [UIntPtr]::Zero)
      Start-Sleep -Milliseconds 100
      [Win]::keybd_event(0x0D, 0x1C, 2, [UIntPtr]::Zero)
      $presses++; $hits = 0
      if ($kind -eq 'continue') { $continued = $true }
      Log "'$kind' screen found, pressed Enter"
      Start-Sleep -Milliseconds 1500
    }
  }
  Log 'done'
} catch { Log "error: $($_.Exception.Message)" } finally { $mutex.ReleaseMutex() }
# Stay open until the game closes, so Steam keeps showing it as running.
if ($game) { $game.WaitForExit() }