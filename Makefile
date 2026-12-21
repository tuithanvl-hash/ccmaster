# CCAster - iOS 12 rootful port (experimental)
#
# Rootful: no THEOS_PACKAGE_SCHEME (files install under /Library, /usr, ...).
# SDK 14.5 (what theos/sdks ships and what the CI already downloads) with a
# deployment target of 12.0. Anything newer than iOS 12 is runtime-checked in
# Tweak.xm; see PORTING_NOTES.md.
#
# arm64 only: modern clang's arm64e uses the stable pointer-auth ABI, which
# the iOS 12 preview-ABI arm64e system cannot load. An arm64-only dylib is
# simply not loaded on A12+ devices (safe) and works on A7-A11 (checkra1n etc.).
ARCHS = arm64
TARGET = iphone:clang:14.5:12.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CCAster

CCAster_FILES = Tweak.xm
CCAster_FRAMEWORKS = UIKit CoreFoundation CFNetwork QuartzCore CoreImage
# ControlCenterServices / SpringBoardUIServices are not linked: every private
# class is looked up at runtime, so a missing framework can never abort the
# dylib load inside SpringBoard.
CCAster_CFLAGS = -fobjc-arc -Wno-error -Wno-unused-getter-return-value -Wno-unguarded-availability -Wno-unguarded-availability-new -Wno-deprecated-declarations -Wno-unused-variable

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs

include $(THEOS_MAKE_PATH)/aggregate.mk
