# Checks installing, turning the logo video off and on, and uninstalling, with a made-up game folder.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) "autoskip test $([guid]::NewGuid().ToString('N')) $([char]0xE9)"
$app = Join-Path $root 'app'; $gameDir = Join-Path $root 'game'; $setup = Join-Path $PSScriptRoot '..\setup.ps1'
$videos = 'media\UI\Videos', 'media\UI\Videos\hires' | ForEach-Object { $d = Join-Path $gameDir $_; New-Item -ItemType Directory -Force $d | Out-Null; Join-Path $d 'T10_MS_Combined.bk2' }
$failed = 0; $count = 0
function Check($name, $ok) { $script:count++; if (-not $ok) { $script:failed++; Write-Host "FAIL $name" -ForegroundColor Red } }
function Reset($text) { foreach ($v in $videos) { [IO.File]::WriteAllText($v, $text) } }
function AllOn { -not ($videos | Where-Object { -not (Test-Path -LiteralPath $_) -or (Test-Path -LiteralPath "$_.off") }) }
function AllOff { -not ($videos | Where-Object { (Test-Path -LiteralPath $_) -or -not (Test-Path -LiteralPath "$_.off") }) }
function Setup([string]$arguments, [string]$answer) { $answer | powershell -NoProfile -ExecutionPolicy Bypass -Command "& '$setup' -Folder '$app' -NoClipboard -NoSteam $arguments; exit `$LASTEXITCODE" | Out-String }
function Intro([bool]$skip) { & { . (Join-Path $app 'ForzaAutoStart.ps1') -LoadOnly; Set-IntroVideo $skip $gameDir } }

Check 'setup with skip adds the switch' ((Setup '-SkipIntro yes') -match 'ForzaAutoStart\.ps1" -SkipIntro %command%')
Check 'setup without skip leaves it out' ((Setup '-SkipIntro no') -match 'ForzaAutoStart\.ps1" %command%')
Reset 'one'; Intro $false; Check 'nothing happens without the switch' (AllOn)
Intro $true; Check 'video off' (AllOff)
Intro $true; Check 'still off after a second launch' (AllOff)
Reset 'two'; Intro $true; Check 'off again after a game update' ((AllOff) -and [IO.File]::ReadAllText("$($videos[0]).off") -eq 'two')
Intro $false; Check 'video back' ((AllOn) -and [IO.File]::ReadAllText($videos[1]) -eq 'two')
Intro $true; $lock = [IO.File]::Open("$($videos[0]).off", 'Open', 'Read', 'None')
$null = Setup '-Uninstall' 'y'; Check 'a locked video stops the uninstall' (Test-Path -LiteralPath (Join-Path $app 'ForzaAutoStart.ps1'))
$lock.Dispose()
$null = Setup '-Uninstall' 'n'; Check 'answering N keeps everything' ((AllOff) -and (Test-Path -LiteralPath (Join-Path $app 'ForzaAutoStart.ps1')))
$null = Setup '-Uninstall' 'y'; Check 'uninstall puts the video back' (AllOn); Check 'uninstall removes the folder' (-not (Test-Path -LiteralPath $app))
foreach ($v in $videos) { [IO.File]::Move($v, "$v.off") }
$null = Setup '-SkipIntro yes'; Intro $true; Intro $false; Check 'files renamed by someone else are left alone' (AllOff)
[IO.Directory]::Delete($root, $true)
Write-Host "$($count - $failed) of $count checks passed"
if ($failed) { exit 1 }
