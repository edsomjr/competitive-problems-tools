#!/usr/bin/env bash
# Stub handler for the 'genpdf' command.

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
                if [[ $# -lt 2 ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                label="$2"
                shift 2
                ;;
            --label=*)
                label="${1#*=}"
                shift
                ;;
            -c|--class)
                if [[ $# -lt 2 ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                doc_class="$2"
                shift 2
                ;;
            --class=*)
                doc_class="${1#*=}"
                shift
                ;;
            -g|--lang)
                if [[ $# -lt 2 ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                lang="$2"
                shift 2
                ;;
            --lang=*)
                lang="${1#*=}"
                shift
                ;;
            -o|--output)
                if [[ $# -lt 2 ]]; then
                    cp_tools_missing_arg "genpdf" "$1"
                    cmd_genpdf_usage >&2
                    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
                fi
                outfile="$2"
                shift 2
                ;;
            --output=*)
                outfile="${1#*=}"
                shift
                ;;
            --)
                shift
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

    case "$lang" in
        en_US|pt_BR) ;;
        *)
            msg_failure "genpdf: language '$lang' not found or unsupported"
            return "$CP_TOOLS_ERR_INVALID_LANGUAGE"
            ;;
    esac

    if [[ -z "$outfile" ]]; then
        if [[ $tutorial -eq 1 ]]; then
            outfile="tutorial.pdf"
        else
            outfile="problem.pdf"
        fi
    fi

    local -a summary=(
        "--output=$outfile"
        "--label=$label"
        "--class=$doc_class"
        "--lang=$lang"
    )
    [[ $list_classes -eq 1 ]] && summary+=("--list")
    [[ $tutorial -eq 1 ]] && summary+=("--tutorial")
    [[ $include_author -eq 0 ]] && summary+=("--no-author")
    [[ $include_contest -eq 0 ]] && summary+=("--no-contest")

    cp_tools_stub "genpdf" "${summary[@]}"
}
