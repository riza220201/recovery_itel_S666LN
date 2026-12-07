#!/bin/bash
# Build OrangeFox fox_16.0 for the itel RS4 (S666LN) on a synced fox_16.0 tree.
#   [VARIANT=eng|user] [RS4_FOX_BUILD_TYPE=Beta|Stable] tools/build-fox.sh [<fox tree>]
#   (default ~/fox_16.0, eng, Unofficial; run with env -u BASH_ENV on the rental)
# The device tree must already be at <tree>/device/itel/S666LN.
set -o pipefail
TREE="${1:-$HOME/fox_16.0}"
DT="$TREE/device/itel/S666LN"
LOG="$TREE/build-fox.log"
# Reference vendor_boot = PixelOS 17 Build 11's (6.12.119 LTS, 188 first-stage modules), as extracted
# from ITS payload.bin (out/vendor_boot.img differs only in the AVB vbmeta/footer).
# Build 5's (6.12.38, gen 5: 0232b17e...) is gone with the 6.12 LTS move.
REF="${RS4_FOX_REFERENCE_VENDOR_BOOT:-$HOME/fox-ref/vendor_boot-pixelos17-build11.img}"
REF_SHA="${RS4_FOX_REFERENCE_SHA256:-1c02c1726c2060b03a38e5b47cc7ef945ca8dc5e5368335a24888b4d5d795207}"
VARIANT="${VARIANT:-eng}"
case "$VARIANT" in eng|user|userdebug) ;; *) echo "!! VARIANT=$VARIANT" >&2; exit 2;; esac
export RS4_FOX_BUILD_TYPE="${RS4_FOX_BUILD_TYPE:-Unofficial}"

cd "$TREE" || { echo "!! no tree at $TREE" >&2; exit 2; }
[ -f "$DT/BoardConfig.mk" ] || { echo "!! no device tree at $DT" >&2; exit 2; }
echo "== reference vendor_boot $REF"
echo "$REF_SHA  $REF" | sha256sum -c --quiet || { echo "!! reference vendor_boot sha256 mismatch" >&2; exit 2; }
export RS4_FOX_REFERENCE_VENDOR_BOOT="$REF"

echo "== patch set"
"$DT/patches-fox16/apply.sh" "$TREE" || exit 2

export FOX_BUILD_DEVICE=S666LN
echo "== envsetup"
source build/envsetup.sh >/dev/null 2>&1 || { echo "!! envsetup failed" >&2; exit 2; }
echo "== lunch twrp_S666LN-bp2a-$VARIANT, FOX_BUILD_TYPE=$RS4_FOX_BUILD_TYPE (redirected, not piped)"
lunch twrp_S666LN-bp2a-$VARIANT > "$TREE/lunch-fox.log" 2>&1 || { echo "!! lunch failed"; tail -25 "$TREE/lunch-fox.log"; exit 2; }
[ "${TARGET_PRODUCT:-}" = "twrp_S666LN" ] || { echo "!! TARGET_PRODUCT='${TARGET_PRODUCT:-}', refusing" >&2; exit 2; }
[ "${FOX_REFERENCE_VENDOR_BOOT_IMAGE:-}" = "$REF" ] || { echo "!! vendorsetup did not export the reference (got '${FOX_REFERENCE_VENDOR_BOOT_IMAGE:-}')" >&2; exit 2; }
[ "${TARGET_BUILD_VARIANT:-}" = "$VARIANT" ] || { echo "!! TARGET_BUILD_VARIANT='${TARGET_BUILD_VARIANT:-}' != $VARIANT" >&2; exit 2; }
[ "${FOX_BUILD_TYPE:-}" = "$RS4_FOX_BUILD_TYPE" ] || { echo "!! FOX_BUILD_TYPE='${FOX_BUILD_TYPE:-}' != $RS4_FOX_BUILD_TYPE" >&2; exit 2; }
echo "   TARGET_PRODUCT=$TARGET_PRODUCT TARGET_DEVICE=${TARGET_DEVICE:-?} VARIANT=$TARGET_BUILD_VARIANT FOX_BUILD_TYPE=$FOX_BUILD_TYPE FOX_VENDOR_BOOT_RECOVERY=${FOX_VENDOR_BOOT_RECOVERY:-}"

echo "== mka adbd vendorbootimage (log $LOG)"
START=$(date +%s)
mka adbd vendorbootimage > "$LOG" 2>&1
rc=$?
echo "   rc=$rc after $(( $(date +%s) - START )) s"
if [ $rc -ne 0 ]; then
    grep -nE "^(FAILED|error:|.*error: |ninja: build stopped|.*#error)" "$LOG" | tail -20 >&2
    tail -30 "$LOG" >&2
    exit $rc
fi
OUT="$(get_build_var PRODUCT_OUT)"; case "$OUT" in /*) ;; *) OUT="$TREE/$OUT";; esac
echo "   PRODUCT_OUT=$OUT"
# vendor_boot recovery: fox makes no OrangeFox*.zip/img; the ship image is tools/repack-img.py <ROM vendor_boot>
# <obj/PACKAGING/vendor_ramdisk_fragments_intermediates/recovery.cpio.lz4>. (This ls used to be the exit status: rc 2.)
ls -l "$OUT"/vendor_boot.img "$OUT"/obj/PACKAGING/vendor_ramdisk_fragments_intermediates/recovery.cpio.lz4
exit 0
