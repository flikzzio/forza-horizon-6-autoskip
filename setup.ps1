# Used by Install.cmd, Uninstall.cmd and install.ps1. Copies one script to your user folder and
# sets the game's Launch Options in Steam, or undoes both. Needs no admin rights.
param(
  [switch]$Uninstall,
  [string]$Folder = (Join-Path $env:LOCALAPPDATA 'ForzaAutoskip'),
  [ValidateSet('ask', 'yes', 'no')][string]$SkipIntro = 'ask',
  # Leave Steam alone and show the line to paste instead.
  [switch]$NoSteam,
  [switch]$NoClipboard,
  # Only for the tests: a made-up Steam folder. The real Steam isn't closed.
  [string]$SteamFolder,
  [switch]$LoadOnly
)
$ErrorActionPreference = 'Stop'
$appId = '2483190'

# Matches this script in the Launch Options, wherever it is installed.
$ownPart = '(?i)(?:"[^"]*\\)?powershell(?:\.exe)?"?\s+(?:-(?!File\b)\w+(?:\s+[^\s"%-][^\s"%]*)?\s+)*-File\s+(?:"[^"]*ForzaAutoStart\.ps1"|[^\s"]*ForzaAutoStart\.ps1)(?<extra>(?:\s+-(?:SkipIntro|(?:PressAnywayAfter|MaxSeconds)\s+\d+)(?=\s|$))*)\s*'

function Get-LaunchLine([string]$script, [bool]$skip, [string]$extra) {
  "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`"$(if ($skip) { ' -SkipIntro' })$extra"
}

# Returns the new Launch Options. Anything else in them is kept.
function Get-NewOptions([string]$current, [string]$script, [bool]$skip, [bool]$remove) {
  $extra = ''
  if ($current -match $ownPart) { $extra = ($Matches['extra'] -replace '(?i)\s+-SkipIntro\b', '').TrimEnd() }
  $rest = [regex]::Replace($current, $ownPart, '').Trim()
  if ($remove) {
    if ($rest -eq '%command%') { return '' }
    return $rest -replace '^%command%\s+', ''
  }
  $line = Get-LaunchLine $script $skip $extra
  $at = $rest.IndexOf('%command%')
  if ($at -ge 0) { return $rest.Substring(0, $at) + "$line " + $rest.Substring($at) }
  return "$line %command% $rest".Trim()
}

# Changes only UserLocalConfigStore > Software > Valve > Steam > apps > 2483190 > LaunchOptions.
# Returns $false if this Steam account doesn't have the game.
function Update-SteamConfig([string]$path, [string]$script, [bool]$skip, [bool]$remove) {
  $wanted = "userlocalconfigstore/software/valve/steam/apps/$appId"
  $lines = New-Object System.Collections.Generic.List[string]
  $lines.AddRange([string[]]([IO.File]::ReadAllText($path) -split "`n"))
  $stack = New-Object System.Collections.Generic.List[string]
  $key = ''; $optionLine = -1; $closeLine = -1; $current = ''
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $text = $lines[$i].Trim()
    if ($text -eq '{') { $stack.Add($key.ToLowerInvariant()) }
    elseif ($text -eq '}') {
      if (($stack -join '/') -eq $wanted) { $closeLine = $i; break }
      if ($stack.Count -eq 0) { return $false }
      $stack.RemoveAt($stack.Count - 1)
    }
    elseif ($text -match '^"((?:\\.|[^"\\])*)"$') { $key = $Matches[1] }
    elseif ($text -match '^"LaunchOptions"\s+"((?:\\.|[^"\\])*)"$' -and ($stack -join '/') -eq $wanted) {
      $optionLine = $i; $current = $Matches[1] -replace '\\(["\\])', '$1'
    }
  }
  if ($closeLine -lt 0) { return $false }
  $new = Get-NewOptions $current $script $skip $remove
  if ($new -ceq $current) { return $true }
  $end = if ($lines[$closeLine].EndsWith("`r")) { "`r" } else { '' }
  $entry = [regex]::Match($lines[$closeLine], '^[ \t]*').Value + "`t`"LaunchOptions`"`t`t`"" + $new.Replace('\', '\\').Replace('"', '\"') + '"' + $end
  if ($optionLine -ge 0) { $lines[$optionLine] = $entry } else { $lines.Insert($closeLine, $entry) }
  # Write a new file first, then swap it in. Steam's old file becomes the backup.
  [IO.File]::WriteAllText("$path.autoskip.new", ($lines -join "`n"), (New-Object Text.UTF8Encoding $false))
  [IO.File]::Replace("$path.autoskip.new", $path, "$path.autoskip.bak")
  return $true
}

