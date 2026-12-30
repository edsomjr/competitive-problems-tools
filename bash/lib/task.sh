#!/usr/bin/env bash
# Shared competitive-problem task helpers (tool building & I/O generation).

[[ -n "${_CP_TOOLS_TASK_SH:-}" ]] && return 0
readonly _CP_TOOLS_TASK_SH=1

# Populated by task_generate_io_files with lines of "input_path<TAB>output_path".
TASK_IO_FILES=()

# Build a configured tool (validator, checker, generator, interactor) into CP_TOOLS_BUILD_DIR.
task_build_tool() {
    local tool="$1"
    local config_file="${2:-$CP_TOOLS_CONFIG_FILE}"
    local source output rc

    if ! fs_make_dir "$CP_TOOLS_BUILD_DIR"; then
        msg_failure "Error creating dir '${CP_TOOLS_BUILD_DIR}'"
        [[ -n "$CP_TOOLS_FS_ERROR" ]] && msg_trace "$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_CREATE_DIR"
    fi

    source="$(config_get ".tools.${tool}" "" "$config_file")"
    if [[ -z "$source" ]]; then
        msg_failure "Tool '${tool}' not configured in '${config_file}'!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_TOOL"
    fi

    output="${CP_TOOLS_BUILD_DIR}/${tool}"
    rc=0
    build_source "$output" "$source" || rc=$?
    if [[ $rc -ne 0 ]]; then
        msg_failure "Can't compile ${tool} '${source}'!"
        [[ -n "$CP_TOOLS_BUILD_ERROR" ]] && msg_trace "$CP_TOOLS_BUILD_ERROR"
        return "$rc"
    fi

    return "$CP_TOOLS_OK"
}

# Build the default solution into CP_TOOLS_BUILD_DIR/solution.
task_build_default_solution() {
    local config_file="${1:-$CP_TOOLS_CONFIG_FILE}"
    local default_sol source output rc

    if ! fs_make_dir "$CP_TOOLS_BUILD_DIR"; then
        msg_failure "Error creating dir '${CP_TOOLS_BUILD_DIR}'"
        [[ -n "$CP_TOOLS_FS_ERROR" ]] && msg_trace "$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_CREATE_DIR"
    fi

    default_sol="$(config_get '.solutions.default' "" "$config_file")"
    if [[ -z "$default_sol" ]]; then
        msg_failure "Default solution not configured in '${config_file}'!"
        return "$CP_TOOLS_ERR_CHECK_MISSING_SOLUTION"
    fi

    source="solutions/${default_sol}"
    output="${CP_TOOLS_BUILD_DIR}/solution"
    rc=0
    build_source "$output" "$source" || rc=$?
    if [[ $rc -ne 0 ]]; then
        msg_failure "Can't compile default solution '${source}'!"
        [[ -n "$CP_TOOLS_BUILD_ERROR" ]] && msg_trace "$CP_TOOLS_BUILD_ERROR"
        return "$rc"
    fi

    return "$CP_TOOLS_OK"
}

# Generate test input (and optionally output) files for testset:
#   all | samples | manual | random
# Populates TASK_IO_FILES array with "input_path\toutput_path" entries.
task_generate_io_files() {
    local testset="${1:-all}"
    local gen_output="${2:-1}"
    local config_file="${3:-$CP_TOOLS_CONFIG_FILE}"

    TASK_IO_FILES=()

    local -a sets=()
    case "$testset" in
        samples|manual|random) sets=("$testset") ;;
        all) sets=(samples manual random) ;;
        *)
            msg_failure "Unknown testset '${testset}'"
            return "$CP_TOOLS_ERR_GENERAL"
            ;;
    esac

    local input_dir="${CP_TOOLS_BUILD_DIR}/input"
    local output_dir="${CP_TOOLS_BUILD_DIR}/output"

    if ! fs_make_dir "$input_dir" || ! fs_make_dir "$output_dir"; then
        msg_failure "Can't create I/O directories in '${CP_TOOLS_BUILD_DIR}'"
        [[ -n "$CP_TOOLS_FS_ERROR" ]] && msg_trace "$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_CREATE_DIR"
    fi

    # Clear previously generated I/O files so stale cases are never mixed in.
    rm -f -- "${input_dir}/"* "${output_dir}/"*

    if [[ "$gen_output" -eq 1 ]]; then
        task_build_default_solution "$config_file" || return $?
    fi

    local next=1
    local set_name src dest params rc
    local -a inputs=()
    local -a param_words=()
    local -a gen_inputs=()

    for set_name in "${sets[@]}"; do
        if [[ "$set_name" == "random" ]]; then
            local -a random_specs=()
            mapfile -t random_specs < <(config_query '(.tests.random // [])[]' "$config_file" 2>/dev/null)
            if [[ ${#random_specs[@]} -eq 0 ]]; then
                continue
            fi

            task_build_tool "generator" "$config_file" || return $?

            for params in "${random_specs[@]}"; do
                dest="${input_dir}/${next}"
                next=$((next + 1))

                # Split generator arguments on whitespace (matching polygon/testlib convention).
                read -r -a param_words <<< "$params"
                rc=0
                run_program "${CP_TOOLS_BUILD_DIR}/generator" "" "$dest" 0 "${param_words[@]}" || rc=$?
                if [[ $rc -ne 0 ]]; then
                    msg_failure "Error generating '${dest}' with parameters '${params}'!"
                    [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
                    return "$CP_TOOLS_ERR_CHECK_TEST_FAILED"
                fi
                gen_inputs+=("$dest")
            done
        else
            mapfile -t inputs < <(config_query "(.tests.${set_name} // {}) | keys[]" "$config_file" 2>/dev/null)
            for src in "${inputs[@]}"; do
                [[ -z "$src" ]] && continue
                dest="${input_dir}/${next}"
                next=$((next + 1))

                if ! cp -- "$src" "$dest" 2>/dev/null; then
                    msg_failure "Can't copy input '${src}' to '${dest}'!"
                    return "$CP_TOOLS_ERR_COPY_DIR"
                fi
                gen_inputs+=("$dest")
            done
        fi
    done

    local i=1 inp outp
    for inp in "${gen_inputs[@]}"; do
        outp=""
        if [[ "$gen_output" -eq 1 ]]; then
            outp="${output_dir}/${i}"
            if ! run_program "${CP_TOOLS_BUILD_DIR}/solution" "$inp" "$outp" 0; then
                msg_failure "Can't generate output for input '${inp}'!"
                [[ -n "$CP_TOOLS_RUN_OUTPUT" ]] && msg_trace "$CP_TOOLS_RUN_OUTPUT"
                return "$CP_TOOLS_ERR_CHECK_TEST_FAILED"
            fi
        fi
        TASK_IO_FILES+=("${inp}"$'\t'"${outp}")
        i=$((i + 1))
    done

    return "$CP_TOOLS_OK"
}
