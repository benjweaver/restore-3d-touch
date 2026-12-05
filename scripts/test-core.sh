#!/bin/sh
set -eu

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"
mkdir -p build
clang -std=c11 -O2 -Wall -Wextra -Werror \
    Core/PressureRecognizer.c Tests/PressureRecognizerTests.c \
    -lm -o build/pressure-recognizer-tests
build/pressure-recognizer-tests

clang -std=c11 -O2 -Wall -Wextra -Werror \
    Core/InteractionPolicy.c Tests/InteractionPolicyTests.c \
    -lm -o build/interaction-policy-tests
build/interaction-policy-tests

clang -std=c11 -O2 -Wall -Wextra -Werror \
    Core/DeviceEligibility.c Tests/DeviceEligibilityTests.c \
    -o build/device-eligibility-tests
build/device-eligibility-tests

if clang -std=c11 -O1 -g -Wall -Wextra -Werror \
    -fsanitize=address,undefined -fno-omit-frame-pointer \
    Core/PressureRecognizer.c Tests/PressureRecognizerTests.c \
    -lm -o build/pressure-recognizer-tests-sanitized 2>/dev/null; then
    ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1 \
        build/pressure-recognizer-tests-sanitized
else
    echo "AddressSanitizer/UndefinedBehaviorSanitizer unavailable; sanitized run skipped" >&2
fi

if clang -std=c11 -O1 -g -Wall -Wextra -Werror \
    -fsanitize=address,undefined -fno-omit-frame-pointer \
    Core/InteractionPolicy.c Tests/InteractionPolicyTests.c \
    -lm -o build/interaction-policy-tests-sanitized 2>/dev/null; then
    ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1 \
        build/interaction-policy-tests-sanitized
else
    echo "Interaction policy sanitizers unavailable; sanitized run skipped" >&2
fi

if clang -std=c11 -O1 -g -Wall -Wextra -Werror \
    -fsanitize=address,undefined -fno-omit-frame-pointer \
    Core/DeviceEligibility.c Tests/DeviceEligibilityTests.c \
    -o build/device-eligibility-tests-sanitized 2>/dev/null; then
    ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1 \
        build/device-eligibility-tests-sanitized
else
    echo "Device eligibility sanitizers unavailable; sanitized run skipped" >&2
fi
