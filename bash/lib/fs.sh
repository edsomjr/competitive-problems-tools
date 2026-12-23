#!/usr/bin/env bash
# Shared filesystem helpers for cp-tools2.

[[ -n "${_CP_TOOLS_FS_SH:-}" ]] && return 0
readonly _CP_TOOLS_FS_SH=1

# Store last error trace from filesystem operations.
CP_TOOLS_FS_ERROR=""

_cp_tools_cp_supports_update_none() {
    local help_out
    help_out="$(cp --help 2>&1 || true)"
    [[ "$help_out" == *"--update[=UPDATE]"* ]]
}

# Create a directory (and missing parents).
fs_make_dir() {
    local path="$1"
    CP_TOOLS_FS_ERROR=""

    if [[ -z "$path" ]]; then
        CP_TOOLS_FS_ERROR="Directory path must not be empty."
        return 1
    fi

    if ! CP_TOOLS_FS_ERROR="$(mkdir -p -- "$path" 2>&1)"; then
        return 1
    fi

    return 0
}

# Copy contents of src directory into dest without overwriting existing files.
fs_copy_dir_no_clobber() {
    local src="$1"
    local dest="$2"
    CP_TOOLS_FS_ERROR=""

    if [[ ! -d "$src" ]]; then
        CP_TOOLS_FS_ERROR="Source directory '${src}' does not exist."
        return 1
    fi

    if [[ ! -d "$dest" ]]; then
        CP_TOOLS_FS_ERROR="Destination directory '${dest}' does not exist."
        return 1
    fi

    local -a cp_opts=(-r)
    if _cp_tools_cp_supports_update_none; then
        cp_opts+=(--update=none)
    else
        cp_opts+=(-n)
    fi

    if ! CP_TOOLS_FS_ERROR="$(cp "${cp_opts[@]}" -- "${src}/." "${dest}/" 2>&1)"; then
        return 1
    fi

    return 0
}

# Remove a directory tree if it exists.
fs_remove_dir() {
    local path="$1"
    CP_TOOLS_FS_ERROR=""

    if [[ -z "$path" ]]; then
        CP_TOOLS_FS_ERROR="Directory path must not be empty."
        return 1
    fi

    if ! CP_TOOLS_FS_ERROR="$(rm -rf -- "$path" 2>&1)"; then
        return 1
    fi

    return 0
}
