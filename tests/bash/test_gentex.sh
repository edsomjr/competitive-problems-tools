#!/usr/bin/env bash
# Tests for the 'gentex' command.

_GENTEX_CACHE=""

_init_gentex_problem() {
    local _out_var="$1"
    local _dir
    _dir="$(make_tmpdir)"

    if [[ -z "$_GENTEX_CACHE" || ! -d "$_GENTEX_CACHE" ]]; then
        _GENTEX_CACHE="$(make_tmpdir)"
        run_cmd "$CP_TOOLS2" init -o "$_GENTEX_CACHE"
        assert_rc 0 "init gentex cache rc" || return 1
    fi

    cp -a -- "${_GENTEX_CACHE}/." "${_dir}/"
    printf -v "$_out_var" '%s' "$_dir"
}

_save_gentex_cache() {
    local src_dir="$1"
    if [[ -n "$_GENTEX_CACHE" && -d "${src_dir}/.cp-build" ]]; then
        rm -rf -- "${_GENTEX_CACHE}/.cp-build"
        cp -a -- "${src_dir}/.cp-build" "${_GENTEX_CACHE}/.cp-build"
    fi
}

test_gentex_help() {
    run_cmd "$CP_TOOLS2" gentex -h
    assert_rc 0 "gentex -h rc" || return 1
    assert_contains "$LAST_STDOUT" "Usage: cp-tools2 gentex" "gentex -h usage" || return 1
    assert_empty "$LAST_STDERR" "gentex -h stderr empty" || return 1

    run_cmd "$CP_TOOLS2" gentex --help
    assert_rc 0 "gentex --help rc" || return 1
    assert_contains "$LAST_STDOUT" "Generate a LaTeX file" "gentex --help desc" || return 1
    assert_empty "$LAST_STDERR" "gentex --help stderr empty"
}

test_gentex_invalid_options_and_lang() {
    run_cmd "$CP_TOOLS2" gentex -z
    assert_rc 2 "gentex -z rc" || return 1
    assert_contains "$LAST_STDERR" "invalid option '-z'" "gentex -z msg" || return 1

    run_cmd "$CP_TOOLS2" gentex -o
    assert_rc 4 "gentex -o missing arg rc" || return 1

    run_cmd "$CP_TOOLS2" gentex --lang=
    assert_rc 4 "gentex --lang= empty rc" || return 1

    run_cmd "$CP_TOOLS2" gentex -g fr_FR
    assert_rc 6 "gentex invalid lang rc" || return 1
    assert_contains "$LAST_STDERR" "fr_FR" "gentex invalid lang msg" || return 1

    run_cmd "$CP_TOOLS2" gentex extra_arg
    assert_rc 2 "gentex extra_arg rc"
}

test_gentex_list_classes() {
    run_cmd "$CP_TOOLS2" gentex -l
    assert_rc 0 "gentex -l rc" || return 1
    assert_empty "$LAST_STDERR" "gentex -l stderr empty" || return 1
    assert_contains "$LAST_STDOUT" "cp_classic" "lists cp_classic" || return 1
    assert_contains "$LAST_STDOUT" "cp_modern" "lists cp_modern" || return 1
    assert_contains "$LAST_STDOUT" "cp_oj" "lists cp_oj" || return 1
    assert_contains "$LAST_STDOUT" "Modern format for competitive problems." "shows description" || return 1

    local tmp
    tmp="$(make_tmpdir)"
    CP_TOOLS_CLASSES_DIR="${tmp}/missing" run_cmd "$CP_TOOLS2" gentex --list
    assert_rc 40 "missing classes dir rc" || return 1
    assert_contains "$LAST_STDERR" "does not exist" "missing classes dir msg"
}

test_gentex_missing_config() {
    local tmp rc=0
    tmp="$(make_tmpdir)"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" gentex
    popd >/dev/null || true

    assert_rc 20 "gentex missing config rc" || rc=1
    assert_contains "$LAST_STDERR" "not found" "gentex missing config msg" || rc=1
    return "$rc"
}

