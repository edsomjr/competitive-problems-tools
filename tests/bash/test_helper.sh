#!/usr/bin/env bash
# Lightweight assertion and execution helpers for cp-tools2 Bash tests.

TEST_PASSED=0
TEST_FAILED=0
LAST_RC=0
LAST_STDOUT=""
LAST_STDERR=""

# Temporary directories created during tests (cleaned up on exit).
_TEST_TMPDIRS_FILE="$(mktemp "${TMPDIR:-/tmp}/cp-tools2-tmpdirs.XXXXXX")"

cleanup_tmpdirs() {
    local d
    if [[ -f "$_TEST_TMPDIRS_FILE" ]]; then
        while IFS= read -r d; do
            [[ -n "$d" && -d "$d" ]] && rm -rf -- "$d"
        done < "$_TEST_TMPDIRS_FILE"
        rm -f -- "$_TEST_TMPDIRS_FILE"
    fi
}
trap cleanup_tmpdirs EXIT

make_tmpdir() {
    local d
    d="$(mktemp -d "${TMPDIR:-/tmp}/cp-tools2-test.XXXXXX")"
    printf '%s\n' "$d" >> "$_TEST_TMPDIRS_FILE"
    printf '%s\n' "$d"
}

# Run a command capturing stdout, stderr, and exit code separately.
run_cmd() {
    local out_file err_file
    out_file="$(mktemp)"
    err_file="$(mktemp)"

    set +e
    NO_COLOR=1 "$@" >"$out_file" 2>"$err_file"
    LAST_RC=$?
    set -e

    LAST_STDOUT="$(<"$out_file")"
    LAST_STDERR="$(<"$err_file")"
    rm -f -- "$out_file" "$err_file"
}

_pass() {
    TEST_PASSED=$((TEST_PASSED + 1))
    printf '  [PASS] %s\n' "$1"
}

_fail() {
    TEST_FAILED=$((TEST_FAILED + 1))
    printf '  [FAIL] %s\n' "$1" >&2
    shift
    local detail
    for detail in "$@"; do
        printf '         %s\n' "$detail" >&2
    done
}

run_test() {
    local name="$1"
    shift
    local failed_before=$TEST_FAILED
    "$@"
    if [[ $TEST_FAILED -eq $failed_before ]]; then
        _pass "$name"
    fi
}

assert_eq() {
    local expected="$1" actual="$2" msg="${3:-values should be equal}"
    if [[ "$expected" != "$actual" ]]; then
        _fail "$msg" "expected: [$expected]" "actual:   [$actual]"
        return 1
    fi
    return 0
}

assert_rc() {
    local expected="$1" msg="${2:-unexpected exit code}"
    assert_eq "$expected" "$LAST_RC" "$msg (stdout=[$LAST_STDOUT] stderr=[$LAST_STDERR])"
}

assert_contains() {
    local haystack="$1" needle="$2" msg="${3:-output missing expected substring}"
    if [[ "$haystack" != *"$needle"* ]]; then
        _fail "$msg" "expected to contain: [$needle]" "actual: [$haystack]"
        return 1
    fi
    return 0
}

assert_empty() {
    local actual="$1" msg="${2:-expected empty string}"
    if [[ -n "$actual" ]]; then
        _fail "$msg" "actual: [$actual]"
        return 1
    fi
    return 0
}

assert_file_exists() {
    local path="$1" msg="${2:-expected file to exist: $1}"
    if [[ ! -f "$path" ]]; then
        _fail "$msg"
        return 1
    fi
    return 0
}

assert_not_exists() {
    local path="$1" msg="${2:-expected path not to exist: $1}"
    if [[ -e "$path" ]]; then
        _fail "$msg"
        return 1
    fi
    return 0
}

assert_dirs_equal() {
    local dir_a="$1" dir_b="$2" msg="${3:-directories differ: $1 vs $2}"
    local diff_out
    if ! diff_out="$(diff -r -- "$dir_a" "$dir_b" 2>&1)"; then
        _fail "$msg" "$diff_out"
        return 1
    fi
    return 0
}
