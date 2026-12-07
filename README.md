# recovery_itel_S666LN

PitchBlack Recovery Project (PBRP 3.7.1, Android 13) for the **itel RS4
(S666LN)** — MediaTek MT6789 (Helio G99), A/B, Virtual A/B, FBE + metadata
encryption.

Boots, decrypts `/data` **completely** — metadata *and* FBE, with **or without**
a screen lock — and brings up MTP and adb together from boot. Verified on
hardware:

```
/data on /dev/block/dm-12 f2fs · /data/media/0 lists Alarms Android Audiobooks DCIM
    in PLAINTEXT, not ciphertext
no screen lock   default-password path      -> decrypts at boot
PIN / pattern /  gatekeeper + secdis path   -> wrong PIN rejected,
  password                                     right PIN decrypts
UDC=musb-hdrc  state=mtp,adb  f1->ffs.mtp  f2->ffs.adb
mcDriverDaemon · keymint · keystore2 · gatekeeper · boot-hal all registered
```

🔴 **The credential path was broken in every build up to and including
3.7.1_13 (03/09/2026), and it failed as a silent HANG** on `Attempting to
decrypt FBE for user 0...`. Gatekeeper was declared in the VINTF manifest and
started by nothing, so TWRP's blocking `getService()` never returned. Anyone
without a screen lock never saw it — which is why it survived every test this
tree records. See `BLOBS-boot-hal.md` for the full account; the short version is
that it cost two blobs, one property and one mount flag.

This tree is authored for this device from its own measurements. It is not a
fork of an existing recovery tree; every fstab entry, offset and flag was derived
from the hardware or from stock firmware and checked against the running device.

---

## Building

```sh
# minimal manifest, PBRP 3.7.1 / android-13
tools/build-pbrp.sh
tools/package-pbrp.sh <recovery.cpio.lz4> <out.zip>
```

`ALLOW_MISSING_DEPENDENCIES=true` is **mandatory** — the minimal manifest drops
826 of 1061 projects and the survivors still reference them.

### 🔴 NINE patches are NOT in the build tree — re-apply after every `repo sync`

```
patches/0001-default-timezone-WIB.patch           bootable/recovery/data.cpp
patches/0002-platform-version-13.patch            build/make/core/version_defaults.mk
patches/0003-create-fscrypt-session-keyring.patch system/vold/KeyUtil.cpp
patches/0004-pbrp-ui-cleanup-and-repack-control.patch  gui/, bootable/recovery/twrpRepacker.cpp
patches/0005-blkroset-before-raw-write.patch      bootable/recovery/partition.cpp
patches/0006-reboot-param-system.patch            gui/theme/common/portrait.xml
patches/0007-partition-list-duplicates-and-names.patch
                                                  bootable/recovery/partition.cpp,
                                                  bootable/recovery/partitionmanager.cpp
patches/0008-pbrp-raw-image-rom-detection.patch   bootable/recovery/twrpinstall/twinstall.cpp,
                                                  gui/theme/common/languages/en.xml
patches/0009-format-data-deletes-userdata-dm-unconditionally.patch
                                                  bootable/recovery/partition.cpp
```

**0009 lets Format Data format a HALF-decrypted /data.** When metadata decryption
succeeds but the FBE user unlock fails (a ROM whose synthetic password this recovery cannot unlock, 2026-10-27),
the `userdata` dm device stays mapped over the raw partition while `Is_Decrypted` is
false; `Wipe_Encryption()` only deleted it when `Is_Decrypted`, so `make_f2fs` hit
"Error: In use by the system!" in the one state where formatting is the way out.
It now deletes the mapping whenever `Decrypted_Block_Device` is set.

Since 20261027 the ramdisk also carries **`dmctl`** (built here) and **`mkfs.erofs`,
`dump.erofs`, `fsck.erofs`** (prebuilts, see `PREBUILTS-erofs.txt` and BoardConfig.mk).

**0008 makes PBRP stop calling a port ROM a "Patch or Fix Package".** Every bucket
in `Prepare_Update_Binary()` tests for the 2016-era block-OTA payload
(`system.new.dat`, `vendor.new.dat`) or a MIUI marker, so a raw-image installer —
ours, and droidian's — reaches the catch-all and is announced as the opposite of
what it is about to do. 0008 adds one positive arm ahead of that catch-all: a zip
carrying `super.img` / `boot.img` / `vendor_boot.img` is a *Raw-Image ROM Package*.
Matched on the **basename**, because layouts differ — ours stores `super.img` at
the top level, droidian's stores `images/super.img`, and `FindEntry()` is an
exact-name lookup that would see neither of the other's.

