#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

REPO_ROOT="$( cd "$BATS_TEST_DIRNAME/.." && pwd )"

setup() {
    export STUB_LOG="$BATS_TEST_TMPDIR/stub.log"
    export PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
}

@test "nomad-fmt: forwards the arguments unchanged" {
    run "$REPO_ROOT/hooks/nomad-fmt.sh" a.nomad.hcl

    [ "$status" -eq 0 ]
    [ "$( cat "$STUB_LOG" )" = "nomad|$PWD|fmt a.nomad.hcl" ]
}
