#!/usr/bin/env bash
# Tests for the 'judge' command.

_JUDGE_CACHE=""

_init_judge_problem() {
    local _out_var="$1"
    local _dir
    _dir="$(make_tmpdir)"

    if [[ -z "$_JUDGE_CACHE" || ! -d "$_JUDGE_CACHE" ]]; then
        _JUDGE_CACHE="$(make_tmpdir)"
        run_cmd "$CP_TOOLS2" init -o "$_JUDGE_CACHE"
        assert_rc 0 "init judge cache rc" || return 1
    fi

    cp -a -- "${_JUDGE_CACHE}/." "${_dir}/"
    printf -v "$_out_var" '%s' "$_dir"
}

_save_judge_cache() {
    local src_dir="$1"
    if [[ -n "$_JUDGE_CACHE" && -d "${src_dir}/.cp-build" ]]; then
        rm -rf -- "${_JUDGE_CACHE}/.cp-build"
        cp -a -- "${src_dir}/.cp-build" "${_JUDGE_CACHE}/.cp-build"
    fi
}

test_judge_help() {
    run_cmd "$CP_TOOLS2" judge -h
    assert_rc 0 "judge -h rc" || return 1
    assert_contains "$LAST_STDOUT" "Usage: cp-tools2 judge" "judge -h usage" || return 1
    assert_empty "$LAST_STDERR" "judge -h stderr empty" || return 1

    run_cmd "$CP_TOOLS2" judge --help
    assert_rc 0 "judge --help rc" || return 1
    assert_contains "$LAST_STDOUT" "Exit codes:" "judge --help exit codes" || return 1
    assert_empty "$LAST_STDERR" "judge --help stderr empty"
}

test_judge_invalid_args_and_missing_files() {
    run_cmd "$CP_TOOLS2" judge
    assert_rc 4 "judge missing arg rc" || return 1
    assert_contains "$LAST_STDERR" "missing solution file" "judge missing msg" || return 1

    run_cmd "$CP_TOOLS2" judge -x
    assert_rc 2 "judge invalid opt rc" || return 1

    run_cmd "$CP_TOOLS2" judge a.cpp b.cpp
    assert_rc 2 "judge extra arg rc" || return 1

    run_cmd "$CP_TOOLS2" judge nonexistent.cpp
    assert_rc 22 "judge missing file rc" || return 1
    assert_contains "$LAST_STDERR" "not found" "judge missing file msg"
}

test_judge_verdicts_and_switching_languages() {
    local tmp rc=0
    _init_judge_problem tmp || return 1

    pushd "$tmp" >/dev/null || return 1

    # Accepted (C++)
    run_cmd "$CP_TOOLS2" judge solutions/solution.cpp
    assert_rc 0 "judge AC cpp rc" || rc=1
    assert_contains "$LAST_STDOUT" "Accepted" "judge AC label" || rc=1
    assert_contains "$LAST_STDOUT" "9/9" "judge AC passed 9/9" || rc=1
    assert_contains "$LAST_STDOUT" "Max time:" "judge prints max time" || rc=1
    assert_contains "$LAST_STDOUT" "Max memory:" "judge prints max memory" || rc=1

    # Accepted (Python) immediately after C++ (verifies stale 'sol' is not reused)
    run_cmd "$CP_TOOLS2" judge solutions/ac.py
    assert_rc 0 "judge AC py rc" || rc=1
    assert_contains "$LAST_STDOUT" "9/9" "judge AC py passed 9/9" || rc=1

    # Accepted (Java)
    run_cmd "$CP_TOOLS2" judge solutions/AC.java
    assert_rc 0 "judge AC java rc" || rc=1
    assert_contains "$LAST_STDOUT" "9/9" "judge AC java passed 9/9" || rc=1

    # Presentation Error
    run_cmd "$CP_TOOLS2" judge solutions/pe.cpp
    assert_rc 51 "judge PE rc" || rc=1
    assert_contains "$LAST_STDOUT" "Presentation Error" "judge PE label" || rc=1

    # Wrong Answer
    run_cmd "$CP_TOOLS2" judge solutions/wa.cpp
    assert_rc 52 "judge WA rc" || rc=1
    assert_contains "$LAST_STDOUT" "Wrong Answer" "judge WA label" || rc=1

    # Runtime Error (Python)
    printf 'raise SystemExit(1)\n' > "${tmp}/solutions/rte.py"
    run_cmd "$CP_TOOLS2" judge solutions/rte.py
    assert_rc 55 "judge RTE rc" || rc=1
    assert_contains "$LAST_STDOUT" "Runtime Error" "judge RTE label" || rc=1

    # Compilation Error (C++)
    printf 'int main( { broken\n' > "${tmp}/solutions/ce.cpp"
    run_cmd "$CP_TOOLS2" judge solutions/ce.cpp
    assert_rc 57 "judge CE rc" || rc=1
    assert_contains "$LAST_STDERR" "compilation" "judge CE msg" || rc=1

    popd >/dev/null || true
    _save_judge_cache "$tmp"
    return "$rc"
}

test_judge_tle() {
    local tmp rc=0
    _init_judge_problem tmp || return 1

    # Shrink timelimit and keep a single sample so the TLE test stays fast.
    jq '.problem.timelimit = 200 | .tests.manual = {} | .tests.random = [] | .tests.samples = { "tests/1": "s1" }' \
        "${tmp}/config.json" > "${tmp}/config.tmp"
    mv "${tmp}/config.tmp" "${tmp}/config.json"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" judge solutions/tle.cpp
    popd >/dev/null || true

    assert_rc 53 "judge TLE rc" || rc=1
    assert_contains "$LAST_STDOUT" "Time Limit Exceeded" "judge TLE label" || rc=1
    return "$rc"
}

run_test "judge -h and --help" test_judge_help
run_test "judge invalid args and missing files" test_judge_invalid_args_and_missing_files
run_test "judge verdicts (AC cpp/py/java, PE, WA, RTE, CE)" test_judge_verdicts_and_switching_languages
run_test "judge detects TLE" test_judge_tle
