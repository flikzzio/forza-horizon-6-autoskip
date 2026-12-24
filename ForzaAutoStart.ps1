# Starts Forza Horizon 6 and presses Enter on "Start Game" and then "Continue".
# From Steam's Launch Options, %command% passes in the game's own command line.
# https://github.com/flikzzio/forza-horizon-6-autoskip
[CmdletBinding(PositionalBinding = $false)]
param(
  # Give up looking for the menus after this many seconds.
  [int]$MaxSeconds = 240,
  # If no menu has been recognised this many seconds after the game window opened,
  # press Enter anyway: every 5 seconds, 4 times at most. 0 turns this off.
  [int]$PressAnywayAfter = 0,
  # Skip the studio logo video by renaming it to .off before the game starts.
  # Launching once without this switch puts the video back.
  [switch]$SkipIntro,
  # Only load the functions below (used by the tests).
  [switch]$LoadOnly,
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$GameCommand
)

# Renames the studio logo video, or puts it back. intro-video.txt lists the files this script has renamed.
$introList = Join-Path $PSScriptRoot 'intro-video.txt'
function Set-IntroVideo([bool]$skip, [string]$gameFolder) {
  $ErrorActionPreference = 'Stop'
  if ($skip) {
    foreach ($sub in 'media\UI\Videos', 'media\UI\Videos\hires') {
      $video = Join-Path (Join-Path $gameFolder $sub) 'T10_MS_Combined.bk2'
      if (-not (Test-Path -LiteralPath $video)) { continue }
      # A game update can bring the video back next to an older .off copy, which is then replaced.
      Move-Item -LiteralPath $video -Destination "$video.off" -Force
      if (@(Get-Content -LiteralPath $introList -Encoding UTF8 -ErrorAction SilentlyContinue) -notcontains $video) { Add-Content -LiteralPath $introList $video -Encoding UTF8 }
    }
  } elseif (Test-Path -LiteralPath $introList) {
    foreach ($video in Get-Content -LiteralPath $introList -Encoding UTF8) {
      if (-not (Test-Path -LiteralPath "$video.off")) { continue }
      if (Test-Path -LiteralPath $video) { Remove-Item -LiteralPath "$video.off" } else { Move-Item -LiteralPath "$video.off" -Destination $video }
    }
    Remove-Item -LiteralPath $introList
  }
}

# Start the game before the rest, so a problem below can never stop it launching.
$introError = ''
if ($GameCommand -and -not $LoadOnly) {
  try { Set-IntroVideo $SkipIntro (Split-Path -Parent $GameCommand[0]) } catch { $introError = $_.Exception.Message }
}
$game = $null
if ($GameCommand -and -not $LoadOnly) {
  $start = @{ FilePath = $GameCommand[0]; PassThru = $true }
  if ($GameCommand.Count -gt 1) {
    $start.ArgumentList = $GameCommand[1..($GameCommand.Count - 1)] | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }
  }
  $game = Start-Process @start
}

$ErrorActionPreference = 'Stop'
$logFile = Join-Path $PSScriptRoot 'last-launch.log'
function Log($m) { try { Add-Content $logFile "$(Get-Date -Format HH:mm:ss) $m" } catch {} }

