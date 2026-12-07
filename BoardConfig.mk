#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# PitchBlack Recovery board config for the itel RS4 (S666LN, MT6789).
#
# Every value here is derived from THIS project's own measurements of the
# device -- device_itel_S666LN/BoardConfig.mk, the stock vendor_boot, and
# on-device readings -- not copied from another RS4 tree. That matters: the
# whole reason this recovery exists is that full backup was the last remaining
# dependency on a banned source, so a port that imports that source's config
# would defeat its own purpose.

DEVICE_PATH := device/itel/S666LN

# --- architecture. Mirrors device_itel_S666LN/BoardConfig.mk exactly; the
# recovery runs on the same silicon as the ROM.
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := cortex-a76
TARGET_CPU_VARIANT_RUNTIME := cortex-a76
TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-2a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a55
TARGET_2ND_CPU_VARIANT_RUNTIME := cortex-a55
TARGET_USES_64_BIT_BINDER := true

TARGET_BOARD_PLATFORM := mt6789
TARGET_NO_BOOTLOADER := true
# The device names this recovery will accept a ROM zip for.
#
# 🔴 THIS IS A PREREQUISITE FOR THE ROM'S IDENTITY CHANGE, not cosmetics.
# twrpinstall/installcommand.cpp:145-169 requires the zip's META-INF metadata
# `pre-device` to equal ONE OF the recovery's own ro.product.device /
# ro.product.model / ro.product.name, or an entry in ro.twrp.target.devices --
# which twrp.cpp:401 sets from this variable. Anything else is INSTALL_ERROR
# "Package is for product X but expected Y".
#
# In recovery those three read S666LN / "itel RS4" / omni_S666LN, and they are
# the RECOVERY's identity: changing the ROM's does not change them. And the ROM's
# pre-device is generated from the ROM's ro.product.device
# (build/make/tools/releasetools/common.py:433), which is exactly the property
# the planned identity fix moves to `itel-S666LN`. So a ROM built with the new
# identity would be REFUSED by a recovery that only accepts S666LN.
#
# The matcher splits on a delimiter CHARACTER SET ("[,|]" passed to
# android::base::Split, so comma and pipe both separate), hence a list works.
# S666LN keeps every existing zip installable; the other two cover the identity
# change whichever field it ends up driving.
#
# ⚠ This only protects users who update their recovery FIRST. Anyone still on an
# older PBRP is unaffected by this line, so the ROM side should ALSO pin
# `ota_override_device` to S666LN so pre-device never moves at all.
TARGET_OTA_ASSERT_DEVICE := S666LN,itel-S666LN,S666LN-OP

# --- kernel. The ROM ships a vanilla 5.10.260 built from itel-rs4-kernel and
# imported as a prebuilt; recovery uses the SAME Image.gz. Do not substitute the
# ksunext kernel here -- root belongs to a hand-patched boot.img flashed on top,
# never to a shipped artifact.
BOARD_KERNEL_IMAGE_NAME := Image.gz
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/Image.gz
TARGET_PREBUILT_DTB := $(DEVICE_PATH)/prebuilt/dtb.img
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img
BOARD_INCLUDE_DTB_IN_BOOTIMG :=

BOARD_BOOT_HEADER_VERSION := 4
BOARD_KERNEL_PAGESIZE := 4096
BOARD_KERNEL_BASE := 0x3fff8000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x26f08000
BOARD_KERNEL_TAGS_OFFSET := 0x07c88000
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,64N2
BOARD_RAMDISK_USE_LZ4 := true

BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --base $(BOARD_KERNEL_BASE)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --pagesize $(BOARD_KERNEL_PAGESIZE)
BOARD_MKBOOTIMG_ARGS += --dtb $(TARGET_PREBUILT_DTB)

# --- 🔴 RECOVERY LIVES IN vendor_boot. There is no recovery partition on this
# device, and recovery shares the boot kernel.
#
# ⚠ The recovery fragment supplies the vendor ramdisk at NORMAL boot as well
# (measured 2026-08-06), so a botched fragment breaks normal-boot module loading
# and not merely recovery. Test as a separate fastboot image before shipping.
#
# ⚠ BOTH vendor_ramdisk fragments must survive. Measured on build 70's
# vendor_boot.img:
#     fragment 0 (platform, type 0x1)   8,321,463 B
#     fragment 1 (recovery, type 0x2)  14,965,666 B
#     dtb + header                        202,496 B
#     ------------------------------------------------
#     used 23,489,625 of 67,108,864  ->  ~43.6 MB headroom
# The PLATFORM fragment carries all four touch firmware blobs and the patched
# adaptive-ts.ko. Drop it and you get a touch UI with no touch input.
BOARD_USES_RECOVERY_AS_BOOT :=
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true
BOARD_INCLUDE_RECOVERY_RAMDISK_IN_VENDOR_BOOT := true
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true

