#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${SCRIPT_DIR}/dist/arm64-v8a"
OPENSCAD_REF="master"
NO_CACHE=""
IMAGE_TAG="ffforgecad-engine-builder:latest"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-cache)
      NO_CACHE="--no-cache"
      shift
      ;;
    --out-dir)
      OUT_DIR="$2"
      shift 2
      ;;
    --openscad-ref)
      OPENSCAD_REF="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--no-cache] [--out-dir <path>] [--openscad-ref <branch|tag|sha>]" >&2
      exit 1
      ;;
  esac
done

mkdir -p "${OUT_DIR}"

echo "=== Building Docker NDK image (${IMAGE_TAG}, OPENSCAD_REF=${OPENSCAD_REF}) ==="
docker build ${NO_CACHE} --build-arg "OPENSCAD_REF=${OPENSCAD_REF}" -t "${IMAGE_TAG}" "${SCRIPT_DIR}"

echo "=== Extracting arm64-v8a binaries to ${OUT_DIR} ==="
CONTAINER_ID="$(docker create "${IMAGE_TAG}")"
trap 'docker rm -f "${CONTAINER_ID}" >/dev/null 2>&1 || true' EXIT

docker cp "${CONTAINER_ID}:/out/libopenscad_cli.so" "${OUT_DIR}/libopenscad_cli.so"
docker cp "${CONTAINER_ID}:/out/libc++_shared.so" "${OUT_DIR}/libc++_shared.so"

echo "=== ELF & 16 KB Page-Size Verification ==="
docker run --rm "${IMAGE_TAG}" /bin/bash -c \
  "/opt/android-ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf -d /out/libopenscad_cli.so | grep NEEDED; /opt/android-ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf -l /out/libopenscad_cli.so | grep -E 'LOAD|0x4000'"

ls -lh "${OUT_DIR}/libopenscad_cli.so" "${OUT_DIR}/libc++_shared.so"
