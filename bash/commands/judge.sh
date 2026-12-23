#!/usr/bin/env bash
# Stub handler for the 'judge' command.

cmd_judge_usage() {
    printf 'Usage: %s judge [-h | --help] <solution.[c|cpp|java|py]>\n' "$CP_TOOLS_NAME"
}

cmd_judge_help() {
    cmd_judge_usage
    cat <<'EOF'

Run a solution against all test sets and report the verdict.

Options:
    -h, --help          Displays this help message.
EOF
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

    cp_tools_stub "judge" "${positional[0]}"
}
