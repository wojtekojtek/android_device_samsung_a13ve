#
# Copyright (C) 2024 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := $(call my-dir)

ifneq ($(filter a13ve, $(TARGET_DEVICE)),)
TEE_FIX := $(PRODUCT_OUT)/tee_fix.sh
$(TEE_FIX): $(LOCAL_PATH)/tee_fix.sh
	cp $< $@
INSTALLED_RADIOIMAGE_TARGET += $(TEE_FIX)
include $(call all-makefiles-under,$(LOCAL_PATH))
endif
