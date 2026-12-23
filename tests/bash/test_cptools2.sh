#!/usr/bin/env bash
# Tests for cp-tools2 global CLI options, dispatch, and symlink resolution.

test_cptools2_no_args() {
    run_cmd "$CP_TOOLS2"
    assert_rc 0 "no args rc" || return 1
    assert_contains "$LAST_STDOUT" "Usage: cp-tools2" "usage shown" || return 1
    assert_empty "$LAST_STDERR" "stderr empty"
}

test_cptools2_help_flags() {
    run_cmd "$CP_TOOLS2" -h
    assert_rc 0 "-h rc" || return 1
    assert_contains "$LAST_STDOUT" "Commands:" "-h lists commands" || return 1
    assert_empty "$LAST_STDERR" "-h stderr empty" || return 1

    run_cmd "$CP_TOOLS2" --help
    assert_rc 0 "--help rc" || return 1
    assert_contains "$LAST_STDOUT" "init" "--help lists init" || return 1
    assert_empty "$LAST_STDERR" "--help stderr empty"
}

test_cptools2_version_flags() {
    run_cmd "$CP_TOOLS2" -v
    assert_rc 0 "-v rc" || return 1
    assert_contains "$LAST_STDOUT" "cp-tools2 " "-v prints name" || return 1
    assert_empty "$LAST_STDERR" "-v stderr empty" || return 1

    run_cmd "$CP_TOOLS2" --version
    assert_rc 0 "--version rc" || return 1
    assert_contains "$LAST_STDOUT" "Written by Edson Alves." "--version prints author" || return 1
    assert_empty "$LAST_STDERR" "--version stderr empty"
}

test_cptools2_grouped_flags_first_wins() {
    run_cmd "$CP_TOOLS2" -hv
    assert_rc 0 "-hv rc" || return 1
    assert_contains "$LAST_STDOUT" "Commands:" "-hv prints help" || return 1

    run_cmd "$CP_TOOLS2" -vh
    assert_rc 0 "-vh rc" || return 1
    assert_contains "$LAST_STDOUT" "Written by Edson Alves." "-vh prints version"
}

test_cptools2_invalid_option_and_command() {
    run_cmd "$CP_TOOLS2" -z
    assert_rc 2 "invalid option rc" || return 1
    assert_empty "$LAST_STDOUT" "stdout empty on invalid option" || return 1
    assert_contains "$LAST_STDERR" "invalid option" "invalid option message" || return 1

    run_cmd "$CP_TOOLS2" bogus
    assert_rc 3 "invalid command rc" || return 1
    assert_empty "$LAST_STDOUT" "stdout empty on invalid command" || return 1
    assert_contains "$LAST_STDERR" "invalid command" "invalid command message"
}

test_cptools2_command_help_pages() {
    local cmd
    for cmd in init check clean genpdf gentex judge; do
        run_cmd "$CP_TOOLS2" "$cmd" --help
        assert_rc 0 "$cmd --help rc" || return 1
        assert_contains "$LAST_STDOUT" "Usage: cp-tools2 $cmd" "$cmd usage" || return 1
        assert_empty "$LAST_STDERR" "$cmd stderr empty" || return 1
    done
}

test_cptools2_stub_commands() {
    run_cmd "$CP_TOOLS2" check -ct
    assert_rc 5 "check stub rc" || return 1
    assert_contains "$LAST_STDERR" "checker tests" "check grouped opts" || return 1

    run_cmd "$CP_TOOLS2" clean -w foo
    assert_rc 5 "clean stub rc" || return 1
    assert_contains "$LAST_STDERR" "--working-dir=foo" "clean working-dir" || return 1

    run_cmd "$CP_TOOLS2" gentex -g en_US --no-author
    assert_rc 5 "gentex stub rc" || return 1
    assert_contains "$LAST_STDERR" "--lang=en_US" "gentex lang" || return 1

    run_cmd "$CP_TOOLS2" gentex -g fr_FR
    assert_rc 6 "gentex invalid lang rc" || return 1

    run_cmd "$CP_TOOLS2" genpdf -t
    assert_rc 5 "genpdf tutorial stub rc" || return 1
    assert_contains "$LAST_STDERR" "--output=tutorial.pdf" "genpdf tutorial out" || return 1

    run_cmd "$CP_TOOLS2" judge
    assert_rc 4 "judge missing arg rc" || return 1

    run_cmd "$CP_TOOLS2" judge solutions/ac.cpp
    assert_rc 5 "judge stub rc" || return 1
    assert_contains "$LAST_STDERR" "solutions/ac.cpp" "judge arg"
}

test_cptools2_symlink_resolution() {
    local tmp
    tmp="$(make_tmpdir)"
    ln -sf "$CP_TOOLS2" "${tmp}/cp-tools2"

    run_cmd "${tmp}/cp-tools2" -v
    assert_rc 0 "symlink rc" || return 1
    assert_contains "$LAST_STDOUT" "cp-tools2 " "symlink version output"
}

run_test "no args prints usage" test_cptools2_no_args
run_test "-h and --help" test_cptools2_help_flags
run_test "-v and --version" test_cptools2_version_flags
run_test "grouped -hv / -vh first wins" test_cptools2_grouped_flags_first_wins
run_test "invalid option and command" test_cptools2_invalid_option_and_command
run_test "all commands expose --help" test_cptools2_command_help_pages
run_test "stub commands parse options" test_cptools2_stub_commands
run_test "symlink invocation resolves root" test_cptools2_symlink_resolution
