#include "../Core/PressureRecognizer.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>

static const PressureThresholds kTestThresholds = {0.30f, 0.45f, 0.70f, 0.20f};

static void testPhysicalThresholds(void) {
    PressureRecognizer recognizer;
    assert(PressureRecognizerInit(&recognizer, kTestThresholds));
    PressureRecognizerBegin(&recognizer);
    for (unsigned i = 0; i < 1000; i++) {
        assert(PressureRecognizerUpdate(&recognizer, 0.10f) == PressureActionNone);
    }
    assert(recognizer.state == PressureStateTracking);
    assert(PressureRecognizerUpdate(&recognizer, 0.31f) == PressureActionActivate);
    assert(PressureRecognizerUpdate(&recognizer, 0.48f) == PressureActionPeek);
    assert(PressureRecognizerUpdate(&recognizer, 0.72f) == PressureActionPop);
    assert(PressureRecognizerEnd(&recognizer) == PressureActionNone);
}

static void testExactThresholdBoundaries(void) {
    PressureRecognizer recognizer;
    assert(PressureRecognizerInit(&recognizer, kTestThresholds));
    PressureRecognizerBegin(&recognizer);
    assert(PressureRecognizerUpdate(&recognizer, nextafterf(0.30f, 0.0f)) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, 0.30f) == PressureActionActivate);
    assert(PressureRecognizerUpdate(&recognizer, nextafterf(0.45f, 0.0f)) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, 0.45f) == PressureActionPeek);
    assert(PressureRecognizerUpdate(&recognizer, nextafterf(0.70f, 0.0f)) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, 0.70f) == PressureActionPop);
    assert(recognizer.state == PressureStatePop);
}

static void testReleaseHysteresisAndReset(void) {
    PressureRecognizer recognizer;
    assert(PressureRecognizerInit(&recognizer, kTestThresholds));
    PressureRecognizerBegin(&recognizer);
    assert(PressureRecognizerUpdate(&recognizer, 0.30f) == PressureActionActivate);
    assert(PressureRecognizerUpdate(&recognizer, 0.25f) == PressureActionNone);
    assert(recognizer.state == PressureStateActivated);
    assert(PressureRecognizerUpdate(&recognizer, 0.30f) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, 0.20f) == PressureActionRelease);
    assert(recognizer.state == PressureStateReleased);
    assert(PressureRecognizerEnd(&recognizer) == PressureActionNone);
    assert(recognizer.state == PressureStateIdle);

    PressureRecognizerBegin(&recognizer);
    assert(recognizer.state == PressureStateTracking);
    assert(PressureRecognizerUpdate(&recognizer, 0.30f) == PressureActionActivate);
    assert(PressureRecognizerEnd(&recognizer) == PressureActionRelease);
    assert(recognizer.state == PressureStateIdle);
}

static void testReleaseAndCancellation(void) {
    PressureRecognizer recognizer;
    assert(PressureRecognizerInit(&recognizer, kTestThresholds));
    PressureRecognizerBegin(&recognizer);
    assert(PressureRecognizerUpdate(&recognizer, 0.50f) ==
           (PressureActionActivate | PressureActionPeek));
    assert(PressureRecognizerUpdate(&recognizer, 0.18f) == PressureActionRelease);
    assert(PressureRecognizerUpdate(&recognizer, 0.80f) == PressureActionNone);
    assert(PressureRecognizerEnd(&recognizer) == PressureActionNone);

    PressureRecognizerBegin(&recognizer);
    assert(PressureRecognizerUpdate(&recognizer, 0.40f) == PressureActionActivate);
    assert(PressureRecognizerCancel(&recognizer) == PressureActionCancel);
    assert(PressureRecognizerUpdate(&recognizer, 0.90f) == PressureActionNone);
}

static void testInvalidInput(void) {
    PressureRecognizer recognizer;
    assert(!PressureThresholdsValid((PressureThresholds){NAN, 0.5f, 0.7f, 0.2f}));
    assert(!PressureThresholdsValid((PressureThresholds){0.3f, INFINITY, 0.7f, 0.2f}));
    assert(!PressureThresholdsValid((PressureThresholds){0.3f, 0.5f, -INFINITY, 0.2f}));
    assert(!PressureRecognizerInit(&recognizer, (PressureThresholds){0.4f, 0.3f, 0.7f, 0.2f}));
    assert(!PressureRecognizerInit(NULL, kTestThresholds));
    assert(PressureRecognizerInit(&recognizer, kTestThresholds));
    PressureRecognizerBegin(&recognizer);
    assert(PressureRecognizerUpdate(&recognizer, -1.0f) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, 2.0f) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, NAN) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, INFINITY) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, -INFINITY) == PressureActionNone);
    assert(PressureRecognizerUpdate(NULL, 0.5f) == PressureActionNone);
    assert(PressureRecognizerEnd(NULL) == PressureActionNone);
    assert(PressureRecognizerCancel(NULL) == PressureActionNone);
    assert(recognizer.state == PressureStateTracking);
}

static void testDeterministicTouchSequences(void) {
    static const float sequence[] = {0.0f, 0.12f, 0.29f, 0.31f, 0.38f,
                                     0.46f, 0.52f, 0.69f, 0.72f, 0.0f};
    for (unsigned cycle = 0; cycle < 10000; cycle++) {
        PressureRecognizer recognizer;
        assert(PressureRecognizerInit(&recognizer, kTestThresholds));
        PressureRecognizerBegin(&recognizer);
        PressureAction observed = PressureActionNone;
        for (unsigned i = 0; i < sizeof(sequence) / sizeof(sequence[0]); i++) {
            observed = (PressureAction)(observed |
                PressureRecognizerUpdate(&recognizer, sequence[i]));
        }
        assert(observed == (PressureActionActivate | PressureActionPeek | PressureActionPop));
        assert(PressureRecognizerEnd(&recognizer) == PressureActionNone);
        assert(recognizer.state == PressureStateIdle);
    }
}

int main(void) {
    testPhysicalThresholds();
    testExactThresholdBoundaries();
    testReleaseHysteresisAndReset();
    testReleaseAndCancellation();
    testInvalidInput();
    testDeterministicTouchSequences();
    puts("PressureRecognizer tests passed");
    return 0;
}
