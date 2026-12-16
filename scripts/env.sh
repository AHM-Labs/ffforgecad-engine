#!/usr/bin/env bash
set -euo pipefail

export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-/opt/android-ndk}"
export ANDROID_ABI="arm64-v8a"
export ANDROID_API="26"
export TARGET_TRIPLE="aarch64-linux-android"
export PREFIX="/opt/android-arm64"

export NDK_TOOLCHAIN="${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/linux-x86_64"
export SYSROOT="${NDK_TOOLCHAIN}/sysroot"

export CC="${NDK_TOOLCHAIN}/bin/${TARGET_TRIPLE}${ANDROID_API}-clang"
export CXX="${NDK_TOOLCHAIN}/bin/${TARGET_TRIPLE}${ANDROID_API}-clang++"
export AR="${NDK_TOOLCHAIN}/bin/llvm-ar"
export RANLIB="${NDK_TOOLCHAIN}/bin/llvm-ranlib"
export STRIP="${NDK_TOOLCHAIN}/bin/llvm-strip"
export NM="${NDK_TOOLCHAIN}/bin/llvm-nm"
export READELF="${NDK_TOOLCHAIN}/bin/llvm-readelf"

export CFLAGS="-O3 -DNDEBUG -fPIC -D__ANDROID_API__=${ANDROID_API}"
export CXXFLAGS="-O3 -DNDEBUG -fPIC -D__ANDROID_API__=${ANDROID_API}"
export LDFLAGS="-L${PREFIX}/lib"
export CPPFLAGS="-I${PREFIX}/include"

export PKG_CONFIG_LIBDIR="${PREFIX}/lib/pkgconfig:${PREFIX}/share/pkgconfig"
export PKG_CONFIG_PATH="${PKG_CONFIG_LIBDIR}"
export PKG_CONFIG_SYSROOT_DIR=""

export CMAKE_TOOLCHAIN_FILE="${ANDROID_NDK_HOME}/build/cmake/android.toolchain.cmake"
export NPROC="$(nproc)"

mkdir -p "${PREFIX}/lib/pkgconfig" "${PREFIX}/include" "${PREFIX}/bin"

# Android NDK sysroot ships zlib without a .pc file; provide one for pkg-config consumers (e.g. lib3mf)
if [ ! -f "${PREFIX}/lib/pkgconfig/zlib.pc" ]; then
  cat > "${PREFIX}/lib/pkgconfig/zlib.pc" <<EOF
prefix=${SYSROOT}/usr
includedir=${SYSROOT}/usr/include
libdir=${SYSROOT}/usr/lib/${TARGET_TRIPLE}/${ANDROID_API}

Name: zlib
Description: zlib compression library
Version: 1.3.1
Libs: -lz
Cflags:
EOF
fi
