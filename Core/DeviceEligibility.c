#include "DeviceEligibility.h"

#include <string.h>

bool D3TDeviceModelHasPhysical3DTouch(const char *productType) {
    if (!productType) return false;
    static const char *const models[] = {
        "iPhone8,1",  "iPhone8,2",
        "iPhone9,1",  "iPhone9,2",  "iPhone9,3",  "iPhone9,4",
        "iPhone10,1", "iPhone10,2", "iPhone10,3",
        "iPhone10,4", "iPhone10,5", "iPhone10,6",
        "iPhone11,2", "iPhone11,4", "iPhone11,6",
    };
    for (unsigned index = 0; index < sizeof(models) / sizeof(models[0]); index++) {
        if (strcmp(productType, models[index]) == 0) return true;
    }
    return false;
}

bool D3TDeviceSupportsRestoration(const char *productType, int osMajorVersion) {
    if (osMajorVersion < 13 || !D3TDeviceModelHasPhysical3DTouch(productType)) return false;
    if (strncmp(productType, "iPhone8,", 8) == 0 ||
        strncmp(productType, "iPhone9,", 8) == 0) return osMajorVersion <= 15;
    if (strncmp(productType, "iPhone10,", 9) == 0) return osMajorVersion <= 16;
    return osMajorVersion <= 18;
}
