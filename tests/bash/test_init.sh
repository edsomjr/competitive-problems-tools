#!/usr/bin/env bash
# Tests for the 'init' command.

test_init_help() {
    run_cmd "$CP_TOOLS2" init -h
    assert_rc 0 "init -h rc" || return 1
    assert_contains "$LAST_STDOUT" "Usage: cp-tools2 init" "init -h usage" || return 1
    assert_empty "$LAST_STDERR" "init -h stderr empty" || return 1

    run_cmd "$CP_TOOLS2" init --help
    assert_rc 0 "init --help rc" || return 1
    assert_contains "$LAST_STDOUT" "Initialize an empty directory" "init --help desc" || return 1
    assert_empty "$LAST_STDERR" "init --help stderr empty"
}

test_init_invalid_options() {
    run_cmd "$CP_TOOLS2" init -i
    assert_rc 2 "init -i rc" || return 1
    assert_empty "$LAST_STDOUT" "init -i stdout empty" || return 1
    assert_contains "$LAST_STDERR" "invalid option '-i'" "init -i msg" || return 1

    run_cmd "$CP_TOOLS2" init --unknown
    assert_rc 2 "init --unknown rc" || return 1
    assert_contains "$LAST_STDERR" "invalid option '--unknown'" "init --unknown msg" || return 1

    run_cmd "$CP_TOOLS2" init extra_arg
    assert_rc 2 "init extra_arg rc" || return 1
    assert_contains "$LAST_STDERR" "unexpected argument 'extra_arg'" "init extra_arg msg"
}

test_init_missing_output_arg() {
    run_cmd "$CP_TOOLS2" init -o
    assert_rc 4 "init -o missing rc" || return 1
    assert_contains "$LAST_STDERR" "requires an argument" "init -o missing msg" || return 1

    run_cmd "$CP_TOOLS2" init --output
    assert_rc 4 "init --output missing rc" || return 1

    run_cmd "$CP_TOOLS2" init --output=
    assert_rc 4 "init --output= empty rc"
}

test_init_default_current_dir() {
    local tmp rc=0
    tmp="$(make_tmpdir)"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" init
    popd >/dev/null || true

    assert_rc 0 "init default rc" || rc=1
    assert_empty "$LAST_STDERR" "init default stderr empty" || rc=1
    assert_contains "$LAST_STDOUT" "Ok!" "init default success msg" || rc=1
    assert_dirs_equal "${REPO_ROOT}/templates" "$tmp" "init default matches templates" || rc=1
    return "$rc"
}

test_init_output_flag_variants() {
    local tmp dest1 dest2 dest3
    tmp="$(make_tmpdir)"
    dest1="${tmp}/a"
    dest2="${tmp}/nested/dir with spaces"
    dest3="${tmp}/eq_dir"

    run_cmd "$CP_TOOLS2" init -o "$dest1"
    assert_rc 0 "init -o rc" || return 1
    assert_empty "$LAST_STDERR" "init -o stderr empty" || return 1
    assert_dirs_equal "${REPO_ROOT}/templates" "$dest1" "init -o matches templates" || return 1

    run_cmd "$CP_TOOLS2" init --output "$dest2"
    assert_rc 0 "init --output spaces rc" || return 1
    assert_empty "$LAST_STDERR" "init --output spaces stderr empty" || return 1
    assert_dirs_equal "${REPO_ROOT}/templates" "$dest2" "init --output spaces matches templates" || return 1

    run_cmd "$CP_TOOLS2" init "--output=${dest3}"
    assert_rc 0 "init --output= rc" || return 1
    assert_empty "$LAST_STDERR" "init --output= stderr empty" || return 1
    assert_dirs_equal "${REPO_ROOT}/templates" "$dest3" "init --output= matches templates"
}

test_init_does_not_override_existing_files() {
    local tmp dest
    tmp="$(make_tmpdir)"
    dest="${tmp}/prob"
    mkdir -p "${dest}/tex/pt_BR"
    printf 'CUSTOM CONFIG\n' > "${dest}/config.json"
    printf 'CUSTOM STATEMENT\n' > "${dest}/tex/pt_BR/statement.tex"

    run_cmd "$CP_TOOLS2" init -o "$dest"
    assert_rc 0 "init no-clobber rc" || return 1
    assert_empty "$LAST_STDERR" "init no-clobber stderr empty (no cp -n warning)" || return 1

    assert_eq "CUSTOM CONFIG" "$(<"${dest}/config.json")" "config.json preserved" || return 1
    assert_eq "CUSTOM STATEMENT" "$(<"${dest}/tex/pt_BR/statement.tex")" "statement.tex preserved" || return 1
    assert_file_exists "${dest}/tools/validator.cpp" "missing template files copied" || return 1
    assert_file_exists "${dest}/solutions/solution.cpp" "missing solutions copied"
}

test_init_missing_templates_dir() {
    local tmp dest
    tmp="$(make_tmpdir)"
    dest="${tmp}/should_not_exist"

    CP_TOOLS_TEMPLATES_DIR="${tmp}/no_templates" run_cmd "$CP_TOOLS2" init -o "$dest"
    assert_rc 12 "missing templates rc" || return 1
    assert_contains "$LAST_STDERR" "Templates directory" "missing templates error" || return 1
    assert_not_exists "$dest" "dest not created when templates missing"
}

test_init_dest_is_regular_file() {
    local tmp target
    tmp="$(make_tmpdir)"
    target="${tmp}/not_a_dir"
    printf 'hello\n' > "$target"

    run_cmd "$CP_TOOLS2" init -o "$target"
    assert_rc 10 "dest is file rc" || return 1
    assert_contains "$LAST_STDERR" "Can't create directory" "create dir failure msg"
}

run_test "init -h and --help" test_init_help
run_test "init invalid options and extra args" test_init_invalid_options
run_test "init missing output argument" test_init_missing_output_arg
run_test "init default initializes current directory" test_init_default_current_dir
run_test "init -o, --output (with spaces), and --output=" test_init_output_flag_variants
run_test "init does not override existing files" test_init_does_not_override_existing_files
run_test "init fails cleanly when templates dir is missing" test_init_missing_templates_dir
run_test "init fails when destination is a regular file" test_init_dest_is_regular_file
