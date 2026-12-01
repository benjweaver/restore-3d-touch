#!/bin/sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"
mkdir -p build
clang -std=c11 -O2 -Wall -Wextra -Werror \
    Core/PressureRecognizer.c Tests/PressureRecognizerTests.c \
    -lm -o build/pressure-recognizer-tests
build/pressure-recognizer-tests
