#!/usr/bin/env bash
# Runner for cp-tools2 Bash test suites.
#
# Usage:
#   ./tests/bash/run_tests.sh [suite ...]
#
# Examples:
#   ./tests/bash/run_tests.sh
#   ./tests/bash/run_tests.sh init
#   ./tests/bash/run_tests.sh cptools2 completion

set -euo pipefail

TESTS_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -P "${TESTS_DIR}/../.." && pwd)"
CP_TOOLS2="${REPO_ROOT}/cp-tools2"

export REPO_ROOT CP_TOOLS2

# shellcheck source=test_helper.sh
source "${TESTS_DIR}/test_helper.sh"

declare -a SUITES=()
if [[ $# -eq 0 ]]; then
    for f in "${TESTS_DIR}"/test_*.sh; do
        [[ "$(basename "$f")" == "test_helper.sh" ]] && continue
        SUITES+=("$f")
    done
else
    for name in "$@"; do
        file="${TESTS_DIR}/test_${name}.sh"
        if [[ ! -f "$file" ]]; then
            printf 'run_tests.sh: test suite not found: %s\n' "$file" >&2
            exit 1
        fi
        SUITES+=("$file")
    done
fi

for suite in "${SUITES[@]}"; do
    suite_name="$(basename "$suite" .sh)"
    printf '==> Suite: %s\n' "$suite_name"
    # shellcheck disable=SC1090
    source "$suite"
done

total=$((TEST_PASSED + TEST_FAILED))
printf '\nSummary: %d passed, %d failed, %d total\n' "$TEST_PASSED" "$TEST_FAILED" "$total"

if [[ $TEST_FAILED -ne 0 ]]; then
    exit 1
fi
