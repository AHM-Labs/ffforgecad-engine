#!/usr/bin/env bash
set -euo pipefail

source /build/scripts/env.sh

SRC_DIR="/build/src"
mkdir -p "${SRC_DIR}"
cd "${SRC_DIR}"

STAGE="${1:-all}"

# Common CMake args for Android arm64-v8a static libraries
CMAKE_ANDROID_ARGS=(
  -G Ninja
  -DCMAKE_TOOLCHAIN_FILE="${CMAKE_TOOLCHAIN_FILE}"
  -DANDROID_ABI="${ANDROID_ABI}"
  -DANDROID_PLATFORM="android-${ANDROID_API}"
  -DANDROID_STL=c++_shared
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX="${PREFIX}"
  -DCMAKE_PREFIX_PATH="${PREFIX}"
  -DCMAKE_FIND_ROOT_PATH="${PREFIX}"
  -DCMAKE_C_FLAGS="-O3 -DNDEBUG -fPIC -I${PREFIX}/include"
  -DCMAKE_CXX_FLAGS="-O3 -DNDEBUG -fPIC -I${PREFIX}/include"
  -DBUILD_SHARED_LIBS=OFF
)

# Write Meson cross file for arm64-v8a
cat > /build/meson-android-arm64.ini <<EOF
[binaries]
c = '${CC}'
cpp = '${CXX}'
ar = '${AR}'
strip = '${STRIP}'
pkg-config = 'pkg-config'

[host_machine]
system = 'android'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[built-in options]
c_args = ['-O3', '-DNDEBUG', '-fPIC', '-I${PREFIX}/include']
cpp_args = ['-O3', '-DNDEBUG', '-fPIC', '-I${PREFIX}/include']
c_link_args = ['-L${PREFIX}/lib']
cpp_link_args = ['-L${PREFIX}/lib']
default_library = 'static'
EOF

build_expat() {
  echo "=== Building expat ==="
  cd "${SRC_DIR}"
  curl -fsSL https://github.com/libexpat/libexpat/releases/download/R_2_6_4/expat-2.6.4.tar.xz -o expat.tar.xz
  tar -xf expat.tar.xz
  cmake -S expat-2.6.4 -B build-expat "${CMAKE_ANDROID_ARGS[@]}" \
    -DEXPAT_BUILD_DOCS=OFF -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_TOOLS=OFF -DEXPAT_SHARED_LIBS=OFF
  cmake --build build-expat -j"${NPROC}"
  cmake --install build-expat
  rm -rf expat.tar.xz expat-2.6.4 build-expat
}

build_libpng() {
  echo "=== Building libpng ==="
  cd "${SRC_DIR}"
  curl -fsSL https://downloads.sourceforge.net/project/libpng/libpng16/1.6.44/libpng-1.6.44.tar.xz -o libpng.tar.xz
  tar -xf libpng.tar.xz
  cmake -S libpng-1.6.44 -B build-libpng "${CMAKE_ANDROID_ARGS[@]}" \
    -DPNG_SHARED=OFF -DPNG_STATIC=ON -DPNG_TESTS=OFF -DPNG_TOOLS=OFF
  cmake --build build-libpng -j"${NPROC}"
  cmake --install build-libpng
  rm -rf libpng.tar.xz libpng-1.6.44 build-libpng
}

build_libxml2() {
  echo "=== Building libxml2 ==="
  cd "${SRC_DIR}"
  curl -fsSL https://download.gnome.org/sources/libxml2/2.13/libxml2-2.13.5.tar.xz -o libxml2.tar.xz
  tar -xf libxml2.tar.xz
  cmake -S libxml2-2.13.5 -B build-libxml2 "${CMAKE_ANDROID_ARGS[@]}" \
    -DLIBXML2_WITH_ICONV=OFF -DLIBXML2_WITH_LZMA=OFF -DLIBXML2_WITH_PYTHON=OFF \
    -DLIBXML2_WITH_TESTS=OFF -DLIBXML2_WITH_PROGRAMS=OFF -DLIBXML2_WITH_ZLIB=ON
  cmake --build build-libxml2 -j"${NPROC}"
  cmake --install build-libxml2
  rm -rf libxml2.tar.xz libxml2-2.13.5 build-libxml2
}

build_libzip() {
  echo "=== Building libzip ==="
  cd "${SRC_DIR}"
  curl -fsSL https://libzip.org/download/libzip-1.11.2.tar.xz -o libzip.tar.xz
  tar -xf libzip.tar.xz
  cmake -S libzip-1.11.2 -B build-libzip "${CMAKE_ANDROID_ARGS[@]}" \
    -DENABLE_COMMONCRYPTO=OFF -DENABLE_GNUTLS=OFF -DENABLE_MBEDTLS=OFF -DENABLE_OPENSSL=OFF \
    -DENABLE_BZIP2=OFF -DENABLE_LZMA=OFF -DENABLE_ZSTD=OFF \
    -DBUILD_TOOLS=OFF -DBUILD_REGRESS=OFF -DBUILD_EXAMPLES=OFF -DBUILD_DOC=OFF
  cmake --build build-libzip -j"${NPROC}"
  cmake --install build-libzip
  rm -rf libzip.tar.xz libzip-1.11.2 build-libzip
}

