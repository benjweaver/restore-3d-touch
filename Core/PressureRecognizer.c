#include "PressureRecognizer.h"

#include <math.h>

bool PressureThresholdsValid(PressureThresholds thresholds) {
    return isfinite(thresholds.activation) && isfinite(thresholds.peek) &&
           isfinite(thresholds.pop) && isfinite(thresholds.release) &&
           thresholds.release >= 0.0f && thresholds.release < thresholds.activation &&
           thresholds.activation > 0.0f && thresholds.activation <= thresholds.peek &&
           thresholds.peek < thresholds.pop && thresholds.pop <= 1.0f;
}

bool PressureRecognizerInit(PressureRecognizer *recognizer, PressureThresholds thresholds) {
    if (!recognizer || !PressureThresholdsValid(thresholds)) return false;
    recognizer->state = PressureStateIdle;
    recognizer->thresholds = thresholds;
    return true;
}

void PressureRecognizerBegin(PressureRecognizer *recognizer) {
    if (recognizer) recognizer->state = PressureStateTracking;
}

PressureAction PressureRecognizerUpdate(PressureRecognizer *recognizer, float normalizedForce) {
    if (!recognizer || !isfinite(normalizedForce) || normalizedForce < 0.0f ||
        normalizedForce > 1.0f) return PressureActionNone;

    PressureState state = recognizer->state;
    if (state == PressureStateIdle || state == PressureStateReleased ||
        state == PressureStateCancelled || state == PressureStatePop) return PressureActionNone;

    if (state >= PressureStateActivated && normalizedForce <= recognizer->thresholds.release) {
        recognizer->state = PressureStateReleased;
        return PressureActionRelease;
    }

    PressureAction action = PressureActionNone;
    if (state == PressureStateTracking && normalizedForce >= recognizer->thresholds.activation) {
        action = (PressureAction)(action | PressureActionActivate);
        state = PressureStateActivated;
    }
    if (state == PressureStateActivated && normalizedForce >= recognizer->thresholds.peek) {
        action = (PressureAction)(action | PressureActionPeek);
        state = PressureStatePeek;
    }
    if (state == PressureStatePeek && normalizedForce >= recognizer->thresholds.pop) {
        action = (PressureAction)(action | PressureActionPop);
        state = PressureStatePop;
    }
    recognizer->state = state;
    return action;
}

PressureAction PressureRecognizerEnd(PressureRecognizer *recognizer) {
    if (!recognizer) return PressureActionNone;
    PressureState state = recognizer->state;
    recognizer->state = PressureStateIdle;
    return (state == PressureStateActivated || state == PressureStatePeek)
               ? PressureActionRelease : PressureActionNone;
}

PressureAction PressureRecognizerCancel(PressureRecognizer *recognizer) {
    if (!recognizer) return PressureActionNone;
    PressureState state = recognizer->state;
    recognizer->state = PressureStateCancelled;
    return (state == PressureStateActivated || state == PressureStatePeek)
               ? PressureActionCancel : PressureActionNone;
}
