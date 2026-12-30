#!/usr/bin/env bash
# Shared JSON configuration helpers (backed by jq) for cp-tools2.

[[ -n "${_CP_TOOLS_CONFIG_SH:-}" ]] && return 0
readonly _CP_TOOLS_CONFIG_SH=1

CP_TOOLS_CONFIG_FILE="${CP_TOOLS_CONFIG_FILE:-config.json}"
CP_TOOLS_CONFIG_ERROR=""

config_require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        CP_TOOLS_CONFIG_ERROR="'jq' is required to parse '${CP_TOOLS_CONFIG_FILE}' but was not found in PATH."
        return 1
    fi
    return 0
}

config_validate() {
    local file="${1:-$CP_TOOLS_CONFIG_FILE}"
    CP_TOOLS_CONFIG_ERROR=""

    config_require_jq || return "$CP_TOOLS_ERR_MISSING_DEPENDENCY"

    if [[ ! -f "$file" ]]; then
        CP_TOOLS_CONFIG_ERROR="Configuration file '${file}' not found."
        return "$CP_TOOLS_ERR_CONFIG_MISSING"
    fi

    local jq_err
    if ! jq_err="$(jq empty "$file" 2>&1)"; then
        CP_TOOLS_CONFIG_ERROR="Invalid JSON in '${file}': ${jq_err}"
        return "$CP_TOOLS_ERR_CONFIG_INVALID"
    fi

    return 0
}

# Print a scalar value at jq path (e.g. '.tools.validator').
# Prints default (empty if omitted) when key is missing or null.
config_get() {
    local jq_expr="$1"
    local default_val="${2:-}"
    local file="${3:-$CP_TOOLS_CONFIG_FILE}"
    local result

    result="$(jq -r --arg def "$default_val" "(${jq_expr}) // \$def" "$file" 2>/dev/null)" || {
        printf '%s\n' "$default_val"
        return 1
    }

    printf '%s\n' "$result"
    return 0
}

# Print a boolean value ("true" or "false") at jq path without treating false as null.
config_get_bool() {
    local jq_expr="$1"
    local default_val="${2:-false}"
    local file="${3:-$CP_TOOLS_CONFIG_FILE}"
    local result

    result="$(jq -r --arg def "$default_val" "if (${jq_expr}) == null then \$def else (${jq_expr}) end" "$file" 2>/dev/null)" || {
        printf '%s\n' "$default_val"
        return 1
    }

    printf '%s\n' "$result"
    return 0
}

# Run an arbitrary jq raw-output query against config file.
config_query() {
    local jq_expr="$1"
    local file="${2:-$CP_TOOLS_CONFIG_FILE}"

    jq -r "$jq_expr" "$file"
}
