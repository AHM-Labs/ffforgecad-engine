# OpenSCAD Patches

Place any `*.patch` files in this directory to have `scripts/build-openscad.sh` automatically apply them via `git apply` before CMake configuration.

By default, upstream OpenSCAD compiles cleanly for `arm64-v8a` Android NDK r27c with `-DNULLGL=ON -DHEADLESS=ON` and requires no patches.
