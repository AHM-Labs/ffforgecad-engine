param(
    [switch]$NoCache
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
$JniLibsDir = Join-Path $RepoRoot "app\src\main\jniLibs\arm64-v8a"
$ImageTag = "scadforge-engine-builder:latest"

New-Item -ItemType Directory -Force -Path $JniLibsDir | Out-Null

Write-Host "=== Building Docker NDK image ($ImageTag) ===" -ForegroundColor Cyan
$dockerArgs = @("build", "-t", $ImageTag)
if ($NoCache) { $dockerArgs += "--no-cache" }
$dockerArgs += $ScriptDir

& docker @dockerArgs
if ($LASTEXITCODE -ne 0) {
    throw "Docker build failed with exit code $LASTEXITCODE"
}

Write-Host "=== Extracting arm64-v8a binaries to $JniLibsDir ===" -ForegroundColor Cyan
$containerId = (& docker create $ImageTag).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($containerId)) {
    throw "Failed to create temporary container from $ImageTag"
}

try {
    & docker cp "${containerId}:/out/libopenscad_cli.so" (Join-Path $JniLibsDir "libopenscad_cli.so")
    if ($LASTEXITCODE -ne 0) { throw "Failed to copy libopenscad_cli.so" }

    & docker cp "${containerId}:/out/libc++_shared.so" (Join-Path $JniLibsDir "libc++_shared.so")
    if ($LASTEXITCODE -ne 0) { throw "Failed to copy libc++_shared.so" }

    Write-Host "=== ELF Verification ===" -ForegroundColor Cyan
    & docker run --rm $ImageTag /bin/bash -c "/opt/android-ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf -d /out/libopenscad_cli.so | grep NEEDED"
}
finally {
    & docker rm -f $containerId | Out-Null
}

Write-Host "=== Output files ===" -ForegroundColor Green
Get-ChildItem $JniLibsDir | Select-Object Name, @{Name="SizeMB";Expression={[math]::Round($_.Length / 1MB, 2)}} | Format-Table -AutoSize
