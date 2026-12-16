FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV ANDROID_NDK_VERSION=r27c
ENV ANDROID_NDK_HOME=/opt/android-ndk
ENV PREFIX=/opt/android-arm64

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    ninja-build \
    meson \
    pkg-config \
    bison \
    flex \
    m4 \
    ragel \
    gperf \
    gettext \
    python3 \
    python3-packaging \
    git \
    curl \
    unzip \
    xz-utils \
    bzip2 \
    automake \
    autoconf \
    libtool \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install Android NDK r27c
RUN curl -fsSL "https://dl.google.com/android/repository/android-ndk-${ANDROID_NDK_VERSION}-linux.zip" -o /tmp/ndk.zip \
    && unzip -q /tmp/ndk.zip -d /opt \
    && mv "/opt/android-ndk-${ANDROID_NDK_VERSION}" "${ANDROID_NDK_HOME}" \
    && rm -f /tmp/ndk.zip

WORKDIR /build
COPY scripts/ /build/scripts/
COPY patches/ /build/patches/
RUN chmod +x /build/scripts/*.sh

# Build static arm64-v8a dependencies in cached stages
RUN /build/scripts/build-deps.sh core
RUN /build/scripts/build-deps.sh fonts
RUN /build/scripts/build-deps.sh glib
RUN /build/scripts/build-deps.sh math
RUN /build/scripts/build-deps.sh boost

# Build static OpenSSL for arm64-v8a (required by OpenSCAD CMakeLists.txt)
RUN bash -lc 'set -euo pipefail; \
  source /build/scripts/env.sh; \
  export ANDROID_NDK_ROOT="${ANDROID_NDK_HOME}"; \
  export PATH="${NDK_TOOLCHAIN}/bin:${PATH}"; \
  mkdir -p /build/src && cd /build/src; \
  curl -fsSL https://github.com/openssl/openssl/releases/download/openssl-3.3.2/openssl-3.3.2.tar.gz -o openssl.tar.gz; \
  tar -xf openssl.tar.gz && cd openssl-3.3.2; \
  ./Configure android-arm64 -D__ANDROID_API__=26 no-shared no-tests no-apps --prefix="${PREFIX}"; \
  make -j"${NPROC}" build_libs && make install_dev; \
  cd /build/src && rm -rf openssl.tar.gz openssl-3.3.2'

# Build headless Manifold-only OpenSCAD (with CGAL headers/GMP/MPFR for upstream compatibility) for arm64-v8a
RUN bash -lc 'set -euo pipefail; \
  source /build/scripts/env.sh; \
  mkdir -p /build/src && cd /build/src; \
  curl -fsSL https://ftp.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz -o gmp.tar.xz; \
  tar -xf gmp.tar.xz && cd gmp-6.3.0; \
  ./configure --host="${TARGET_TRIPLE}" --prefix="${PREFIX}" --enable-static --disable-shared --enable-cxx CC_FOR_BUILD=gcc; \
  make -j"${NPROC}" && make install; \
  cd /build/src && rm -rf gmp.tar.xz gmp-6.3.0; \
  curl -fsSL https://ftp.gnu.org/gnu/mpfr/mpfr-4.2.1.tar.xz -o mpfr.tar.xz; \
  tar -xf mpfr.tar.xz && cd mpfr-4.2.1; \
  ./configure --host="${TARGET_TRIPLE}" --prefix="${PREFIX}" --enable-static --disable-shared --with-gmp="${PREFIX}"; \
  make -j"${NPROC}" && make install; \
  cd /build/src && rm -rf mpfr.tar.xz mpfr-4.2.1; \
  curl -fsSL https://github.com/CGAL/cgal/releases/download/v5.6.2/CGAL-5.6.2.tar.xz -o cgal.tar.xz; \
  tar -xf cgal.tar.xz; \
  cmake -S CGAL-5.6.2 -B build-cgal -DCMAKE_INSTALL_PREFIX="${PREFIX}" -DCGAL_HEADER_ONLY=ON; \
  cmake --install build-cgal; \
  rm -rf cgal.tar.xz CGAL-5.6.2 build-cgal'

RUN sed -i 's/-DENABLE_CGAL=OFF/-DENABLE_CGAL=ON/' /build/scripts/build-openscad.sh && \
    sed -i 's/-Wl,-z,max-page-size=16384/-Wl,-z,max-page-size=16384 -lpng16 -lexpat -liconv -lpcre2-8 -lffi -lz -lm/' /build/scripts/build-openscad.sh && \
    /build/scripts/build-openscad.sh
