#!/usr/bin/env bash
# Shared CLI helpers (usage, help, version, stub reporting) for cp-tools2.

[[ -n "${_CP_TOOLS_CLI_SH:-}" ]] && return 0
readonly _CP_TOOLS_CLI_SH=1

cp_tools_usage() {
    printf 'Usage: %s [-h | --help] [-v | --version] <command> [options]\n' "$CP_TOOLS_NAME"
}

cp_tools_help() {
    local cmd

    cp_tools_usage
    cat <<'EOF'

Format, test and pack competitive programming problems.

Options:
    -h, --help          Displays this help message.
    -v, --version       Displays version information.

Commands:
EOF

    for cmd in "${CP_TOOLS_COMMANDS[@]}"; do
        printf '    %-19s %s\n' "$cmd" "${CP_TOOLS_COMMAND_DESC[$cmd]}"
    done

    printf "\nRun '%s <command> --help' for more information on a command.\n" "$CP_TOOLS_NAME"
}

cp_tools_version() {
    cat <<EOF
${CP_TOOLS_NAME} ${CP_TOOLS_VERSION}
License GPLv3+: GNU GPL version 3 or later <http://gnu.org/licenses/gpl.html>.
This is free software: you are free to change and redistribute it.
There is NO WARRANTY, to the extent permitted by law.

Written by Edson Alves.
EOF
}

# Report that a command handler is currently a stub.
cp_tools_stub() {
    local cmd="$1"
    shift || true

    if [[ $# -gt 0 ]]; then
        msg_warning "Command '${cmd}' is not implemented yet (args: $*)."
    else
        msg_warning "Command '${cmd}' is not implemented yet."
    fi

    return "$CP_TOOLS_ERR_NOT_IMPLEMENTED"
}

# Print an option error message for a command and return invalid-option code.
cp_tools_invalid_option() {
    local scope="$1"
    local opt="$2"

    msg_failure "${scope}: invalid option '${opt}'"
    return "$CP_TOOLS_ERR_INVALID_OPTION"
}

# Print a missing option argument error message.
cp_tools_missing_arg() {
    local scope="$1"
    local opt="$2"

    msg_failure "${scope}: option '${opt}' requires an argument"
    return "$CP_TOOLS_ERR_MISSING_ARGUMENT"
}
