#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# OrangeFox build variables for the itel RS4 (S666LN), fox_16.0.
# Sourced by build/envsetup.sh; exports only when building THIS device.

FDEVICE="S666LN"

fox_get_target_device() {
	local chkdev=$(echo "$BASH_SOURCE" | grep -w \"$FDEVICE\")
	if [ -n "$chkdev" ]; then
		FOX_BUILD_DEVICE="$FDEVICE"
	else
		chkdev=$(set | grep BASH_ARGV | grep -w \"$FDEVICE\")
		[ -n "$chkdev" ] && FOX_BUILD_DEVICE="$FDEVICE"
	fi
}

if [ -z "$1" -a -z "$FOX_BUILD_DEVICE" ]; then
	fox_get_target_device
fi

if [ "$1" = "$FDEVICE" -o "$FOX_BUILD_DEVICE" = "$FDEVICE" ]; then
	# Virtual A/B, recovery in vendor_boot (header v4, no recovery partition).
	export FOX_AB_DEVICE=1
	export FOX_VIRTUAL_AB_DEVICE=1
	export FOX_VENDOR_BOOT_RECOVERY=1
	export FOX_RECOVERY_VENDOR_BOOT_PARTITION="/dev/block/by-name/vendor_boot"

	# 🔴 The shipped vendor_boot is the ROM's own with ONLY the recovery ramdisk
	# replaced: the platform fragment (first-stage 6.12 modules, touch firmware) and
	# the DTB must be the ROM's, byte for byte. Default reference = PixelOS 17
	# Build 11 (6.12.119 LTS, KMI gen 7; sha256 checked by tools/build-fox.sh first).
	export FOX_REFERENCE_VENDOR_BOOT_IMAGE="${RS4_FOX_REFERENCE_VENDOR_BOOT:-$HOME/fox-ref/vendor_boot-pixelos17-build11.img}"

	# Operator 12-01: strip Magisk (root here is a hand-patched KSU boot.img), keep the rest.
	export FOX_DELETE_MAGISK_ADDON=1

	export FOX_USE_BASH_SHELL=1
	export FOX_ASH_IS_BASH=1
	export FOX_USE_SED_BINARY=1
	export FOX_USE_TAR_BINARY=1
	export FOX_USE_LZ4_BINARY=1
	export FOX_USE_ZSTD_BINARY=1
	export FOX_USE_FSCK_EROFS_BINARY=1
	export FOX_ENABLE_APP_MANAGER=1
	# Operator 12-03: two variants -- "Stable" for the channel, "Beta" (eng) for our debugging.
	export FOX_BUILD_TYPE="${RS4_FOX_BUILD_TYPE:-Unofficial}"
	export OF_MAINTAINER="riza220201"
	export FOX_TARGET_DEVICES="S666LN,itel-S666LN,S666LN-OP"
else
	if [ -z "$FOX_BUILD_DEVICE" -a -z "$BASH_SOURCE" ]; then
		echo "I: This script requires bash. Not processing the $FDEVICE $(basename $0)"
	fi
fi
