#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASES_DIR="${SCRIPT_DIR}/cases"
OUT_DIR="${SCRIPT_DIR}/out"
mkdir -p "${OUT_DIR}"

DESKTOP_OPENSCAD="${DESKTOP_OPENSCAD:-$(command -v openscad || true)}"
ADB_BIN="${ADB_BIN:-$(command -v adb || true)}"
DEVICE_SERIAL="${DEVICE_SERIAL:-}"
PACKAGE_NAME="${PACKAGE_NAME:-com.ahmlabs.ffforgecad}"
LOCAL_BINARY_DIR="${LOCAL_BINARY_DIR:-}"

if [[ -z "${DESKTOP_OPENSCAD}" ]]; then
  echo "ERROR: openscad not found in PATH. Set DESKTOP_OPENSCAD=/path/to/openscad." >&2
  exit 1
fi
if [[ -z "${ADB_BIN}" ]]; then
  echo "ERROR: adb not found in PATH. Set ADB_BIN=/path/to/adb." >&2
  exit 1
fi

ADB_ARGS=()
if [[ -n "${DEVICE_SERIAL}" ]]; then
  ADB_ARGS=(-s "${DEVICE_SERIAL}")
fi
run_adb() {
  "${ADB_BIN}" "${ADB_ARGS[@]}" "$@"
}

if [[ -n "${LOCAL_BINARY_DIR}" ]]; then
  REMOTE_BIN_DIR="/data/local/tmp/ffforgecad-parity-bin"
  run_adb shell "rm -rf ${REMOTE_BIN_DIR} && mkdir -p ${REMOTE_BIN_DIR}"
  run_adb push "${LOCAL_BINARY_DIR}/libopenscad_cli.so" "${REMOTE_BIN_DIR}/libopenscad_cli.so" >/dev/null
  run_adb push "${LOCAL_BINARY_DIR}/libc++_shared.so" "${REMOTE_BIN_DIR}/libc++_shared.so" >/dev/null
  run_adb shell "chmod +x ${REMOTE_BIN_DIR}/libopenscad_cli.so"
  ANDROID_LIB_DIR="${REMOTE_BIN_DIR}"
  ANDROID_BIN="${REMOTE_BIN_DIR}/libopenscad_cli.so"
else
  PKG_PATH="$(run_adb shell "pm path ${PACKAGE_NAME}" | head -n1 | tr -d '\r' | sed 's/^package://')"
  if [[ -z "${PKG_PATH}" ]]; then
    echo "ERROR: Package ${PACKAGE_NAME} not installed. Set LOCAL_BINARY_DIR=/path/to/arm64-v8a." >&2
    exit 1
  fi
  BASE_DIR="${PKG_PATH%/*}"
  ANDROID_LIB_DIR="${BASE_DIR}/lib/arm64"
  ANDROID_BIN="${ANDROID_LIB_DIR}/libopenscad_cli.so"
fi

REMOTE_WORK="/data/local/tmp/ffforgecad-parity"
run_adb shell "rm -rf ${REMOTE_WORK} && mkdir -p ${REMOTE_WORK}/out"

echo "Desktop: $("${DESKTOP_OPENSCAD}" --version 2>&1 | head -n1)"
echo "Android: $(run_adb shell "LD_LIBRARY_PATH=${ANDROID_LIB_DIR} ${ANDROID_BIN} --version 2>&1" | head -n1)"

PASS=0
TOTAL=0

