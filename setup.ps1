# Used by Install.cmd and Uninstall.cmd. Copies one script to your user folder, or removes it. Needs no admin rights.
param([switch]$Uninstall, [string]$Folder = (Join-Path $env:LOCALAPPDATA 'ForzaAutoskip'), [switch]$NoClipboard, [ValidateSet('ask', 'yes', 'no')][string]$SkipIntro = 'ask')
$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'ForzaAutoStart.ps1'; $target = Join-Path $Folder 'ForzaAutoStart.ps1'
Write-Host ''
if ($Uninstall) {
  if (-not (Test-Path -LiteralPath $target)) { Write-Host 'Forza Horizon 6 Autoskip is not installed.'; exit 0 }
  Write-Host 'First clear the Launch Options in Steam:'
  Write-Host '  Library > right-click Forza Horizon 6 > Properties > General > Launch Options'
  Write-Host 'If you leave them, Steam will not be able to start the game.' -ForegroundColor Yellow
  Write-Host ''
  if ((Read-Host 'Are the Launch Options cleared? Type Y to remove the script') -notmatch '^\s*y') { Write-Host 'Nothing was removed.'; exit 0 }
  try { & { . $target -LoadOnly; Set-IntroVideo $false '' } }
  catch { Write-Host "The intro video could not be put back: $($_.Exception.Message)" -ForegroundColor Red; Write-Host 'Close the game and run Uninstall.cmd again.'; exit 1 }
  foreach ($n in 'ForzaAutoStart.ps1', 'last-launch.log') { $f = Join-Path $Folder $n; if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f } }
  if (-not (Get-ChildItem -LiteralPath $Folder -Force)) { Remove-Item -LiteralPath $Folder }
  Write-Host 'Removed.' -ForegroundColor Green
  exit 0
}
if (-not (Test-Path -LiteralPath $source)) {
  Write-Host 'ForzaAutoStart.ps1 is missing. Extract the whole zip first, then run Install.cmd again.' -ForegroundColor Red; exit 1
}
if (-not (Test-Path -LiteralPath $Folder)) { New-Item -ItemType Directory -Path $Folder | Out-Null }
Copy-Item -LiteralPath $source -Destination $target -Force
Unblock-File -LiteralPath $target
if ($SkipIntro -eq 'ask') {
  Write-Host 'Skip the studio logo video too? This renames two video files in the game folder.'
  Write-Host 'Nothing is deleted, and Uninstall.cmd puts them back.'
  $SkipIntro = if ((Read-Host 'Y or N (Enter = Y)') -match '^\s*n') { 'no' } else { 'yes' }
  Write-Host ''
}
$intro = if ($SkipIntro -eq 'yes') { ' -SkipIntro' } else { '' }
$line = "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$target`"$intro %command%"
$copied = $false
if (-not $NoClipboard) { try { Set-Clipboard -Value $line; $copied = $true } catch {} }
Write-Host 'Installed. One step left, in Steam:' -ForegroundColor Green
Write-Host ''
Write-Host '  1. Library > right-click Forza Horizon 6 > Properties > General'
Write-Host "  2. Click the Launch Options box and $(if ($copied) { 'press Ctrl+V' } else { 'paste the line below' })"
Write-Host '  3. Close that window and press Play'
Write-Host ''
Write-Host $(if ($copied) { 'This line is already copied for you:' } else { 'Copy this line:' })
Write-Host ''
Write-Host $line -ForegroundColor Cyan
