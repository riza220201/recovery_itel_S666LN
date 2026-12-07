# recovery_itel_S666LN

**OrangeFox Recovery** (`fox_16.0`, Android 16 base) for the **itel RS4 (S666LN)** — MediaTek MT6789
(Helio G99), A/B, Virtual A/B, FBE + metadata encryption, running the **6.12 kernel** of the PixelOS 17
(Android 17) ROM.

| branch | what |
|---|---|
| **`fox_16.0`** (default) | OrangeFox R12.0, Android 16 base, 6.12 kernel ROMs |
| `lineage-20.0` | PitchBlack Recovery 3.7.1 (Android 13 base, 5.10 kernel ROMs). Not developed any more. |

This tree is authored for this device from its own measurements, ported from this repository's own
PitchBlack tree. It is not a fork of another recovery tree for this phone.

## Status

Measured on hardware on 07/12/2026 — **R12.0 Beta** (`eng`), on PixelOS 17 Build 11 (kernel 6.12.119):

- decrypts `/data` (metadata + FBE)
- **fastbootd over USB**: `adb reboot fastboot`, and switching to fastboot from inside OrangeFox
  (`is-userspace: yes`, `current-slot`, `super-partition-name` answer)
- MTP and ADB at the same time; ADB sideload, with USB back to MTP + ADB afterwards
- boots from both slots (slot B by `adb reboot recovery`, slot A by the bootloader's `fastboot reboot recovery`)
- the installer zip (below) writes both slots, each keeping its own platform fragment

Proven on the previous test builds (b14–b16, 01/12/2026) with the same code, not re-tested on R12.0 Beta:
pattern decrypt, decrypt on the first boot after a security-patch change, slot switching (stock boot
HAL), Format Data on A/B, the per-slot vendor_boot reflash menu.

Known issues:

- an `adb push` of a large file to the microSD **while OrangeFox exports it over MTP** can reset USB; copy
  files to the card from Android or a PC first
- `fastboot getvar battery-voltage` reads 0 when the phone reboots straight into fastbootd
- the flashlight LED stays dark in recovery (the same driver lights it in Android)

## How the recovery is laid out

There is no recovery partition. The recovery is the `recovery` ramdisk fragment of **vendor_boot**
(header v4); the other fragment (the *platform* fragment: first-stage kernel modules, touch firmware) and
the DTB belong to the ROM and its kernel, and both fragments are loaded in recovery. So a recovery image
must always be the ROM's own vendor_boot with **only** the recovery fragment replaced.

- `tools/repack-img.py <ROM vendor_boot.img> <recovery.cpio.lz4> <out.img>` builds that image.
- `tools/package-fox.sh <recovery.cpio.lz4> <out.zip>` builds the flashable zip. Its installer
  (`tools/update-binary-fox`) does the swap on the phone, in **each slot's own** vendor_boot, and writes
  nothing unless both slots pass a control (recovery fragment = ours, platform fragment unchanged).
  Both slots, because AOSP-style ROMs install to the inactive slot and switch to it. Each its own, because
  the two slots can hold different ROMs with different kernel modules.
- A ROM install or OTA replaces vendor_boot (and OrangeFox with it): flash the zip again afterwards.

## Building

```sh
# OrangeFox fox_16.0 (https://gitlab.com/OrangeFox/sync)
repo init -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0 --depth=1
repo sync -c
git clone -b fox_16.0 https://github.com/riza220201/recovery_itel_S666LN device/itel/S666LN

# the target ROM's vendor_boot (e.g. from its payload.bin) as the reference
export RS4_FOX_REFERENCE_VENDOR_BOOT=<vendor_boot.img> RS4_FOX_REFERENCE_SHA256=<its sha256>
VARIANT=eng RS4_FOX_BUILD_TYPE=Beta device/itel/S666LN/tools/build-fox.sh
```

`build-fox.sh` applies `patches-fox16/` (on OrangeFox `bootable/recovery` `2a59df0`; `apply.sh` refuses any
other base), lunches `twrp_S666LN-bp2a-$VARIANT` and builds `vendorbootimage`. The output that matters is
`out/target/product/S666LN/obj/PACKAGING/vendor_ramdisk_fragments_intermediates/recovery.cpio.lz4`; the
build's own `vendor_boot.img` carries a 4-byte placeholder platform fragment and is not flashable.

Then gate and package:

```sh
tools/repack-img.py <ROM vendor_boot.img> recovery.cpio.lz4 fox.img
tools/fox-gates.sh fox.img <ROM vendor_boot.img>    # G1-G7: platform/DTB/header == ROM's, nothing
                                                    # shadowed, NEEDED + symbols resolve, VINTF, size
tools/package-fox.sh recovery.cpio.lz4 OrangeFox-<version>-S666LN.zip
```

**Only `eng` (or `userdebug`) builds.** OrangeFox's recovery policy makes `recovery`, `init`, `adbd`,
`fastbootd`, `logd`, `ueventd` and `postinstall` permissive, and AOSP refuses that in a `user` build
(`permissive domains not allowed in user builds`). OrangeFox's own Stable releases are `eng` builds too;
Stable and Beta differ only in `FOX_BUILD_TYPE`.

## Patches (`patches-fox16/`, on OrangeFox `bootable/recovery`)

| patch | what |
|---|---|
| 0001 | vendor_boot reflash per slot (each slot repacked against its own image) + repack control |
| 0002 | partition list: no duplicates, real names |
| 0003 | reflash menu writes both slots; the "after ROM" checkbox only the slot the ROM wrote |
| 0005 | Format Data: alias symlinks skipped, a pre-format hook frees `/data` |

(0004, a bounded USB wait after sideload, was dropped: upstream `188892b` does the same.)

## Device-specific notes

- **fastbootd** needs two things from `init.recovery.usb.rc`: the health HAL started together with
  fastboot (fastbootd looks it up *before* it opens its USB endpoints and waits for it forever), and the
  `mtp,adb` composition's `f2` link removed on `none` (OrangeFox's own `none` action removes only `f1`;
  a stale `ffs.adb` fails every later bind with `-ENODEV`).
- **Boot HAL**: the stock MediaTek implementation inverts its UFS-BSG success check on this kernel; the
  shipped copy carries a one-instruction fix (`cbz` → `cbnz`). See `BLOBS-boot-hal.txt`.
- **Kernel modules** come from the ROM: reboot-mode drivers from the platform fragment's
  `modules.load.recovery`, battery/charger/thermal drivers from the installed slot's `vendor_dlkm`
  (`OF_LOAD_ROM_MODULES`), so they always match the kernel that is booted.

## Provenance

Stock-derived blobs come from this device's own **revision 28** firmware dump (`251212V1661`), never from
a third-party recovery; `BLOBS-boot-hal.txt` documents each one and what proved it necessary.
`PREBUILTS-erofs.txt` lists the erofs tools (built from AOSP source) and their sha256s.

Licensed under the Apache License, Version 2.0 — see `LICENSE`.