🔴 **It is a MESSAGE and nothing else, deliberately.** The arm sets no
`DataManager` value, which is exactly what the catch-all did for these zips.
Verified before it was written: `pb_install_*` are `gui_msg` **string names** (21
hits = `twinstall.cpp` + 20 translations), `PB_CALL_DEACTIVATION` has **0 readers**
(6 hits: one `#define`, one init, four writes), and `STD`/`NON_STD` are both
`#define`d to `"0"` — the same DataManager key, a variable literally named `"0"`
(`variables.h:196-197`). The one flag in that block that *does* have readers is
`PB_MIUI_ZIP_TMP` (`twinstall.cpp:119, 304, 589`, gating the OTA-survival backup),
and we have never set it. CONTROL: `tw_auto_reflashtwrp` has a real `GetValue` at
`twinstall.cpp:567` and theme bindings at `portrait.xml:745, 4184`.

⚠ **It does NOT change dispatch, and cannot.** `TWinstall_zip()` picks the branch
at line 525 from the zip's structure — `update-binary` vs `payload_properties.txt`
— *before* `Prepare_Update_Binary()` classifies anything. Our package and an
AnyKernel3 kernel zip therefore take the same path and always will.

**0006 is why "Reboot System" after an install lands in system.** The reboot
happens on `tw_reboot_param`, not `tw_action_param`, and the shipped theme's
`reboot_system_routine` set only the latter — so once anything in the session
had set `tw_reboot_param` (selecting Reboot -> Recovery and backing out is
enough), every later "System" reboot used the stale target.

**0007 is why the Backup and Flash Image lists read like one phone.** Without
it, five `/mnt/vendor/*` partitions appear TWICE — `Find_Partition_By_Path()`
truncates a nested mount point to `/mnt` before looking it up, so the
"add what the fstab lacked" pass never sees them — and `display=` never
reaches either menu, because both render `Backup_Display_Name` and the v2
merge path sets only `Display_Name`.

**0005 is what makes "Automatically Reflash PBRP after flashing a ROM" work.**
Without it that feature writes ONE slot and silently fails on the other. TWRP's
`Raw_Read_Write` opens the destination successfully and then `write()` returns
**EPERM**, because `blkdev_write_iter()` refuses a block device the kernel has
marked read-only. After an A/B ROM install the OTA's TARGET slot is left in
exactly that state, so the reflash wrote `vendor_boot_a` and failed on
`vendor_boot_b` — leaving the ROM on B with the stock recovery on it. Measured
on hardware 2026-09-03:

```
1782  write vendor_boot_a -> ok
1785  Overriding slot to 'B'
1839  write vendor_boot_b -> Error writing destination fd (Operation not permitted)
```

The fix is one `ioctl(BLKROSET, 0)` before the write — exactly what this device's
own flashable zip has always done (`blockdev --setrw`, `tools/update-binary:109`),
which is why the zip works even immediately after a ROM flash and the built-in
did not.

**0003 is what makes FBE work.** Losing it silently returns you to "encrypted
with FBE" and ciphertext filenames. `installKey()` calls
`installProvisioningKey()` unconditionally *after* the modern
`FS_IOC_ADD_ENCRYPTION_KEY` ioctl has already succeeded, and that needs a session
keyring named `fscrypt`. `add_key("keyring", …)` appears nowhere in
`system/vold` or `bootable/recovery` — AOSP's vold creates it at startup, and
recovery has no vold. Creating it on miss is the whole fix.

0002 exists because `PLATFORM_VERSION` **cannot** be set from BoardConfig or the
environment: `version_defaults.mk` is included at `envsetup.mk:68` while product
config is line 312 and board config line 323, so its `ifndef` has already fired;
and soong scrubs the variable from the environment. Both were tried and both
silently produced `ro.build.version.release=12` with no build error. KeyMint binds
every key blob to the OS version and both patch levels, so getting this wrong
makes the TEE answer `KM_ERROR_KEY_REQUIRES_UPGRADE (-62)`.

---

## Installing

Prefer the **ZIP**. It swaps only the recovery fragment, on-device, against the
`vendor_boot` actually installed, and writes **both slots**:

```sh
adb sideload PitchBlack-S666LN-3.7.1_13-<date>.zip
```

The `.img` is repacked against a host-side donor and therefore pins the platform
fragment to that donor's — so it can go stale, and it has: the donor in use for
one release was three ROM builds out of date. It exists for the one case the zip
cannot serve, a device whose PBRP has already been replaced by a ROM's own
recovery and must be recovered over fastboot.

```sh
fastboot flash vendor_boot --slot=all PitchBlack-S666LN-3.7.1_13-<date>.img
```

Build it with `tools/repack-img.py`, never by hand:

