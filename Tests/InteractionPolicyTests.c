#include "../Core/InteractionPolicy.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>

static void testSensitivity(void) {
    assert(D3TSensitivityMultiplier(D3TSensitivityLight) == 0.8);
    assert(D3TSensitivityMultiplier(D3TSensitivityMedium) == 1.0);
    assert(D3TSensitivityMultiplier(D3TSensitivityFirm) == 1.2);
    assert(fabs(D3TScaleForce(2.6, D3TSensitivityLight) - 3.25) < 0.0001);
    assert(fabs(D3TScaleForce(2.6, D3TSensitivityMedium) - 2.6) < 0.0001);
    assert(D3TScaleForce(NAN, D3TSensitivityMedium) != D3TScaleForce(NAN, D3TSensitivityMedium));
}

static void testNormalizedPopPolicy(void) {
    assert(D3TPopFallbackThreshold() == 0.825);
    assert(!D3TShouldCommitPop(2, 5.4, 6.667, 1.0, D3TSensitivityMedium));
    assert(D3TShouldCommitPop(2, 5.6, 6.667, 1.0, D3TSensitivityMedium));
    assert(!D3TShouldCommitPop(3, 1.0, 0.0, 0.079, D3TSensitivityMedium));
    assert(D3TShouldCommitPop(3, 1.0, 0.0, 0.08, D3TSensitivityMedium));
    assert(D3TShouldCommitPop(2, 4.5, 6.667, 1.0, D3TSensitivityLight));
    assert(!D3TShouldCommitPop(2, 6.0, 6.667, 1.0, D3TSensitivityFirm));
    assert(!D3TShouldCommitPop(2, 6.0, 0.0, 1.0, D3TSensitivityMedium));
}

static void testCompatibilityStyles(void) {
    unsigned long style = 0;
    assert(D3TActivationStyleForSystemFeature(D3TSystemFeatureControlCenter, 18, &style));
    assert(style == 4);
    assert(D3TActivationStyleForSystemFeature(D3TSystemFeatureNotification, 13, &style));
    assert(style == 1);
    assert(D3TActivationStyleForSystemFeature(D3TSystemFeatureLockScreen, 14, &style));
    assert(style == 4);
    assert(!D3TActivationStyleForSystemFeature(D3TSystemFeatureLockScreen, 12, &style));
    assert(!D3TActivationStyleForSystemFeature(D3TSystemFeatureLockScreen, 18, NULL));
}

int main(void) {
    testSensitivity();
    testNormalizedPopPolicy();
    testCompatibilityStyles();
    puts("InteractionPolicy tests passed");
    return 0;
}
