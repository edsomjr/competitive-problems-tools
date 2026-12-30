#!/usr/bin/env bash
# Implementation of the 'judge' command.

cmd_judge_usage() {
    printf 'Usage: %s judge [-h | --help] <solution.[c|cpp|java|py]>\n' "$CP_TOOLS_NAME"
}

cmd_judge_help() {
    cmd_judge_usage
    cat <<'EOF'

Run a solution against all test sets and report the verdict.

Options:
    -h, --help          Displays this help message.

Exit codes:
    0                   Accepted (AC)
    51                  Presentation Error (PE)
    52                  Wrong Answer (WA)
    53                  Time Limit Exceeded (TLE)
    54                  Memory Limit Exceeded (MLE)
    55                  Runtime Error (RTE)
    56                  Undefined Error (UNDEF)
    57                  Compilation Error (CE)
EOF
}

_cmd_judge_verdict_label() {
    case "$1" in
        "$CP_TOOLS_VERDICT_AC")    printf 'Accepted\n' ;;
        "$CP_TOOLS_VERDICT_PE")    printf 'Presentation Error\n' ;;
        "$CP_TOOLS_VERDICT_WA")    printf 'Wrong Answer\n' ;;
        "$CP_TOOLS_VERDICT_TLE")   printf 'Time Limit Exceeded\n' ;;
        "$CP_TOOLS_VERDICT_MLE")   printf 'Memory Limit Exceeded\n' ;;
        "$CP_TOOLS_VERDICT_RTE")   printf 'Runtime Error\n' ;;
        "$CP_TOOLS_VERDICT_CE")    printf 'Compilation Error\n' ;;
        *)                         printf 'Undefined Error\n' ;;
    esac
}

_cmd_judge_verdict_color() {
    case "$1" in
        "$CP_TOOLS_VERDICT_AC")    printf '1;92' ;;
        "$CP_TOOLS_VERDICT_PE")    printf '1;93' ;;
        "$CP_TOOLS_VERDICT_WA")    printf '1;91' ;;
        "$CP_TOOLS_VERDICT_TLE")   printf '1;96' ;;
        "$CP_TOOLS_VERDICT_MLE")   printf '1;95' ;;
        "$CP_TOOLS_VERDICT_RTE")   printf '1;94' ;;
        "$CP_TOOLS_VERDICT_CE")    printf '1;35' ;;
        *)                         printf '1;90' ;;
    esac
}

_cmd_judge_verdict_rank() {
    case "$1" in
        "$CP_TOOLS_VERDICT_AC")    printf '0\n' ;;
        "$CP_TOOLS_VERDICT_PE")    printf '1\n' ;;
        "$CP_TOOLS_VERDICT_WA")    printf '2\n' ;;
        "$CP_TOOLS_VERDICT_TLE")   printf '3\n' ;;
        "$CP_TOOLS_VERDICT_MLE")   printf '4\n' ;;
        "$CP_TOOLS_VERDICT_RTE")   printf '5\n' ;;
        "$CP_TOOLS_VERDICT_CE")    printf '7\n' ;;
        *)                         printf '6\n' ;;
    esac
}

_cmd_judge_ms_to_sec() {
    local ms="${1:-1000}"
    if [[ ! "$ms" =~ ^[0-9]+$ ]]; then
        ms=1000
    fi
    printf '%d.%03d\n' "$((ms / 1000))" "$((ms % 1000))"
}

_cmd_judge_gt() {
    LC_ALL=C awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 > b + 0) }'
}

_cmd_judge_table_rule() {
    printf '+------+----------------------------------+--------------+--------------+\n'
}

