# FFForgeCAD Native Engine (`libopenscad_cli.so`)

Public **GPLv3 Corresponding Source & Reproducible Android NDK Cross-Compilation Toolchain** for the native `arm64-v8a` OpenSCAD engine (`libopenscad_cli.so`) used by **[FFForgeCAD](https://ffforgecad.ahm-labs.com)** (`com.ahmlabs.ffforgecad`).

Anyone is free to build, fork, inspect, or embed this engine under the **GNU General Public License v3.0 or later** ([`LICENSE`](./LICENSE)). We plan to keep this repository updated alongside upstream OpenSCAD releases with `-DEXPERIMENTAL=ON` (`--backend=manifold --enable=roof`) enabled wherever supported.

---

## Highlights

- **Headless Native `arm64-v8a` Binary (`libopenscad_cli.so`)**: Cross-compiled with **Android NDK r27c** (`API 26+`), **Manifold** geometry kernel, **oneTBB** multi-threading, **Clipper2**, **CGAL 5.6.2**, **GMP / MPFR**, **FreeType / HarfBuzz / Fontconfig**, **lib3mf**, and **OpenSSL 3.3.2**.
- **Experimental Features Enabled**: Built with `-DEXPERIMENTAL=ON` so `roof()` and Manifold improvements work out of the box.
- **Android 15+ 16 KB Page-Size Compatible**: Linked with `-Wl,-z,max-page-size=16384`.
- **Zero WebAssembly / Browser Sandbox Overhead**: Runs directly as a native ARM64 process on Android, delivering desktop-class Manifold CSG performance.
- **Reproducible Desktop-vs-Android Parity Suite**: Includes [`tests/run-parity-tests.ps1`](./tests/run-parity-tests.ps1) and [`tests/run-parity-tests.sh`](./tests/run-parity-tests.sh) to verify exact triangle counts and 3D bounding boxes against upstream desktop OpenSCAD.

---

## Quick Start: Building `libopenscad_cli.so`

### Prerequisites
- Docker Desktop / Docker Engine (Linux containers)
- PowerShell 5.1+ (Windows) or Bash (Linux / macOS)

### Windows (PowerShell)

```powershell
.\build-engine.ps1
```

Optional flags:
```powershell
.\build-engine.ps1 -OutDir .\dist\arm64-v8a -OpenScadRef master -NoCache
```

### Linux / macOS (Bash)

```bash
chmod +x build-engine.sh
./build-engine.sh
```

Optional flags:
```bash
./build-engine.sh --out-dir ./dist/arm64-v8a --openscad-ref master --no-cache
```

Outputs are written to `dist/arm64-v8a/`:
- `libopenscad_cli.so` (~15.2 MB stripped `ELF64 AArch64`)
- `libc++_shared.so`

To also fetch the bundled OpenSCAD libraries (`BOSL2`, `MCAD`, `NopSCADlib`, `Round-Anything`, `threads-scad`), run:
```powershell
.\fetch-libraries.ps1
```

---

## Android Integration Guide

1. Copy `dist/arm64-v8a/libopenscad_cli.so` and `dist/arm64-v8a/libc++_shared.so` into your Android module's `src/main/jniLibs/arm64-v8a/` directory.
   Android automatically extracts `jniLibs` into `context.applicationInfo.nativeLibraryDir` with executable permissions (`W^X` compliant on Android 10+).
2. Invoke `libopenscad_cli.so` from Kotlin/Java via `ProcessBuilder` as an isolated subprocess:

```kotlin
val libDir = context.applicationInfo.nativeLibraryDir
val binary = File(libDir, "libopenscad_cli.so").absolutePath

val pb = ProcessBuilder(
    binary,
    "--backend=manifold",
    "--enable=roof",
    "-o", output3mf.absolutePath,
    inputScad.absolutePath
)
pb.environment()["LD_LIBRARY_PATH"] = libDir
pb.environment()["OPENSCADPATH"] = bundledLibrariesDir.absolutePath
pb.environment()["FONTCONFIG_FILE"] = fontconfigConf.absolutePath
pb.environment()["HOME"] = workDir.absolutePath
pb.environment()["TMPDIR"] = cacheDir.absolutePath
```

---

## Desktop-vs-Android Parity Test Suite

The [`tests/`](./tests) directory verifies geometric parity between **Desktop OpenSCAD** and **`libopenscad_cli.so` on Android** across 7 deterministic cases (`01_csg_boolean.scad` through `07_menger_mini.scad`, covering CSG booleans, twisted `linear_extrude`, `rotate_extrude`, `offset`, `hull`, 2D `minkowski`, experimental `roof()`, multi-color `.3mf` export, `-D` customizer overrides, and a Level-2 Menger sponge).

Run on Windows:
```powershell
.\tests\run-parity-tests.ps1 -DeviceSerial <adb-serial>
```
Run on Linux / macOS:
```bash
DEVICE_SERIAL=<adb-serial> ./tests/run-parity-tests.sh
```
*(Pass `-LocalBinaryDir .\dist\arm64-v8a` / `LOCAL_BINARY_DIR=./dist/arm64-v8a` to test a freshly compiled binary directly via `/data/local/tmp` without installing an APK.)*

### Verified Parity Results (`OpenSCAD Nightly 2026.02.13` Ryzen 9 9955HX vs. `Galaxy Z Fold7 SM-F966B`)

| Test Case | Triangles (Android / Desktop) | Max BBox Delta | Desktop Time | Android Time | Status |
| :--- | ---: | ---: | ---: | ---: | :--- |
| `01_csg_boolean` | `888 / 888` | `0 mm` | 111 ms | **40 ms** | **PASS** |
| `02_extrude_offset` | `7204 / 7204` | `0 mm` | 126 ms | **92 ms** | **PASS** |
| `03_hull_minkowski` | `1272 / 1272` | `0 mm` | 109 ms | **32 ms** | **PASS** |
| `04_experimental_roof` | `136 / 136` | `0 mm` | 103 ms | **29 ms** | **PASS** |
| `05_multicolor_3mf` | `1236 / 1236` | `0 mm` | 128 ms | **87 ms** | **PASS** |
| `06_customizer_override` | `176 / 176` | `0 mm` | 108 ms | **32 ms** | **PASS** |
| `07_menger_mini` | `4800 / 4800` | `0 mm` | 158 ms | **116 ms** | **PASS** |

---

## Real-World Community Benchmarks

Measured end-to-end (`--backend=manifold --enable=roof -o out.3mf`) on **AMD Ryzen 9 9955HX** vs. **Samsung Galaxy Z Fold7 (`SM-F966B`, Snapdragon 8 Elite)**:

| Benchmark Model | Source | Triangles | Desktop | Android |
| :--- | :--- | ---: | ---: | ---: |
| `scalemail.scad` | `kintel/openscad-benchmark` | 39,768 | 647 ms | **484 ms** |
| `chainmail.scad` | `kintel/openscad-benchmark` | 224,200 | 1,177 ms | **1,102 ms** |
| `bosl2_wiki_trefoil.scad` | BOSL2 `rounding.scad` Ex. 14 | 52,570 | 6,400 ms | **6,185 ms** *(1.04 s engine)* |
| `10_twisted_lattice_vase.scad` | FFForgeCAD showcase | 221,180 | 685 ms | **987 ms** |
| `menger.scad` (Level 3) | `kintel/openscad-benchmark` | 394,636 | 4,506 ms | **6,610 ms** |
| `smoothed-cup.scad` | 3D `minkowski()` (CGAL fallback) | 8,972 | 3,653 ms | 11,738 ms |

*Note: Manifold-accelerated CSG and high-poly meshes run at near-desktop speed on ARM64; operations that fall back to single-threaded CGAL exact arithmetic (such as 3D `minkowski()` / `offset3d()`) remain slower on mobile.*

---

## Upstream Components & Licenses

| Component | Version / Source | License |
| :--- | :--- | :--- |
| **OpenSCAD** | [openscad/openscad](https://github.com/openscad/openscad) | GPLv2+ |
| **CGAL** | 5.6.2 ([CGAL/cgal](https://github.com/CGAL/cgal)) | GPLv3+ / LGPLv3+ |
| **GMP / MPFR** | 6.3.0 / 4.2.1 (GNU) | LGPLv3 / GPLv2+ |
| **Manifold** | [elalish/manifold](https://github.com/elalish/manifold) | Apache-2.0 |
| **oneTBB** | [oneapi-src/oneTBB](https://github.com/oneapi-src/oneTBB) | Apache-2.0 |
| **Clipper2** | [AngusJohnson/Clipper2](https://github.com/AngusJohnson/Clipper2) | BSL-1.0 |
| **lib3mf** | [3MFConsortium/lib3mf](https://github.com/3MFConsortium/lib3mf) | BSD-2-Clause |
| **FreeType / HarfBuzz / Fontconfig / OpenSSL** | Upstream releases | FTL/GPLv2 / MIT / MIT / Apache-2.0 |
| **BOSL2** | [BelfrySCAD/BOSL2](https://github.com/BelfrySCAD/BOSL2) | BSD-2-Clause |
| **MCAD** | [openscad/MCAD](https://github.com/openscad/MCAD) | LGPL-2.1 |
| **NopSCADlib** | [nophead/NopSCADlib](https://github.com/nophead/NopSCADlib) | GPLv3 |
| **Round-Anything** | [Irev-Dev/Round-Anything](https://github.com/Irev-Dev/Round-Anything) | MIT |
| **threads-scad** | [rcolyer/threads-scad](https://github.com/rcolyer/threads-scad) | MIT |

See [`LICENSE`](./LICENSE) and [`NOTICE.md`](./NOTICE.md) for full licensing details, and visit **[ffforgecad.ahm-labs.com](https://ffforgecad.ahm-labs.com)** for the FFForgeCAD Android app, docs, and early access.
