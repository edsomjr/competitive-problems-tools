#!/usr/bin/env bash
# Stub handler for the 'init' command.

cmd_init_usage() {
    printf 'Usage: %s init [-h | --help] [-o | --output <output_dir>]\n' "$CP_TOOLS_NAME"
}

cmd_init_help() {
    cmd_init_usage
    cat <<'EOF'

Initialize an empty directory with template files. If a file already exists,
it is not overridden.

Options:
    -h, --help          Displays this help message.
    -o, --output <dir>  Directory to be initialized (default: '.').
EOF
}

cmd_init() {
    local output_dir="."

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                cmd_init_help
                return "$CP_TOOLS_OK"
                ;;
            -o|--output)
                if [[ $# -lt 2 ]]; then
                    cp_tools_missing_arg "init" "$1"
                    cmd_init_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                output_dir="$2"
                shift 2
                ;;
            --output=*)
                output_dir="${1#*=}"
                shift
                ;;
            --)
                shift
                break
                ;;
            -*)
                cp_tools_invalid_option "init" "$1"
                cmd_init_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
            *)
                msg_failure "init: unexpected argument '$1'"
                cmd_init_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
        esac
    done

    cp_tools_stub "init" "--output=$output_dir"
}
