ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = GVSProfileIsolation
GVSProfileIsolation_FILES = Tweak.x
GVSProfileIsolation_CFLAGS = -fobjc-arc
GVSProfileIsolation_FRAMEWORKS = Foundation
GVSProfileIsolation_LIBRARIES = substrate
GVSProfileIsolation_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries

include $(THEOS_MAKE_PATH)/tweak.mk
