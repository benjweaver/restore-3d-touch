#!/bin/sh
set -eu

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"
mkdir -p build

# compile output [clang options and sources...]
compile() {
    output=$1
    shift
    clang -std=c11 -Wall -Wextra -Werror "$@" -lm -o "$output"
}

compile_sanitized() {
    output=$1
    shift
    compile "$output" -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer "$@"
}

# Decide once whether this toolchain can build sanitized programs, so a compile
# error in the code under test always fails instead of being skipped.
printf 'int main(void) { return 0; }\n' > build/sanitizer-probe.c
if compile_sanitized build/sanitizer-probe build/sanitizer-probe.c 2>/dev/null; then
    sanitizers_available=true
else
    sanitizers_available=false
    echo "AddressSanitizer/UndefinedBehaviorSanitizer unavailable; sanitized runs skipped" >&2
fi
rm -f build/sanitizer-probe build/sanitizer-probe.c

for component in InteractionPolicy DeviceEligibility; do
    compile "build/$component-tests" -O2 "Core/$component.c" "Tests/${component}Tests.c"
    "build/$component-tests"
    if [ "$sanitizers_available" = true ]; then
        compile_sanitized "build/$component-tests-sanitized" \
            "Core/$component.c" "Tests/${component}Tests.c"
        ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1 \
            "build/$component-tests-sanitized"
    fi
done
