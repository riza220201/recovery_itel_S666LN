#!/bin/bash
# Gates for an OrangeFox vendor_boot before it may go near the phone.
#   tools/fox-gates.sh <built vendor_boot.img> <reference vendor_boot.img> [<work dir>]
# Needs: unpack_bootimg, lz4, cpio, readelf (llvm-readelf ok). Exit 0 only if every gate passes.
#
#  G1  platform fragment (type 0x1), DTB, cmdline and header of the built image == the reference's
#  G2  the recovery fragment shadows NO regular file of the platform fragment, and ships no
#      lib/modules, first_stage_ramdisk or modules.load* (they would override the ROM's normal boot)
#  G3  every NEEDED of every ELF in the recovery fragment resolves inside it (/system/lib64,
#      /system/lib64/hw, /vendor/lib64, /system/lib for 32-bit) -- "ls says it is there either way"
#  G4  image size <= 64 MiB partition
#  G5  this device's files are present (decrypt stack, scripts, rc, tools)
set -uo pipefail
IMG="${1:?usage: fox-gates.sh <built vendor_boot.img> <reference vendor_boot.img> [work]}"
REF="${2:?reference vendor_boot.img}"
# Work dir: ~330 MB per run, so not a small /tmp tmpfs. Default under $FOX_GATES_TMP (else ~/.cache/fox-gates),
# removed at the end unless KEEP=1 or a dir is given.
if [ -n "${3:-}" ]; then W="$3"; CLEAN=0; else R="${FOX_GATES_TMP:-$HOME/.cache/fox-gates}"; mkdir -p "$R"; W=$(mktemp -d -p "$R" fox-gates.XXXXXX); CLEAN=1; fi
[ "${KEEP:-0}" = 1 ] && CLEAN=0
trap '[ "$CLEAN" = 1 ] && rm -rf "$W"' EXIT
READELF=$(command -v llvm-readelf || command -v readelf)
FAIL=0
fail() { echo "  ✗ $*"; FAIL=1; }
ok()   { echo "  ✓ $*"; }
rm -rf "$W/b" "$W/r" "$W/rec" "$W/plat"; mkdir -p "$W/b" "$W/r" "$W/rec" "$W/plat"

unpack_bootimg --boot_img "$IMG" --out "$W/b" > "$W/b.txt" 2>&1 || { echo "!! cannot unpack $IMG"; exit 2; }
unpack_bootimg --boot_img "$REF" --out "$W/r" > "$W/r.txt" 2>&1 || { echo "!! cannot unpack $REF"; exit 2; }

echo "== G1 platform fragment / DTB / header == reference"
for f in vendor_ramdisk00 dtb bootconfig; do
    if cmp -s "$W/b/$f" "$W/r/$f"; then ok "$f identical ($(sha256sum < "$W/b/$f" | cut -c1-12))"
    else fail "$f DIFFERS (built $(sha256sum < "$W/b/$f" 2>/dev/null | cut -c1-12) vs ref $(sha256sum < "$W/r/$f" | cut -c1-12))"; fi
done
for k in "vendor command line args" "kernel load address" "ramdisk load address" "tags load address" "dtb address" "page size" "product name"; do
    a=$(grep -i "^$k" "$W/b.txt"); b=$(grep -i "^$k" "$W/r.txt")
    [ "$a" = "$b" ] && ok "$k: ${a#*:}" || fail "$k: built '${a#*:}' ref '${b#*:}'"
done
n=$(grep -c 'vendor_ramdisk[0-9]*: {' "$W/b.txt"); [ "$n" = 2 ] && ok "2 vendor ramdisk fragments" || fail "$n fragments"
grep -A4 'vendor_ramdisk01: {' "$W/b.txt" | grep -q 'type: 0x2' && ok "fragment 01 is type 0x2 (recovery)" || fail "fragment 01 is not type 0x2"