function Initialize-Native {
  Add-Type -AssemblyName System.Drawing
  Add-Type -ReferencedAssemblies System.Drawing @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class Win {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
  [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);

  // Real pixels on every monitor, also when their scaling differs.
  public static void UseRealPixels() {
    try { if (SetThreadDpiAwarenessContext(new IntPtr(-4)) != IntPtr.Zero) return; } catch (EntryPointNotFoundException) { }
    SetProcessDPIAware();
  }
  // The game picture in screen pixels, without title bar and borders.
  public static Rectangle GameArea(IntPtr h) {
    RECT r; POINT p = new POINT();
    if (!GetClientRect(h, out r) || !ClientToScreen(h, ref p)) return Rectangle.Empty;
    return new Rectangle(p.X, p.Y, r.R, r.B);
  }
}

// Finds the two menus. All positions below are in a 960 x 540 picture of the menu.
// On other screen shapes that picture may sit at the left, in the middle, or be stretched, so all of those are tried.
public static class Menu {
  const double Wide = 16.0 / 9.0;
  // The part of the game picture that is captured: the left 42% of the lower half.
  public static Rectangle Part(int w, int h) { return new Rectangle(0, h / 2, (int)(w * 0.42), h - h / 2); }

  public static string Find(Bitmap part, int w, int h) {
    double shape = (double)w / h;
    string s = Look(part, w, h, 540.0 / h, 540.0 / h);
    if (s == "" && shape < Wide - 0.02) s = Look(part, w, h, 960.0 / w, 960.0 / w);
    if (s == "" && Math.Abs(shape - Wide) > 0.02) s = Look(part, w, h, 960.0 / w, 540.0 / h);
    return s;
  }

  static int[] px; static int pw, ph, top;
  static string Look(Bitmap part, int w, int h, double sx, double sy) {
    pw = Math.Max(1, (int)Math.Round(part.Width * sx)); ph = Math.Max(1, (int)Math.Round(part.Height * sy));
    top = (int)Math.Round((h / 2) * sy);
    using (Bitmap b = new Bitmap(pw, ph, PixelFormat.Format32bppRgb)) {
      using (Graphics g = Graphics.FromImage(b)) using (ImageAttributes a = new ImageAttributes()) {
        a.SetWrapMode(WrapMode.TileFlipXY); g.InterpolationMode = InterpolationMode.HighQualityBilinear; g.PixelOffsetMode = PixelOffsetMode.Half;
        g.DrawImage(part, new Rectangle(0, 0, pw, ph), 0, 0, part.Width, part.Height, GraphicsUnit.Pixel, a);
      }
      BitmapData d = b.LockBits(new Rectangle(0, 0, pw, ph), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
      px = new int[pw * ph]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d);
    }
    int maxX = Math.Max(0, (int)(w * sx - 960) / 2 + 2), maxY = Math.Max(0, (int)Math.Round(h * sy) - 540);
    for (int oy = 0; oy <= maxY; oy++) for (int ox = 0; ox <= maxX; ox++) if (IsStart(ox, oy)) return "start";
    // The menu grows upwards if the game ever adds an entry to it.
    for (int oy = -60; oy <= maxY + 3; oy++) for (int ox = 0; ox <= maxX; ox++) if (IsContinue(ox, oy)) return "continue";
    return "";
  }

  static bool At(int x, int y, out int r, out int g, out int b) {
    r = g = b = 0; y -= top; if (x < 0 || y < 0 || x >= pw || y >= ph) return false;
    int c = px[y * pw + x]; r = (c >> 16) & 255; g = (c >> 8) & 255; b = c & 255; return true;
  }

  // The pink and white "HORIZON 6" logo.
  static bool IsStart(int ox, int oy) {
    int n = 0, pink = 0, white = 0, r, g, b;
    for (int y = 432; y < 486; y += 2) for (int x = 48; x < 230; x += 4) {
      if (!At(x + ox, y + oy, out r, out g, out b)) return false;
      n++;
      if (r > 180 && g < 0.62 * r && b > 0.33 * r && b > g) pink++;
      else if (Math.Min(r, Math.Min(g, b)) > 190) white++;
    }
    return pink > 0.06 * n && white > 0.10 * n;
  }

  // "Continue" selected (black with a yellow edge) above "Options" and "Exit" (white).
  // Only the ends of the buttons are checked, because the text in the middle depends on the language.
  static readonly int[] Xs = { 32, 40, 48, 56, 196, 204, 212 };
  static bool IsContinue(int ox, int oy) {
    int r, g, b, lo = 255, hi = 0;
    foreach (int y in new int[] { 455, 464, 480, 490 }) foreach (int x in Xs) {
      if (!At(x + ox, y + oy, out r, out g, out b)) return false;
      int min = Math.Min(r, Math.Min(g, b)), max = Math.Max(r, Math.Max(g, b));
      if (min < 150 || max - min > 40) return false;
      lo = Math.Min(lo, min); hi = Math.Max(hi, max);
    }
    if (hi - lo > 50) return false;
    foreach (int y in new int[] { 426, 432, 438 }) foreach (int x in Xs) {
      if (!At(x + ox, y + oy, out r, out g, out b) || Math.Max(r, Math.Max(g, b)) > 0.3 * lo) return false;
    }
    int edge = 0, above = 0;
    foreach (int x in Xs) {
      for (int y = 415; y <= 422; y++) if (At(x + ox, y + oy, out r, out g, out b) && r > 0.55 * lo && g > 0.5 * lo && b < 0.75 * Math.Min(r, g)) { edge++; break; }
      if (At(x + ox, 406 + oy, out r, out g, out b) && Math.Min(r, Math.Min(g, b)) >= lo - 10) above++;
    }
    return edge >= 5 && above < Xs.Length;   // a white button above means that "Continue" isn't the first entry
  }
}
'@
  [Win]::UseRealPixels()
}

