#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# OrangeFox Recovery (fox_16.0, Android 16 base) board config for the itel RS4
# (S666LN, MT6789), running the 6.12 kernel (Ujang-X-Hinojoburi) of the
# PixelOS 17 tree.
#
# Ported from this repo's PitchBlack tree (branch lineage-20.0). Every value is
# this project's own measurement of the device; the history of each one is in
# that branch's BoardConfig.mk and in the project notes. What changed for 6.12
# is said where it changed.

DEVICE_PATH := device/itel/S666LN

# --- architecture (same silicon as the ROM)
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

TARGET_BOARD_PLATFORM := mt6789
TARGET_BOOTLOADER_BOARD_NAME := S666LN
TARGET_NO_BOOTLOADER := true

# The device names a ROM zip may target (installcommand pre-device check).
TARGET_OTA_ASSERT_DEVICE := S666LN,itel-S666LN,S666LN-OP

# --- kernel: the 6.12 kernel package `seventeen` (device_itel_S666LN-kernel),
# vanilla 6.12.119-Ujang-X-Hinojoburi efe45fd2 (f24c6c6), DTB dc8a7c3d, DTBO 55cf6f03. Recovery
# shares the boot kernel; these only satisfy the build. The image that ships is
# the ROM's own vendor_boot with ONLY the recovery fragment replaced
# (FOX_REFERENCE_VENDOR_BOOT_IMAGE in vendorsetup.sh, tools/repack-img.py).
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

# --- 🔴 RECOVERY LIVES IN vendor_boot (no recovery partition; shares the boot kernel).
# The platform fragment (type 0x1) carries the first-stage modules + touch firmware and
# is the ROM's; this build only owns the recovery fragment (type 0x2). Gate before the
# phone: the fragment must shadow NO path of the platform fragment (a fragment that
# ships lib/modules would override the ROM's normal-boot module set).
BOARD_USES_RECOVERY_AS_BOOT :=
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true
BOARD_INCLUDE_RECOVERY_RAMDISK_IN_VENDOR_BOOT := true
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true

BOARD_FLASH_BLOCK_SIZE := 262144
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_DTBOIMG_PARTITION_SIZE := 8388608

# --- dynamic partitions, as the ROM tree (seventeen) declares them
BOARD_SUPER_PARTITION_SIZE := 9847996416
BOARD_SUPER_PARTITION_GROUPS := mtk_dynamic_partitions
BOARD_MTK_DYNAMIC_PARTITIONS_SIZE := 4294967296
BOARD_MTK_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext product vendor vendor_dlkm odm_dlkm
BOARD_USES_METADATA_PARTITION := true

TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_COPY_OUT_VENDOR := vendor

# --- A/B (Virtual A/B). Only partitions that exist on this unit with _a/_b
# (no vbmeta_system/vbmeta_vendor/init_boot content: init_boot is empty, the
# vbmeta_* are not partitions here).
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS := \
    boot \
    dtbo \
    odm_dlkm \
    product \
    system \
    system_ext \
    vbmeta \
    vendor \
    vendor_boot \
    vendor_dlkm
BOARD_USES_AB_IMAGE := true

# --- recovery fstab: the same entries PBRP proved (sdcard = mmcblk0p1, OTG,
# logo slot-selected, md1img present).
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery/root/system/etc/recovery.fstab

# --- display: 720x1612, measured.
TARGET_SCREEN_WIDTH := 720
TARGET_SCREEN_HEIGHT := 1612
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TW_THEME := portrait_hdpi
TW_EXTRA_LANGUAGES := true
TW_DEFAULT_LANGUAGE := en
TW_FRAMERATE := 60

# Backlight: measured on 6.12 in recovery (12-01) = same node as 5.10, max 4095.
TW_BRIGHTNESS_PATH := "/sys/class/leds/lcd-backlight/brightness"
TW_MAX_BRIGHTNESS := 4095
TW_DEFAULT_BRIGHTNESS := 1200

# --- temperature / battery. 🆕 6.12: the thermal + battery drivers are vendor_dlkm
# modules (loaded below from the slot's own vendor_dlkm), and zone NUMBERS differ
# between recovery and Android (battery = zone1 in recovery, zone2 in Android, zone28
# on 5.10). init.recovery.mt6789.rc resolves the zone BY TYPE (soc_max) once modules
# are loaded and links it here; with no link the gauge reads nothing (no wrong sensor).
TW_CUSTOM_CPU_TEMP_PATH := /tmp/rs4_cpu_temp
# Battery from sysfs (/sys/class/power_supply/battery), not the health HAL.
TW_USE_LEGACY_BATTERY_SERVICES := true

