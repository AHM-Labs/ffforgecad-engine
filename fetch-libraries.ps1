param(
    [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$AssetsDir = if ([string]::IsNullOrWhiteSpace($OutDir)) { Join-Path $ScriptDir "dist\assets" } else { $OutDir }
$LibsDir = Join-Path $AssetsDir "libraries"
$FontsDir = Join-Path $AssetsDir "fonts"
$SamplesDir = Join-Path $AssetsDir "samples"
$ModelsDir = Join-Path $ScriptDir "dist\models"

New-Item -ItemType Directory -Force -Path $LibsDir, $FontsDir, $SamplesDir, $ModelsDir | Out-Null

function Copy-LibraryFiles {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$TargetDir
    )
    New-Item -ItemType Directory -Force -Path $TargetDir | Out-Null
    Get-ChildItem -Path $SourceDir -File |
        Where-Object {
            $_.Name -like "*.scad" -or
            $_.Name -like "LICENSE*" -or
            $_.Name -like "COPYING*" -or
            $_.Name -like "NOTICE*"
        } |
        Copy-Item -Destination $TargetDir -Force
}

# 1. BOSL2
$Bosl2Target = Join-Path $LibsDir "BOSL2"
if (-not (Test-Path (Join-Path $Bosl2Target "std.scad"))) {
    Write-Host "Downloading BOSL2..." -ForegroundColor Cyan
    $tmpZip = Join-Path $env:TEMP "bosl2.zip"
    $tmpExtract = Join-Path $env:TEMP "bosl2-extract"
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Invoke-WebRequest -Uri "https://github.com/BelfrySCAD/BOSL2/archive/refs/heads/master.zip" -OutFile $tmpZip -UseBasicParsing
    Expand-Archive -Path $tmpZip -DestinationPath $tmpExtract -Force
    $extractedDir = Get-ChildItem $tmpExtract | Select-Object -First 1
    Copy-LibraryFiles -SourceDir $extractedDir.FullName -TargetDir $Bosl2Target
    Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Write-Host "BOSL2 installed to $Bosl2Target" -ForegroundColor Green
} else {
    Write-Host "BOSL2 already present." -ForegroundColor DarkGray
}

# 2. MCAD
$McadTarget = Join-Path $LibsDir "MCAD"
if (-not (Test-Path (Join-Path $McadTarget "involute_gears.scad"))) {
    Write-Host "Downloading MCAD..." -ForegroundColor Cyan
    $tmpZip = Join-Path $env:TEMP "mcad.zip"
    $tmpExtract = Join-Path $env:TEMP "mcad-extract"
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Invoke-WebRequest -Uri "https://github.com/openscad/MCAD/archive/refs/heads/master.zip" -OutFile $tmpZip -UseBasicParsing
    Expand-Archive -Path $tmpZip -DestinationPath $tmpExtract -Force
    $extractedDir = Get-ChildItem $tmpExtract | Select-Object -First 1
    Copy-LibraryFiles -SourceDir $extractedDir.FullName -TargetDir $McadTarget
    $bitmapDir = Join-Path $extractedDir.FullName "bitmap"
    if (Test-Path $bitmapDir) {
        Copy-Item -Path $bitmapDir -Destination $McadTarget -Recurse -Force
    }
    Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Write-Host "MCAD installed to $McadTarget" -ForegroundColor Green
} else {
    Write-Host "MCAD already present." -ForegroundColor DarkGray
}

# 2b. NopSCADlib (lean copy: core, vitamins, printed, utils, top-level *.scad)
$NopTarget = Join-Path $LibsDir "NopSCADlib"
if (-not (Test-Path (Join-Path $NopTarget "lib.scad"))) {
    Write-Host "Downloading NopSCADlib..." -ForegroundColor Cyan
    $tmpZip = Join-Path $env:TEMP "nopscadlib.zip"
    $tmpExtract = Join-Path $env:TEMP "nopscadlib-extract"
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Invoke-WebRequest -Uri "https://github.com/nophead/NopSCADlib/archive/refs/heads/master.zip" -OutFile $tmpZip -UseBasicParsing
    Expand-Archive -Path $tmpZip -DestinationPath $tmpExtract -Force
    $extractedDir = Get-ChildItem $tmpExtract | Select-Object -First 1
    Copy-LibraryFiles -SourceDir $extractedDir.FullName -TargetDir $NopTarget
    foreach ($sub in @("core", "vitamins", "printed", "utils")) {
        $subPath = Join-Path $extractedDir.FullName $sub
        if (Test-Path $subPath) {
            Copy-Item -Path $subPath -Destination $NopTarget -Recurse -Force
        }
    }
    Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Write-Host "NopSCADlib installed to $NopTarget" -ForegroundColor Green
} else {
    Write-Host "NopSCADlib already present." -ForegroundColor DarkGray
}

# 2c. Round-Anything
$RoundTarget = Join-Path $LibsDir "Round-Anything"
if (-not (Test-Path (Join-Path $RoundTarget "polyround.scad"))) {
    Write-Host "Downloading Round-Anything..." -ForegroundColor Cyan
    $tmpZip = Join-Path $env:TEMP "round-anything.zip"
    $tmpExtract = Join-Path $env:TEMP "round-anything-extract"
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Invoke-WebRequest -Uri "https://github.com/Irev-Dev/Round-Anything/archive/refs/heads/master.zip" -OutFile $tmpZip -UseBasicParsing
    Expand-Archive -Path $tmpZip -DestinationPath $tmpExtract -Force
    $extractedDir = Get-ChildItem $tmpExtract | Select-Object -First 1
    Copy-LibraryFiles -SourceDir $extractedDir.FullName -TargetDir $RoundTarget
    Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Write-Host "Round-Anything installed to $RoundTarget" -ForegroundColor Green
} else {
    Write-Host "Round-Anything already present." -ForegroundColor DarkGray
}

# 2d. threads-scad
$ThreadsTarget = Join-Path $LibsDir "threads-scad"
if (-not (Test-Path (Join-Path $ThreadsTarget "threads.scad"))) {
    Write-Host "Downloading threads-scad..." -ForegroundColor Cyan
    $tmpZip = Join-Path $env:TEMP "threads-scad.zip"
    $tmpExtract = Join-Path $env:TEMP "threads-scad-extract"
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Invoke-WebRequest -Uri "https://github.com/rcolyer/threads-scad/archive/refs/heads/master.zip" -OutFile $tmpZip -UseBasicParsing
    Expand-Archive -Path $tmpZip -DestinationPath $tmpExtract -Force
    $extractedDir = Get-ChildItem $tmpExtract | Select-Object -First 1
    Copy-LibraryFiles -SourceDir $extractedDir.FullName -TargetDir $ThreadsTarget
    Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $tmpExtract -ErrorAction SilentlyContinue
    Write-Host "threads-scad installed to $ThreadsTarget" -ForegroundColor Green
} else {
    Write-Host "threads-scad already present." -ForegroundColor DarkGray
}

# 3. Liberation Sans TTF Fonts (bundled for text() support)
$SansRegular = Join-Path $FontsDir "LiberationSans-Regular.ttf"
if (-not (Test-Path $SansRegular)) {
    Write-Host "Downloading Noto Sans fonts..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/notofonts/noto-fonts/main/hinted/ttf/NotoSans/NotoSans-Regular.ttf" -OutFile (Join-Path $FontsDir "NotoSans-Regular.ttf") -UseBasicParsing
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/notofonts/noto-fonts/main/hinted/ttf/NotoSans/NotoSans-Bold.ttf" -OutFile (Join-Path $FontsDir "NotoSans-Bold.ttf") -UseBasicParsing
    Copy-Item -Path (Join-Path $FontsDir "NotoSans-Regular.ttf") -Destination $SansRegular -Force
    Write-Host "Fonts installed to $FontsDir" -ForegroundColor Green
} else {
    Write-Host "Fonts already present." -ForegroundColor DarkGray
}

# 4. Generate fonts.conf for ADB benchmark (App generates its own runtime fonts.conf with absolute filesDir)
$FontsConf = @"
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <dir>/data/local/tmp/scadforge-bench/fonts</dir>
  <dir>/system/fonts</dir>
  <cachedir>/data/local/tmp/scadforge-bench/fontcache</cachedir>
</fontconfig>
"@
Set-Content -Path (Join-Path $FontsDir "fonts.conf") -Value $FontsConf -Encoding UTF8

# 5. Mirror benchmark models into app/src/main/assets/samples/
if (Test-Path $ModelsDir) {
    Copy-Item -Path (Join-Path $ModelsDir "*.scad") -Destination $SamplesDir -Force
    Write-Host "Mirrored benchmark models to $SamplesDir" -ForegroundColor Green
}
