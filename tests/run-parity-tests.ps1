param(
    [string]$DesktopOpenScad = "",
    [string]$AdbPath = "",
    [string]$DeviceSerial = "",
    [string]$PackageName = "com.ahmlabs.ffforgecad",
    [string]$LocalBinaryDir = ""
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

$TestsDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$CasesDir = Join-Path $TestsDir "cases"
$OutDir = Join-Path $TestsDir "out"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# Locate Desktop OpenSCAD
if ([string]::IsNullOrWhiteSpace($DesktopOpenScad)) {
    $candidates = @(
        "C:\Program Files\OpenSCAD (Nightly)\openscad.com",
        "C:\Program Files\OpenSCAD\openscad.com",
        "C:\Program Files (x86)\OpenSCAD\openscad.com"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { $DesktopOpenScad = $c; break }
    }
    if ([string]::IsNullOrWhiteSpace($DesktopOpenScad)) {
        $cmd = Get-Command openscad -ErrorAction SilentlyContinue
        if ($cmd) { $DesktopOpenScad = $cmd.Source }
    }
}
if ([string]::IsNullOrWhiteSpace($DesktopOpenScad) -or -not (Test-Path $DesktopOpenScad)) {
    throw "Desktop OpenSCAD not found. Pass -DesktopOpenScad <path>."
}

# Locate ADB
if ([string]::IsNullOrWhiteSpace($AdbPath)) {
    if (-not [string]::IsNullOrWhiteSpace($env:ANDROID_HOME)) {
        $sdkAdb = Join-Path $env:ANDROID_HOME "platform-tools\adb.exe"
        if (Test-Path $sdkAdb) { $AdbPath = $sdkAdb }
    }
    if ([string]::IsNullOrWhiteSpace($AdbPath)) {
        $cmd = Get-Command adb -ErrorAction SilentlyContinue
        if ($cmd) { $AdbPath = $cmd.Source }
    }
}
if ([string]::IsNullOrWhiteSpace($AdbPath) -or -not (Test-Path $AdbPath)) {
    throw "adb not found. Pass -AdbPath <path>."
}

$adbBase = @()
if (-not [string]::IsNullOrWhiteSpace($DeviceSerial)) {
    $adbBase = @("-s", $DeviceSerial)
}

function Invoke-Adb {
    param([string[]]$AdbArgs)
    $all = $adbBase + $AdbArgs
    & $AdbPath @all
}

function Parse-MeshMetrics {
    param([string]$FilePath)
    $ext = [System.IO.Path]::GetExtension($FilePath).ToLowerInvariant()
    if ($ext -eq ".stl") {
        $bytes = [System.IO.File]::ReadAllBytes($FilePath)
        if ($bytes.Length -lt 84) { throw "Invalid STL file ($($bytes.Length) bytes): $FilePath" }
        $triCount = [BitConverter]::ToUInt32($bytes, 80)
        $minX = [double]::PositiveInfinity; $maxX = [double]::NegativeInfinity
        $minY = [double]::PositiveInfinity; $maxY = [double]::NegativeInfinity
        $minZ = [double]::PositiveInfinity; $maxZ = [double]::NegativeInfinity

        if ((84 + 50 * [long]$triCount) -eq $bytes.Length) {
            # Binary STL
            $offset = 84
            for ($i = 0; $i -lt $triCount; $i++) {
                $vOff = $offset + 12
                for ($v = 0; $v -lt 3; $v++) {
                    $x = [BitConverter]::ToSingle($bytes, $vOff)
                    $y = [BitConverter]::ToSingle($bytes, $vOff + 4)
                    $z = [BitConverter]::ToSingle($bytes, $vOff + 8)
                    if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
                    if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
                    if ($z -lt $minZ) { $minZ = $z }; if ($z -gt $maxZ) { $maxZ = $z }
                    $vOff += 12
                }
                $offset += 50
            }
            return @{
                Triangles = [int]$triCount
                BBox = @($minX, $maxX, $minY, $maxY, $minZ, $maxZ)
            }
        } else {
            # ASCII STL
            $lines = [System.IO.File]::ReadLines($FilePath)
            $tris = 0
            $inv = [System.Globalization.CultureInfo]::InvariantCulture
            foreach ($line in $lines) {
                $t = $line.Trim()
                if ($t.StartsWith("facet normal")) {
                    $tris++
                } elseif ($t.StartsWith("vertex ")) {
                    $parts = $t.Split([char[]]@(' ', "`t"), [System.StringSplitOptions]::RemoveEmptyEntries)
                    if ($parts.Length -ge 4) {
                        $x = [double]::Parse($parts[1], $inv)
                        $y = [double]::Parse($parts[2], $inv)
                        $z = [double]::Parse($parts[3], $inv)
                        if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
                        if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
                        if ($z -lt $minZ) { $minZ = $z }; if ($z -gt $maxZ) { $maxZ = $z }
                    }
                }
            }
            return @{
                Triangles = $tris
                BBox = @($minX, $maxX, $minY, $maxY, $minZ, $maxZ)
            }
        }
    } elseif ($ext -eq ".3mf") {
        $zip = [System.IO.Compression.ZipFile]::OpenRead($FilePath)
        try {
            $entry = $zip.Entries | Where-Object { $_.FullName -match '3dmodel\.model$' } | Select-Object -First 1
            if (-not $entry) { throw "Missing 3dmodel.model inside 3MF: $FilePath" }
            $sr = New-Object System.IO.StreamReader($entry.Open())
            $xmlText = $sr.ReadToEnd()
            $sr.Close()
            [xml]$doc = $xmlText
            $nsMgr = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
            $nsMgr.AddNamespace("m", "http://schemas.microsoft.com/3dmanufacturing/core/2015/02")
            $verts = $doc.SelectNodes("//m:vertex", $nsMgr)
            $tris = $doc.SelectNodes("//m:triangle", $nsMgr)
            $minX = [double]::PositiveInfinity; $maxX = [double]::NegativeInfinity
            $minY = [double]::PositiveInfinity; $maxY = [double]::NegativeInfinity
            $minZ = [double]::PositiveInfinity; $maxZ = [double]::NegativeInfinity
            foreach ($v in $verts) {
                $x = [double]$v.GetAttribute("x")
                $y = [double]$v.GetAttribute("y")
                $z = [double]$v.GetAttribute("z")
                if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
                if ($z -lt $minZ) { $minZ = $z }; if ($z -gt $maxZ) { $maxZ = $z }
            }
            return @{
                Triangles = $tris.Count
                BBox = @($minX, $maxX, $minY, $maxY, $minZ, $maxZ)
            }
        } finally {
            $zip.Dispose()
        }
    } else {
        throw "Unsupported mesh extension: $ext"
    }
}

# Resolve Android execution mode
$useLocalTmp = -not [string]::IsNullOrWhiteSpace($LocalBinaryDir)
$androidLibDir = ""
$androidBin = ""
if ($useLocalTmp) {
    $remoteBinDir = "/data/local/tmp/ffforgecad-parity-bin"
    Invoke-Adb @("shell", "rm -rf $remoteBinDir && mkdir -p $remoteBinDir") | Out-Null
    Invoke-Adb @("push", (Join-Path $LocalBinaryDir "libopenscad_cli.so"), "$remoteBinDir/libopenscad_cli.so") | Out-Null
    Invoke-Adb @("push", (Join-Path $LocalBinaryDir "libc++_shared.so"), "$remoteBinDir/libc++_shared.so") | Out-Null
    Invoke-Adb @("shell", "chmod +x $remoteBinDir/libopenscad_cli.so") | Out-Null
    $androidLibDir = $remoteBinDir
    $androidBin = "$remoteBinDir/libopenscad_cli.so"
} else {
    $pmOut = (Invoke-Adb @("shell", "pm path $PackageName")).Trim()
    if ([string]::IsNullOrWhiteSpace($pmOut)) {
        throw "Package $PackageName not installed on device. Pass -LocalBinaryDir <path-to-arm64-v8a>."
    }
    $pkgPath = ($pmOut -split "`n")[0].Replace("package:", "").Trim()
    $baseDir = $pkgPath.Substring(0, $pkgPath.LastIndexOf("/"))
    $androidLibDir = "$baseDir/lib/arm64"
    $androidBin = "$androidLibDir/libopenscad_cli.so"
}

$cases = @(
    @{ Name = "01_csg_boolean"; File = "01_csg_boolean.scad"; Ext = ".stl"; ExtraArgs = @() },
    @{ Name = "02_extrude_offset"; File = "02_extrude_offset.scad"; Ext = ".stl"; ExtraArgs = @() },
    @{ Name = "03_hull_minkowski"; File = "03_hull_minkowski.scad"; Ext = ".stl"; ExtraArgs = @() },
    @{ Name = "04_experimental_roof"; File = "04_experimental_roof.scad"; Ext = ".stl"; ExtraArgs = @() },
    @{ Name = "05_multicolor_3mf"; File = "05_multicolor_3mf.scad"; Ext = ".3mf"; ExtraArgs = @() },
    @{ Name = "06_customizer_override"; File = "06_customizer_override.scad"; Ext = ".stl"; ExtraArgs = @("-D", "width=45", "-D", "height=22", "-D", "hole_d=10") },
    @{ Name = "07_menger_mini"; File = "07_menger_mini.scad"; Ext = ".stl"; ExtraArgs = @() }
)

$remoteWork = "/data/local/tmp/ffforgecad-parity"
Invoke-Adb @("shell", "rm -rf $remoteWork && mkdir -p $remoteWork/out") | Out-Null

$dtVer = (& $DesktopOpenScad --version 2>&1) -join " "
$andVer = (Invoke-Adb @("shell", "LD_LIBRARY_PATH=$androidLibDir $androidBin --version 2>&1")) -join " "
Write-Host "Desktop: $($dtVer.Trim())"
Write-Host "Android: $($andVer.Trim())"
Write-Host ""

$results = @()
$allPassed = $true

foreach ($c in $cases) {
    $inLocal = Join-Path $CasesDir $c.File
    $dtOut = Join-Path $OutDir ($c.Name + "_desktop" + $c.Ext)
    $andOut = Join-Path $OutDir ($c.Name + "_android" + $c.Ext)
    $inRemote = "$remoteWork/$($c.File)"
    $outRemote = "$remoteWork/out/$($c.Name)$($c.Ext)"

    # Desktop render
    $dtArgs = @("--backend=manifold", "--enable=roof") + $c.ExtraArgs + @("-o", $dtOut, $inLocal)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $null = & $DesktopOpenScad @dtArgs 2>&1
    $dtRc = $LASTEXITCODE
    $sw.Stop()
    $dtMs = $sw.ElapsedMilliseconds

    # Android render
    Invoke-Adb @("push", $inLocal, $inRemote) | Out-Null
    $extraJoined = if ($c.ExtraArgs.Count -gt 0) { ($c.ExtraArgs -join " ") } else { "" }
    $andCmd = "LD_LIBRARY_PATH=$androidLibDir TMPDIR=$remoteWork $androidBin --backend=manifold --enable=roof $extraJoined -o $outRemote $inRemote"
    $andOutLog = Invoke-Adb @("shell", "S=`$(date +%s%3N); $andCmd >/dev/null 2>&1; RC=`$?; E=`$(date +%s%3N); echo RC=`$RC MS=`$((E - S))")
    $andRc = 1; $andMs = -1
    if ($andOutLog -match "RC=(\d+)\s+MS=(\d+)") {
        $andRc = [int]$Matches[1]
        $andMs = [int]$Matches[2]
    }
    Invoke-Adb @("pull", $outRemote, $andOut) | Out-Null

    $status = "FAIL"
    $dtTris = 0; $andTris = 0; $bboxDiff = 999.0
    if ($dtRc -eq 0 -and $andRc -eq 0 -and (Test-Path $dtOut) -and (Test-Path $andOut)) {
        $mDt = Parse-MeshMetrics $dtOut
        $mAnd = Parse-MeshMetrics $andOut
        $dtTris = $mDt.Triangles
        $andTris = $mAnd.Triangles
        $maxDelta = 0.0
        for ($k = 0; $k -lt 6; $k++) {
            $d = [math]::Abs($mDt.BBox[$k] - $mAnd.BBox[$k])
            if ($d -gt $maxDelta) { $maxDelta = $d }
        }
        $bboxDiff = [math]::Round($maxDelta, 4)
        if ($dtTris -gt 0 -and $dtTris -eq $andTris -and $bboxDiff -le 0.05) {
            $status = "PASS"
        }
    }
    if ($status -ne "PASS") { $allPassed = $false }

    $results += [PSCustomObject]@{
        Case = $c.Name
        Status = $status
        Triangles = "$andTris / $dtTris"
        BBoxMaxDeltaMm = $bboxDiff
        DesktopMs = $dtMs
        AndroidMs = $andMs
    }
}

Invoke-Adb @("shell", "rm -rf $remoteWork") | Out-Null
if ($useLocalTmp) { Invoke-Adb @("shell", "rm -rf $remoteBinDir") | Out-Null }

$results | Format-Table -AutoSize
$passCount = ($results | Where-Object { $_.Status -eq "PASS" }).Count
Write-Host "Summary: $passCount / $($results.Count) parity checks PASSED"
if (-not $allPassed) { exit 1 }
