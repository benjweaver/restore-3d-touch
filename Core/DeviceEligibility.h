#ifndef RESTORE_3D_TOUCH_DEVICE_ELIGIBILITY_H
#define RESTORE_3D_TOUCH_DEVICE_ELIGIBILITY_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

bool D3TDeviceModelHasPhysical3DTouch(const char *productType);
bool D3TDeviceSupportsRestoration(const char *productType, int osMajorVersion);

#ifdef __cplusplus
}
#endif

#endif
