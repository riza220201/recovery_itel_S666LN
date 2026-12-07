#!/bin/bash
#
# package-fox.sh <recovery.cpio.lz4> <out.zip>
#
# Wrap the OrangeFox recovery ramdisk fragment in a flashable zip whose installer
# (tools/update-binary-fox) swaps ONLY the recovery fragment in each slot's own
# vendor_boot, on the device. Input = the build's
# obj/PACKAGING/vendor_ramdisk_fragments_intermediates/recovery.cpio.lz4, shipped BYTE FOR BYTE:
# the installer unpacks with `magiskboot unpack -n` (no decompression), so the fragment must be in
# the vendor_boot's own format (lz4 legacy). A decompressed cpio gets recompressed by repack and the
# installer's control then (correctly) refuses -- measured 12-07, nothing written.
set -euo pipefail
IN="${1:?usage: package-fox.sh <recovery.cpio.lz4> <out.zip>}"
OUT="${2:?usage: package-fox.sh <recovery.cpio.lz4> <out.zip>}"
OUT="$(readlink -m "$OUT")"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "${TMP}"' EXIT
[ "$(head -c 4 "$IN" | od -An -tx1 | tr -d ' ')" = "02214c18" ] \
  || { echo "!! $IN is not lz4 legacy (the vendor_boot ramdisk format)" >&2; exit 2; }
cp "$IN" "${TMP}/vendor_ramdisk_recovery.cpio"          # name the installer expects; content stays lz4
# list to a file: `cpio | grep -q` under pipefail fails on cpio's SIGPIPE when grep matches early
lz4 -dc "$IN" | cpio -it > "${TMP}/list" 2>/dev/null || true
grep -qx 'system/bin/recovery' "${TMP}/list" || { echo "!! no system/bin/recovery in the fragment" >&2; exit 2; }
rm -f "${TMP}/list"
SZ=$(stat -c%s "${TMP}/vendor_ramdisk_recovery.cpio")
mkdir -p "${TMP}/META-INF/com/google/android"
echo "# dummy; update-binary is a shell script" > "${TMP}/META-INF/com/google/android/updater-script"
cp "${HERE}/update-binary-fox" "${TMP}/META-INF/com/google/android/update-binary"
chmod 755 "${TMP}/META-INF/com/google/android/update-binary"
sh -n "${TMP}/META-INF/com/google/android/update-binary" || { echo "!! installer syntax error" >&2; exit 3; }
rm -f "${OUT}"
( cd "${TMP}" && zip -q -r -X "${OUT}" META-INF vendor_ramdisk_recovery.cpio )
echo "== $(stat -c%s "${OUT}") bytes  ${OUT}"
echo "== fragment sha256 $(sha256sum "${TMP}/vendor_ramdisk_recovery.cpio" | cut -d' ' -f1) (${SZ} B, lz4 legacy, as built)"
