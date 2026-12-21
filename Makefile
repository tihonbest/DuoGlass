TARGET := iphone:clang:latest:15.0
ARCHS := arm64
INSTALL_TARGET_PROCESSES := SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := DuoGlass
DuoGlass_FILES := Tweak.x MotionEngine.m FoldRenderer.m
DuoGlass_CFLAGS := -fobjc-arc -Wall -Wextra
DuoGlass_FRAMEWORKS := UIKit QuartzCore CoreMotion Metal MetalKit

include $(THEOS_MAKE_PATH)/tweak.mk
