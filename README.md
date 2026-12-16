# FFForgeCAD Native Engine (`libopenscad_cli.so`)

Public **GPLv3 Corresponding Source & Reproducible Android NDK Cross-Compilation Toolchain** for the native `arm64-v8a` OpenSCAD engine (`libopenscad_cli.so`) bundled as an isolated subprocess in **FFForgeCAD** (`com.ahmlabs.ffforgecad`).

---

## Rebuilding `libopenscad_cli.so` (`arm64-v8a`)

### Prerequisites
- Docker Desktop (Linux containers)
- PowerShell 5.1+ (Windows) or Bash

### Build Command

```powershell
.\build-engine.ps1
```

This builds the Docker image from `Dockerfile` (Android **NDK r27c**, API level 26, `arm64-v8a`), downloads and cross-compiles all upstream dependencies (`scripts/build-deps.sh`), compiles OpenSCAD with `--backend=manifold` (`scripts/build-openscad.sh`), and outputs the stripped `libopenscad_cli.so` + `libc++_shared.so` aligned with `-Wl,-z,max-page-size=16384` (Android 15 16 KB page-size compatible).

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

See [`fetch-libraries.ps1`](./fetch-libraries.ps1) and [`scripts/build-deps.sh`](./scripts/build-deps.sh) for exact upstream fetch URLs and build flags.
