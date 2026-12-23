#!/usr/bin/env bash
# Installer / uninstaller for cp-tools2.

set -euo pipefail

APP_NAME="cp-tools2"
SCRIPT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -P "${SCRIPT_DIR}/.." && pwd)"

PREFIX="/usr/local"
COMPLETION_DIR=""
COMPLETION_NAME=""
DEV_MODE=0
UNINSTALL=0
DRY_RUN=0

usage() {
    cat <<EOF
Usage: ${0##*/} [options]

Install or uninstall ${APP_NAME} and its Bash tab-completion script.

Options:
    --prefix <dir>          Installation prefix (default: /usr/local).
                            Example: --prefix "\$HOME/.local" (no sudo needed).
    --completion-dir <dir>  Directory for the Bash completion script.
                            Defaults to /etc/bash_completion.d when prefix is
                            /usr/local, or <prefix>/share/bash-completion/completions
                            otherwise.
    --dev, --link           Symlink directly to this repository instead of
                            copying files (useful during development).
    --uninstall             Remove installed ${APP_NAME} files.
    -n, --dry-run           Show actions without making any changes.
    -h, --help              Display this help message.
EOF
}

run_cmd() {
    if [[ $DRY_RUN -eq 1 ]]; then
        printf '[dry-run]'
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    "$@"
}

info() {
    printf '==> %s\n' "$*"
}

die() {
    printf '%s: error: %s\n' "${0##*/}" "$*" >&2
    exit 1
}

check_writable_parent() {
    local target="$1"
    local probe="$target"

    [[ $DRY_RUN -eq 1 ]] && return 0

    while [[ ! -e "$probe" && "$probe" != "/" ]]; do
        probe="$(dirname "$probe")"
    done

    if [[ ! -w "$probe" ]]; then
        die "no write permission for '${target}' (try running with sudo or --prefix \"\$HOME/.local\")"
    fi
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --prefix)
                [[ $# -lt 2 ]] && die "option '$1' requires an argument"
                PREFIX="$2"
                shift 2
                ;;
            --prefix=*)
                PREFIX="${1#*=}"
                shift
                ;;
            --completion-dir)
                [[ $# -lt 2 ]] && die "option '$1' requires an argument"
                COMPLETION_DIR="$2"
                shift 2
                ;;
            --completion-dir=*)
                COMPLETION_DIR="${1#*=}"
                shift
                ;;
            --dev|--link)
                DEV_MODE=1
                shift
                ;;
            --uninstall)
                UNINSTALL=1
                shift
                ;;
            -n|--dry-run)
                DRY_RUN=1
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                die "unknown option '$1' (run with --help for usage)"
                ;;
        esac
    done

    # Strip trailing slash unless PREFIX is "/".
    if [[ "$PREFIX" != "/" ]]; then
        PREFIX="${PREFIX%/}"
    fi

    BIN_DIR="${PREFIX}/bin"
    LIB_DIR="${PREFIX}/lib/${APP_NAME}"

    if [[ -z "$COMPLETION_DIR" ]]; then
        if [[ "$PREFIX" == "/usr/local" ]]; then
            COMPLETION_DIR="/etc/bash_completion.d"
            COMPLETION_NAME="${APP_NAME}-completion.sh"
        else
            COMPLETION_DIR="${PREFIX}/share/bash-completion/completions"
            COMPLETION_NAME="${APP_NAME}"
        fi
    else
        COMPLETION_DIR="${COMPLETION_DIR%/}"
        if [[ "$COMPLETION_DIR" == */bash_completion.d ]]; then
            COMPLETION_NAME="${APP_NAME}-completion.sh"
        else
            COMPLETION_NAME="${APP_NAME}"
        fi
    fi

    COMPLETION_FILE="${COMPLETION_DIR}/${COMPLETION_NAME}"
}

do_install() {
    [[ -f "${REPO_ROOT}/${APP_NAME}" ]] || die "missing '${REPO_ROOT}/${APP_NAME}'"
    [[ -d "${REPO_ROOT}/bash" ]] || die "missing '${REPO_ROOT}/bash'"
    [[ -f "${REPO_ROOT}/scripts/${APP_NAME}-completion.sh" ]] || \
        die "missing '${REPO_ROOT}/scripts/${APP_NAME}-completion.sh'"

    check_writable_parent "$BIN_DIR"
    check_writable_parent "$COMPLETION_DIR"
    if [[ $DEV_MODE -eq 0 ]]; then
        check_writable_parent "$LIB_DIR"
    fi

    run_cmd mkdir -p "$BIN_DIR" "$COMPLETION_DIR"

    if [[ $DEV_MODE -eq 1 ]]; then
        info "Installing ${APP_NAME} (dev symlink mode) into ${PREFIX}"
        run_cmd ln -sfn "${REPO_ROOT}/${APP_NAME}" "${BIN_DIR}/${APP_NAME}"
        run_cmd ln -sfn "${REPO_ROOT}/scripts/${APP_NAME}-completion.sh" "$COMPLETION_FILE"
    else
        info "Installing ${APP_NAME} into ${PREFIX}"
        run_cmd rm -rf "$LIB_DIR"
        run_cmd mkdir -p "$LIB_DIR"
        run_cmd cp "${REPO_ROOT}/${APP_NAME}" "${LIB_DIR}/${APP_NAME}"
        run_cmd chmod 755 "${LIB_DIR}/${APP_NAME}"
        run_cmd cp -r "${REPO_ROOT}/bash" "${LIB_DIR}/bash"

        local dir
        for dir in templates classes metadata; do
            if [[ -d "${REPO_ROOT}/${dir}" ]]; then
                run_cmd cp -r "${REPO_ROOT}/${dir}" "${LIB_DIR}/${dir}"
            fi
        done

        # Symlink bin entry to LIB_DIR so cp-tools2 resolves CP_TOOLS_ROOT automatically
        # for any --prefix without hardcoding paths.
        run_cmd ln -sfn "${LIB_DIR}/${APP_NAME}" "${BIN_DIR}/${APP_NAME}"
        run_cmd cp "${REPO_ROOT}/scripts/${APP_NAME}-completion.sh" "$COMPLETION_FILE"
        run_cmd chmod 644 "$COMPLETION_FILE"
    fi

    info "Done!"
    printf '    binary:     %s/%s\n' "$BIN_DIR" "$APP_NAME"
    if [[ $DEV_MODE -eq 0 ]]; then
        printf '    files:      %s\n' "$LIB_DIR"
    fi
    printf '    completion: %s\n' "$COMPLETION_FILE"

    if [[ $DRY_RUN -eq 0 ]]; then
        printf '\nOpen a new terminal or run:\n    source %q\n' "$COMPLETION_FILE"
        if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
            printf '\nNote: %s is not in your PATH. Add it with:\n    export PATH="%s:$PATH"\n' "$BIN_DIR" "$BIN_DIR"
        fi
    fi
}

do_uninstall() {
    check_writable_parent "${BIN_DIR}/${APP_NAME}"
    check_writable_parent "$COMPLETION_FILE"
    if [[ -e "$LIB_DIR" ]]; then
        check_writable_parent "$LIB_DIR"
    fi

    info "Uninstalling ${APP_NAME} from ${PREFIX}"
    run_cmd rm -f "${BIN_DIR}/${APP_NAME}"
    run_cmd rm -f "$COMPLETION_FILE"
    run_cmd rm -rf "$LIB_DIR"
    info "Done!"
}

main() {
    parse_args "$@"
    if [[ $UNINSTALL -eq 1 ]]; then
        do_uninstall
    else
        do_install
    fi
}

main "$@"
