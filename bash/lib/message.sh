#!/usr/bin/env bash
# Terminal output formatting and status message helpers for cp-tools2.

[[ -n "${_CP_TOOLS_MESSAGE_SH:-}" ]] && return 0
readonly _CP_TOOLS_MESSAGE_SH=1

# Enable ANSI colors only when writing to a terminal and NO_COLOR is unset.
_cp_tools_use_color() {
    local fd="${1:-1}"
    [[ -z "${NO_COLOR:-}" && -t "$fd" ]]
}

_cp_tools_style() {
    local fd="$1"
    local code="$2"
    local text="$3"

    if _cp_tools_use_color "$fd"; then
        printf '\033[%sm%s\033[0m' "$code" "$text"
    else
        printf '%s' "$text"
    fi
}

msg_info() {
    printf '%s\n' "$(_cp_tools_style 1 '90' "$*")"
}

msg_header() {
    printf '%s\n' "$(_cp_tools_style 1 '1' "$*")"
}

msg_success() {
    local text="${1:-}"
    local prefix
    prefix="$(_cp_tools_style 1 '1;92' 'Ok!')"

    if [[ -n "$text" ]]; then
        printf '%s %s\n' "$prefix" "$(_cp_tools_style 1 '90' "$text")"
    else
        printf '%s\n' "$prefix"
    fi
}

msg_warning() {
    local prefix
    prefix="$(_cp_tools_style 2 '1;93' 'Warning!')"
    printf '%s %s\n' "$prefix" "$(_cp_tools_style 2 '3;93' "$*")" >&2
}

msg_failure() {
    local prefix
    prefix="$(_cp_tools_style 2 '1;91' 'Fail!')"
    printf '%s %s\n' "$prefix" "$(_cp_tools_style 2 '3;91' "$*")" >&2
}

msg_trace() {
    local line
    printf '\n%s\n' "$(_cp_tools_style 2 '1;35' 'Errors:')" >&2
    while IFS= read -r line; do
        printf '%s\n' "$(_cp_tools_style 2 '3;35' $'\t'"$line")" >&2
    done <<< "$1"
}
