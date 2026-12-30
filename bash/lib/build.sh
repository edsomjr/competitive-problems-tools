#!/usr/bin/env bash
# Shared source compilation and program execution helpers for cp-tools2.

[[ -n "${_CP_TOOLS_BUILD_SH:-}" ]] && return 0
readonly _CP_TOOLS_BUILD_SH=1

CP_TOOLS_BUILD_ERROR=""
CP_TOOLS_RUN_OUTPUT=""

# Build/prepare an executable at `output` from source file `src`.
# Supports: .cpp, .c, .py, .java.
# Skips rebuilding if `output` exists and is newer than `src`.
build_source() {
    local output="$1"
    local src="$2"
    CP_TOOLS_BUILD_ERROR=""

    if [[ ! -f "$src" ]]; then
        CP_TOOLS_BUILD_ERROR="Source file '${src}' not found."
        return "$CP_TOOLS_ERR_BUILD_FAILED"
    fi

    # Skip rebuild if output is up to date (modification time).
    if [[ -x "$output" && ! "$src" -nt "$output" ]]; then
        return "$CP_TOOLS_OK"
    fi

    local ext="${src##*.}"
    local err_out

    case "$ext" in
        cpp)
            if ! command -v g++ >/dev/null 2>&1; then
                CP_TOOLS_BUILD_ERROR="'g++' not found in PATH."
                return "$CP_TOOLS_ERR_MISSING_DEPENDENCY"
            fi
            if ! err_out="$(g++ -o "$output" -O2 -std=c++20 -W -Wall "$src" 2>&1)"; then
                CP_TOOLS_BUILD_ERROR="$err_out"
                return "$CP_TOOLS_ERR_BUILD_FAILED"
            fi
            ;;
        c)
            if ! command -v gcc >/dev/null 2>&1; then
                CP_TOOLS_BUILD_ERROR="'gcc' not found in PATH."
                return "$CP_TOOLS_ERR_MISSING_DEPENDENCY"
            fi
            if ! err_out="$(gcc -o "$output" -O2 -std=c11 -W -Wall -lm "$src" 2>&1)"; then
                CP_TOOLS_BUILD_ERROR="$err_out"
                return "$CP_TOOLS_ERR_BUILD_FAILED"
            fi
            ;;
        py)
            local py_bin
            py_bin="$(command -v python3 2>/dev/null || true)"
            if [[ -z "$py_bin" ]]; then
                CP_TOOLS_BUILD_ERROR="'python3' not found in PATH."
                return "$CP_TOOLS_ERR_MISSING_DEPENDENCY"
            fi
            local abs_src
            abs_src="$(readlink -f "$src" 2>/dev/null || printf '%s' "$src")"
            {
                printf '#!/usr/bin/env bash\n'
                printf 'exec %q %q "$@"\n' "$py_bin" "$abs_src"
            } > "$output"
            chmod 755 "$output"
            ;;
        java)
            if ! command -v javac >/dev/null 2>&1 || ! command -v java >/dev/null 2>&1; then
                CP_TOOLS_BUILD_ERROR="'javac' and 'java' are required in PATH."
                return "$CP_TOOLS_ERR_MISSING_DEPENDENCY"
            fi
            local class_dir class_name out_dir
            class_dir="$(dirname "$output")/java_classes"
            class_name="$(basename "$src" .java)"
            out_dir="${class_dir}/${class_name}"
            rm -rf -- "$out_dir"
            mkdir -p -- "$out_dir"
            if ! err_out="$(javac -d "$out_dir" "$src" 2>&1)"; then
                CP_TOOLS_BUILD_ERROR="$err_out"
                return "$CP_TOOLS_ERR_BUILD_FAILED"
            fi
            local abs_out_dir
            abs_out_dir="$(readlink -f "$out_dir" 2>/dev/null || printf '%s' "$out_dir")"
            {
                printf '#!/usr/bin/env bash\n'
                printf 'exec java -cp %q %q "$@"\n' "$abs_out_dir" "$class_name"
            } > "$output"
            chmod 755 "$output"
            ;;
        *)
            CP_TOOLS_BUILD_ERROR="Unsupported source extension '.${ext}' for '${src}'."
            return "$CP_TOOLS_ERR_BUILD_UNSUPPORTED"
            ;;
    esac

    return "$CP_TOOLS_OK"
}

