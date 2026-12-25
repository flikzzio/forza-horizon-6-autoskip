# Checks setting and removing the Launch Options, with a made-up Steam folder. The real Steam is never touched.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) "autoskip steam $([guid]::NewGuid().ToString('N')) $([char]0xE9)"
$app = Join-Path $root 'app'; $steam = Join-Path $root 'steam [x]'; $setup = Join-Path $PSScriptRoot '..\setup.ps1'
$one = Join-Path $steam 'userdata\111\config\localconfig.vdf'; $two = Join-Path $steam 'userdata\222\config\localconfig.vdf'
foreach ($f in $one, $two) { [IO.Directory]::CreateDirectory((Split-Path -Parent $f)) | Out-Null }
$failed = 0; $count = 0
function Check($name, $ok) { $script:count++; if (-not $ok) { $script:failed++; Write-Host "FAIL $name" -ForegroundColor Red } }
function Setup([string]$arguments) { '' | powershell -NoProfile -ExecutionPolicy Bypass -Command "& '$setup' -Folder '$app' -SteamFolder '$steam' -NoClipboard $arguments; exit `$LASTEXITCODE" | Out-String }
# A small copy of how Steam's file looks. The same app number also appears outside "apps", and must be left alone.
function Vdf([string]$options, [string]$id = '2483190') {
  $o = if ($options) { "`t`t`t`t`t`t`"LaunchOptions`"`t`t`"$options`"`n" } else { '' }
  "`"UserLocalConfigStore`"`n{`n`t`"friends`"`n`t{`n`t`t`"PersonaName`"`t`t`"J$([char]0xF6)rg \`"x\`" {`"`n`t}`n`t`"Software`"`n`t{`n`t`t`"Valve`"`n`t`t{`n`t`t`t`"Steam`"`n`t`t`t{`n`t`t`t`t`"apps`"`n`t`t`t`t{`n`t`t`t`t`t`"10`"`n`t`t`t`t`t{`n`t`t`t`t`t`t`"LaunchOptions`"`t`t`"-other`"`n`t`t`t`t`t}`n`t`t`t`t`t`"$id`"`n`t`t`t`t`t{`n`t`t`t`t`t`t`"LastPlayed`"`t`t`"1`"`n$o`t`t`t`t`t`t`"cloud`"`n`t`t`t`t`t`t{`n`t`t`t`t`t`t`t`"LaunchOptions`"`t`t`"nested`"`n`t`t`t`t`t`t}`n`t`t`t`t`t}`n`t`t`t`t}`n`t`t`t}`n`t`t}`n`t}`n`t`"apps`"`n`t{`n`t`t`"2483190`"`n`t`t{`n`t`t`t`"LaunchOptions`"`t`t`"wrong place`"`n`t`t}`n`t}`n}`n"
}
function Save($path, $text) { [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false)) }
function Esc($text) { $text.Replace('\', '\\').Replace('"', '\"') }
$script = Join-Path $app 'ForzaAutoStart.ps1'
$plain = "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""

# Installing
$before = Vdf ''; $other = Vdf '' '999'; Save $one $before; Save $two $other
$out = Setup '-SkipIntro yes'; $after = [IO.File]::ReadAllText($one)
Check 'says it is installed' ($out -match 'Installed\. Press Play')
$added = "`t`t`t`t`t`t`"LaunchOptions`"`t`t`"$(Esc "$plain -SkipIntro %command%")`"`n"
Check 'adds exactly one line' ($after.Contains($added) -and $after.Replace($added, '') -ceq $before)
Check 'no byte order mark' ([IO.File]::ReadAllBytes($one)[0] -eq 0x22)
Check 'an account without the game is unchanged' ([IO.File]::ReadAllText($two) -ceq $other)
Check 'keeps a backup' ([IO.File]::ReadAllText("$one.autoskip.bak") -ceq $before)
Check 'leaves no temporary file' (-not (Test-Path -LiteralPath "$one.autoskip.new"))
$null = Setup '-SkipIntro yes'; Check 'installing twice changes nothing' ([IO.File]::ReadAllText($one) -ceq $after)
$null = Setup '-SkipIntro no'; Check 'the video choice can be changed' ([IO.File]::ReadAllText($one).Contains((Esc "$plain %command%")))

# Uninstalling
$out = Setup '-Uninstall'; Check 'uninstall empties the options' ([IO.File]::ReadAllText($one).Contains("`"LaunchOptions`"`t`t`"`"`n"))
Check 'uninstall removes the script' ($out -match 'Removed' -and -not (Test-Path -LiteralPath $app))
Check 'a second uninstall has nothing to do' ((Setup '-Uninstall') -match 'not installed')
Save $one (Vdf (Esc "$plain -SkipIntro %command% -novid"))
$null = Setup '-Uninstall'; Check 'options are cleaned even if the script is gone' ([IO.File]::ReadAllText($one) -ceq (Vdf '-novid'))

# Files that can't be used
Save $one (Vdf '' '999'); Check 'no game: shows the line to paste' ((Setup '-SkipIntro yes') -match 'could not be set[\s\S]*%command%')
Save $one "`"UserLocalConfigStore`"`n{`n`t`"Software`"`n"; $cut = [IO.File]::ReadAllText($one)
Check 'a broken file is left alone' ((Setup '-SkipIntro yes') -match 'could not be set' -and [IO.File]::ReadAllText($one) -ceq $cut)
Save $one (Vdf '').Replace("`n", "`r`n"); $null = Setup '-SkipIntro no'
Check 'keeps Windows line endings' (-not ([IO.File]::ReadAllText($one) -match '(?<!\r)\n'))

# Combining with other options
. $setup -LoadOnly
$new = 'C:\New Folder\ForzaAutoStart.ps1'; $n = "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$new`""
$old = 'powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\Users\me\ForzaAutoStart\ForzaAutoStart.ps1"'
$cases = @(
  @('', "$n -SkipIntro %command%", ''),
  @('%command%', "$n -SkipIntro %command%", ''),
  @('-novid', "$n -SkipIntro %command% -novid", '-novid'),
  @('%command% -novid', "$n -SkipIntro %command% -novid", '-novid'),
  @('"C:\my tool.exe" %command% -a', "`"C:\my tool.exe`" $n -SkipIntro %command% -a", '"C:\my tool.exe" %command% -a'),
  @("$old %command%", "$n -SkipIntro %command%", ''),
  @("$old -SkipIntro -PressAnywayAfter 45 %command% -b", "$n -SkipIntro -PressAnywayAfter 45 %command% -b", '-b'),
  @("`"C:\my tool.exe`" $old -SkipIntro %command%", "`"C:\my tool.exe`" $n -SkipIntro %command%", '"C:\my tool.exe" %command%'),
  @('powershell.exe -File C:\x\ForzaAutoStart.ps1 %command%', "$n -SkipIntro %command%", ''),
  @('powershell -File "C:\other.ps1" %command%', "powershell -File `"C:\other.ps1`" $n -SkipIntro %command%", 'powershell -File "C:\other.ps1" %command%')
)
foreach ($c in $cases) {
  Check "set: $($c[0])" ((Get-NewOptions $c[0] $new $true $false) -ceq $c[1])
  Check "remove: $($c[0])" ((Get-NewOptions $c[0] '' $false $true) -ceq $c[2])
  Check "set, then remove: $($c[0])" ((Get-NewOptions $c[1] '' $false $true) -ceq $c[2])
}
[IO.Directory]::Delete($root, $true)
Write-Host "$($count - $failed) of $count checks passed"
if ($failed) { exit 1 }