# --- 🆕 vendor_dlkm drivers in recovery (proven live 12-01).
# OF_LOAD_ROM_MODULES: OrangeFox mounts the INSTALLED slot's /vendor_dlkm and loads
# these with the ROM's own modules.dep (so the .ko always matches the booted kernel;
# nothing is copied into the fragment). Order = the ROM's modules.load order.
# ⚠ The charger chain bounces USB once while it binds (chg_type_det attach inquiry).
OF_LOAD_ROM_MODULES := 1
TW_LOAD_VENDOR_MODULES_EXCLUDE_GKI := true
TW_LOAD_VENDOR_MODULES := "charger_class.ko adapter_class.ko mtk_charger_algorithm_class.ko sc8950.ko sc8548_charger.ko mtk_chg_type_det.ko mt6358_battery.ko mtk_battery_manager.ko mtk_charger_framework.ko soc_temp_lvts.ko pmic_temp.ko thermal-generic-adc.ko board_temp.ko mtk_battery_oc_throttling.ko mtk_bp_thl.ko flashlight.ko flashlights-ocp81375.ko"

# --- decryption (THE reason the PBRP port existed; proven on 6.12 12-01: metadata +
# user 0 with a pattern through gatekeeper + KeyMint). The stack is the device's stock
# Trustonic userspace under recovery/root (= what the PixelOS 17 vendor ships).
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_CRYPTO_FBE := true
TW_INCLUDE_FBE_METADATA_DECRYPT := true
TW_USE_FSCRYPT_POLICY := 2
# ⚠ KeyMint binds key blobs to the OS version + both patch levels: they must EQUAL
# the installed ROM's (ahead untested, behind fatal). sync-rom-spl.sh adopts the
# ROM's own values at boot (early from the persist cache, late from the slot's
# partitions, synchronously before Decrypt_Data). The release stays the base's own 16:
# fox's CTS release list has no 17 (build/make/core/tasks/cts.mk refuses it), and the ROM's
# release (17 for PixelOS, 16 for AICP) is adopted at runtime like the patch levels --
# PBRP ran this way for months (built as 13, decrypting A16). Patch-level defaults =
# PixelOS 17 build 5 (2026-11-01, vendor 2025-04-05).
PLATFORM_VERSION := 16
PLATFORM_VERSION_LAST_STABLE := $(PLATFORM_VERSION)
PLATFORM_SECURITY_PATCH := 2026-11-01
VENDOR_SECURITY_PATCH := 2025-04-05

# --- storage / tools
RECOVERY_SDCARD_ON_DATA := true
TW_INCLUDE_NTFS_3G := true
# exFAT through the kernel driver (CONFIG_EXFAT_FS), not FUSE.
TW_NO_EXFAT_FUSE := true
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_RESETPROP := true
TW_INCLUDE_LPTOOLS := true
TW_ENABLE_ALL_PARTITION_TOOLS := true
OF_ENABLE_LPTOOLS := 1
OF_USE_DMCTL := 1
TW_EXCLUDE_APEX := true
TW_NO_SCREEN_BLANK := true
TW_USE_TOOLBOX := true
# The USB gadget is ours (init.recovery.usb.rc: adb + MTP + fastbootd on musb-hdrc).
TW_EXCLUDE_DEFAULT_USB_INIT := true
TW_HAS_MTP := true

# --- OrangeFox
OF_MAINTAINER := riza220201
# OF_SCREEN_H is the theme's design height at its 1080-px design WIDTH (gui/pages.cpp: scale_w =
# fb_w/1080, scale_h = fb_h/OF_SCREEN_H), NOT the panel height: 1612 * 1080/720 = 2418 gives a
# uniform 0.667x. 1612 (fox build 11) scaled height 1.0x vs width 0.667x -- operator: "the
# resolution looks very wrong". OF_STATUS_H is in the same 1080-wide units.
OF_SCREEN_H := 2418
OF_STATUS_H := 96
OF_STATUS_INDENT_LEFT := 48
OF_STATUS_INDENT_RIGHT := 48
OF_ALLOW_DISABLE_NAVBAR := 0
# patch 0001's WIB as OrangeFox's own knob.
OF_DEFAULT_TIMEZONE := WIB-7
# Torch: /sys/class/torch/torch/torch_level (our ocp81375 driver) through an LED-class
# shim made by init.recovery.mt6789.rc. ⚠ In recovery the LED stays dark (12-01, open).
OF_FLASHLIGHT_ENABLE := 1
OF_FL_PATH1 := /tmp/fox_torch
OF_QUICK_BACKUP_LIST := /boot;/data;
OF_NO_TREBLE_COMPATIBILITY_CHECK := 1

