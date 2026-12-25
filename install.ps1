# One-line install, for pasting into PowerShell. See the README.
# Downloads the two scripts to a temporary folder and runs setup.ps1 from there.
param([switch]$Uninstall)
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  $temp = Join-Path ([IO.Path]::GetTempPath()) "ForzaAutoskip-$([guid]::NewGuid().ToString('N'))"
  New-Item -ItemType Directory -Path $temp | Out-Null
  try {
    foreach ($name in 'setup.ps1', 'ForzaAutoStart.ps1') {
      Invoke-WebRequest "https://raw.githubusercontent.com/flikzzio/forza-horizon-6-autoskip/main/$name" -OutFile (Join-Path $temp $name) -UseBasicParsing
    }
    $options = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $temp 'setup.ps1'))
    if ($Uninstall) { $options += '-Uninstall' }
    powershell @options
  } finally { Remove-Item -LiteralPath $temp -Recurse -Force }
}
