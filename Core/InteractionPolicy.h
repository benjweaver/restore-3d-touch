#ifndef RESTORE_3D_TOUCH_INTERACTION_POLICY_H
#define RESTORE_3D_TOUCH_INTERACTION_POLICY_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum {
    D3TSensitivityLight = 0,
    D3TSensitivityMedium = 1,
    D3TSensitivityFirm = 2,
} D3TSensitivity;

typedef enum {
    D3TSystemFeatureControlCenter,
    D3TSystemFeatureNotification,
    D3TSystemFeatureLockScreen,
} D3TSystemFeature;

double D3TSensitivityMultiplier(D3TSensitivity sensitivity);
double D3TScaleForce(double force, D3TSensitivity sensitivity);
double D3TNormalizedForce(double force, double maximumPossibleForce,
                          D3TSensitivity sensitivity);
double D3TPopFallbackThreshold(void);
bool D3TShouldCommitPop(int historicalForceStage, double force,
                        double maximumPossibleForce, double elapsed,
                        D3TSensitivity sensitivity);
bool D3TActivationStyleForSystemFeature(D3TSystemFeature feature, int osMajor,
                                        unsigned long *styleOut);

#ifdef __cplusplus
}
#endif

#endif
