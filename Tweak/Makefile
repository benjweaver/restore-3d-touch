include $(THEOS)/makefiles/common.mk

_THEOS_TARGET_LDFLAGS := $(filter-out -multiply_defined suppress,$(_THEOS_TARGET_LDFLAGS))

TWEAK_NAME = Restore3DTouch
Restore3DTouch_FILES = Tweak.xm
Restore3DTouch_CFLAGS = -fobjc-arc -Wall -Wextra -Werror \
    -fmodules-cache-path=$(abspath $(THEOS)/../build/ModuleCache)
Restore3DTouch_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