# Execute a program with optional stdin, stdout, timeout (seconds), and extra args.
# Captures combined stderr (and stdout if no outfile is given) in CP_TOOLS_RUN_OUTPUT.
# Usage: run_program <program> <infile> <outfile> <timeout_s> [args...]
run_program() {
    local program="$1"
    local infile="$2"
    local outfile="$3"
    local timeout_s="$4"
    shift 4

    local -a cmd=("$program" "$@")
    if [[ -n "$timeout_s" && "$timeout_s" != "0" ]]; then
        cmd=(timeout "${timeout_s}s" "${cmd[@]}")
    fi

    local cap_file rc=0
    cap_file="$(mktemp)"

    if [[ -n "$infile" && -n "$outfile" ]]; then
        "${cmd[@]}" <"$infile" >"$outfile" 2>"$cap_file" || rc=$?
    elif [[ -n "$infile" ]]; then
        "${cmd[@]}" <"$infile" >"$cap_file" 2>&1 || rc=$?
    elif [[ -n "$outfile" ]]; then
        "${cmd[@]}" >"$outfile" 2>"$cap_file" || rc=$?
    else
        "${cmd[@]}" >"$cap_file" 2>&1 || rc=$?
    fi

    CP_TOOLS_RUN_OUTPUT="$(<"$cap_file")"
    rm -f -- "$cap_file"
    return "$rc"
}

# Profile results populated by profile_program.
CP_TOOLS_PROFILE_ELAPSED="0.000000"
CP_TOOLS_PROFILE_MEMORY="0.000"

# Execute a program measuring wall-clock time (seconds) and peak RSS memory (MB).
# Uses /usr/bin/time -v when available; falls back to date +%s%N for timing.
# Usage: profile_program <program> <infile> <outfile> <timeout_s> [args...]
profile_program() {
    local program="$1"
    local infile="$2"
    local outfile="$3"
    local timeout_s="$4"
    shift 4

    CP_TOOLS_PROFILE_ELAPSED="0.000000"
    CP_TOOLS_PROFILE_MEMORY="0.000"
    CP_TOOLS_RUN_OUTPUT=""

    local -a cmd=("$program" "$@")
    if [[ -n "$timeout_s" && "$timeout_s" != "0" ]]; then
        cmd=(timeout "${timeout_s}s" "${cmd[@]}")
    fi

    local has_gnu_time=0
    local time_file=""
    local cap_file=""
    if [[ -x /usr/bin/time ]]; then
        has_gnu_time=1
        time_file="$(mktemp)"
        cmd=(/usr/bin/time -v -o "$time_file" "${cmd[@]}")
    fi

    cap_file="$(mktemp)"
    local t_start t_end rc=0
    t_start="$(date +%s%N)"

    if [[ -n "$infile" && -n "$outfile" ]]; then
        "${cmd[@]}" <"$infile" >"$outfile" 2>"$cap_file" || rc=$?
    elif [[ -n "$infile" ]]; then
        "${cmd[@]}" <"$infile" >"$cap_file" 2>&1 || rc=$?
    elif [[ -n "$outfile" ]]; then
        "${cmd[@]}" >"$outfile" 2>"$cap_file" || rc=$?
    else
        "${cmd[@]}" >"$cap_file" 2>&1 || rc=$?
    fi

    t_end="$(date +%s%N)"
    CP_TOOLS_RUN_OUTPUT="$(<"$cap_file")"
    rm -f -- "$cap_file"

    if [[ "$t_start" =~ ^[0-9]+$ && "$t_end" =~ ^[0-9]+$ ]]; then
        CP_TOOLS_PROFILE_ELAPSED="$(LC_ALL=C awk -v s="$t_start" -v e="$t_end" 'BEGIN { printf "%.6f", (e - s) / 1000000000.0 }')"
    fi

    if [[ $has_gnu_time -eq 1 && -f "$time_file" ]]; then
        local max_rss_kb
        max_rss_kb="$(awk -F: '/Maximum resident set size/ { gsub(/[^0-9]/, "", $2); print $2; exit }' "$time_file")"
        rm -f -- "$time_file"
        if [[ "$max_rss_kb" =~ ^[0-9]+$ ]]; then
            CP_TOOLS_PROFILE_MEMORY="$(LC_ALL=C awk -v kb="$max_rss_kb" 'BEGIN { printf "%.3f", kb / 1024.0 }')"
        fi
    fi

    return "$rc"
}
