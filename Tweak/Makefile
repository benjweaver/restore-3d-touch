include $(THEOS)/makefiles/common.mk

_THEOS_TARGET_LDFLAGS := $(filter-out -multiply_defined suppress,$(_THEOS_TARGET_LDFLAGS))

TWEAK_NAME = Restore3DTouch
Restore3DTouch_FILES = Tweak.xm ../Core/DeviceEligibility.c ../Core/InteractionPolicy.c
Restore3DTouch_CFLAGS = -fobjc-arc -fno-autolink -Wall -Wextra -Werror \
    -fmodules-cache-path=$(abspath $(THEOS_PROJECT_DIR)/build/ModuleCache)
Restore3DTouch_FRAMEWORKS = UIKit Foundation CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk
