#!/usr/bin/env bash
# Implementation of the 'gentex' command.

cmd_gentex_usage() {
    printf 'Usage: %s gentex [-h | --help] [-o | --output <outfile>] [-b | --label <label>] [-c | --class <doc_class>] [-g | --lang <lang>] [-l | --list] [-t | --tutorial] [--no-author] [--no-contest]\n' "$CP_TOOLS_NAME"
}

cmd_gentex_help() {
    cmd_gentex_usage
    cat <<'EOF'

Generate a LaTeX file from the problem description.

Options:
    -b, --label <label>   Defines the problem label (default: 'A').
    -c, --class <class>   Document class to use (default: 'cp_modern').
    -g, --lang <lang>     Problem language: 'en_US' or 'pt_BR' (default: 'pt_BR').
    -h, --help            Displays this help message.
    -l, --list            Lists all available document classes.
    -o, --output <file>   Output file. If omitted, writes to stdout.
    -t, --tutorial        Generates LaTeX file for the problem's tutorial.
    --no-author           Omits problem's author.
    --no-contest          Omits problem's contest.
EOF
}

cmd_gentex() {
    local outfile="" label="A" doc_class="cp_modern" lang="pt_BR"
    local list_classes=0 tutorial=0 include_author=1 include_contest=1

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                cmd_gentex_help
                return "$CP_TOOLS_OK"
                ;;
            -l|--list)
                list_classes=1
                shift
                ;;
            -t|--tutorial)
                tutorial=1
                shift
                ;;
            --no-author)
                include_author=0
                shift
                ;;
            --no-contest)
                include_contest=0
                shift
                ;;
            -b|--label)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "gentex" "$1"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                label="$2"
                shift 2
                ;;
            --label=*)
                label="${1#*=}"
                if [[ -z "$label" ]]; then
                    cp_tools_missing_arg "gentex" "--label"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            -c|--class)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "gentex" "$1"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                doc_class="$2"
                shift 2
                ;;
            --class=*)
                doc_class="${1#*=}"
                if [[ -z "$doc_class" ]]; then
                    cp_tools_missing_arg "gentex" "--class"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            -g|--lang)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "gentex" "$1"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                lang="$2"
                shift 2
                ;;
            --lang=*)
                lang="${1#*=}"
                if [[ -z "$lang" ]]; then
                    cp_tools_missing_arg "gentex" "--lang"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            -o|--output)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "gentex" "$1"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                outfile="$2"
                shift 2
                ;;
            --output=*)
                outfile="${1#*=}"
                if [[ -z "$outfile" ]]; then
                    cp_tools_missing_arg "gentex" "--output"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            --)
                shift
                if [[ $# -gt 0 ]]; then
                    msg_failure "gentex: unexpected argument '$1'"
                    cmd_gentex_usage >&2
                    return "$CP_TOOLS_ERR_INVALID_OPTION"
                fi
                break
                ;;
            -*)
                cp_tools_invalid_option "gentex" "$1"
                cmd_gentex_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
            *)
                msg_failure "gentex: unexpected argument '$1'"
                cmd_gentex_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
        esac
    done

    if [[ $list_classes -eq 1 ]]; then
        latex_list_classes
        return $?
    fi

    if ! latex_validate_language "$lang"; then
        msg_failure "gentex: language '${lang}' not found or unsupported"
        return "$CP_TOOLS_ERR_INVALID_LANGUAGE"
    fi

    local cfg_rc=0
    config_validate "$CP_TOOLS_CONFIG_FILE" || cfg_rc=$?
    if [[ $cfg_rc -ne 0 ]]; then
        msg_failure "$CP_TOOLS_CONFIG_ERROR"
        return "$cfg_rc"
    fi

    local generator_fn="latex_generate_problem"
    [[ $tutorial -eq 1 ]] && generator_fn="latex_generate_tutorial"

    if [[ -n "$outfile" ]]; then
        local out_dir tmp_out rc=0
        out_dir="$(dirname "$outfile")"
        if [[ -d "$outfile" || ! -d "$out_dir" || ! -w "$out_dir" ]]; then
            msg_failure "gentex: can't write output file '${outfile}'!"
            return "$CP_TOOLS_ERR_GENTEX_INVALID_OUTFILE"
        fi

        tmp_out="$(mktemp)"
        "$generator_fn" "$doc_class" "$lang" "$include_author" "$include_contest" "$label" >"$tmp_out" || rc=$?
        if [[ $rc -ne 0 ]]; then
            rm -f -- "$tmp_out"
            return "$rc"
        fi

        if ! mv -- "$tmp_out" "$outfile" 2>/dev/null; then
            rm -f -- "$tmp_out"
            msg_failure "gentex: can't write output file '${outfile}'!"
            return "$CP_TOOLS_ERR_GENTEX_INVALID_OUTFILE"
        fi

        return "$CP_TOOLS_OK"
    fi

    "$generator_fn" "$doc_class" "$lang" "$include_author" "$include_contest" "$label"
}
