#!/usr/bin/env bash
# Implementation of the 'check' command.

cmd_check_usage() {
    printf 'Usage: %s check [-h | --help] [-a | --all] [-c | --checker] [-s | --solutions] [-t | --tests] [-v | --validator]\n' "$CP_TOOLS_NAME"
}

cmd_check_help() {
    cmd_check_usage
    cat <<'EOF'

Verify problem files and tools.

Options:
    -a, --all           Validates everything (default option).
    -c, --checker       Validates the checker.
    -h, --help          Displays this help message.
    -s, --solutions     Validates the solutions.
    -t, --tests         Validates the tests.
    -v, --validator     Validates the validator.
EOF
}

# Map testlib checker exit code to verdict string.
_cmd_check_code_to_verdict() {
    case "$1" in
        4) printf 'AC\n' ;;
        5) printf 'PE\n' ;;
        6) printf 'WA\n' ;;
        *) printf 'UNDEF\n' ;;
    esac
}

# Map verdict string to testlib checker exit code.
_cmd_check_verdict_to_code() {
    case "$1" in
        AC) printf '4\n' ;;
        PE) printf '5\n' ;;
        WA) printf '6\n' ;;
        *) return 1 ;;
    esac
}

# Severity ranking so the worst case verdict wins across test cases.
_cmd_check_verdict_rank() {
    case "$1" in
        AC) printf '0\n' ;;
        PE) printf '1\n' ;;
        WA) printf '2\n' ;;
        TLE) printf '3\n' ;;
        RTE) printf '4\n' ;;
        *) printf '5\n' ;;
    esac
}

# Format milliseconds as decimal seconds (e.g. 1500 -> 1.500).
_cmd_check_ms_to_sec() {
    local ms="${1:-1000}"
    if [[ ! "$ms" =~ ^[0-9]+$ ]]; then
        ms=1000
    fi
    printf '%d.%03d\n' "$((ms / 1000))" "$((ms % 1000))"
}

