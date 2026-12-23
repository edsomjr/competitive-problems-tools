#!/usr/bin/env bash
# Implementation of the 'init' command.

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

_cmd_init_copy_templates() {
    local dest="$1"

    msg_info "Initializing directory '${dest}' ..."

    if [[ ! -d "$CP_TOOLS_TEMPLATES_DIR" ]]; then
        msg_failure "Templates directory '${CP_TOOLS_TEMPLATES_DIR}' not found!"
        return "$CP_TOOLS_ERR_MISSING_TEMPLATES"
    fi

    if ! fs_make_dir "$dest"; then
        msg_failure "Can't create directory '${dest}'!"
        [[ -n "$CP_TOOLS_FS_ERROR" ]] && msg_trace "$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_CREATE_DIR"
    fi

    if ! fs_copy_dir_no_clobber "$CP_TOOLS_TEMPLATES_DIR" "$dest"; then
        msg_failure "Directory '${dest}' could not be initialized!"
        [[ -n "$CP_TOOLS_FS_ERROR" ]] && msg_trace "$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_COPY_DIR"
    fi

    msg_success
    return "$CP_TOOLS_OK"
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
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "init" "$1"
                    cmd_init_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                output_dir="$2"
                shift 2
                ;;
            --output=*)
                output_dir="${1#*=}"
                if [[ -z "$output_dir" ]]; then
                    cp_tools_missing_arg "init" "--output"
                    cmd_init_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            --)
                shift
                if [[ $# -gt 0 ]]; then
                    msg_failure "init: unexpected argument '$1'"
                    cmd_init_usage >&2
                    return "$CP_TOOLS_ERR_INVALID_OPTION"
                fi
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

    _cmd_init_copy_templates "$output_dir"
}
