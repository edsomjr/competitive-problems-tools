# Bash completion for cp-tools2.
#
# Usage:
#   source scripts/cp-tools2-completion.sh
# Or copy this file to /etc/bash_completion.d/

_cp_tools2_classes() {
    local classes_dir=""
    local bin_path=""
    local bin_root=""
    local candidate file name

    bin_path="$(command -v cp-tools2 2>/dev/null || true)"
    if [[ -n "$bin_path" ]] && command -v readlink >/dev/null 2>&1; then
        bin_root="$(dirname "$(readlink -f "$bin_path" 2>/dev/null || printf '%s' "$bin_path")")"
    fi

    for candidate in \
        "${CP_TOOLS_CLASSES_DIR:-}" \
        "${CP_TOOLS_ROOT:+${CP_TOOLS_ROOT}/classes}" \
        "${bin_root:+${bin_root}/classes}" \
        "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd)/classes" \
        "/usr/local/lib/cp-tools2/classes" \
        "${HOME}/.local/lib/cp-tools2/classes" \
        "/usr/local/lib/cp-tools/classes"; do
        if [[ -n "$candidate" && -d "$candidate" ]]; then
            classes_dir="$candidate"
            break
        fi
    done

    [[ -z "$classes_dir" ]] && return 0

    for file in "${classes_dir}"/*.cls; do
        [[ -e "$file" ]] || continue
        name="${file##*/}"
        printf '%s\n' "${name%.cls}"
    done
}

_cp_tools2_complete_dirs() {
    local cur="$1"
    compopt -o filenames -o nospace 2>/dev/null || true
    mapfile -t COMPREPLY < <(compgen -d -- "$cur")
}

_cp_tools2_complete_files() {
    local cur="$1"
    compopt -o filenames 2>/dev/null || true
    mapfile -t COMPREPLY < <(compgen -f -- "$cur")
}

_cp_tools2_complete_solutions() {
    local cur="$1"
    local -a matches=()
    local item

    compopt -o filenames 2>/dev/null || true

    while IFS= read -r item; do
        [[ -d "$item" ]] && continue
        case "$item" in
            *.c|*.cpp|*.java|*.py)
                matches+=("$item")
                ;;
        esac
    done < <(compgen -f -- "$cur")

    while IFS= read -r item; do
        matches+=("${item}/")
    done < <(compgen -d -- "$cur")

    COMPREPLY=("${matches[@]}")
}

_cp_tools2() {
    local cur prev cmd
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    local global_opts="-h --help -v --version"
    local commands="init check clean genpdf gentex judge"

    COMPREPLY=()

    # First argument: command name or global option.
    if [[ $COMP_CWORD -eq 1 ]]; then
        if [[ "$cur" == -* ]]; then
            mapfile -t COMPREPLY < <(compgen -W "$global_opts" -- "$cur")
        else
            mapfile -t COMPREPLY < <(compgen -W "$commands" -- "$cur")
        fi
        return 0
    fi

    cmd="${COMP_WORDS[1]}"

    # Handle --option=value both when '=' is kept inside cur and when split by COMP_WORDBREAKS.
    if [[ "$prev" == "=" && $COMP_CWORD -ge 3 ]]; then
        local eq_opt="${COMP_WORDS[COMP_CWORD-2]}"
        case "$eq_opt" in
            --lang)
                mapfile -t COMPREPLY < <(compgen -W "en_US pt_BR" -- "$cur")
                return 0
                ;;
            --class)
                local classes
                classes="$(_cp_tools2_classes)"
                mapfile -t COMPREPLY < <(compgen -W "$classes" -- "$cur")
                return 0
                ;;
            --output)
                if [[ "$cmd" == "init" ]]; then
                    _cp_tools2_complete_dirs "$cur"
                else
                    _cp_tools2_complete_files "$cur"
                fi
                return 0
                ;;
            --working-dir)
                _cp_tools2_complete_dirs "$cur"
                return 0
                ;;
        esac
    fi

    if [[ "$cur" == --lang=* ]]; then
        local val="${cur#--lang=}"
        mapfile -t COMPREPLY < <(compgen -P "--lang=" -W "en_US pt_BR" -- "$val")
        return 0
    elif [[ "$cur" == --class=* ]]; then
        local val="${cur#--class=}"
        local classes
        classes="$(_cp_tools2_classes)"
        mapfile -t COMPREPLY < <(compgen -P "--class=" -W "$classes" -- "$val")
        return 0
    elif [[ "$cur" == --output=* ]]; then
        local val="${cur#--output=}"
        compopt -o filenames 2>/dev/null || true
        if [[ "$cmd" == "init" ]]; then
            mapfile -t COMPREPLY < <(compgen -P "--output=" -d -- "$val")
        else
            mapfile -t COMPREPLY < <(compgen -P "--output=" -f -- "$val")
        fi
        return 0
    elif [[ "$cur" == --working-dir=* ]]; then
        local val="${cur#--working-dir=}"
        compopt -o filenames 2>/dev/null || true
        mapfile -t COMPREPLY < <(compgen -P "--working-dir=" -d -- "$val")
        return 0
    fi

    case "$cmd" in
        init)
            case "$prev" in
                -o|--output)
                    _cp_tools2_complete_dirs "$cur"
                    return 0
                    ;;
            esac
            mapfile -t COMPREPLY < <(compgen -W "-h --help -o --output" -- "$cur")
            ;;
        check)
            mapfile -t COMPREPLY < <(compgen -W "-h --help -a --all -c --checker -s --solutions -t --tests -v --validator" -- "$cur")
            ;;
        clean)
            case "$prev" in
                -w|--working-dir)
                    _cp_tools2_complete_dirs "$cur"
                    return 0
                    ;;
            esac
            mapfile -t COMPREPLY < <(compgen -W "-h --help -w --working-dir" -- "$cur")
            ;;
        gentex|genpdf)
            case "$prev" in
                -g|--lang)
                    mapfile -t COMPREPLY < <(compgen -W "en_US pt_BR" -- "$cur")
                    return 0
                    ;;
                -c|--class)
                    local classes
                    classes="$(_cp_tools2_classes)"
                    mapfile -t COMPREPLY < <(compgen -W "$classes" -- "$cur")
                    return 0
                    ;;
                -o|--output)
                    _cp_tools2_complete_files "$cur"
                    return 0
                    ;;
                -b|--label)
                    return 0
                    ;;
            esac
            mapfile -t COMPREPLY < <(compgen -W "-h --help -o --output -b --label -c --class -g --lang -l --list -t --tutorial --no-author --no-contest" -- "$cur")
            ;;
        judge)
            if [[ "$cur" == -* ]]; then
                mapfile -t COMPREPLY < <(compgen -W "-h --help" -- "$cur")
            else
                _cp_tools2_complete_solutions "$cur"
            fi
            ;;
    esac

    return 0
}

complete -F _cp_tools2 cp-tools2
