#
# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# OrangeFox (fox_16.0, Android 16 base) for the itel RS4 (S666LN).
# The release config is part of the lunch target on this base: bp2a, as the
# official fox_16.0 reference device (lunch twrp_mondrian-bp2a-eng).

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/twrp_S666LN.mk

COMMON_LUNCH_CHOICES := \
    twrp_S666LN-bp2a-eng