BOARD_FLASH_BLOCK_SIZE := 262144
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_SUPER_PARTITION_SIZE := 9847996416
BOARD_USES_METADATA_PARTITION := true

TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_COPY_OUT_VENDOR := vendor

# --- A/B. Virtual A/B, one physical copy plus COW snapshots.
# A/B. AB_OTA_UPDATER without AB_OTA_PARTITIONS is a hard error
# (build/make/core/Makefile:4795). The list is the partitions that actually
# carry _a/_b suffixes on this unit, read off /dev/block/by-name rather than
# assumed -- logical ones first, then the slotted images.
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS := \
    system \
    system_ext \
    product \
    vendor \
    vendor_dlkm \
    odm_dlkm \
    boot \
    init_boot \
    vendor_boot \
    dtbo \
    vbmeta \
    vbmeta_system \
    vbmeta_vendor
BOARD_USES_AB_IMAGE := true
# ⚠ PRODUCT_USE_DYNAMIC_PARTITIONS is NOT a BOARD_ variable and is readonly by
# the time BoardConfig.mk is read -- assigning it here is a hard error. It
# lives in omni_S666LN.mk instead. device_itel_S666LN/BoardConfig.mk:451
# records the same split for the ROM tree; this repeated it.

# --- recovery fstab. The SAME fstab first-stage init and /vendor use, exactly
# as the ROM tree does -- one file, so recovery and normal boot cannot disagree
# about a mount point. Its sdcard and usb-otg entries (11240000.mmc*,
# 11230000.msdc*, mt_usb*) were verified present on 2026-08-18; the older
# "recovery has no sdcard entry" note is stale.
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery/root/system/etc/recovery.fstab

# --- display. 720x1612 panel (measured from a screencap on build 69).
TARGET_SCREEN_WIDTH := 720
TARGET_SCREEN_HEIGHT := 1612
TARGET_RECOVERY_PIXEL_FORMAT := "RGBX_8888"
TW_THEME := portrait_hdpi
TW_EXTRA_LANGUAGES := true

# Backlight. Measured on the running device: max_brightness reads 4095, and the
# node is the leds class one. ⚠ That node is a SECONDARY interface -- the panel
# is actually driven through the display driver's lcm_setbacklight_cmdq -- but
# it is the one recovery can write, and writing it does light the panel
# (verified 2026-08-19 when the screen came back from a zero backlight).
TW_BRIGHTNESS_PATH := "/sys/class/leds/lcd-backlight/brightness"
TW_MAX_BRIGHTNESS := 4095
TW_DEFAULT_BRIGHTNESS := 1200

# --- temperature readout.
# TWRP defaults to /sys/class/thermal/thermal_zone0/temp (data.cpp:710). On this
# device zone0 is `soc_max`, and EVERY cpu_*/gpu_*/soc_* zone returns EINVAL:
#     cat /sys/class/thermal/thermal_zone0/temp
#     cat: ... Invalid argument
# The MTK LVTS sensors need a thermal HAL that recovery does not run, so there
# is no CPU temperature to be had here. That empty read is why the gauge showed
# 0 degrees.
#
# Measured on the device: of 29 zones, exactly one reports a usable value:
#     thermal_zone28  battery  37000
# so the gauge shows BATTERY temperature. That is not the CPU, and it is
# labelled as CPU in the UI; it is the only real sensor available in recovery.
#
# [!] Unquoted on purpose. twcommon.h:38 is EXPAND(x) -> STRINGIFY(x) -> #x, so
# a quoted value would stringify to a path with embedded quotes.
# [!] Zone numbering comes from driver probe order. If a kernel change reorders
# them this silently reads the wrong sensor; check `cat .../thermal_zone28/type`
# still says `battery`.
TW_CUSTOM_CPU_TEMP_PATH := /sys/class/thermal/thermal_zone28/temp

