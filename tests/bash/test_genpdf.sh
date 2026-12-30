#!/usr/bin/env bash
# Tests for the 'genpdf' command.

test_genpdf_help() {
    run_cmd "$CP_TOOLS2" genpdf -h
    assert_rc 0 "genpdf -h rc" || return 1
    assert_contains "$LAST_STDOUT" "Usage: cp-tools2 genpdf" "genpdf -h usage" || return 1
    assert_empty "$LAST_STDERR" "genpdf -h stderr empty" || return 1

    run_cmd "$CP_TOOLS2" genpdf --help
    assert_rc 0 "genpdf --help rc" || return 1
    assert_contains "$LAST_STDOUT" "Generate a PDF file" "genpdf --help desc" || return 1
    assert_empty "$LAST_STDERR" "genpdf --help stderr empty"
}

test_genpdf_invalid_options_and_lang() {
    run_cmd "$CP_TOOLS2" genpdf -z
    assert_rc 2 "genpdf -z rc" || return 1
    assert_contains "$LAST_STDERR" "invalid option '-z'" "genpdf -z msg" || return 1

    run_cmd "$CP_TOOLS2" genpdf -o
    assert_rc 4 "genpdf -o missing arg rc" || return 1

    run_cmd "$CP_TOOLS2" genpdf --lang=
    assert_rc 4 "genpdf --lang= empty rc" || return 1

    run_cmd "$CP_TOOLS2" genpdf -g es_ES
    assert_rc 6 "genpdf invalid lang rc" || return 1
    assert_contains "$LAST_STDERR" "es_ES" "genpdf invalid lang msg" || return 1

    run_cmd "$CP_TOOLS2" genpdf extra_arg
    assert_rc 2 "genpdf extra_arg rc"
}

test_genpdf_list_classes() {
    run_cmd "$CP_TOOLS2" genpdf -l
    assert_rc 0 "genpdf -l rc" || return 1
    assert_empty "$LAST_STDERR" "genpdf -l stderr empty" || return 1
    assert_contains "$LAST_STDOUT" "cp_classic" "lists cp_classic" || return 1
    assert_contains "$LAST_STDOUT" "cp_modern" "lists cp_modern" || return 1
    assert_contains "$LAST_STDOUT" "cp_oj" "lists cp_oj"
}

test_genpdf_missing_config_and_invalid_outfile() {
    local tmp rc=0
    tmp="$(make_tmpdir)"

    pushd "$tmp" >/dev/null || return 1
    run_cmd "$CP_TOOLS2" genpdf
    assert_rc 20 "genpdf missing config rc" || rc=1
    assert_contains "$LAST_STDERR" "not found" "genpdf missing config msg" || rc=1

    run_cmd "$CP_TOOLS2" init
    assert_rc 0 "genpdf init rc" || rc=1

    run_cmd "$CP_TOOLS2" genpdf -o "${tmp}/no_such_dir/out.pdf"
    assert_rc 43 "genpdf invalid outfile rc" || rc=1
    assert_contains "$LAST_STDERR" "can't write output file" "genpdf invalid outfile msg" || rc=1
    popd >/dev/null || true

    return "$rc"
}

test_genpdf_generates_problem_and_tutorial_pdfs() {
    if ! command -v pdflatex >/dev/null 2>&1; then
        printf '  [SKIP] pdflatex not installed\n'
        return 0
    fi

    local tmp rc=0
    tmp="$(make_tmpdir)"
    run_cmd "$CP_TOOLS2" init -o "$tmp"
    assert_rc 0 "init rc" || return 1

    pushd "$tmp" >/dev/null || return 1

    # Default problem PDF
    run_cmd "$CP_TOOLS2" genpdf
    assert_rc 0 "genpdf default rc" || rc=1
    assert_empty "$LAST_STDERR" "genpdf default stderr empty" || rc=1
    assert_contains "$LAST_STDOUT" "File 'problem.pdf' generated." "genpdf default msg" || rc=1
    assert_file_exists "${tmp}/problem.pdf" "problem.pdf exists" || rc=1
    if [[ -f "${tmp}/problem.pdf" && ! -s "${tmp}/problem.pdf" ]]; then
        _fail "problem.pdf should not be empty"
        rc=1
    fi

    # Tutorial PDF with custom -o passed BEFORE -t (regression test vs C++ original)
    run_cmd "$CP_TOOLS2" genpdf -o "${tmp}/custom_tut.pdf" -t -g en_US -b B --no-author --no-contest
    assert_rc 0 "genpdf custom tutorial rc" || rc=1
    assert_empty "$LAST_STDERR" "genpdf custom tutorial stderr empty" || rc=1
    assert_contains "$LAST_STDOUT" "custom_tut.pdf" "custom_tut.pdf msg" || rc=1
    assert_file_exists "${tmp}/custom_tut.pdf" "custom_tut.pdf exists" || rc=1
    if [[ -f "${tmp}/custom_tut.pdf" && ! -s "${tmp}/custom_tut.pdf" ]]; then
        _fail "custom_tut.pdf should not be empty"
        rc=1
    fi

    popd >/dev/null || true
    return "$rc"
}

run_test "genpdf -h and --help" test_genpdf_help
run_test "genpdf invalid options and language" test_genpdf_invalid_options_and_lang
run_test "genpdf -l / --list document classes" test_genpdf_list_classes
run_test "genpdf fails cleanly on missing config and invalid outfile" test_genpdf_missing_config_and_invalid_outfile
run_test "genpdf builds problem and tutorial PDFs with pdflatex" test_genpdf_generates_problem_and_tutorial_pdfs
