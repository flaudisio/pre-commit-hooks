#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

REPO_ROOT="$( cd "$BATS_TEST_DIRNAME/.." && pwd )"

setup() {
    export STUB_LOG="$BATS_TEST_TMPDIR/stub.log"
    export PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
}

@test "packer-validate: runs packer from the template's directory" {
    local template_dir="$BATS_TEST_TMPDIR/templates"
    mkdir -p "$template_dir"
    echo '{}' > "$template_dir/main.json"

    run "$REPO_ROOT/hooks/packer-validate.sh" "$template_dir/main.json"

    [ "$status" -eq 0 ]
    [ "$( cat "$STUB_LOG" )" = "packer|$template_dir|validate main.json" ]
}

@test "packer-validate: reports the template and exits 1 on failure" {
    local template_dir="$BATS_TEST_TMPDIR/templates"
    mkdir -p "$template_dir"
    echo '{}' > "$template_dir/main.json"

    STUB_EXIT=1 TERM=xterm run --separate-stderr \
        "$REPO_ROOT/hooks/packer-validate.sh" "$template_dir/main.json"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"==> $template_dir/main.json"* ]]
}

@test "packer-validate: prints escape codes as colors, not literally" {
    local template_dir="$BATS_TEST_TMPDIR/templates"
    mkdir -p "$template_dir"
    echo '{}' > "$template_dir/main.json"

    STUB_EXIT=1 TERM=xterm run --separate-stderr \
        "$REPO_ROOT/hooks/packer-validate.sh" "$template_dir/main.json"

    [[ "$stderr" != *'\e['* ]]
}