# --- battery readout.
# Read the battery from sysfs instead of the health HAL.
#
# twrp.cpp:456 picks between two paths: with TW_USE_LEGACY_BATTERY_SERVICES it
# fopen()s /sys/class/power_supply/battery/{capacity,status}; without it, it
# calls GetBatteryInfo(), which goes through libhealthhalutils to
# IHealth::getService().
#
# That HAL route is fragile here. PBRP ships android.hardware.health@2.0-service
# and @2.1-service, but BOTH are `disabled` in their rc files with no `interface`
# lines, so nothing can start them and nothing lazy-starts them either. It only
# ever worked by accident: with NO parseable device VINTF manifest, libhidl logs
# "Potential race detected. The VINTF manifest is not being enforced" and falls
# back to a PASSTHROUGH lookup, which finds
# /system/lib64/hw/android.hardware.health@2.0-impl-2.1.so.
#
# Adding our own manifest (needed for keymint) made the manifest authoritative,
# health is not declared in it, and the passthrough fallback stopped. The gauge
# vanished -- reported the first time a build ever reached the main menu WITH
# that manifest present. sysfs has no such dependency.
TW_USE_LEGACY_BATTERY_SERVICES := true

# --- decryption. THE REASON THIS PORT EXISTS.
# fscrypt v2 policy: Android 11+ and this device is FBE, not FDE. The
# vold.decrypt=trigger_restart_framework path is FDE-only and does not apply.
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_CRYPTO_FBE := true
TW_INCLUDE_FBE_METADATA_DECRYPT := true
TW_USE_FSCRYPT_POLICY := 2
# ⚠ THESE THREE MUST MATCH THE ROM EXACTLY. They are not cosmetic.
#
# KeyMint binds every key blob to the OS version and the two patch levels, and
# `strings` on the stock keymint binary shows these are the ONLY three
# properties it reads:
#     ro.build.version.release  ro.build.version.security_patch
#     ro.vendor.build.security_patch
#
# The TWRP recipe value here was 2127-12-31 / 16.1.0 -- a deliberate far-future
# date. On this device that is fatal: the TEE saw the real metadata key as stale
# and answered KM_ERROR_KEY_REQUIRES_UPGRADE (-62), then failed the upgrade with
# KM_ERROR_INVALID_ARGUMENT (-38), so /data never decrypted and TWRP hung
# forever in waitForService() before even drawing its UI.
#
# Measured on the running ROM (build 71), which is what created the key:
#     /system/build.prop  ro.build.version.release=13
#                         ro.build.version.security_patch=2024-09-05
#     /vendor/build.prop  ro.vendor.build.security_patch=2025-04-05
#
# Proven on the device: with resetprop setting exactly these three values,
# /data decrypted and mounted (dm-12, 228G). With 2127-12-31 it does not.
#
# If the ROM's security patch level ever changes, change it here too.
#
# 🔴 2026-08-24: IT CHANGED, AND THIS LINE WAS NOT UPDATED WITH IT. Tier B moved
# the ROM from 2024-09-05 to 2026-02-01 (build 74). The recovery kept declaring
# 2024-09-05, so build 74's vold upgraded the metadata key blob to the new patch
# level -- Android has an upgrade path (system/vold/KeyStorage.cpp,
# CommitUpgradedKey) -- and PBRP, still reporting the OLD level, was then refused
# by rollback protection. There is no downgrade path; a recovery BEHIND the ROM
# can never open the key.
#
# Symptom, exactly as this comment predicted: /dev/block/mapper has no userdata
# entry, "Unable to decrypt metadata encryption", "FBE setup failed. Trying
# FDE...", 0 MB internal storage, and PBRP reporting the volume unencrypted.
# /metadata itself mounts fine and ro.crypto.state reads encrypted.
#
# ⚠ The recovery's OWN sources are not at 2026-02; this value exists to satisfy
# KeyMint's key binding, not to advertise a patch level to a user. Keep it equal
# to the ROM's -- ahead is untested, behind is fatal.
# [!] PLATFORM_VERSION is NOT set here. version_defaults.mk:130 guards it with
# `ifndef` and runs BEFORE this file, so an assignment here is silently dead --
# the built image came out with ro.build.version.release=12. It is exported by
# tools/build-pbrp.sh instead. The other two below DO work from here.
PLATFORM_SECURITY_PATCH := 2026-02-01
VENDOR_SECURITY_PATCH := 2025-04-05
TW_DEFAULT_LANGUAGE := en

# --- storage / misc
RECOVERY_SDCARD_ON_DATA := true
TW_INCLUDE_NTFS_3G := true

