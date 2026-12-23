#!/usr/bin/env bash
# Tests for scripts/cp-tools2-completion.sh.

_get_completions() {
    local cword="$1"
    shift
    # Run inside a subshell to keep test environment clean.
    (
        # shellcheck source=../../scripts/cp-tools2-completion.sh
        source "${REPO_ROOT}/scripts/cp-tools2-completion.sh"
        COMP_WORDS=("$@")
        COMP_CWORD="$cword"
        COMPREPLY=()
        _cp_tools2
        printf '%s\n' "${COMPREPLY[*]}"
    )
}

test_completion_commands_and_globals() {
    local out
    out="$(_get_completions 1 cp-tools2 "")"
    assert_eq "init check clean genpdf gentex judge" "$out" "all commands" || return 1

    out="$(_get_completions 1 cp-tools2 "ge")"
    assert_eq "genpdf gentex" "$out" "prefix ge" || return 1

    out="$(_get_completions 1 cp-tools2 "-")"
    assert_eq "-h --help -v --version" "$out" "global options"
}

test_completion_subcommand_options() {
    local out
    out="$(_get_completions 2 cp-tools2 init "")"
    assert_eq "-h --help -o --output" "$out" "init opts" || return 1

    out="$(_get_completions 2 cp-tools2 check "")"
    assert_eq "-h --help -a --all -c --checker -s --solutions -t --tests -v --validator" "$out" "check opts" || return 1

    out="$(_get_completions 2 cp-tools2 clean "")"
    assert_eq "-h --help -w --working-dir" "$out" "clean opts" || return 1

    out="$(_get_completions 2 cp-tools2 gentex "")"
    assert_contains "$out" "--no-author" "gentex includes --no-author" || return 1
    assert_contains "$out" "--no-contest" "gentex includes --no-contest"
}

test_completion_option_values() {
    local out
    out="$(_get_completions 3 cp-tools2 genpdf -g "")"
    assert_eq "en_US pt_BR" "$out" "genpdf -g languages" || return 1

    out="$(_get_completions 3 cp-tools2 genpdf -c "")"
    assert_contains "$out" "cp_modern" "genpdf -c classes" || return 1

    out="$(_get_completions 2 cp-tools2 genpdf "--lang=p")"
    assert_eq "--lang=pt_BR" "$out" "unsplit --lang=" || return 1

    out="$(_get_completions 4 cp-tools2 genpdf "--lang" "=" "")"
    assert_eq "en_US pt_BR" "$out" "split --lang =" || return 1

    out="$(_get_completions 4 cp-tools2 genpdf "--class" "=" "cp_m")"
    assert_eq "cp_modern" "$out" "split --class ="
}

test_completion_paths_and_solutions() {
    local tmp out
    tmp="$(make_tmpdir)"
    mkdir -p "${tmp}/sub"
    touch "${tmp}/sol.cpp" "${tmp}/sol.py" "${tmp}/sol.c" "${tmp}/Sol.java" "${tmp}/notes.txt"

    out="$(_get_completions 2 cp-tools2 judge "${tmp}/")"
    assert_contains "$out" "sol.cpp" "judge completes .cpp" || return 1
    assert_contains "$out" "sol.py" "judge completes .py" || return 1
    assert_contains "$out" "sol.c" "judge completes .c" || return 1
    assert_contains "$out" "Sol.java" "judge completes .java" || return 1
    assert_contains "$out" "sub/" "judge completes directories" || return 1
    if [[ "$out" == *"notes.txt"* ]]; then
        _fail "judge should ignore non-solution files" "actual: [$out]"
        return 1
    fi

    out="$(_get_completions 3 cp-tools2 init -o "${tmp}/")"
    assert_eq "${tmp}/sub" "$out" "init -o completes dirs only"
}

run_test "completes commands and global options" test_completion_commands_and_globals
run_test "completes command options" test_completion_subcommand_options
run_test "completes option values (split and unsplit)" test_completion_option_values
run_test "completes solution files and dirs" test_completion_paths_and_solutions
