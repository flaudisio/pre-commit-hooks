#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

REPO_ROOT="$( cd "$BATS_TEST_DIRNAME/.." && pwd )"

@test "check-zero-width-spaces: flags U+200B as file:line and exits 1" {
    printf 'a\u200bb\n' > "$BATS_TEST_TMPDIR/bad.txt"

    run --separate-stderr "$REPO_ROOT/hooks/check-zero-width-spaces.sh" "$BATS_TEST_TMPDIR/bad.txt"

    [ "$status" -eq 1 ]
    [ "${stderr_lines[0]}" = \
        "$BATS_TEST_TMPDIR/bad.txt:1 Found one or more zero-width-spaces (U+200B)" ]
}

@test "check-zero-width-spaces: reports every offending line" {
    printf 'a\u200bb\nclean\nc\u200bd\n' > "$BATS_TEST_TMPDIR/bad.txt"

    run --separate-stderr "$REPO_ROOT/hooks/check-zero-width-spaces.sh" "$BATS_TEST_TMPDIR/bad.txt"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"bad.txt:1 Found"* ]]
    [[ "$stderr" == *"bad.txt:3 Found"* ]]
    [[ "$stderr" != *"clean"* ]]
}

@test "check-zero-width-spaces: accepts clean files" {
    printf 'clean\n' > "$BATS_TEST_TMPDIR/ok.txt"

    run "$REPO_ROOT/hooks/check-zero-width-spaces.sh" "$BATS_TEST_TMPDIR/ok.txt"

    [ "$status" -eq 0 ]
    [ -z "$output" ]
}