# Names the menu shown in the game window: 'start', 'continue' or ''.
function Get-GameScreen([Drawing.Rectangle]$area) {
  if ($area.Width -lt 1000 -or $area.Height -lt 500) { return '' }
  $part = [Menu]::Part($area.Width, $area.Height)
  $bmp = New-Object Drawing.Bitmap $part.Width, $part.Height
  $g = [Drawing.Graphics]::FromImage($bmp)
  try {
    $g.CopyFromScreen($area.X + $part.X, $area.Y + $part.Y, 0, 0, $bmp.Size)
    return [Menu]::Find($bmp, $area.Width, $area.Height)
  } catch { return '' } finally { $g.Dispose(); $bmp.Dispose() }
}

function Send-Enter {
  [Win]::keybd_event(0x0D, 0x1C, 0, [UIntPtr]::Zero)
  Start-Sleep -Milliseconds 100
  [Win]::keybd_event(0x0D, 0x1C, 2, [UIntPtr]::Zero)
}

function Start-FromSteam {
  $steam = Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue
  $app = Get-ItemProperty 'HKCU:\Software\Valve\Steam\Apps\2483190' -ErrorAction SilentlyContinue
  if ($steam.SteamExe -and $app.Installed -eq 1) {
    Start-Process $steam.SteamExe -ArgumentList '-applaunch 2483190'
    Log 'asked Steam to start the game'
  } else { Log 'game not found in Steam, waiting for you to start it' }
}

if ($LoadOnly) { return }

$first = $false; $mutex = $null
try {
  $mutex = New-Object Threading.Mutex($true, 'ForzaAutoStart', [ref]$first)
  if ($first) {
    Set-Content $logFile "$(Get-Date) launcher started"
    Initialize-Native
    if ($game) { Log "started by Steam: $($GameCommand -join ' ')" }
    elseif (Get-Process forzahorizon6 -ErrorAction SilentlyContinue) { Log 'game was already running' }
    else { Start-FromSteam }
    if ($introError) { Log "intro video not changed: $introError" } elseif ($game -and $SkipIntro) { Log 'intro video is off' }

    $sw = [Diagnostics.Stopwatch]::StartNew()
    $seen = $false; $activated = $false; $continued = $false
    $presses = 0; $blind = 0; $hits = 0; $last = ''; $opened = $null; $nextBlind = 0
    while ($sw.Elapsed.TotalSeconds -lt $MaxSeconds) {
      Start-Sleep -Milliseconds 500
      $p = Get-Process forzahorizon6 -ErrorAction SilentlyContinue | Select-Object -First 1
      if (-not $p) { if ($seen) { Log 'game closed'; break } else { continue } }
      if (-not $seen) { $seen = $true; Log 'game process running' }
      $h = $p.MainWindowHandle
      if ($h -eq [IntPtr]::Zero) { continue }
      $area = [Win]::GameArea($h)
      if ($area.Width -lt 1000 -or $area.Height -lt 500) { continue }   # splash screen or minimised
      if ($null -eq $opened) { $opened = $sw.Elapsed.TotalSeconds; Log "game window is $($area.Width) x $($area.Height)" }
      if ([Win]::GetForegroundWindow() -ne $h) {
        # Bring the game forward once. After that, leave the active window alone.
        if (-not $activated) {
          $activated = $true
          try { (New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null } catch {}
          [Win]::SetForegroundWindow($h) | Out-Null
        }
        $hits = 0; continue
      }
      $kind = Get-GameScreen $area
      if ($kind -and $kind -eq $last) { $hits++ } else { $hits = [int][bool]$kind }
      $last = $kind
      if (-not $kind -and $continued) { Log 'loading into the game'; break }
      if ($hits -ge 2 -and [Win]::GetForegroundWindow() -eq $h) {
        if ($presses -ge 12) { Log 'gave up after 12 presses'; break }
        Send-Enter
        $presses++; $hits = 0
        if ($kind -eq 'continue') { $continued = $true }
        Log "'$kind' screen found, pressed Enter"
        Start-Sleep -Milliseconds 1500
      }
      elseif ($PressAnywayAfter -gt 0 -and $presses -eq 0 -and -not $kind) {
        $now = $sw.Elapsed.TotalSeconds
        if ($now - $opened -ge $PressAnywayAfter -and $now -ge $nextBlind) {
          if ($blind -ge 4) { Log 'stopped after 4 presses without recognising a menu'; break }
          Send-Enter; $blind++; $nextBlind = $now + 5
          Log 'no menu recognised, pressed Enter anyway'
        }
      }
    }
    if ($seen -and $presses -eq 0 -and $blind -eq 0) { Log 'no menu was recognised, so nothing was pressed' }
    Log 'done'
  }
} catch { Log "error: $($_.Exception.Message)" } finally { if ($first -and $mutex) { $mutex.ReleaseMutex() } }

# Stay open until the game closes, so Steam keeps showing it as running.
if ($game) { $game.WaitForExit() }