```sh
# DONOR = vendor_boot.img from the LATEST ROM build's own *-signed-images.zip.
# Not a previous PBRP .img, and not a dump off the device.
unzip -j crDroidAndroid-13.0-<date>-S666LN-*-signed-images.zip vendor_boot.img
tools/repack-img.py vendor_boot.img <recovery-fragment.lz4> out.img
# then run the avbtool command it prints (footer is Algorithm NONE, so the
# salt and fingerprint are read off the donor rather than hardcoded)
```

It **self-tests before writing anything**: it repacks the donor with the donor's
own recovery fragment and refuses to continue unless that reproduces the donor
byte for byte, AVB footer included. It also rejects a donor whose platform
fragment is implausibly small, which is the "PBRP's own platform fragment is
four bytes" mistake in another costume — flash that and you get a touch UI with
no touch input.

⚠ `vendor_boot` is where recovery lives on this device (recovery-as-boot, GKI).
There is no `recovery` partition.

---

## What is in here

```
BoardConfig.mk          derived from this project's own measurements
omni_S666LN.mk          product definition
recovery/root/system/etc/recovery.fstab
                        29 entries, all 21 device paths verified to resolve on
                        the running device (8 via slotselect)
recovery/root/*.rc      init + the USB gadget work (see below)
sepolicy/               vendor + private policy
patches/                the nine tree patches above
prebuilt/               Image.gz, dtb.img, dtbo.img
recovery/root/…         stock blobs — see BLOBS-boot-hal.md for why each is here
tools/                  build, package, repack-img, and the installer's
                        update-binary
```

Two fstab facts that came from checking the device rather than copying the ROM's
fstab:

* `logo` **is** slot-selected here (`logo_a`/`logo_b`). The ROM fstab lists it
  without `slotselect`, which works there but resolves to a nonexistent
  `/dev/block/by-name/logo` in recovery.
* `init_boot` and `md1img` were missing from the first draft. `md1img` is the
  **modem** image — a "full backup" that saves nvdata but not md1img restores a
  phone whose radio has no firmware.

Decryption flags derive from the ROM fstab's own userdata line
(`fileencryption=aes-256-xts:aes-256-cts:v2+inlinecrypt_optimized`,
`keydirectory=/metadata/vold/metadata_encryption`), which is why
`TW_USE_FSCRYPT_POLICY := 2`, `TW_INCLUDE_FBE_METADATA_DECRYPT := true`, and why
`/metadata` must mount before `/data`.

---

## Gotchas that cost the most time

* **`class_start` does not exist in recovery's init.** A service with only
  `class main` is parsed, defined, and **never started**. Start it from an
  explicit trigger (`on post-fs`, after the persist mount).
* **`/system/etc/init/hw/init.rc` owns the USB gadget** and has triggers for
  `adb | fastboot | sideload | none` only — "mtp" appears nowhere in it. Do not
  hand-roll a competing gadget; fill in the missing case in its style. It takes
  two stages: relink `f1=ffs.mtp f2=ffs.adb` and restart adbd, then bind the UDC
  once *both* `sys.usb.ffs.ready` and `sys.usb.ffs.mtp.ready` are set. Doing both
  in one block cannot work — `start adbd` is asynchronous.
* **`stop adbd` kills the service cgroup**, including anything spawned from an
  adb shell; `setsid` does not save it. Loggers for USB tests must not live under
  adbd.
* **A HAL declared in the VINTF manifest and started by nobody is worse than an
  absent one.** TWRP uses the *blocking* `getService()`, so a declaration with no
  registrant turns a missing feature into an unbounded wait with no error text —
  hwservicemanager just retries `ctl.interface_start` once a second forever. This
  has now cost two hangs from the same cause: `IBootControl` (splash screen) and
  `IGatekeeper` (credential decrypt, shipped publicly). Grep the manifest against
  the `service` blocks in `recovery/root/*.rc` before shipping.
* **Test the configuration the feature is FOR, not the one you happen to run.**
  The developer's phone has no screen lock, so every decrypt measurement ever
  recorded here took `Decrypt_Device("!")` and the entire gatekeeper path — the
  one every ordinary user takes — was never once executed. `/data/system_de/0/
  spblob/` not existing is the one-command check for "this device has never had
  a credential", and therefore for "these results say nothing about users".
* **keystore2 dereferences `getDeviceHalManifest()` without a null check**, so a
  device VINTF manifest that is missing *or unparseable* SIGSEGVs it in a Binder
  thread. The manifest must also be meta-version **4.0** — PBRP's libvintf is
  `kMetaVersion{4,0}` and rejects a 5.0 vendor manifest wholesale, so the ROM's
  manifest can never be reused here.

---

## Provenance

Stock-derived blobs come from this device's own **revision 28** firmware dump
(`251212V1661`), never from a third-party recovery. `BLOBS-boot-hal.md` documents
each one and what proved it necessary.

Licensed under the Apache License, Version 2.0 — see `LICENSE`.