_cmd_judge_run() {
    local solution_path="$1"

    msg_info "Judging solution '${solution_path}'..."

    if [[ ! -f "$solution_path" ]]; then
        msg_failure "Solution file '${solution_path}' not found!"
        return "$CP_TOOLS_ERR_BUILD_FAILED"
    fi

    local cfg_rc=0
    config_validate "$CP_TOOLS_CONFIG_FILE" || cfg_rc=$?
    if [[ $cfg_rc -ne 0 ]]; then
        msg_failure "$CP_TOOLS_CONFIG_ERROR"
        return "$cfg_rc"
    fi

    task_build_tool "validator" || return $?
    task_build_tool "checker" || return $?

    # Always remove the previous 'sol' executable so switching languages or
    # older source files never reuses a stale binary.
    local program="${CP_TOOLS_BUILD_DIR}/sol"
    rm -f -- "$program"

    local rc=0
    build_source "$program" "$solution_path" || rc=$?
    if [[ $rc -ne 0 ]]; then
        msg_failure "Error on solution '${solution_path}' compilation!"
        [[ -n "$CP_TOOLS_BUILD_ERROR" ]] && msg_trace "$CP_TOOLS_BUILD_ERROR"
        return "$CP_TOOLS_VERDICT_CE"
    fi

    task_generate_io_files "all" 1 || return $?
    if [[ ${#TASK_IO_FILES[@]} -eq 0 ]]; then
        msg_failure "There are no I/O files to judge!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_IO"
    fi

    local timelimit_ms memory_limit timelimit_s run_timeout_s
    timelimit_ms="$(config_get '.problem.timelimit' '1000' "$CP_TOOLS_CONFIG_FILE")"
    memory_limit="$(config_get '.problem.memory_limit' '256' "$CP_TOOLS_CONFIG_FILE")"
    timelimit_s="$(_cmd_judge_ms_to_sec "$timelimit_ms")"
    run_timeout_s="$(_cmd_judge_ms_to_sec "$((timelimit_ms * 2))")"

    local out_file="${CP_TOOLS_BUILD_DIR}/out"
    local final_verdict="$CP_TOOLS_VERDICT_AC"
    local final_rank=0
    local passed=0
    local tmax="0.000000"
    local mmax="0.000"

    _cmd_judge_table_rule
    printf '| %4s | %-32s | %12s | %12s |\n' "#" "Verdict" "Time (s)" "Memory (MB)"
    _cmd_judge_table_rule

    local pair input answer number case_verdict case_rank label color styled_label padded_label
    for pair in "${TASK_IO_FILES[@]}"; do
        input="${pair%%$'\t'*}"
        answer="${pair#*$'\t'}"
        number="${input##*/}"

        if ! run_program "${CP_TOOLS_BUILD_DIR}/validator" "$input" "" 0; then
            msg_failure "Input file '${input}' is invalid!"
            [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
            return "$CP_TOOLS_ERR_CHECK_INVALID_INPUT"
        fi

        rc=0
        profile_program "$program" "$input" "$out_file" "$run_timeout_s" || rc=$?

        case_verdict="$CP_TOOLS_VERDICT_AC"
        if [[ $rc -eq 124 || $rc -eq 137 ]]; then
            case_verdict="$CP_TOOLS_VERDICT_TLE"
        elif [[ $rc -ne 0 ]]; then
            case_verdict="$CP_TOOLS_VERDICT_RTE"
        fi

        if _cmd_judge_gt "$CP_TOOLS_PROFILE_ELAPSED" "$timelimit_s"; then
            case_verdict="$CP_TOOLS_VERDICT_TLE"
        fi

        if _cmd_judge_gt "$CP_TOOLS_PROFILE_MEMORY" "$memory_limit"; then
            case_verdict="$CP_TOOLS_VERDICT_MLE"
        fi

        if [[ "$case_verdict" -eq "$CP_TOOLS_VERDICT_AC" ]]; then
            rc=0
            run_program "${CP_TOOLS_BUILD_DIR}/checker" "" "" "$run_timeout_s" "$input" "$out_file" "$answer" || rc=$?
            case "$rc" in
                4) case_verdict="$CP_TOOLS_VERDICT_AC" ;;
                5) case_verdict="$CP_TOOLS_VERDICT_PE" ;;
                6) case_verdict="$CP_TOOLS_VERDICT_WA" ;;
                *) case_verdict="$CP_TOOLS_VERDICT_UNDEF" ;;
            esac
        fi

        case_rank="$(_cmd_judge_verdict_rank "$case_verdict")"
        if [[ $case_rank -gt $final_rank ]]; then
            final_rank=$case_rank
            final_verdict="$case_verdict"
        fi

        if _cmd_judge_gt "$CP_TOOLS_PROFILE_ELAPSED" "$tmax"; then
            tmax="$CP_TOOLS_PROFILE_ELAPSED"
        fi
        if _cmd_judge_gt "$CP_TOOLS_PROFILE_MEMORY" "$mmax"; then
            mmax="$CP_TOOLS_PROFILE_MEMORY"
        fi

        [[ "$case_verdict" -eq "$CP_TOOLS_VERDICT_AC" ]] && passed=$((passed + 1))

        label="$(_cmd_judge_verdict_label "$case_verdict")"
        color="$(_cmd_judge_verdict_color "$case_verdict")"
        printf -v padded_label '%-32s' "$label"
        styled_label="$(_cp_tools_style 1 "$color" "$padded_label")"

        printf '| %4s | %s | %12s | %12s |\n' "$number" "$styled_label" "$CP_TOOLS_PROFILE_ELAPSED" "$CP_TOOLS_PROFILE_MEMORY"
        _cmd_judge_table_rule
    done

    local final_label final_color
    final_label="$(_cmd_judge_verdict_label "$final_verdict")"
    final_color="$(_cmd_judge_verdict_color "$final_verdict")"

    printf '\n'
    printf '%-12s %s\n' "Verdict:" "$(_cp_tools_style 1 "$final_color" "$final_label")"
    printf '%-12s %d/%d\n' "Passed:" "$passed" "${#TASK_IO_FILES[@]}"
    printf '%-12s %s s\n' "Max time:" "$tmax"
    printf '%-12s %s MB\n' "Max memory:" "$mmax"

    return "$final_verdict"
}

cmd_judge() {
    local -a positional=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                cmd_judge_help
                return "$CP_TOOLS_OK"
                ;;
            --)
                shift
                positional+=("$@")
                break
                ;;
            -*)
                cp_tools_invalid_option "judge" "$1"
                cmd_judge_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
            *)
                positional+=("$1")
                shift
                ;;
        esac
    done

    if [[ ${#positional[@]} -lt 1 ]]; then
        msg_failure "judge: missing solution file"
        cmd_judge_usage >&2
        return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
    fi

    if [[ ${#positional[@]} -gt 1 ]]; then
        msg_failure "judge: unexpected argument '${positional[1]}'"
        cmd_judge_usage >&2
        return "$CP_TOOLS_ERR_INVALID_OPTION"
    fi

    _cmd_judge_run "${positional[0]}"
}
