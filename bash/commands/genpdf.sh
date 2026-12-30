#!/usr/bin/env bash
# Implementation of the 'genpdf' command.

cmd_genpdf_usage() {
    printf 'Usage: %s genpdf [-h | --help] [-o | --output <outfile>] [-b | --label <label>] [-c | --class <doc_class>] [-g | --lang <lang>] [-l | --list] [-t | --tutorial] [--no-author] [--no-contest]\n' "$CP_TOOLS_NAME"
}

cmd_genpdf_help() {
    cmd_genpdf_usage
    cat <<'EOF'

Generate a PDF file from the problem description.

Options:
    -b, --label <label>   Defines the problem label (default: 'A').
    -c, --class <class>   Document class to use (default: 'cp_modern').
    -g, --lang <lang>     Problem language: 'en_US' or 'pt_BR' (default: 'pt_BR').
    -h, --help            Displays this help message.
    -l, --list            Lists all available document classes.
    -o, --output <file>   Output file (default: 'problem.pdf' or 'tutorial.pdf').
    -t, --tutorial        Generates the PDF for the problem's tutorial.
    --no-author           Omits problem's author.
    --no-contest          Omits problem's contest.
EOF
}

_cmd_genpdf_build() {
    local doc_class="$1"
    local lang="$2"
    local include_author="$3"
    local include_contest="$4"
    local label="$5"
    local outfile="$6"
    local tutorial="$7"

    local out_dir
    out_dir="$(dirname "$outfile")"
    if [[ -d "$outfile" || ! -d "$out_dir" || ! -w "$out_dir" ]]; then
        msg_failure "genpdf: can't write output file '${outfile}'!"
        return "$CP_TOOLS_ERR_GENPDF_INVALID_OUTFILE"
    fi

    if ! fs_make_dir "$CP_TOOLS_BUILD_DIR"; then
        msg_failure "Error creating dir '${CP_TOOLS_BUILD_DIR}'!"
        [[ -n "$CP_TOOLS_FS_ERROR" ]] && msg_trace "$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_CREATE_DIR"
    fi

    local base="problem"
    local generator_fn="latex_generate_problem"
    if [[ $tutorial -eq 1 ]]; then
        base="tutorial"
        generator_fn="latex_generate_tutorial"
    fi

    local tex_file="${CP_TOOLS_BUILD_DIR}/${base}.tex"
    local pdf_file="${CP_TOOLS_BUILD_DIR}/${base}.pdf"
    local tmp_tex rc=0

    tmp_tex="$(mktemp)"
    "$generator_fn" "$doc_class" "$lang" "$include_author" "$include_contest" "$label" >"$tmp_tex" || rc=$?
    if [[ $rc -ne 0 ]]; then
        rm -f -- "$tmp_tex"
        msg_failure "Error generating the LaTeX file '${tex_file}'!"
        return "$rc"
    fi

    rm -f -- "$tex_file" "$pdf_file"
    mv -- "$tmp_tex" "$tex_file"

    rc=0
    latex_build_pdf "$pdf_file" "$tex_file" || rc=$?
    if [[ $rc -ne 0 ]]; then
        msg_failure "Error generating the PDF file '${pdf_file}'!"
        [[ -n "$CP_TOOLS_LATEX_ERROR" ]] && msg_trace "$CP_TOOLS_LATEX_ERROR"
        return "$rc"
    fi

    local cp_err=""
    if ! cp_err="$(cp -- "$pdf_file" "$outfile" 2>&1)"; then
        msg_failure "Error copying PDF file '${pdf_file}' to '${outfile}'!"
        [[ -n "$cp_err" ]] && msg_trace "$cp_err"
        return "$CP_TOOLS_ERR_GENPDF_INVALID_OUTFILE"
    fi

    msg_success "File '${outfile}' generated."
    return "$CP_TOOLS_OK"
}

cmd_genpdf() {
    local outfile="" label="A" doc_class="cp_modern" lang="pt_BR"
    local list_classes=0 tutorial=0 include_author=1 include_contest=1

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                cmd_genpdf_help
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
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                label="$2"
                shift 2
                ;;
            --label=*)
                label="${1#*=}"
                if [[ -z "$label" ]]; then
                    cp_tools_missing_arg "genpdf" "--label"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            -c|--class)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                doc_class="$2"
                shift 2
                ;;
            --class=*)
                doc_class="${1#*=}"
                if [[ -z "$doc_class" ]]; then
                    cp_tools_missing_arg "genpdf" "--class"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            -g|--lang)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                lang="$2"
                shift 2
                ;;
            --lang=*)
                lang="${1#*=}"
                if [[ -z "$lang" ]]; then
                    cp_tools_missing_arg "genpdf" "--lang"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            -o|--output)
                if [[ $# -lt 2 || -z "$2" ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                outfile="$2"
                shift 2
                ;;
            --output=*)
                outfile="${1#*=}"
                if [[ -z "$outfile" ]]; then
                    cp_tools_missing_arg "genpdf" "--output"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                shift
                ;;
            --)
                shift
                if [[ $# -gt 0 ]]; then
                    msg_failure "genpdf: unexpected argument '$1'"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_INVALID_OPTION"
                fi
                break
                ;;
            -*)
                cp_tools_invalid_option "genpdf" "$1"
                cmd_genpdf_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
            *)
                msg_failure "genpdf: unexpected argument '$1'"
                cmd_genpdf_usage >&2
                return "$CP_TOOLS_ERR_INVALID_OPTION"
                ;;
        esac
    done

    if [[ $list_classes -eq 1 ]]; then
        latex_list_classes
        return $?
    fi

    if ! latex_validate_language "$lang"; then
        msg_failure "genpdf: language '${lang}' not found or unsupported"
        return "$CP_TOOLS_ERR_INVALID_LANGUAGE"
    fi

    local cfg_rc=0
    config_validate "$CP_TOOLS_CONFIG_FILE" || cfg_rc=$?
    if [[ $cfg_rc -ne 0 ]]; then
        msg_failure "$CP_TOOLS_CONFIG_ERROR"
        return "$cfg_rc"
    fi

    if [[ -z "$outfile" ]]; then
        if [[ $tutorial -eq 1 ]]; then
            outfile="tutorial.pdf"
        else
            outfile="problem.pdf"
        fi
    fi

    _cmd_genpdf_build "$doc_class" "$lang" "$include_author" "$include_contest" "$label" "$outfile" "$tutorial"
}
