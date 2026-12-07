#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# OrangeFox Recovery product for the itel RS4 (S666LN, MT6789), fox_16.0.
#
# Built from OrangeFox's official sources and THIS project's own device tree
# (the PBRP tree, branch lineage-20.0, ported) -- nothing from any other RS4
# recovery. That is the reason this recovery exists at all: a custom recovery
# is a provenance item, like the device tree.

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)

# Virtual A/B: the ROMs this recovery installs are Virtual A/B payload OTAs.
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota.mk)

# TWRP/OrangeFox common product config (vendor/twrp, fox_16.0).
$(call inherit-product, vendor/twrp/config/common.mk)

# Belongs here, not in BoardConfig.mk (readonly there).
PRODUCT_USE_DYNAMIC_PARTITIONS := true

PRODUCT_DEVICE := S666LN
PRODUCT_NAME := twrp_S666LN
PRODUCT_BRAND := Itel
PRODUCT_MODEL := itel RS4
PRODUCT_MANUFACTURER := Itel
PRODUCT_RELEASE_NAME := S666LN

# Launch API of the device (stock A12); PixelOS 17 keeps it (no init_boot).
PRODUCT_SHIPPING_API_LEVEL := 31

# Identity is the device's real one.
PRODUCT_BUILD_PROP_OVERRIDES += \
    TARGET_DEVICE=S666LN \
    PRODUCT_NAME=S666LN

# Partition tools in the RECOVERY ramdisk (lptools/lpdump come with
# TW_ENABLE_ALL_PARTITION_TOOLS / OF_ENABLE_LPTOOLS; fastbootd for userspace
# fastboot; update_engine_sideload for A/B payload installs).
PRODUCT_PACKAGES += \
    fastbootd \
    update_engine_sideload \
    android.hardware.fastboot@1.1-impl-mock

# The FBE decryption stack is NOT built here: it is the device's stock Trustonic
# userspace (the same files the PixelOS 17 vendor tree ships), placed under
# recovery/root and copied into the ramdisk wholesale. See BoardConfig.mk.
