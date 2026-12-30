#!/usr/bin/env bash
# Tests for the 'check' command.

_SHARED_CHECK_CACHE=""

# Populate a temp problem directory (via nameref var) reusing compiled .cp-build
# artifacts from the shared cache so testlib.h is compiled only once per test run.
_init_temp_problem() {
    local _out_var="$1"
    local _dir
    _dir="$(make_tmpdir)"

    if [[ -z "$_SHARED_CHECK_CACHE" || ! -d "$_SHARED_CHECK_CACHE" ]]; then
        _SHARED_CHECK_CACHE="$(make_tmpdir)"
        run_cmd "$CP_TOOLS2" init -o "$_SHARED_CHECK_CACHE"
        assert_rc 0 "init shared check cache rc" || return 1
    fi

    cp -a -- "${_SHARED_CHECK_CACHE}/." "${_dir}/"
    printf -v "$_out_var" '%s' "$_dir"
}

# Save the compiled .cp-build directory back to the shared cache for reuse.
_save_check_cache() {
    local src_dir="$1"
    if [[ -n "$_SHARED_CHECK_CACHE" && -d "${src_dir}/.cp-build" ]]; then
        rm -rf -- "${_SHARED_CHECK_CACHE}/.cp-build"
        cp -a -- "${src_dir}/.cp-build" "${_SHARED_CHECK_CACHE}/.cp-build"
    fi
}

test_check_help() {
    run_cmd "$CP_TOOLS2" check -h
    assert_rc 0 "check -h rc" || return 1
    assert_contains "$LAST_STDOUT" "Usage: cp-tools2 check" "check -h usage" || return 1
    assert_empty "$LAST_STDERR" "check -h stderr empty" || return 1

    run_cmd "$CP_TOOLS2" check --help
    assert_rc 0 "check --help rc" || return 1
    assert_contains "$LAST_STDOUT" "Verify problem files and tools." "check --help desc" || return 1
    assert_empty "$LAST_STDERR" "check --help stderr empty"
}

test_check_invalid_options_and_args() {
    run_cmd "$CP_TOOLS2" check -x
    assert_rc 2 "check -x rc" || return 1
    assert_empty "$LAST_STDOUT" "check -x stdout empty" || return 1
    assert_contains "$LAST_STDERR" "invalid option '-x'" "check -x msg" || return 1

    run_cmd "$CP_TOOLS2" check -vx
    assert_rc 2 "check -vx rc" || return 1
    assert_contains "$LAST_STDERR" "invalid option '-vx'" "check -vx msg" || return 1

    run_cmd "$CP_TOOLS2" check extra_arg
    assert_rc 2 "check extra_arg rc" || return 1
    assert_contains "$LAST_STDERR" "unexpected argument 'extra_arg'" "check extra_arg msg"
}

test_check_missing_and_invalid_config() {
    local tmp rc=0
    tmp="$(make_tmpdir)"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" check -v
    popd >/dev/null || true

    assert_rc 20 "missing config rc" || rc=1
    assert_contains "$LAST_STDERR" "not found" "missing config msg" || rc=1

    printf '{ invalid json\n' > "${tmp}/config.json"
    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" check -v
    popd >/dev/null || true

    assert_rc 21 "invalid config rc" || rc=1
    assert_contains "$LAST_STDERR" "Invalid JSON" "invalid config msg" || rc=1
    return "$rc"
}