echo "== G2 recovery fragment shadows nothing of the platform's"
lz4 -dc "$W/b/vendor_ramdisk00" | (cd "$W/plat" && cpio -id --quiet 2>/dev/null)
lz4 -dc "$W/b/vendor_ramdisk01" > "$W/rec.cpio" 2>/dev/null || gzip -dc "$W/b/vendor_ramdisk01" > "$W/rec.cpio"
(cd "$W/rec" && cpio -id --quiet --no-absolute-filenames < "$W/rec.cpio" 2>/dev/null)
(cd "$W/plat" && find . -type f | sort) > "$W/plat.files"
(cd "$W/rec" && find . \( -type f -o -type l \) | sort) > "$W/rec.files"
sh=$(comm -12 "$W/plat.files" "$W/rec.files")
[ -z "$sh" ] && ok "no shared file paths ($(wc -l < "$W/plat.files") platform / $(wc -l < "$W/rec.files") recovery)" || { fail "shadowed:"; echo "$sh" | sed 's/^/      /'; }
bad=$(grep -E '^\./(lib/modules|first_stage_ramdisk)/|modules\.load' "$W/rec.files")
[ -z "$bad" ] && ok "no lib/modules, first_stage_ramdisk, modules.load*" || { fail "forbidden paths:"; echo "$bad" | sed 's/^/      /'; }

# /etc must be A16's symlink to /system/etc: a real /etc dir (PBRP's tree shipped one) hides
# /system/etc -- fstab, twrp.flags, ld.config -- from everything that reads /etc/...
if [ -L "$W/rec/etc" ] && [ "$(readlink "$W/rec/etc")" = "/system/etc" ]; then ok "/etc -> /system/etc"
else fail "/etc is not the /system/etc symlink ($(ls -ld "$W/rec/etc" 2>&1 | cut -c1-60))"; fi
[ -f "$W/rec/system/etc/cgroups.json" ] && ok "system/etc/cgroups.json (the base's cgroups.recovery.json)" || fail "system/etc/cgroups.json ABSENT"
# fox_16.0 ships NO task_profiles.json in recovery on purpose (prebuilt/Android.mk:507, copy
# commented out; its reference device runs without). Reported, not required.
# logd aborts without task_profiles.json (fox build 9): required, and it must be the A16 one
# (an A12 copy names profiles this libprocessgroup does not have).
if [ -f "$W/rec/system/etc/task_profiles.json" ] && grep -q '"SCHED_SP_BACKGROUND"\|"ServiceCapacityLow"' "$W/rec/system/etc/task_profiles.json"; then
    ok "system/etc/task_profiles.json ($(grep -c '"Name"' "$W/rec/system/etc/task_profiles.json") names)"
else fail "system/etc/task_profiles.json ABSENT or without SCHED_SP_BACKGROUND"; fi