function Get-SteamFolder {
  if ($SteamFolder) { return $SteamFolder }
  $path = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
  if ($path) { $path.Replace('/', '\') }
}
function Get-SteamConfigs {
  if ($NoSteam) { return }
  $steam = Get-SteamFolder
  if (-not $steam -or -not (Test-Path -LiteralPath "$steam\userdata")) { return }
  foreach ($user in [IO.Directory]::GetDirectories("$steam\userdata")) {
    $file = "$user\config\localconfig.vdf"
    if (Test-Path -LiteralPath $file) { $file }
  }
}

# Returns $true once the Launch Options are saved for at least one Steam account.
function Set-SteamOptions([string]$script, [bool]$skip, [bool]$remove) {
  $configs = @(Get-SteamConfigs)
  if (-not $configs) { return $false }
  # Steam writes this file again when it closes, so it has to be closed first.
  $reopen = $false
  if (-not $SteamFolder -and (Get-Process steam -ErrorAction SilentlyContinue)) {
    if ((Get-ItemProperty 'HKCU:\Software\Valve\Steam').RunningAppID) { throw 'A Steam game is running. Close it first, then run this again.' }
    Write-Host 'Closing Steam for a moment to save the Launch Options...'
    $exe = Join-Path (Get-SteamFolder) 'steam.exe'
    Start-Process $exe -ArgumentList '-shutdown'
    $reopen = $true
    $limit = (Get-Date).AddSeconds(60)
    while (Get-Process steam -ErrorAction SilentlyContinue) {
      if ((Get-Date) -gt $limit) { throw 'Steam did not close. Exit Steam yourself, then run this again.' }
      Start-Sleep -Milliseconds 500
    }
  }
  $saved = $false
  try { foreach ($config in $configs) { if (Update-SteamConfig $config $script $skip $remove) { $saved = $true } } }
  finally {
    if ($reopen) { Write-Host 'Starting Steam again...'; Start-Process explorer.exe -ArgumentList "`"$exe`"" }
  }
  return $saved
}

if ($LoadOnly) { return }

$source = Join-Path $PSScriptRoot 'ForzaAutoStart.ps1'; $target = Join-Path $Folder 'ForzaAutoStart.ps1'
Write-Host ''
if (Get-Process forzahorizon6 -ErrorAction SilentlyContinue) { Write-Host 'Close Forza Horizon 6 first, then run this again.' -ForegroundColor Red; exit 1 }

if ($Uninstall) {
  $installed = Test-Path -LiteralPath $target
  $inSteam = [bool](Get-SteamConfigs | Where-Object { [IO.File]::ReadAllText($_) -match 'ForzaAutoStart\.ps1' })
  if (-not $installed -and -not $inSteam) { Write-Host 'Forza Horizon 6 Autoskip is not installed.'; exit 0 }
  $cleared = $false
  try { $cleared = Set-SteamOptions '' $false $true } catch { Write-Host $_.Exception.Message -ForegroundColor Red; Write-Host 'Nothing was removed.'; exit 1 }
  if (-not $cleared) {
    Write-Host 'First clear the Launch Options in Steam:'
    Write-Host '  Library > right-click Forza Horizon 6 > Properties > General > Launch Options'
    Write-Host 'If you leave them, Steam will not be able to start the game.' -ForegroundColor Yellow
    Write-Host ''
    if ((Read-Host 'Are the Launch Options cleared? Type Y to remove the script') -notmatch '^\s*y') { Write-Host 'Nothing was removed.'; exit 0 }
  }
  if ($installed) {
    try { & { . $target -LoadOnly; Set-IntroVideo $false '' } }
    catch { Write-Host "The intro video could not be put back: $($_.Exception.Message)" -ForegroundColor Red; Write-Host 'Close the game and uninstall again.'; exit 1 }
    foreach ($n in 'ForzaAutoStart.ps1', 'last-launch.log') { $f = Join-Path $Folder $n; if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f } }
    if (-not (Get-ChildItem -LiteralPath $Folder -Force)) { Remove-Item -LiteralPath $Folder }
  }
  Write-Host 'Removed. The game starts as it did before.' -ForegroundColor Green
  exit 0
}

if (-not (Test-Path -LiteralPath $source)) {
  Write-Host 'ForzaAutoStart.ps1 is missing. Extract the whole zip first, then run Install.cmd again.' -ForegroundColor Red; exit 1
}
if ($SkipIntro -eq 'ask') {
  Write-Host 'Skip the studio logo video too? This renames two video files in the game folder.'
  Write-Host 'Nothing is deleted, and uninstalling puts them back.'
  $SkipIntro = if ((Read-Host 'Y or N (Enter = Y)') -match '^\s*n') { 'no' } else { 'yes' }
  Write-Host ''
}
if (-not (Test-Path -LiteralPath $Folder)) { New-Item -ItemType Directory -Path $Folder | Out-Null }
Copy-Item -LiteralPath $source -Destination $target -Force
Unblock-File -LiteralPath $target

$set = $false
try { $set = Set-SteamOptions $target ($SkipIntro -eq 'yes') $false } catch { Write-Host $_.Exception.Message -ForegroundColor Yellow; Write-Host '' }
if ($set) { Write-Host 'Installed. Press Play in Steam as usual.' -ForegroundColor Green; exit 0 }

$line = "$(Get-LaunchLine $target ($SkipIntro -eq 'yes') '') %command%"
$copied = $false
if (-not $NoClipboard) { try { Set-Clipboard -Value $line; $copied = $true } catch {} }
Write-Host 'Almost done. The Launch Options could not be set for you, so do this in Steam:' -ForegroundColor Yellow
Write-Host ''
Write-Host '  1. Library > right-click Forza Horizon 6 > Properties > General'
Write-Host "  2. Click the Launch Options box and $(if ($copied) { 'press Ctrl+V' } else { 'paste the line below' })"
Write-Host '  3. Close that window and press Play'
Write-Host ''
Write-Host $(if ($copied) { 'This line is already copied for you:' } else { 'Copy this line:' })
Write-Host ''
Write-Host $line -ForegroundColor Cyan
