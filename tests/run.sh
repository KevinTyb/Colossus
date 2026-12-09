#!/usr/bin/env bash

set -euo pipefail

mapfile -d '' tests < <(
    find tests -type f -name '*.test.luau' -print0 | sort -z
)

if (( ${#tests[@]} == 0 )); then
    echo "No test files found."
    exit 1
fi

for test_file in "${tests[@]}"; do
    echo "Running $test_file"
    lune run "$test_file"
    echo
done

echo "All test suites passed."
