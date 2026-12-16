param(
    [switch]$NoCache,
    [string]$OutDir = "",
    [string]$OpenScadRef = "master"
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Join-Path $ScriptDir "dist\arm64-v8a"
}
$ImageTag = "ffforgecad-engine-builder:latest"

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

Write-Host "=== Building Docker NDK image ($ImageTag, OPENSCAD_REF=$OpenScadRef) ===" -ForegroundColor Cyan
$dockerArgs = @("build", "--build-arg", "OPENSCAD_REF=$OpenScadRef", "-t", $ImageTag)
if ($NoCache) { $dockerArgs += "--no-cache" }
$dockerArgs += $ScriptDir

& docker @dockerArgs
if ($LASTEXITCODE -ne 0) {
    throw "Docker build failed with exit code $LASTEXITCODE"
}

Write-Host "=== Extracting arm64-v8a binaries to $OutDir ===" -ForegroundColor Cyan
$containerId = (& docker create $ImageTag).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($containerId)) {
    throw "Failed to create temporary container from $ImageTag"
}

try {
    & docker cp "${containerId}:/out/libopenscad_cli.so" (Join-Path $OutDir "libopenscad_cli.so")
    if ($LASTEXITCODE -ne 0) { throw "Failed to copy libopenscad_cli.so" }

    & docker cp "${containerId}:/out/libc++_shared.so" (Join-Path $OutDir "libc++_shared.so")
    if ($LASTEXITCODE -ne 0) { throw "Failed to copy libc++_shared.so" }

    Write-Host "=== ELF & 16 KB Page-Size Verification ===" -ForegroundColor Cyan
    & docker run --rm $ImageTag /bin/bash -c "/opt/android-ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf -d /out/libopenscad_cli.so | grep NEEDED; /opt/android-ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf -l /out/libopenscad_cli.so | grep -E 'LOAD|0x4000'"
}
finally {
    & docker rm -f $containerId | Out-Null
}

Write-Host "=== Output files ===" -ForegroundColor Green
Get-ChildItem $OutDir | Select-Object Name, @{Name="SizeMB";Expression={[math]::Round($_.Length / 1MB, 2)}} | Format-Table -AutoSize
