$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$project = Split-Path -Parent $MyInvocation.MyCommand.Path
$parent  = Split-Path -Parent $project
$work    = Join-Path $project 'build'
$sdk     = Join-Path $env:LOCALAPPDATA 'Android\Sdk'

function Find-Jdk {
  foreach ($root in @('C:\Program Files\Eclipse Adoptium', 'C:\Program Files\Java', 'C:\Program Files\Android')) {
    if (-not (Test-Path $root)) { continue }
    $dirs = Get-ChildItem -Path $root -Directory -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'jdk-?17|jdk17|17\.0' -and (Test-Path (Join-Path $_.FullName 'bin\javac.exe')) } |
            Select-Object -First 1
    if ($dirs) { return $dirs.FullName }
  }
  throw 'JDK 17 not found. Run: winget install --id EclipseAdoptium.Temurin.17.JDK'
}
function Find-BuildTools($sdkRoot) {
  $btRoot = Join-Path $sdkRoot 'build-tools'
  if (-not (Test-Path $btRoot)) { throw "Android build-tools not found in $btRoot" }
  $v = Get-ChildItem -Path $btRoot -Directory |
       Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
       Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
  if (-not $v) { throw 'No build-tools installed.' }
  return $v.FullName
}
function Find-Platform($sdkRoot) {
  $pRoot = Join-Path $sdkRoot 'platforms'
  $v = Get-ChildItem -Path $pRoot -Directory |
       Where-Object { $_.Name -match '^android-\d+$' } |
       Sort-Object { [int]($_.Name -replace 'android-','') } -Descending | Select-Object -First 1
  if (-not $v) { throw 'No Android platform installed.' }
  return Join-Path $v.FullName 'android.jar'
}

$jdk = Find-Jdk
$env:JAVA_HOME = $jdk
$env:PATH = "$jdk\bin;$env:PATH"
$javac = Join-Path $jdk 'bin\javac.exe'
$keytool = Join-Path $jdk 'bin\keytool.exe'
$jar = Join-Path $jdk 'bin\jar.exe'
$buildTools = Find-BuildTools $sdk
$platform = Find-Platform $sdk
$aapt2 = Join-Path $buildTools 'aapt2.exe'
$d8 = Join-Path $buildTools 'd8.bat'
$zipalign = Join-Path $buildTools 'zipalign.exe'
$apksigner = Join-Path $buildTools 'apksigner.bat'

Write-Host "JDK:        $jdk"
Write-Host "Build tools:$buildTools"
Write-Host "Platform:   $platform"

if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Force -Path $work, (Join-Path $work 'assets'), (Join-Path $work 'gen') | Out-Null

