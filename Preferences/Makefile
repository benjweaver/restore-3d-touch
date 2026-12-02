include $(THEOS)/makefiles/common.mk

# Settings is an arm64e system process on the primary A12 target.
ARCHS = arm64e

_THEOS_TARGET_LDFLAGS := $(filter-out -multiply_defined suppress,$(_THEOS_TARGET_LDFLAGS))

BUNDLE_NAME = Restore3DTouchPrefs
Restore3DTouchPrefs_FILES = RootListController.m ExclusionsListController.m
Restore3DTouchPrefs_FRAMEWORKS = UIKit
Restore3DTouchPrefs_PRIVATE_FRAMEWORKS = Preferences
Restore3DTouchPrefs_INSTALL_PATH = /Library/PreferenceBundles
Restore3DTouchPrefs_CFLAGS = -fobjc-arc -Wall -Wextra -Werror \
    -fmodules-cache-path=$(abspath $(THEOS)/../build/ModuleCache)
Restore3DTouchPrefs_USE_MODULES = 0
# This minimal stub describes the one private class we link against. Its name and
# install path were verified in the 22H20 Preferences binary; no Apple code is bundled.
Restore3DTouchPrefs_LDFLAGS = -F$(abspath $(THEOS)/../stubs)

include $(THEOS_MAKE_PATH)/bundle.mk
