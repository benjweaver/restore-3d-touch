#include "../Core/PressureRecognizer.h"

#include <assert.h>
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
    assert(!PressureRecognizerInit(&recognizer, (PressureThresholds){0.4f, 0.3f, 0.7f, 0.2f}));
    assert(PressureRecognizerInit(&recognizer, kTestThresholds));
    PressureRecognizerBegin(&recognizer);
    assert(PressureRecognizerUpdate(&recognizer, -1.0f) == PressureActionNone);
    assert(PressureRecognizerUpdate(&recognizer, 2.0f) == PressureActionNone);
    assert(recognizer.state == PressureStateTracking);
}

int main(void) {
    testPhysicalThresholds();
    testReleaseAndCancellation();
    testInvalidInput();
    puts("PressureRecognizer tests passed");
    return 0;
}