# Mount exFAT with the KERNEL driver, not FUSE.
#
# TWRP prefers exfat-fuse purely because the binary exists: partition.cpp:1597
#   if (Current_File_System == "exfat" && Path_Exists("/system/bin/exfat-fuse"))
# and the kernel path at :1690 is guarded by `if (!exfat_mounted ...)`, so it is
# never reached. Measured on the device 2026-08-20, mounting an OTG stick:
#   I:cmd: /system/bin/exfat-fuse -o big_writes,max_read=131072,... /dev/block/sdd1 /usb_otg
#
# This kernel has exfat natively -- CONFIG_EXFAT_FS=y, and `exfat` is listed in
# /proc/filesystems on the running recovery -- so the FUSE round-trip buys
# nothing and costs throughput on every read and write. Installing a 1.6 GB ROM
# zip from OTG goes through it.
#
# The flag removes the binary (Android.mk:606 drops it from TWRP_REQUIRED_MODULES,
# :789 stops building it) and defines -DTW_NO_EXFAT_FUSE. With the binary gone the
# Path_Exists test fails, the probe block is skipped, and mount() runs with fstype
# "exfat". If that fails, :1692 falls back to vfat, so the safety net survives.
#
# ⚠ It does NOT remove exFAT support: mkexfatfs and fsck.exfat are gated by
# TW_NO_EXFAT, which stays unset, so Format and Repair still work.
#
# 🔑 What is given up: upstream uses a successful FUSE mount as a PROBE, then
# unmounts and lets the kernel mount it -- because "some kernels let us mount
# vfat as exfat which doesn't work out too well" (partition.cpp:1608). Without
# the binary there is no probe, and detection rests on Check_FS_Type()/blkid.
# That is the correct trade here: blkid reads the exFAT superblock directly, and
# this is one known kernel rather than the arbitrary set upstream supports.
TW_NO_EXFAT_FUSE := true
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_RESETPROP := true

# --- the liblp partition tools. Needed to FLASH A PORTED ROM, nothing less.
#
# A port-ROM installer cannot use the ROM's own logical partition sizes: the
# donor's system/vendor/product are a different shape, and a raw write can
# never grow a logical partition (Flash_Image refuses an image larger than the
# current extent, and it is right to -- only lpmake or update_engine can move
# an extent). What every port installer for this class of device does instead is
# rewrite the super METADATA from the recovery shell:
#
#     lptools clear-cow
#     lptools unmap system$SLOT && lptools remove system$SLOT      (x6)
#     lptools create system$SLOT <donor size>                      (x6)
#     lptools map system$SLOT                                      (x6)
#     <decompress the donor image straight onto /dev/block/mapper/system$SLOT>
#
# 🔴 IT WAS NEVER A BUILD PROBLEM -- THE BINARIES WERE BEING BUILT ALL ALONG AND
#    INSTALLED WHERE THIS PRODUCT THROWS THEM AWAY. Measured 2026-09-08 in the
#    build tree:
#      out/target/product/S666LN/system/bin/lptools          EXISTS
#      out/target/product/S666LN/system/bin/lpdump           EXISTS
#      out/target/product/S666LN/recovery/root/system/bin/   NEITHER
#    bootable/recovery/Android.mk:187-195 already adds lpdump and lptools to
#    TWRP_REQUIRED_MODULES whenever PRODUCT_USE_DYNAMIC_PARTITIONS is true (it
#    is, omni_S666LN.mk:31), which is why they COMPILED. But required-module
#    resolution installs the ordinary device variant into $(TARGET_OUT)/bin --
#    the system image, which this product never builds and never ships. Only
#    bootable/recovery/prebuilt/Android.mk copies a binary into the recovery
#    ramdisk, and its lp* block (:317-337) is gated on THIS flag.
#
# What the flag brings in, all of it relinked against the libs already in the
# ramdisk (liblp, libfs_mgr, libsparse, libbase, libcutils, libutils,
# libhidlbase and android.hardware.boot@1.1 are all present -- checked in the
# shipped fragment before setting this):
#     lptools                    create/remove/resize/replace/map/unmap/free/
#                                unlimited-group/clear-cow  -- the one that matters
#     lpdump lpdumpd bootctl     read the metadata back, and the slot
#     lpmake lpadd lpflash lpunpack   the rest of the family, for completeness
#
# ⚠ Two things a port installer on THIS device has to know, neither of which
#   the tools can tell you:
#   1. Our ROM declares BOARD_MTK_DYNAMIC_PARTITIONS_SIZE := 4 GiB
#      (device_itel_S666LN/BoardConfig.mk:397), so the group ceiling on a
#      device running our ROM is 4 GiB, not the ~9.16 GiB the super can hold.
#      A donor set larger than that needs `lptools unlimited-group` FIRST or
#      `lptools create` fails with "Not enough space to resize partition".
#   2. `lptools clear-cow` deletes the Virtual A/B snapshot partitions. Do it
#      only with no update pending -- upstream guards this with the boot HAL's
#      merge status, and that guard is compiled out of lptools_static (we ship
#      the dynamic one, which keeps it, but the HAL has to be up to answer).
TW_ENABLE_ALL_PARTITION_TOOLS := true