check_case() {
  local name="$1" file="$2" ext="$3" extra="$4"
  TOTAL=$((TOTAL + 1))
  local in_local="${CASES_DIR}/${file}"
  local dt_out="${OUT_DIR}/${name}_desktop${ext}"
  local and_out="${OUT_DIR}/${name}_android${ext}"
  local in_remote="${REMOTE_WORK}/${file}"
  local out_remote="${REMOTE_WORK}/out/${name}${ext}"

  local t0 t1 dt_ms
  t0=$(python3 -c 'import time; print(int(time.time()*1000))')
  # shellcheck disable=SC2086
  "${DESKTOP_OPENSCAD}" --backend=manifold --enable=roof ${extra} -o "${dt_out}" "${in_local}" >/dev/null 2>&1
  t1=$(python3 -c 'import time; print(int(time.time()*1000))')
  dt_ms=$((t1 - t0))

  run_adb push "${in_local}" "${in_remote}" >/dev/null
  local and_res
  and_res="$(run_adb shell "S=\$(date +%s%3N); LD_LIBRARY_PATH=${ANDROID_LIB_DIR} TMPDIR=${REMOTE_WORK} ${ANDROID_BIN} --backend=manifold --enable=roof ${extra} -o ${out_remote} ${in_remote} >/dev/null 2>&1; RC=\$?; E=\$(date +%s%3N); echo RC=\$RC MS=\$((E - S))")"
  local and_ms
  and_ms="$(echo "${and_res}" | sed -n 's/.*MS=\([0-9]*\).*/\1/p')"
  run_adb pull "${out_remote}" "${and_out}" >/dev/null

  python3 - "${name}" "${dt_out}" "${and_out}" "${dt_ms}" "${and_ms}" <<'PY'
import sys, struct, zipfile, xml.etree.ElementTree as ET
name, dt_out, and_out, dt_ms, and_ms = sys.argv[1:]

def metrics(path):
    if path.endswith(".stl"):
        data = open(path, "rb").read()
        tris = struct.unpack_from("<I", data, 80)[0]
        bb = [float("inf"), float("-inf")] * 3
        if len(data) == 84 + 50 * tris:
            off = 84
            for _ in range(tris):
                for v in range(3):
                    x, y, z = struct.unpack_from("<fff", data, off + 12 + v * 12)
                    bb[0], bb[1] = min(bb[0], x), max(bb[1], x)
                    bb[2], bb[3] = min(bb[2], y), max(bb[3], y)
                    bb[4], bb[5] = min(bb[4], z), max(bb[5], z)
                off += 50
            return tris, bb
        tris = 0
        for line in data.decode("utf-8", errors="ignore").splitlines():
            t = line.strip()
            if t.startswith("facet normal"):
                tris += 1
            elif t.startswith("vertex "):
                p = t.split()
                if len(p) >= 4:
                    x, y, z = float(p[1]), float(p[2]), float(p[3])
                    bb[0], bb[1] = min(bb[0], x), max(bb[1], x)
                    bb[2], bb[3] = min(bb[2], y), max(bb[3], y)
                    bb[4], bb[5] = min(bb[4], z), max(bb[5], z)
        return tris, bb
    with zipfile.ZipFile(path) as zf:
        m = [n for n in zf.namelist() if n.endswith("3dmodel.model")][0]
        root = ET.fromstring(zf.read(m))
        ns = {"m": "http://schemas.microsoft.com/3dmanufacturing/core/2015/02"}
        verts = root.findall(".//m:vertex", ns)
        tris = len(root.findall(".//m:triangle", ns))
        bb = [float("inf"), float("-inf")] * 3
        for v in verts:
            x, y, z = float(v.attrib["x"]), float(v.attrib["y"]), float(v.attrib["z"])
            bb[0], bb[1] = min(bb[0], x), max(bb[1], x)
            bb[2], bb[3] = min(bb[2], y), max(bb[3], y)
            bb[4], bb[5] = min(bb[4], z), max(bb[5], z)
        return tris, bb

t_dt, b_dt = metrics(dt_out)
t_and, b_and = metrics(and_out)
delta = max(abs(a - b) for a, b in zip(b_dt, b_and))
ok = (t_dt > 0 and t_dt == t_and and delta <= 0.05)
print(f"{name:24s} | {'PASS' if ok else 'FAIL'} | tri: {t_and}/{t_dt} | bbox_delta: {delta:.4f} mm | desktop: {dt_ms} ms | android: {and_ms} ms")
sys.exit(0 if ok else 1)
PY
  if [[ $? -eq 0 ]]; then
    PASS=$((PASS + 1))
  fi
}

check_case "01_csg_boolean" "01_csg_boolean.scad" ".stl" ""
check_case "02_extrude_offset" "02_extrude_offset.scad" ".stl" ""
check_case "03_hull_minkowski" "03_hull_minkowski.scad" ".stl" ""
check_case "04_experimental_roof" "04_experimental_roof.scad" ".stl" ""
check_case "05_multicolor_3mf" "05_multicolor_3mf.scad" ".3mf" ""
check_case "06_customizer_override" "06_customizer_override.scad" ".stl" "-D width=45 -D height=22 -D hole_d=10"
check_case "07_menger_mini" "07_menger_mini.scad" ".stl" ""

run_adb shell "rm -rf ${REMOTE_WORK}" >/dev/null
echo "Summary: ${PASS} / ${TOTAL} parity checks PASSED"
[[ "${PASS}" -eq "${TOTAL}" ]]
