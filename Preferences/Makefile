# The stubs live in the repository, not in Theos, which may be installed elsewhere.
PREFERENCES_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

include $(THEOS)/makefiles/common.mk

# Older 3D Touch devices use arm64; the XS family uses arm64e.
ARCHS = arm64 arm64e

_THEOS_TARGET_LDFLAGS := $(filter-out -multiply_defined suppress,$(_THEOS_TARGET_LDFLAGS))

BUNDLE_NAME = Restore3DTouchPrefs
Restore3DTouchPrefs_FILES = RootListController.m ExclusionsListController.m \
    PressureTestController.m ../Core/InteractionPolicy.c
Restore3DTouchPrefs_FRAMEWORKS = UIKit Foundation CoreGraphics
Restore3DTouchPrefs_PRIVATE_FRAMEWORKS = Preferences
Restore3DTouchPrefs_INSTALL_PATH = /Library/PreferenceBundles
Restore3DTouchPrefs_CFLAGS = -fobjc-arc -fno-autolink -Wall -Wextra -Werror \
    -fmodules-cache-path=$(abspath $(THEOS_PROJECT_DIR)/build/ModuleCache)
Restore3DTouchPrefs_USE_MODULES = 0
# This minimal stub describes the two private classes we link against
# (PSListController and PSViewController). Their names and the install path were
# verified in the 22H20 Preferences binary; no Apple code is bundled.
Restore3DTouchPrefs_LDFLAGS = -F$(PREFERENCES_DIR)/../stubs

include $(THEOS_MAKE_PATH)/bundle.mk
