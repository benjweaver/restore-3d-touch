#include "../Core/DeviceEligibility.h"

#include <assert.h>
#include <stdio.h>

static void testPhysicalModels(void) {
    static const struct { const char *model; int maximumOS; } supported[] = {
        {"iPhone8,1", 15}, {"iPhone8,2", 15},
        {"iPhone9,1", 15}, {"iPhone9,2", 15},
        {"iPhone9,3", 15}, {"iPhone9,4", 15},
        {"iPhone10,1", 16}, {"iPhone10,2", 16}, {"iPhone10,3", 16},
        {"iPhone10,4", 16}, {"iPhone10,5", 16}, {"iPhone10,6", 16},
        {"iPhone11,2", 18}, {"iPhone11,4", 18}, {"iPhone11,6", 18},
    };
    for (unsigned index = 0; index < sizeof(supported) / sizeof(supported[0]); index++) {
        assert(D3TDeviceModelHasPhysical3DTouch(supported[index].model));
        assert(D3TDeviceSupportsRestoration(supported[index].model, 13));
        assert(D3TDeviceSupportsRestoration(supported[index].model, supported[index].maximumOS));
        assert(!D3TDeviceSupportsRestoration(supported[index].model,
                                             supported[index].maximumOS + 1));
    }
}

static void testUnsupportedModelsAndVersions(void) {
    static const char *const unsupported[] = {
        "iPhone8,4", "iPhone11,8", "iPhone12,1", "iPhone15,3", "iPad8,1", "unknown",
    };
    for (unsigned index = 0; index < sizeof(unsupported) / sizeof(unsupported[0]); index++) {
        assert(!D3TDeviceModelHasPhysical3DTouch(unsupported[index]));
        assert(!D3TDeviceSupportsRestoration(unsupported[index], 18));
    }
    assert(!D3TDeviceModelHasPhysical3DTouch(NULL));
    assert(!D3TDeviceSupportsRestoration("iPhone11,6", 12));
    assert(!D3TDeviceSupportsRestoration("iPhone11,6", 19));
}

int main(void) {
    testPhysicalModels();
    testUnsupportedModelsAndVersions();
    puts("DeviceEligibility tests passed");
    return 0;
}
