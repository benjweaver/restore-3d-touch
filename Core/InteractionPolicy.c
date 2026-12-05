#include "InteractionPolicy.h"

#include <math.h>

// Apple's original 3D Touch sensitivity control used 0.8, 1.0, and 1.2.
// Native UIKit classifiers consume this multiplier directly. Scaling reported
// force is reserved for newer drivers that bypass Apple's sensitivity setting.
double D3TSensitivityMultiplier(D3TSensitivity sensitivity) {
    switch (sensitivity) {
        case D3TSensitivityLight: return 0.8;
        case D3TSensitivityFirm: return 1.2;
        case D3TSensitivityMedium:
        default: return 1.0;
    }
}

double D3TScaleForce(double force, D3TSensitivity sensitivity) {
    if (!isfinite(force) || force <= 0.0) return force;
    return force / D3TSensitivityMultiplier(sensitivity);
}

double D3TNormalizedForce(double force, double maximumPossibleForce,
                          D3TSensitivity sensitivity) {
    if (!isfinite(force) || !isfinite(maximumPossibleForce) || force < 0.0 ||
        maximumPossibleForce <= 0.0) return -1.0;
    double normalized = D3TScaleForce(force, sensitivity) / maximumPossibleForce;
    if (normalized < 0.0) return 0.0;
    if (normalized > 1.0) return 1.0;
    return normalized;
}

double D3TPopFallbackThreshold(void) {
    // The accepted XS Max build used 5.5 of a measured 6.667 maximum. Keep
    // that Medium behavior while expressing it as a portable fraction.
    return 0.825;
}

bool D3TShouldCommitPop(int historicalForceStage, double force,
                        double maximumPossibleForce, double elapsed,
                        D3TSensitivity sensitivity) {
    if (!isfinite(elapsed) || elapsed < 0.0) return false;
    if (historicalForceStage >= 3 && elapsed >= 0.08) return true;
    double normalized = D3TNormalizedForce(force, maximumPossibleForce, sensitivity);
    return normalized >= D3TPopFallbackThreshold() && elapsed >= 0.12;
}

bool D3TActivationStyleForSystemFeature(D3TSystemFeature feature, int osMajor,
                                        unsigned long *styleOut) {
    // These mappings are statically verified on iOS 18.7. Earlier releases use
    // the same guarded selectors but remain experimental until tested there.
    if (!styleOut || osMajor < 13 || osMajor > 18) return false;
    switch (feature) {
        case D3TSystemFeatureControlCenter:
        case D3TSystemFeatureLockScreen:
            *styleOut = 4;
            return true;
        case D3TSystemFeatureNotification:
            *styleOut = 1;
            return true;
    }
    return false;
}
