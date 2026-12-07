#!/bin/bash
# Write a GATED OrangeFox test image to vendor_boot_a from a running recovery (root adb), read it
# back, reboot into it (slot _a's guard sends every reboot to LK fastboot -> fastboot reboot
# recovery) and print the decrypt-stack state.   tools/fox-test-flash.sh <image> <sha256>
set -uo pipefail
IMG="${1:?image}"; SHA="${2:?sha256}"; LEN=$(stat -c%s "$IMG")
[ "$(sha256sum "$IMG" | cut -d' ' -f1)" = "$SHA" ] || { echo "!! host image sha mismatch"; exit 2; }
[ "$(adb get-state 2>/dev/null)" = recovery ] || { echo "!! phone not in recovery"; exit 2; }
[ "$(adb shell getprop ro.boot.slot_suffix | tr -d '\r')" = _a ] || { echo "!! not slot _a"; exit 2; }
adb push "$IMG" /tmp/fox-test.img >/dev/null || exit 2
adb shell "F=/tmp/fox-test.img; T=/dev/block/by-name/vendor_boot_a
  [ \"\$(sha256sum \$F | cut -d' ' -f1)\" = $SHA ] || { echo PUSH-MISMATCH; exit 1; }
  blockdev --setrw \$T; dd if=\$F of=\$T bs=1048576 conv=fsync 2>/dev/null; sync
  R=\$(head -c $LEN \$T | sha256sum | cut -d' ' -f1); echo readback \$R; [ \"\$R\" = $SHA ]" || { echo "!! write/readback FAILED"; exit 3; }
adb reboot recovery
for i in $(seq 1 40); do [ -n "$(fastboot devices 2>/dev/null)" ] && break; sleep 2; done
timeout 20 fastboot reboot recovery >/dev/null 2>&1
for i in $(seq 1 90); do [ -n "$(adb get-state 2>/dev/null)" ] && { echo "adb=$(adb get-state) after $((i*2)) s"; break; }; sleep 2; done
sleep 20
adb shell 'getprop ro.build.display.id; for s in mobicore vendor.keymint-trustonic vendor.gatekeeper-1-0 keystore2 boot-hal-1-2 logd; do echo "  $s: $(getprop init.svc.$s)"; done; grep -E "password type|User 0|Successfully decrypted|Failed to decrypt|Unable to decrypt" /tmp/recovery.log | tail -6'
