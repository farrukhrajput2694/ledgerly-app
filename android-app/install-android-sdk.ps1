$ErrorActionPreference = 'Stop'
$sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
$jdk = $null
foreach ($root in @('C:\Program Files\Eclipse Adoptium', 'C:\Program Files\Java')) {
  if (-not (Test-Path $root)) { continue }
  $d = Get-ChildItem -Path $root -Directory -Recurse -ErrorAction SilentlyContinue |
       Where-Object { $_.Name -match '17' -and (Test-Path (Join-Path $_.FullName 'bin\javac.exe')) } |
       Select-Object -First 1
  if ($d) { $jdk = $d.FullName; break }
}
if (-not $jdk) { throw 'JDK 17 not found yet.' }
$env:JAVA_HOME = $jdk
$env:PATH = "$jdk\bin;$env:PATH"

$manager = Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
if (-not (Test-Path $manager)) { throw "sdkmanager not found at $manager" }

Write-Host 'Accepting SDK licenses...'
$yes = (1..40 | ForEach-Object { 'y' }) -join "`n"
$yes | & $manager --licenses --sdk_root=$sdk | Out-Null

Write-Host 'Installing Android SDK packages...'
& $manager --sdk_root=$sdk 'platform-tools' 'platforms;android-34' 'build-tools;34.0.0'
if ($LASTEXITCODE -ne 0) { throw 'sdkmanager install failed' }
Write-Host 'Android SDK ready.'