test_check_template_all_and_flags() {
    local tmp rc=0
    _init_temp_problem tmp || return 1

    pushd "$tmp" >/dev/null || return 1

    # Individual checks
    run_cmd "$CP_TOOLS2" check -v
    assert_rc 0 "check -v rc" || rc=1
    assert_contains "$LAST_STDOUT" "Testing the validator" "check -v msg" || rc=1
    assert_contains "$LAST_STDOUT" "Ok!" "check -v Ok!" || rc=1
    assert_empty "$LAST_STDERR" "check -v stderr empty" || rc=1

    run_cmd "$CP_TOOLS2" check -c
    assert_rc 0 "check -c rc" || rc=1
    assert_contains "$LAST_STDOUT" "Testing the checker" "check -c msg" || rc=1
    assert_contains "$LAST_STDOUT" "Ok!" "check -c Ok!" || rc=1
    assert_empty "$LAST_STDERR" "check -c stderr empty" || rc=1

    run_cmd "$CP_TOOLS2" check -t
    assert_rc 0 "check -t rc" || rc=1
    assert_contains "$LAST_STDOUT" "Validating the input files" "check -t msg" || rc=1
    assert_contains "$LAST_STDOUT" "Ok!" "check -t Ok!" || rc=1
    assert_empty "$LAST_STDERR" "check -t stderr empty" || rc=1

    run_cmd "$CP_TOOLS2" check -s
    assert_rc 0 "check -s rc" || rc=1
    assert_contains "$LAST_STDOUT" "Validating solutions" "check -s msg" || rc=1
    assert_contains "$LAST_STDOUT" "5 solutions validated" "check -s count" || rc=1
    assert_empty "$LAST_STDERR" "check -s stderr empty" || rc=1

    # Grouped flags
    run_cmd "$CP_TOOLS2" check -vt
    assert_rc 0 "check -vt rc" || rc=1
    assert_contains "$LAST_STDOUT" "Testing the validator" "check -vt ran validator" || rc=1
    assert_contains "$LAST_STDOUT" "Validating the input files" "check -vt ran tests" || rc=1

    # Default (no flags) runs all checks
    run_cmd "$CP_TOOLS2" check
    assert_rc 0 "check default rc" || rc=1
    assert_contains "$LAST_STDOUT" "Testing the validator" "default ran validator" || rc=1
    assert_contains "$LAST_STDOUT" "Testing the checker" "default ran checker" || rc=1
    assert_contains "$LAST_STDOUT" "Validating the input files" "default ran tests" || rc=1
    assert_contains "$LAST_STDOUT" "Validating solutions" "default ran solutions" || rc=1

    popd >/dev/null || true
    _save_check_cache "$tmp"
    return "$rc"
}

test_check_validator_mismatch_fails() {
    local tmp rc=0
    _init_temp_problem tmp || return 1

    # Flip expected verdict for tests/validator/1 (valid input) to INVALID.
    jq '.tests.validator["tests/validator/1"] = "INVALID"' "${tmp}/config.json" > "${tmp}/config.tmp"
    mv "${tmp}/config.tmp" "${tmp}/config.json"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" check -v
    popd >/dev/null || true

    assert_rc 34 "validator mismatch rc" || rc=1
    assert_contains "$LAST_STDERR" "expected 'INVALID', got 'OK'" "validator mismatch msg" || rc=1
    return "$rc"
}

test_check_checker_mismatch_fails() {
    local tmp rc=0
    _init_temp_problem tmp || return 1

    # Flip expected verdict for in1 (AC output) to WA.
    jq '.tests.checker["tests/checker/in1"][1] = "WA"' "${tmp}/config.json" > "${tmp}/config.tmp"
    mv "${tmp}/config.tmp" "${tmp}/config.json"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" check -c
    popd >/dev/null || true

    assert_rc 34 "checker mismatch rc" || rc=1
    assert_contains "$LAST_STDERR" "got 'AC'" "checker mismatch got" || rc=1
    assert_contains "$LAST_STDERR" "expected 'WA'" "checker mismatch expected" || rc=1
    return "$rc"
}

test_check_solution_mismatch_fails() {
    local tmp rc=0
    _init_temp_problem tmp || return 1

    # Place wa.cpp under the 'ac' group and remove other groups for speed.
    jq '.solutions = { "default": "solution.cpp", "ac": ["wa.cpp"] }' "${tmp}/config.json" > "${tmp}/config.tmp"
    mv "${tmp}/config.tmp" "${tmp}/config.json"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" check -s
    popd >/dev/null || true

    assert_rc 34 "solution mismatch rc" || rc=1
    assert_contains "$LAST_STDERR" "expected 'AC', got 'WA'" "solution mismatch msg" || rc=1
    return "$rc"
}

run_test "check -h and --help" test_check_help
run_test "check invalid options and args" test_check_invalid_options_and_args
run_test "check missing and invalid config.json" test_check_missing_and_invalid_config
run_test "check validates template (-v, -c, -t, -s, -vt, default)" test_check_template_all_and_flags
run_test "check fails on validator verdict mismatch" test_check_validator_mismatch_fails
run_test "check fails on checker verdict mismatch" test_check_checker_mismatch_fails
run_test "check fails on solution verdict mismatch" test_check_solution_mismatch_fails