build_freetype_and_harfbuzz() {
  echo "=== Building freetype (pass 1) ==="
  cd "${SRC_DIR}"
  curl -fsSL https://download.savannah.gnu.org/releases/freetype/freetype-2.13.3.tar.xz -o freetype.tar.xz
  tar -xf freetype.tar.xz
  cmake -S freetype-2.13.3 -B build-ft1 "${CMAKE_ANDROID_ARGS[@]}" \
    -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_PNG=OFF -DFT_DISABLE_ZLIB=OFF
  cmake --build build-ft1 -j"${NPROC}"
  cmake --install build-ft1
  rm -rf build-ft1

  echo "=== Building harfbuzz ==="
  curl -fsSL https://github.com/harfbuzz/harfbuzz/releases/download/10.1.0/harfbuzz-10.1.0.tar.xz -o harfbuzz.tar.xz
  tar -xf harfbuzz.tar.xz
  cmake -S harfbuzz-10.1.0 -B build-hb "${CMAKE_ANDROID_ARGS[@]}" \
    -DHB_HAVE_FREETYPE=ON -DHB_HAVE_GLIB=OFF -DHB_HAVE_ICU=OFF -DHB_HAVE_GOBJECT=OFF -DHB_BUILD_SUBSET=OFF
  cmake --build build-hb -j"${NPROC}"
  cmake --install build-hb
  rm -rf harfbuzz.tar.xz harfbuzz-10.1.0 build-hb

  echo "=== Building freetype (pass 2 with harfbuzz) ==="
  cmake -S freetype-2.13.3 -B build-ft2 "${CMAKE_ANDROID_ARGS[@]}" \
    -DFT_REQUIRE_HARFBUZZ=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_PNG=OFF -DFT_DISABLE_ZLIB=OFF
  cmake --build build-ft2 -j"${NPROC}"
  cmake --install build-ft2
  rm -rf freetype.tar.xz freetype-2.13.3 build-ft2
}

build_fontconfig() {
  echo "=== Building fontconfig ==="
  cd "${SRC_DIR}"
  curl -fsSL https://www.freedesktop.org/software/fontconfig/release/fontconfig-2.15.0.tar.xz -o fontconfig.tar.xz
  tar -xf fontconfig.tar.xz
  meson setup build-fc fontconfig-2.15.0 \
    --cross-file /build/meson-android-arm64.ini \
    --prefix="${PREFIX}" \
    --libdir=lib \
    -Ddoc=disabled -Dtests=disabled -Dtools=disabled -Dnls=disabled
  ninja -C build-fc -j"${NPROC}"
  ninja -C build-fc install
  rm -rf fontconfig.tar.xz fontconfig-2.15.0 build-fc
}

build_glib() {
  echo "=== Building pcre2 ==="
  cd "${SRC_DIR}"
  curl -fsSL https://github.com/PCRE2Project/pcre2/releases/download/pcre2-10.44/pcre2-10.44.tar.bz2 -o pcre2.tar.bz2
  tar -xf pcre2.tar.bz2
  cmake -S pcre2-10.44 -B build-pcre2 "${CMAKE_ANDROID_ARGS[@]}" \
    -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=OFF
  cmake --build build-pcre2 -j"${NPROC}"
  cmake --install build-pcre2
  rm -rf pcre2.tar.bz2 pcre2-10.44 build-pcre2

  echo "=== Building libffi ==="
  curl -fsSL https://github.com/libffi/libffi/releases/download/v3.4.6/libffi-3.4.6.tar.gz -o libffi.tar.gz
  tar -xf libffi.tar.gz
  cd libffi-3.4.6
  ./configure --host="${TARGET_TRIPLE}" --prefix="${PREFIX}" --enable-static --disable-shared --disable-docs
  make -j"${NPROC}"
  make install
  cd "${SRC_DIR}"
  rm -rf libffi.tar.gz libffi-3.4.6

  echo "=== Building libiconv ==="
  curl -fsSL https://ftp.gnu.org/pub/gnu/libiconv/libiconv-1.17.tar.gz -o libiconv.tar.gz
  tar -xf libiconv.tar.gz
  cd libiconv-1.17
  ./configure --host="${TARGET_TRIPLE}" --prefix="${PREFIX}" --enable-static --disable-shared --disable-nls
  make -j"${NPROC}"
  make install
  cd "${SRC_DIR}"
  rm -rf libiconv.tar.gz libiconv-1.17

  echo "=== Building glib ==="
  curl -fsSL https://download.gnome.org/sources/glib/2.82/glib-2.82.4.tar.xz -o glib.tar.xz
  tar -xf glib.tar.xz
  meson setup build-glib glib-2.82.4 \
    --cross-file /build/meson-android-arm64.ini \
    --prefix="${PREFIX}" \
    --libdir=lib \
    -Dtests=false -Dglib_debug=disabled -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dselinux=disabled -Dxattr=false
  ninja -C build-glib -j"${NPROC}"
  ninja -C build-glib install
  rm -rf glib.tar.xz glib-2.82.4 build-glib
}

