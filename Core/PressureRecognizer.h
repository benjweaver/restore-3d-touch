#ifndef RESTORE_3D_TOUCH_PRESSURE_RECOGNIZER_H
#define RESTORE_3D_TOUCH_PRESSURE_RECOGNIZER_H

#include <stdbool.h>
#include <stdint.h>

typedef enum {
    PressureStateIdle,
    PressureStateTracking,
    PressureStateActivated,
    PressureStatePeek,
    PressureStatePop,
    PressureStateReleased,
    PressureStateCancelled
} PressureState;

typedef enum {
    PressureActionNone = 0,
    PressureActionActivate = 1 << 0,
    PressureActionPeek = 1 << 1,
    PressureActionPop = 1 << 2,
    PressureActionRelease = 1 << 3,
    PressureActionCancel = 1 << 4
} PressureAction;

typedef struct {
    // All thresholds are fractions of maximumPossibleForce, not elapsed time.
    float activation;
    float peek;
    float pop;
    float release;
} PressureThresholds;

typedef struct {
    PressureState state;
    PressureThresholds thresholds;
} PressureRecognizer;

bool PressureThresholdsValid(PressureThresholds thresholds);
bool PressureRecognizerInit(PressureRecognizer *recognizer, PressureThresholds thresholds);
void PressureRecognizerBegin(PressureRecognizer *recognizer);
PressureAction PressureRecognizerUpdate(PressureRecognizer *recognizer, float normalizedForce);
PressureAction PressureRecognizerEnd(PressureRecognizer *recognizer);
PressureAction PressureRecognizerCancel(PressureRecognizer *recognizer);

#endif
