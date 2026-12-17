#!/usr/bin/env bash
set -euo pipefail

source /build/scripts/env.sh

SRC_DIR="/build/src"
OUT_DIR="/out"
mkdir -p "${SRC_DIR}" "${OUT_DIR}"
cd "${SRC_DIR}"

OPENSCAD_REF="${OPENSCAD_REF:-bd45a510d17b4e9ea9598e0217e0420011f81b2a}"
echo "=== Cloning OpenSCAD (${OPENSCAD_REF}, with Manifold & Clipper2 submodules) ==="
if [ ! -d openscad ]; then
  git clone --depth 1 --branch "${OPENSCAD_REF}" --recurse-submodules --shallow-submodules \
    https://github.com/openscad/openscad.git openscad 2>/dev/null || {
    git clone https://github.com/openscad/openscad.git openscad
    git -C openscad checkout "${OPENSCAD_REF}"
    git -C openscad submodule update --init --recursive --depth 1
  }
fi

cd openscad

# Apply any patches in /build/patches if present
if compgen -G "/build/patches/*.patch" > /dev/null; then
  for p in /build/patches/*.patch; do
    echo "Applying patch: $p"
    git apply "$p"
  done
fi

echo "=== Configuring OpenSCAD (Headless / NULLGL / Manifold-only / arm64-v8a) ==="
cmake -S . -B build-android -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="${CMAKE_TOOLCHAIN_FILE}" \
  -DANDROID_ABI="${ANDROID_ABI}" \
  -DANDROID_PLATFORM="android-${ANDROID_API}" \
  -DANDROID_STL=c++_shared \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="${PREFIX}" \
  -DCMAKE_FIND_ROOT_PATH="${PREFIX}" \
  -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=BOTH \
  -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=BOTH \
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=BOTH \
  -DCMAKE_C_FLAGS="-O3 -DNDEBUG -fPIC -I${PREFIX}/include" \
  -DCMAKE_CXX_FLAGS="-O3 -DNDEBUG -fPIC -I${PREFIX}/include" \
  -DCMAKE_EXE_LINKER_FLAGS="-L${PREFIX}/lib -Wl,-z,max-page-size=16384 -lpng16 -lexpat -liconv -lpcre2-8 -lffi -lz -lm" \
  -DNULLGL=ON \
  -DHEADLESS=ON \
  -DENABLE_CGAL=ON \
  -DENABLE_MANIFOLD=ON \
  -DEXPERIMENTAL=ON \
  -DUSE_BUILTIN_MANIFOLD=ON \
  -DUSE_BUILTIN_CLIPPER2=ON \
  -DMANIFOLD_PAR=TBB \
  -DUSE_MIMALLOC=OFF \
  -DENABLE_CAIRO=OFF \
  -DENABLE_SPNAV=OFF \
  -DENABLE_HIDAPI=OFF \
  -DENABLE_PYTHON=OFF \
  -DENABLE_TESTS=OFF \
  -DINFO=ON

echo "=== Building OpenSCAD ==="
cmake --build build-android --target OpenSCADExe -j"${NPROC}"

# Locate compiled binary (OpenSCAD names it 'openscad' or 'OpenSCADExe')
BIN_PATH=""
for candidate in build-android/openscad build-android/OpenSCADExe; do
  if [ -f "${candidate}" ]; then
    BIN_PATH="${candidate}"
    break
  fi
done

if [ -z "${BIN_PATH}" ]; then
  echo "ERROR: Could not find compiled OpenSCAD binary in build-android/" >&2
  ls -la build-android/
  exit 1
fi

cp "${BIN_PATH}" "${OUT_DIR}/libopenscad_cli.so"
"${STRIP}" --strip-unneeded "${OUT_DIR}/libopenscad_cli.so"

cp "${NDK_TOOLCHAIN}/sysroot/usr/lib/${TARGET_TRIPLE}/libc++_shared.so" "${OUT_DIR}/libc++_shared.so"

echo "=== Verifying ELF & dynamic dependencies ==="
"${READELF}" -h "${OUT_DIR}/libopenscad_cli.so" | grep -E "Machine|Class"
"${READELF}" -d "${OUT_DIR}/libopenscad_cli.so" | grep NEEDED
ls -lh "${OUT_DIR}"