# 🔴 Reflash after a ROM install = ramdisk-only repack of EACH slot against its own
# vendor_boot. Without this flag fox's Flash_Current_Twrp() dd's the WHOLE active
# vendor_boot over the inactive slot -- platform fragment (first-stage modules) and DTB
# included -- i.e. it would overwrite a just-installed ROM's vendor_boot with the old
# ROM's. patches-fox16/0001
# makes the second slot repack against its own image and #errors if this is unset.
OF_RECOVERY_AB_FULL_REFLASH_RAMDISK := 1

# --- 🆕 fox_16.0 NEEDED gaps (tools/fox-gates.sh G3/G7):
# The stock A12 KeyMint service (the ROM's own, decrypt stack) links the A12 libraries
# android.hardware.security.{keymint,secureclock,sharedsecret}-V1-ndk_platform.so. This A16
# base's keymint-V1-ndk is NOT a substitute: RemotelyProvisionedComponent moved to the
# separate rkp interface, so the service dies with "cannot locate symbol
# ...BnRemotelyProvisionedComponentD2Ev" (fox build 8, on the phone). The three real
# _platform libraries ship in recovery/root/system/lib64: the VNDK v31 copies the PixelOS 17
# device tree already carries for the same service (prebuilts/vndk31, commit 522c555),
# sha256 683cbfc1 / 2b5b1c44 / ef38d730; every import resolves in this ramdisk (G7).
# Built into system/lib64 but never relinked into the ramdisk ("built is not shipped"):
# recovery itself + libtar + fscryptpolicyget need libsysutils; lpdumpd/liblpdump need
# libfs_mgr_binder + libsnapshot.
TARGET_RECOVERY_DEVICE_MODULES += libsysutils libfs_mgr_binder libsnapshot
RECOVERY_LIBRARY_SOURCE_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/libsysutils.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libfs_mgr_binder.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libsnapshot.so

# logd + logcat in recovery (as fox's reference device): without them every ALOG of the
# stock HALs is lost -- the gatekeeper "exited with status 0" of build 8 left no trace.
TARGET_USES_LOGD := true
TWRP_INCLUDE_LOGCAT := true

# Stock MTK boot-control impl (recovery/root/system/lib64/hw, stock ce1d8bc5..., patched
# `--add-needed libshim_base.so` -> see shims/Android.bp) imports
# android::base::Trim(const std::string&), gone from A16 libbase: without the shim
# boot-hal-1-2 dies in the linker and slot control is lost (G7 on fox build 8).
#
# 🔴 And one instruction patched (file offset 0xbf50, SetBootRegionSlot): `cbz w21` -> `cbnz w21`
# (0x34fff5d5 -> 0x35fff5d5). The stock HAL switches the UFS boot LUN first with the old
# UFS_IOCTL_QUERY (0x5388) on /dev/block/sdc -- gone on 6.12 -- then with libmtk_bsg's
# ioctrl_w_attr(/dev/ufs-bsg0), which returns 0 on SUCCESS; the stock branch treats 0 as failure
# and falls into the eMMC path ("Could not read EXT_CSD" -> "Operation failed"). Proven 12-01 on
# 6.12: ufshcd_upiu trace = write attribute IDN 0 (bBootLunEn) = 2, query response 0x00 (success),
# while bootctl said rc 70; with the patch swapped in live, `bootctl set-active-boot-slot 1` rc 0.
# On 5.10 the old ioctl always succeeds first, which is why the inverted branch was never reached.
# Chain: stock ce1d8bc5 -> +libshim_base edf46d02 -> +cbnz 44882ccc.
TARGET_RECOVERY_DEVICE_MODULES += libshim_base
RECOVERY_LIBRARY_SOURCE_FILES += $(TARGET_OUT_SHARED_LIBRARIES)/libshim_base.so

# task_profiles.json: fox_16.0 ships none in recovery (prebuilt/Android.mk:507), but logd
# aborts without it (fox build 9 on the phone: "Failed to find SCHED_SP_BACKGROUND task
# profile ... failed to set background scheduling policy" -> SIGABRT, restarting). Ship the
# base's OWN A16 file (built for TW_INCLUDE_CRYPTO), never PBRP's A12 one.
BOARD_RECOVERY_IMAGE_PREPARE += cp -f $(TARGET_OUT_ETC)/task_profiles.json $(TARGET_RECOVERY_ROOT_OUT)/system/etc/task_profiles.json;