_cmd_check_validate_validator() {
    task_build_tool "validator" || return $?

    local -a test_inputs=()
    mapfile -t test_inputs < <(config_query '(.tests.validator // {}) | keys[]' "$CP_TOOLS_CONFIG_FILE" 2>/dev/null)

    if [[ ${#test_inputs[@]} -eq 0 ]]; then
        msg_failure "There are no tests for the validator!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_TESTS"
    fi

    msg_info "Testing the validator (${#test_inputs[@]} tests) ..."

    local input expected got rc
    for input in "${test_inputs[@]}"; do
        expected="$(config_get ".tests.validator[\"${input}\"]" "" "$CP_TOOLS_CONFIG_FILE")"
        case "$expected" in
            OK|INVALID) ;;
            *)
                msg_failure "Invalid validator verdict '${expected}' for '${input}'"
                return "$CP_TOOLS_ERR_CHECK_INVALID_VERDICT"
                ;;
        esac

        if [[ ! -f "$input" ]]; then
            msg_failure "Validator test input '${input}' not found!"
            return "$CP_TOOLS_ERR_CHECK_INVALID_INPUT"
        fi

        rc=0
        run_program "${CP_TOOLS_BUILD_DIR}/validator" "$input" "" 0 || rc=$?
        if [[ $rc -eq 0 && "$CP_TOOLS_RUN_OUTPUT" != *"FAIL"* ]]; then
            got="OK"
        else
            got="INVALID"
        fi

        if [[ "$got" != "$expected" ]]; then
            msg_failure "Validator test '${input}' failed: expected '${expected}', got '${got}'!"
            [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
            return "$CP_TOOLS_ERR_CHECK_TEST_FAILED"
        fi
    done

    msg_success
    return "$CP_TOOLS_OK"
}

_cmd_check_validate_checker() {
    task_build_tool "validator" || return $?
    task_build_tool "checker" || return $?
    task_build_default_solution || return $?

    local -a test_inputs=()
    mapfile -t test_inputs < <(config_query '(.tests.checker // {}) | keys[]' "$CP_TOOLS_CONFIG_FILE" 2>/dev/null)

    if [[ ${#test_inputs[@]} -eq 0 ]]; then
        msg_failure "There are no tests for the checker!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_TESTS"
    fi

    msg_info "Testing the checker (${#test_inputs[@]} tests) ..."

    local input output verdict expected_code got_code got_verdict rc
    local res_file="${CP_TOOLS_BUILD_DIR}/.res"

    for input in "${test_inputs[@]}"; do
        output="$(config_query ".tests.checker[\"${input}\"][0] // \"\"" "$CP_TOOLS_CONFIG_FILE")"
        verdict="$(config_query ".tests.checker[\"${input}\"][1] // \"\"" "$CP_TOOLS_CONFIG_FILE")"

        if ! expected_code="$(_cmd_check_verdict_to_code "$verdict")"; then
            msg_failure "Invalid checker verdict '${verdict}' for '${input}'!"
            return "$CP_TOOLS_ERR_CHECK_INVALID_VERDICT"
        fi

        if [[ ! -f "$input" ]]; then
            msg_failure "Checker test input '${input}' not found!"
            return "$CP_TOOLS_ERR_CHECK_INVALID_INPUT"
        fi

        if [[ ! -f "$output" ]]; then
            msg_failure "Checker test output '${output}' not found!"
            return "$CP_TOOLS_ERR_CHECK_INVALID_INPUT"
        fi

        if ! run_program "${CP_TOOLS_BUILD_DIR}/validator" "$input" "" 0; then
            msg_failure "Input file '${input}' is invalid!"
            [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
            return "$CP_TOOLS_ERR_CHECK_INVALID_INPUT"
        fi

        if ! run_program "${CP_TOOLS_BUILD_DIR}/solution" "$input" "$res_file" 0; then
            msg_failure "Can't generate output for input '${input}'!"
            [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
            return "$CP_TOOLS_ERR_CHECK_TEST_FAILED"
        fi

        got_code=0
        run_program "${CP_TOOLS_BUILD_DIR}/checker" "" "" 0 "$input" "$output" "$res_file" || got_code=$?

        if [[ "$got_code" -ne "$expected_code" ]]; then
            got_verdict="$(_cmd_check_code_to_verdict "$got_code")"
            msg_failure "Checker test '${input}' failed: got '${got_verdict}' (rc=${got_code}), expected '${verdict}'!"
            [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
            return "$CP_TOOLS_ERR_CHECK_TEST_FAILED"
        fi
    done

    msg_success
    return "$CP_TOOLS_OK"
}

_cmd_check_validate_tests() {
    task_build_tool "validator" || return $?
    task_generate_io_files "all" 0 || return $?

    if [[ ${#TASK_IO_FILES[@]} -eq 0 ]]; then
        msg_failure "There are no I/O files to validate!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_IO"
    fi

    msg_info "Validating the input files (${#TASK_IO_FILES[@]} tests) ..."

    local pair input
    for pair in "${TASK_IO_FILES[@]}"; do
        input="${pair%%$'\t'*}"
        if ! run_program "${CP_TOOLS_BUILD_DIR}/validator" "$input" "" 0; then
            msg_failure "Input file '${input}' is invalid!"
            [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
            return "$CP_TOOLS_ERR_CHECK_INVALID_INPUT"
        fi
    done

    msg_success
    return "$CP_TOOLS_OK"
}

_cmd_check_validate_solutions() {
    task_build_tool "checker" || return $?
    task_generate_io_files "all" 1 || return $?

    if [[ ${#TASK_IO_FILES[@]} -eq 0 ]]; then
        msg_failure "There are no I/O files to validate solutions!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_IO"
    fi

    local -a groups=()
    mapfile -t groups < <(config_query '(.solutions // {}) | keys[] | select(. != "default")' "$CP_TOOLS_CONFIG_FILE" 2>/dev/null)

    if [[ ${#groups[@]} -eq 0 ]]; then
        msg_failure "There are no solution groups to validate!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_SOLUTION"
    fi

    local timelimit_ms timelimit_s checker_timeout_s
    timelimit_ms="$(config_get '.problem.timelimit' '1000' "$CP_TOOLS_CONFIG_FILE")"
    timelimit_s="$(_cmd_check_ms_to_sec "$timelimit_ms")"
    checker_timeout_s="$(_cmd_check_ms_to_sec "$((timelimit_ms * 2))")"

    local group expected sol_name sol_path sol_bin pair input answer out_file
    local rc worst_verdict case_verdict worst_rank case_rank checked=0
    local -a sol_files=()
    out_file="${CP_TOOLS_BUILD_DIR}/.sol_out"

    msg_info "Validating solutions (time limit: ${timelimit_s}s) ..."

    for group in "${groups[@]}"; do
        expected="${group^^}"
        mapfile -t sol_files < <(config_query "(.solutions[\"${group}\"] // [])[]" "$CP_TOOLS_CONFIG_FILE" 2>/dev/null)

        for sol_name in "${sol_files[@]}"; do
            [[ -z "$sol_name" ]] && continue
            checked=$((checked + 1))
            sol_path="solutions/${sol_name}"
            sol_bin="${CP_TOOLS_BUILD_DIR}/sol_${sol_name//[^A-Za-z0-9._-]/_}"

            rc=0
            build_source "$sol_bin" "$sol_path" || rc=$?
            if [[ $rc -ne 0 ]]; then
                msg_failure "Can't compile solution '${sol_path}'!"
                [[ -n "$CP_TOOLS_BUILD_ERROR" ]] && msg_trace "$CP_TOOLS_BUILD_ERROR"
                return "$rc"
            fi

            worst_verdict="AC"
            worst_rank=0

            for pair in "${TASK_IO_FILES[@]}"; do
                input="${pair%%$'\t'*}"
                answer="${pair#*$'\t'}"

                rc=0
                run_program "$sol_bin" "$input" "$out_file" "$timelimit_s" || rc=$?

                if [[ $rc -eq 124 || $rc -eq 137 ]]; then
                    case_verdict="TLE"
                elif [[ $rc -ne 0 ]]; then
                    case_verdict="RTE"
                else
                    rc=0
                    run_program "${CP_TOOLS_BUILD_DIR}/checker" "" "" "$checker_timeout_s" "$input" "$out_file" "$answer" || rc=$?
                    case_verdict="$(_cmd_check_code_to_verdict "$rc")"
                fi

                case_rank="$(_cmd_check_verdict_rank "$case_verdict")"
                if [[ $case_rank -gt $worst_rank ]]; then
                    worst_rank=$case_rank
                    worst_verdict="$case_verdict"
                fi

                if [[ "$case_verdict" == "TLE" || "$case_verdict" == "RTE" ]]; then
                    break
                fi
            done

            if [[ "$worst_verdict" != "$expected" ]]; then
                msg_failure "Solution '${sol_path}' verdict mismatch: expected '${expected}', got '${worst_verdict}'!"
                return "$CP_TOOLS_ERR_CHECK_TEST_FAILED"
            fi
        done
    done

    if [[ $checked -eq 0 ]]; then
        msg_failure "No solution files listed in '${CP_TOOLS_CONFIG_FILE}'!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_SOLUTION"
    fi

    msg_success "(${checked} solutions validated)"
    return "$CP_TOOLS_OK"
}

cmd_check() {
    local -a targets=()
    local opt chars i ch

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                cmd_check_help
                return "$CP_TOOLS_OK"
                ;;
            -a|--all)
                targets+=("all")
                shift
                ;;
            -c|--checker)
                targets+=("checker")
                shift
                ;;
            -s|--solutions)
                targets+=("solutions")
                shift
                ;;
            -t|--tests)
                targets+=("tests")
                shift
                ;;
            -v|--validator)
                targets+=("validator")
                shift
                ;;
            --)
                shift
                if [[ $# -gt 0 ]]; then
                    msg_failure "check: unexpected argument '$1'"
                    cmd_check_usage >&2
                    return "$CP_TOOLS_ERR_INVALID_OPTION"
                fi
                break
                ;;
            -[acstvh][acstvh]*)
                chars="${1#-}"
                for (( i = 0; i < ${#chars}; i++ )); do
                    ch="${chars:i:1}"
                    case "$ch" in
                        a) targets+=("all") ;;
                        c) targets+=("checker") ;;
                        s) targets+=("solutions") ;;
                        t) targets+=("tests") ;;
                        v) targets+=("validator") ;;
                        h)
                            cmd_check_help
                            return "$CP_TOOLS_OK"
                            ;;
                        *)
                            cp_tools_invalid_option "check" "-$ch"
                            cmd_check_usage >&2
                            return "$CP_TOOLS_ERR_INVALID_OPTION"
                            ;;
                    esac
                done
                shift
                ;;
            -*)
                opt="$1"
                cp_tools_invalid_option "check" "$opt"
                cmd_check_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
            *)
                msg_failure "check: unexpected argument '$1'"
                cmd_check_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
        esac
    done

    local cfg_rc=0
    config_validate "$CP_TOOLS_CONFIG_FILE" || cfg_rc=$?
    if [[ $cfg_rc -ne 0 ]]; then
        msg_failure "$CP_TOOLS_CONFIG_ERROR"
        return "$cfg_rc"
    fi

    # Determine which checks to run (deduplicated, logical order).
    local run_v=0 run_c=0 run_t=0 run_s=0
    local t
    if [[ ${#targets[@]} -eq 0 ]]; then
        run_v=1; run_c=1; run_t=1; run_s=1
    else
        for t in "${targets[@]}"; do
            case "$t" in
                all) run_v=1; run_c=1; run_t=1; run_s=1 ;;
                validator) run_v=1 ;;
                checker) run_c=1 ;;
                tests) run_t=1 ;;
                solutions) run_s=1 ;;
            esac
        done
    fi

    [[ $run_v -eq 1 ]] && { _cmd_check_validate_validator || return $?; }
    [[ $run_c -eq 1 ]] && { _cmd_check_validate_checker || return $?; }
    [[ $run_t -eq 1 ]] && { _cmd_check_validate_tests || return $?; }
    [[ $run_s -eq 1 ]] && { _cmd_check_validate_solutions || return $?; }

    return "$CP_TOOLS_OK"
}