# 🔴 …and one library the flag itself gets wrong on a tree this old. PBRP's
# prebuilt/Android.mk:330 relinks `liblpdump_interface-V1-cpp.so`, the name
# AOSP gave that AIDL interface AFTER versioning went in. Here it is still
#     out/target/product/S666LN/system/lib64/liblpdump_interface-cpp.so
# so the -V1 line copies nothing, silently, and lpdump + lpdumpd land in the
# ramdisk unable to start:  CANNOT LINK EXECUTABLE — liblpdump_interface-cpp.so.
# Caught by reading the NEEDED list of every binary the flag installed against
# what was actually in system/lib64, BEFORE flashing — `ls` says the tool is
# there either way. lptools does NOT need it; lpdump does.
TW_RECOVERY_ADDITIONAL_RELINK_LIBRARY_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/liblpdump_interface-cpp.so

# --- dmctl: the device-mapper itself, from the recovery shell. (2026-10-27)
# Format Data on a half-decrypted /data -- metadata layer mapped as dm-N, the FBE user
# NOT unlocked -- died in make_f2fs with "Error: In use by the system!": the dm device
# held the raw partition, and the recovery had no tool to list or remove it (no dmctl,
# no dmsetup). Patch 0009 fixes Format Data itself; dmctl is for every other case
# (`dmctl list devices`, `dmctl delete userdata`). Built from THIS tree's
# system/core/fs_mgr/tools (static libfs_mgr; libbase + liblog already in the ramdisk).
# TARGET_RECOVERY_DEVICE_MODULES makes it build; only the relink list puts it in the
# ramdisk (the lptools lesson above: built is not shipped).
TARGET_RECOVERY_DEVICE_MODULES += dmctl
TW_RECOVERY_ADDITIONAL_RELINK_BINARY_FILES += $(TARGET_OUT_EXECUTABLES)/dmctl

# --- mkfs.erofs / dump.erofs / fsck.erofs: PREBUILTS in recovery/root/system/bin. (2026-10-27)
# This tree's external/erofs-utils is an Android 12L snapshot whose mkfs.erofs is
# cc_binary_host only (no device variant, no dump/fsck). The binaries are the RECOVERY
# variants of AOSP erofs-utils, built 2026-08-18 by our own clean crDroid tree
# (out/target/product/S666LN/recovery/root/system/bin -- AOSP source, no device-tree
# content; not a pre-clean-tree "shipped" build). Measured before shipping: NEEDED is
# libc, libm, libdl, libc++ only; version nodes LIBC + LIBC_N; and all 178 / 47 / 57
# undefined symbols are DEFINED by this ramdisk's own lib64 -- 0 missing. sha256 in
# PREBUILTS-erofs.txt (repo root, not the ramdisk).
TW_HAS_MTP := true
# [!] TW_MTP_DEVICE deliberately NOT set. It would define USB_MTP_DEVICE, the
# fallback path in mtp_MtpServer.cpp, and /dev/mtp_usb is the KERNEL f_mtp
# gadget which this kernel does not have (creating functions/mtp.gs0 fails with
# ENOENT on the device). TWRP prefers FFS when /dev/usb-ffs/mtp/ep0 is writable,
# which init.recovery.usb.rc now provides.
TW_EXCLUDE_APEX := true
TW_NO_SCREEN_BLANK := true
TW_SCREEN_BLANK_ON_BOOT := true
TW_USE_TOOLBOX := true

# --- SELinux. Recovery reuses the ROM tree's policy so the TEE stack keeps the
# labels it was granted; without them keymint cannot open its own trustlets.
BOARD_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy

# --- 🔴 EXPORT THE TW_*/PB_* VARIABLES INTO SOONG. MUST BE LAST.
#
# bootable/recovery does NOT read TW_THEME from make. It reads it from a soong
# VendorConfig namespace:
#   bootable/recovery/soong/makevars.go:8
#     makeVars := ctx.Config().VendorConfig("pbVarsPlugin")
# and vendor/pb/config/BoardConfigSoong.mk is what populates that namespace from
# the TW_* variables set above.
#
# Without this include every TW_* assignment in this file is invisible to the
# recovery build, and it dies in soong bootstrap with
#   (theme selection failed; exiting)
# listing the valid themes -- which reads as "TW_THEME is unset" even though it
# is set right here. Include it AFTER the assignments, or it exports nothing.
include vendor/pb/config/BoardConfigSoong.mk