build_math_and_tbb() {
  echo "=== Building double-conversion ==="
  cd "${SRC_DIR}"
  curl -fsSL https://github.com/google/double-conversion/archive/refs/tags/v3.3.0.tar.gz -o dc.tar.gz
  tar -xf dc.tar.gz
  cmake -S double-conversion-3.3.0 -B build-dc "${CMAKE_ANDROID_ARGS[@]}" -DBUILD_TESTING=OFF
  cmake --build build-dc -j"${NPROC}"
  cmake --install build-dc
  rm -rf dc.tar.gz double-conversion-3.3.0 build-dc

  echo "=== Building eigen3 ==="
  curl -fsSL https://gitlab.com/libeigen/eigen/-/archive/3.4.0/eigen-3.4.0.tar.bz2 -o eigen.tar.bz2
  tar -xf eigen.tar.bz2
  cmake -S eigen-3.4.0 -B build-eigen "${CMAKE_ANDROID_ARGS[@]}" -DBUILD_TESTING=OFF -DEIGEN_BUILD_DOC=OFF
  cmake --build build-eigen -j"${NPROC}"
  cmake --install build-eigen
  rm -rf eigen.tar.bz2 eigen-3.4.0 build-eigen

  echo "=== Building oneTBB ==="
  curl -fsSL https://github.com/oneapi-src/oneTBB/archive/refs/tags/v2021.13.0.tar.gz -o tbb.tar.gz
  tar -xf tbb.tar.gz
  cmake -S oneTBB-2021.13.0 -B build-tbb "${CMAKE_ANDROID_ARGS[@]}" \
    -DTBB_TEST=OFF -DTBB_STRICT=OFF -DTBB_ENABLE_IPO=OFF -DBUILD_SHARED_LIBS=OFF
  cmake --build build-tbb -j"${NPROC}"
  cmake --install build-tbb
  rm -rf tbb.tar.gz oneTBB-2021.13.0 build-tbb

  echo "=== Building lib3mf ==="
  curl -fsSL https://github.com/3MFConsortium/lib3mf/archive/refs/tags/v2.3.2.tar.gz -o lib3mf.tar.gz
  tar -xf lib3mf.tar.gz
  sed -i 's/add_library(${PROJECT_NAME} SHARED/add_library(${PROJECT_NAME} STATIC/' lib3mf-2.3.2/CMakeLists.txt
  sed -i 's/add_library(lib3mf SHARED/add_library(lib3mf STATIC/' lib3mf-2.3.2/CMakeLists.txt
  cmake -S lib3mf-2.3.2 -B build-lib3mf "${CMAKE_ANDROID_ARGS[@]}" \
    -DLIB3MF_TESTS=OFF -DUSE_INCLUDED_ZLIB=OFF -DUSE_INCLUDED_LIBZIP=OFF
  cmake --build build-lib3mf -j"${NPROC}"
  cmake --install build-lib3mf
  rm -rf lib3mf.tar.gz lib3mf-2.3.2 build-lib3mf
}

build_boost() {
  echo "=== Building Boost 1.86.0 ==="
  cd "${SRC_DIR}"
  curl -fsSL https://archives.boost.io/release/1.86.0/source/boost_1_86_0.tar.bz2 -o boost.tar.bz2
  tar -xf boost.tar.bz2
  cd boost_1_86_0
  ./bootstrap.sh --with-libraries=filesystem,program_options,regex,thread,system,chrono,atomic,date_time
  cat > project-config.jam <<EOF
using clang : android : ${CXX} : <archiver>${AR} <ranlib>${RANLIB} ;
EOF
  ./b2 -j"${NPROC}" \
    --with-filesystem \
    --with-program_options \
    --with-regex \
    --with-thread \
    --with-system \
    --with-chrono \
    --with-atomic \
    --with-date_time \
    toolset=clang-android \
    target-os=android \
    architecture=arm \
    address-model=64 \
    abi=aapcs \
    binary-format=elf \
    link=static \
    runtime-link=shared \
    threading=multi \
    variant=release \
    cxxflags="-O3 -DNDEBUG -fPIC" \
    --prefix="${PREFIX}" \
    install
  cd "${SRC_DIR}"
  rm -rf boost.tar.bz2 boost_1_86_0
}

case "${STAGE}" in
  core)
    build_expat
    build_libpng
    build_libxml2
    build_libzip
    ;;
  fonts)
    build_freetype_and_harfbuzz
    build_fontconfig
    ;;
  glib)
    build_glib
    ;;
  math)
    build_math_and_tbb
    ;;
  boost)
    build_boost
    ;;
  all)
    build_expat
    build_libpng
    build_libxml2
    build_libzip
    build_freetype_and_harfbuzz
    build_fontconfig
    build_glib
    build_math_and_tbb
    build_boost
    ;;
  *)
    echo "Unknown stage: ${STAGE}" >&2
    exit 1
    ;;
esac