echo "== G3 NEEDED resolves inside the recovery fragment"
miss=0; nelf=0
while IFS= read -r f; do
    p="$W/rec/$f"; [ -f "$p" ] && [ ! -L "$p" ] || continue
    head -c4 "$p" | grep -q $'\x7fELF' || continue
    nelf=$((nelf+1))
    cls=$("$READELF" -h "$p" 2>/dev/null | awk '/Class:/{print $2}')
    [ "$cls" = ELF32 ] && dirs="system/lib system/lib/hw vendor/lib vendor/lib/hw" || dirs="system/lib64 system/lib64/hw vendor/lib64 vendor/lib64/hw apex/com.android.runtime/lib64/bionic"
    for lib in $("$READELF" -d "$p" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
        found=0; for d in $dirs; do [ -e "$W/rec/$d/$lib" ] && { found=1; break; }; done
        [ $found = 1 ] || { echo "      ${f#./} -> $lib MISSING"; miss=$((miss+1)); }
    done
done < "$W/rec.files"
[ $miss = 0 ] && ok "$nelf ELF files, every NEEDED found" || fail "$miss unresolved NEEDED in $nelf ELF files"

echo "== G7 stock A12 blobs: every imported SYMBOL is exported by their NEEDED libs in the ramdisk"
NM=$(command -v llvm-nm || command -v nm); s7=0
for f in system/bin/mcDriverDaemon system/bin/kmsetkey_ca.trustonic system/bin/hw/android.hardware.security.keymint-service.trustonic \
         system/bin/hw/android.hardware.gatekeeper@1.0-service system/lib64/libMcClient.so system/lib64/hw/gatekeeper.trustonic.so \
         system/lib64/hw/android.hardware.gatekeeper@1.0-impl.so system/lib64/hw/android.hardware.boot@1.0-impl-1.2-mtkimpl.so \
         system/lib64/libmtk_bsg.so system/lib64/android.hardware.security.keymint-V1-ndk_platform.so \
         system/lib64/android.hardware.security.secureclock-V1-ndk_platform.so system/lib64/android.hardware.security.sharedsecret-V1-ndk_platform.so; do
    p="$W/rec/$f"; [ -f "$p" ] || { fail "$f absent"; continue; }
    # transitive closure of NEEDED inside the ramdisk
    libs=""; todo=$("$READELF" -d "$p" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
    while [ -n "$todo" ]; do
        next=""; for l in $todo; do case " $libs " in *" $l "*) continue;; esac; libs="$libs $l"
            q=""; for d in system/lib64 system/lib64/hw vendor/lib64; do [ -e "$W/rec/$d/$l" ] && { q="$W/rec/$d/$l"; break; }; done
            [ -n "$q" ] && next="$next $("$READELF" -d "$q" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | tr '\n' ' ')"
        done; todo="$next"
    done
    exp=$(for l in $libs; do for d in system/lib64 system/lib64/hw vendor/lib64; do [ -e "$W/rec/$d/$l" ] && { "$NM" -D --defined-only "$W/rec/$d/$l" 2>/dev/null; break; }; done; done | awk '{print $NF}' | sed 's/@.*//' | sort -u)
    und=$("$NM" -D --undefined-only "$p" 2>/dev/null | awk '$1!="w"{print $NF}' | sed 's/@.*//' | sort -u)
    m=$(comm -23 <(echo "$und") <(echo "$exp") | grep -v '^__cxa_finalize$\|^__register_atfork$\|^$')
    if [ -z "$m" ]; then ok "$f ($(echo "$und" | grep -c .) imports)"; else fail "$f: $(echo "$m" | wc -l) missing, e.g. $(echo "$m" | head -2 | tr '\n' ' ')"; s7=1; fi
done

echo "== G6 VINTF: no instance declared twice per manifest; decrypt HALs declared"
python3 - "$W/rec" <<'PYG' || FAIL=1
import sys, os, glob, xml.etree.ElementTree as ET
root = sys.argv[1]; bad = 0; seen = {}
for kind, base in (("device", "vendor/etc/vintf"), ("framework", "system/etc/vintf")):
    main = os.path.join(root, base, "manifest.xml")
    frags = sorted(glob.glob(os.path.join(root, base, "manifest", "*.xml")))
    if not os.path.isfile(main):
        # measured (fox build 10): with no main manifest libvintf fails the whole manifest
        # (-2) and its fragments are never read
        if frags: print("  ✗ %s manifest: %d fragment(s) but no %s/manifest.xml -> fragments IGNORED" % (kind, len(frags), base)); bad = 1
        frags = []
    files = ([main] if os.path.isfile(main) else []) + frags
    decl = {}
    for f in files:
        try:
            t = ET.parse(f).getroot()
        except Exception as e:
            print("  ✗ %s does not parse: %s" % (f[len(root):], e)); bad = 1; continue
        for h in t.findall("hal"):
            name = (h.findtext("name") or "").strip()
            fq = [x.text.strip() for x in h.findall("fqname")]
            for itf in h.findall("interface"):
                for inst in itf.findall("instance"):
                    fq.append("%s/%s" % (itf.findtext("name").strip(), inst.text.strip()))
            for q in set(q.split("::")[-1] for q in fq):
                key = (name, q)
                if key in decl:
                    print("  ✗ %s: %s %s declared in %s and %s" % (kind, name, q, decl[key], f[len(root):])); bad = 1
                decl[key] = f[len(root):]
    seen.update({k: kind for k in decl})
    print("  ✓ %s manifest: %d declarations in %d files" % (kind, len(decl), len(files)))
for need in [("android.hardware.security.keymint", "IKeyMintDevice/default"),
             ("android.hardware.gatekeeper", "IGatekeeper/default"),
             ("android.system.keystore2", "IKeystoreService/default"),
             # hwservicemanager disables HIDL without this (gatekeeper + boot HAL are HIDL)
             ("android.hidl.manager", "IServiceManager/default"),
             # slot control for A/B installs (fox build 11: undeclared -> bootctl dead)
             ("android.hardware.boot", "IBootControl/default")]:
    if need in seen: print("  ✓ %s %s (%s)" % (need[0], need[1], seen[need]))
    else: print("  ✗ %s %s NOT declared" % need); bad = 1
sys.exit(bad)
PYG

echo "== G4 size"
sz=$(stat -c%s "$IMG"); [ "$sz" -le 67108864 ] && ok "$sz B <= 67108864" || fail "$sz B > partition"
used=$(( $(stat -c%s "$W/b/vendor_ramdisk00") + $(stat -c%s "$W/b/vendor_ramdisk01") + $(stat -c%s "$W/b/dtb") ))
ok "used $used B (platform $(stat -c%s "$W/b/vendor_ramdisk00"), recovery $(stat -c%s "$W/b/vendor_ramdisk01"), dtb $(stat -c%s "$W/b/dtb"))"

echo "== G5 this device's files"
for f in system/bin/mcDriverDaemon system/bin/hw/android.hardware.security.keymint-service.trustonic \
         system/bin/hw/android.hardware.gatekeeper@1.0-service system/lib64/hw/gatekeeper.trustonic.so \
         system/lib64/hw/android.hardware.gatekeeper@1.0-impl.so system/lib64/libMcClient.so \
         system/lib64/hw/android.hardware.boot@1.0-impl-1.2-mtkimpl.so system/lib64/libmtk_bsg.so \
         vendor/etc/vintf/manifest.xml system/bin/sync-rom-spl.sh system/bin/beforemodules.sh \
         system/bin/rs4-fox-sysfs.sh init.recovery.mt6789.rc init.recovery.usb.rc system/etc/twrp.flags \
         system/etc/recovery.fstab system/bin/magiskboot system/bin/dmctl system/bin/lptools \
         system/bin/recovery system/bin/adbd system/bin/fastbootd; do
    { [ -e "$W/rec/$f" ] || [ -L "$W/rec/$f" ]; } && ok "$f" || fail "$f ABSENT"
done
reg=$(ls "$W/rec/vendor/app/mcRegistry" 2>/dev/null | wc -l); [ "$reg" -ge 28 ] && ok "mcRegistry $reg files" || fail "mcRegistry $reg files (< 28)"
for x in system/bin/sync-rom-spl.sh system/bin/beforemodules.sh system/bin/rs4-fox-sysfs.sh; do
    [ -x "$W/rec/$x" ] || fail "$x not executable in the cpio"
done
grep -h -E '^ro\.(build\.version\.(release|security_patch)|vendor\.build\.security_patch|orangefox\.(version|build)|product\.device)=' "$W/rec/prop.default" "$W/rec/system/etc/prop.default" 2>/dev/null | sort -u | sed 's/^/    /'

echo
[ $FAIL = 0 ] && echo "== ALL GATES PASS" || echo "== GATES FAILED"
exit $FAIL