# App icons for all Android densities
$sizes = @{ 'mipmap-mdpi' = 48; 'mipmap-hdpi' = 72; 'mipmap-xhdpi' = 96; 'mipmap-xxhdpi' = 144; 'mipmap-xxxhdpi' = 192 }
$sourceIcon = Join-Path $parent 'icon-192.png'
foreach ($k in $sizes.Keys) {
  $dir = Join-Path $project "res\$k"
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $src = [System.Drawing.Image]::FromFile($sourceIcon)
  $bmp = New-Object System.Drawing.Bitmap($sizes[$k], $sizes[$k])
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.DrawImage($src, 0, 0, $sizes[$k], $sizes[$k])
  $bmp.Save((Join-Path $dir 'ic_launcher.png'), [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose(); $src.Dispose()
}

# Bundle the web app as offline assets
$include = @('index.html', 'update.json', 'manifest.webmanifest', 'sw.js', 'icon.svg', 'icon-180.png', 'icon-192.png', 'icon-512.png')
Get-ChildItem -Path $parent -File | Where-Object { $include -contains $_.Name } | Copy-Item -Destination (Join-Path $work 'assets') -Force

Write-Host 'Compiling resources...'
& $aapt2 compile --dir (Join-Path $project 'res') -o (Join-Path $work 'compiled.flata')
if ($LASTEXITCODE -ne 0) { throw 'aapt2 compile failed' }

Write-Host 'Linking resources and manifest...'
$versionCode = 10
if ($env:LEDGERLY_VERSION_CODE -match '^\d+$') { $versionCode = [int]$env:LEDGERLY_VERSION_CODE }
$versionName = '1.9'
if ($env:LEDGERLY_VERSION_NAME) { $versionName = $env:LEDGERLY_VERSION_NAME }
$baseApk = Join-Path $work 'app-base.apk'
& $aapt2 link -o $baseApk -I $platform --manifest (Join-Path $project 'AndroidManifest.xml') -R (Join-Path $work 'compiled.flata') --java (Join-Path $work 'gen') --auto-add-overlay --min-sdk-version 21 --target-sdk-version 34 --version-code $versionCode --version-name $versionName
if ($LASTEXITCODE -ne 0) { throw 'aapt2 link failed' }

Write-Host 'Compiling Java...'
$rJava = Join-Path $work 'gen\com\ledgerly\app\R.java'
$mainJava = Join-Path $project 'src\com\ledgerly\app\MainActivity.java'
$classesDir = Join-Path $work 'classes'
New-Item -ItemType Directory -Force -Path $classesDir | Out-Null
& $javac -source 8 -target 8 -Xlint:-options -encoding UTF-8 -cp $platform -d $classesDir $rJava $mainJava
if ($LASTEXITCODE -ne 0) { throw 'javac failed' }

Write-Host 'Converting to DEX...'
$classesJar = Join-Path $work 'classes.jar'
& $jar cf $classesJar -C $classesDir .
& $d8 --lib $platform --output $work $classesJar
if ($LASTEXITCODE -ne 0) { throw 'd8 failed' }

Write-Host 'Packaging APK...'
$dex = Join-Path $work 'classes.dex'
if (-not (Test-Path $dex)) { throw 'classes.dex was not generated' }
$archive = [System.IO.Compression.ZipFile]::Open($baseApk, [System.IO.Compression.ZipArchiveMode]::Update)
try {
  $entry = $archive.CreateEntry('classes.dex', [System.IO.Compression.CompressionLevel]::Optimal)
  $src = [IO.File]::OpenRead($dex)
  $dst = $entry.Open(); $src.CopyTo($dst); $dst.Dispose(); $src.Dispose()
  Get-ChildItem -Path (Join-Path $work 'assets') -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring((Join-Path $work 'assets').Length).TrimStart('\').Replace('\','/')
    $e = $archive.CreateEntry("assets/$rel", [System.IO.Compression.CompressionLevel]::Optimal)
    $s = [IO.File]::OpenRead($_.FullName)
    $d = $e.Open(); $s.CopyTo($d); $d.Dispose(); $s.Dispose()
  }
} finally { $archive.Dispose() }

Write-Host 'Aligning...'
$aligned = Join-Path $work 'app-aligned.apk'
if (Test-Path $aligned) { Remove-Item $aligned -Force }
& $zipalign -p -f 4 $baseApk $aligned
if ($LASTEXITCODE -ne 0) { throw 'zipalign failed' }

Write-Host 'Signing...'
$keystore = Join-Path $project 'debug.jks'
if (-not (Test-Path $keystore)) {
  & $keytool -genkeypair -v -keystore $keystore -storepass android -keypass android -alias androiddebugkey -dname 'CN=Android Debug,O=Android,C=US' -validity 10000 -keyalg RSA -keysize 2048 | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'keytool failed' }
}
$out = Join-Path $parent 'Ledgerly.apk'
if (Test-Path $out) { Remove-Item $out -Force }
& $apksigner sign --ks $keystore --ks-pass pass:android --key-pass pass:android --out $out $aligned
if ($LASTEXITCODE -ne 0) { throw 'apksigner failed' }

& $apksigner verify --verbose $out
Write-Host ""
Write-Host "APK ready: $out"
Get-Item $out | Select-Object FullName, Length
