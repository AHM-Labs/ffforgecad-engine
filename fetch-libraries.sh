#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ASSETS_DIR="${SCRIPT_DIR}/dist/assets"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out-dir)
      ASSETS_DIR="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--out-dir <path>]" >&2
      exit 1
      ;;
  esac
done

LIBS_DIR="${ASSETS_DIR}/libraries"
FONTS_DIR="${ASSETS_DIR}/fonts"
SAMPLES_DIR="${ASSETS_DIR}/samples"
MODELS_DIR="${SCRIPT_DIR}/dist/models"

mkdir -p "${LIBS_DIR}" "${FONTS_DIR}" "${SAMPLES_DIR}" "${MODELS_DIR}"

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "${TMP_ROOT}"' EXIT

copy_library_files() {
  local src_dir="$1"
  local dst_dir="$2"
  mkdir -p "${dst_dir}"
  shopt -s nullglob
  for f in "${src_dir}"/*.scad "${src_dir}"/LICENSE* "${src_dir}"/COPYING* "${src_dir}"/NOTICE*; do
    if [[ -f "${f}" ]]; then
      cp -f "${f}" "${dst_dir}/"
    fi
  done
  shopt -u nullglob
}

download_and_extract() {
  local name="$1"
  local url="$2"
  local work_dir="${TMP_ROOT}/${name}"
  local zip_path="${TMP_ROOT}/${name}.zip"
  local extract_dir="${work_dir}/extract"

  mkdir -p "${extract_dir}"
  curl -fsSL "${url}" -o "${zip_path}"
  unzip -q "${zip_path}" -d "${extract_dir}"

  local first_dir
  first_dir="$(find "${extract_dir}" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  if [[ -z "${first_dir}" ]]; then
    echo "ERROR: Failed to locate extracted directory for ${name}" >&2
    exit 1
  fi
  echo "${first_dir}"
}

# 1. BOSL2
BOSL2_TARGET="${LIBS_DIR}/BOSL2"
if [[ ! -f "${BOSL2_TARGET}/std.scad" ]]; then
  echo "Downloading BOSL2..."
  src_dir="$(download_and_extract "bosl2" "https://github.com/BelfrySCAD/BOSL2/archive/refs/heads/master.zip")"
  copy_library_files "${src_dir}" "${BOSL2_TARGET}"
  echo "BOSL2 installed to ${BOSL2_TARGET}"
else
  echo "BOSL2 already present."
fi

# 2. MCAD
MCAD_TARGET="${LIBS_DIR}/MCAD"
if [[ ! -f "${MCAD_TARGET}/involute_gears.scad" ]]; then
  echo "Downloading MCAD..."
  src_dir="$(download_and_extract "mcad" "https://github.com/openscad/MCAD/archive/refs/heads/master.zip")"
  copy_library_files "${src_dir}" "${MCAD_TARGET}"
  if [[ -d "${src_dir}/bitmap" ]]; then
    cp -Rf "${src_dir}/bitmap" "${MCAD_TARGET}/"
  fi
  echo "MCAD installed to ${MCAD_TARGET}"
else
  echo "MCAD already present."
fi

# 2b. NopSCADlib (lean copy: core, vitamins, printed, utils, top-level *.scad)
NOP_TARGET="${LIBS_DIR}/NopSCADlib"
if [[ ! -f "${NOP_TARGET}/lib.scad" ]]; then
  echo "Downloading NopSCADlib..."
  src_dir="$(download_and_extract "nopscadlib" "https://github.com/nophead/NopSCADlib/archive/refs/heads/master.zip")"
  copy_library_files "${src_dir}" "${NOP_TARGET}"
  for sub in core vitamins printed utils; do
    if [[ -d "${src_dir}/${sub}" ]]; then
      cp -Rf "${src_dir}/${sub}" "${NOP_TARGET}/"
    fi
  done
  echo "NopSCADlib installed to ${NOP_TARGET}"
else
  echo "NopSCADlib already present."
fi

# 2c. Round-Anything
ROUND_TARGET="${LIBS_DIR}/Round-Anything"
if [[ ! -f "${ROUND_TARGET}/polyround.scad" ]]; then
  echo "Downloading Round-Anything..."
  src_dir="$(download_and_extract "round-anything" "https://github.com/Irev-Dev/Round-Anything/archive/refs/heads/master.zip")"
  copy_library_files "${src_dir}" "${ROUND_TARGET}"
  echo "Round-Anything installed to ${ROUND_TARGET}"
else
  echo "Round-Anything already present."
fi

# 2d. threads-scad
THREADS_TARGET="${LIBS_DIR}/threads-scad"
if [[ ! -f "${THREADS_TARGET}/threads.scad" ]]; then
  echo "Downloading threads-scad..."
  src_dir="$(download_and_extract "threads-scad" "https://github.com/rcolyer/threads-scad/archive/refs/heads/master.zip")"
  copy_library_files "${src_dir}" "${THREADS_TARGET}"
  echo "threads-scad installed to ${THREADS_TARGET}"
else
  echo "threads-scad already present."
fi

# 3. Noto Sans / Liberation Sans TTF Fonts (bundled for text() support)
SANS_REGULAR="${FONTS_DIR}/LiberationSans-Regular.ttf"
if [[ ! -f "${SANS_REGULAR}" ]]; then
  echo "Downloading Noto Sans fonts..."
  curl -fsSL "https://raw.githubusercontent.com/notofonts/noto-fonts/main/hinted/ttf/NotoSans/NotoSans-Regular.ttf" -o "${FONTS_DIR}/NotoSans-Regular.ttf"
  curl -fsSL "https://raw.githubusercontent.com/notofonts/noto-fonts/main/hinted/ttf/NotoSans/NotoSans-Bold.ttf" -o "${FONTS_DIR}/NotoSans-Bold.ttf"
  cp -f "${FONTS_DIR}/NotoSans-Regular.ttf" "${SANS_REGULAR}"
  echo "Fonts installed to ${FONTS_DIR}"
else
  echo "Fonts already present."
fi

# 4. Generate fonts.conf for ADB benchmark (App generates its own runtime fonts.conf with absolute filesDir)
cat > "${FONTS_DIR}/fonts.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <dir>/data/local/tmp/scadforge-bench/fonts</dir>
  <dir>/system/fonts</dir>
  <cachedir>/data/local/tmp/scadforge-bench/fontcache</cachedir>
</fontconfig>
EOF

# 5. Mirror benchmark models into samples/
shopt -s nullglob
model_files=("${MODELS_DIR}"/*.scad)
shopt -u nullglob
if [[ ${#model_files[@]} -gt 0 ]]; then
  cp -f "${model_files[@]}" "${SAMPLES_DIR}/"
  echo "Mirrored benchmark models to ${SAMPLES_DIR}"
fi