test_gentex_problem_stdout_and_options() {
    local tmp rc=0
    _init_gentex_problem tmp || return 1

    pushd "$tmp" >/dev/null || return 1

    # Default: pt_BR, cp_modern, label A, author (from author.name) and contest included
    run_cmd "$CP_TOOLS2" gentex
    assert_rc 0 "gentex default rc" || rc=1
    assert_empty "$LAST_STDERR" "gentex default stderr empty" || rc=1
    assert_contains "$LAST_STDOUT" '\documentclass[portuguese]{cp_modern}' "default docclass" || rc=1
    assert_contains "$LAST_STDOUT" '\header{Evento onde o problema foi aplicado pela primeira vez}{Nome do Autor}' "default header" || rc=1
    assert_contains "$LAST_STDOUT" '\begin{problem}{A}{' "default label A" || rc=1
    assert_contains "$LAST_STDOUT" '{1.0}{256}' "default time and memory" || rc=1
    assert_contains "$LAST_STDOUT" '\input{tex/pt_BR/statement}' "default statement include" || rc=1
    assert_contains "$LAST_STDOUT" '\iosample{6cm}{8cm}{.cp-build/input/1}{.cp-build/output/1}' "sample 1" || rc=1
    assert_contains "$LAST_STDOUT" '\iosample{6cm}{8cm}{.cp-build/input/3}{.cp-build/output/3}' "sample 3" || rc=1
    assert_contains "$LAST_STDOUT" '\end{document}' "ends document" || rc=1

    # Custom options: en_US, cp_classic, label B, --no-author, --no-contest
    run_cmd "$CP_TOOLS2" gentex -g en_US -c cp_classic -b B --no-author --no-contest
    assert_rc 0 "gentex custom rc" || rc=1
    assert_contains "$LAST_STDOUT" '\documentclass[english]{cp_classic}' "custom docclass" || rc=1
    assert_contains "$LAST_STDOUT" '\header{}{}' "omits contest and author" || rc=1
    assert_contains "$LAST_STDOUT" '\begin{problem}{B}{Title}{1.0}{256}' "custom label and title" || rc=1
    assert_contains "$LAST_STDOUT" '\input{tex/en_US/statement}' "en_US statement include" || rc=1

    popd >/dev/null || true
    _save_gentex_cache "$tmp"
    return "$rc"
}

test_gentex_tutorial_and_output_file() {
    local tmp rc=0
    _init_gentex_problem tmp || return 1

    # Test boolean false in config.json (must not be overridden by jq '//' default)
    jq '.PDF.include_author = false' "${tmp}/config.json" > "${tmp}/config.tmp"
    mv "${tmp}/config.tmp" "${tmp}/config.json"

    pushd "$tmp" >/dev/null || return 1

    run_cmd "$CP_TOOLS2" gentex -t -b C -o "${tmp}/tutorial.tex"
    assert_rc 0 "gentex tutorial -o rc" || rc=1
    assert_empty "$LAST_STDERR" "gentex tutorial -o stderr empty" || rc=1
    assert_empty "$LAST_STDOUT" "gentex tutorial -o stdout empty" || rc=1
    assert_file_exists "${tmp}/tutorial.tex" "tutorial.tex created" || rc=1

    local content
    content="$(<"${tmp}/tutorial.tex")"
    assert_contains "$content" '\documentclass[portuguese]{cp_modern}' "tutorial docclass" || rc=1
    assert_contains "$content" '\header{Evento onde o problema foi aplicado pela primeira vez}{}' "include_author=false respected" || rc=1
    assert_contains "$content" '\textbf{\Large{C.' "tutorial label C" || rc=1
    assert_contains "$content" '\input{tex/pt_BR/tutorial}' "tutorial input" || rc=1

    # Invalid output file path (nonexistent parent directory)
    run_cmd "$CP_TOOLS2" gentex -t -o "${tmp}/no_such_dir/out.tex"
    assert_rc 41 "gentex invalid outfile rc" || rc=1
    assert_contains "$LAST_STDERR" "can't write output file" "gentex invalid outfile msg" || rc=1

    popd >/dev/null || true
    return "$rc"
}

run_test "gentex -h and --help" test_gentex_help
run_test "gentex invalid options and language" test_gentex_invalid_options_and_lang
run_test "gentex -l / --list document classes" test_gentex_list_classes
run_test "gentex fails cleanly when config.json missing" test_gentex_missing_config
run_test "gentex generates problem LaTeX with options" test_gentex_problem_stdout_and_options
run_test "gentex generates tutorial LaTeX to file and respects bool false" test_gentex_tutorial_and_output_file
