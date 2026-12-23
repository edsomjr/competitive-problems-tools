#!/usr/bin/env bash
# Stub handler for the 'check' command.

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
                break
                ;;
            -[acstv][acstv]*)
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

    if [[ ${#targets[@]} -eq 0 ]]; then
        targets=("all")
    fi

    cp_tools_stub "check" "${targets[@]}"
}
