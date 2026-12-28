#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

# Script-level tests: each hook runs directly against a stubbed tool, so no
# hadolint, packer or nomad binary is required.

REPO_ROOT="$( cd "$BATS_TEST_DIRNAME/.." && pwd )"

setup() {
    export STUB_LOG="$BATS_TEST_TMPDIR/stub.log"
    export PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
}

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

@test "hadolint: splits a spaced arg into two argv entries" {
    run "$REPO_ROOT/hooks/hadolint.sh" "--ignore DL3013" "--config x.yaml" Dockerfile

    [ "$status" -eq 0 ]
    [ "$( cat "$STUB_LOG" )" = $'hadolint|'"$PWD"$'|--ignore DL3013 --config x.yaml Dockerfile' ]
}

@test "hadolint: keeps --flag=value as a single entry" {
    run "$REPO_ROOT/hooks/hadolint.sh" --trusted-registry=registry.example.com:5000 Dockerfile

    [ "$status" -eq 0 ]
    [ "$( cat "$STUB_LOG" )" = \
        "hadolint|$PWD|--trusted-registry=registry.example.com:5000 Dockerfile" ]
}

@test "hadolint: fails when any file fails, having checked all of them" {
    STUB_EXIT=1 run "$REPO_ROOT/hooks/hadolint.sh" a.Dockerfile b.Dockerfile

    [ "$status" -eq 1 ]
    [ "$( grep -c '^hadolint|' "$STUB_LOG" )" -eq 2 ]
}

@test "hadolint: succeeds without arguments" {
    run "$REPO_ROOT/hooks/hadolint.sh"

    [ "$status" -eq 0 ]
    [ ! -e "$STUB_LOG" ]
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

@test "nomad-fmt: forwards the arguments unchanged" {
    run "$REPO_ROOT/hooks/nomad-fmt.sh" a.nomad.hcl

    [ "$status" -eq 0 ]
    [ "$( cat "$STUB_LOG" )" = "nomad|$PWD|fmt a.nomad.hcl" ]
}

@test "block-ansible-galaxy: accepts Git-pinned collections and roles" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: 0123456789abcdef0123456789abcdef01234567
roles:
  - name: geerlingguy.docker
    scm: git
    src: git@github.com:geerlingguy/ansible-role-docker.git
    version: fedcba9876543210fedcba9876543210fedcba98
YAML

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}

@test "block-ansible-galaxy: rejects Galaxy-style roles" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
roles:
  - src: geerlingguy.docker
    version: 8.0.1
YAML

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"requirements.yml: roles[0] (geerlingguy.docker): missing required field 'name'"* ]]
    [[ "$stderr" == *"scm must be 'git'"* ]]
    [[ "$stderr" == *"src must be a Git URL"* ]]
    [[ "$stderr" == *"version must be a 40-character lowercase hex commit hash"* ]]
}

@test "block-ansible-galaxy: rejects Galaxy-style collections" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: community.general
YAML

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[0] (community.general): type must be 'git'"* ]]
    [[ "$stderr" == *"source must be a Git URL"* ]]
    [[ "$stderr" == *"version must be a 40-character lowercase hex commit hash"* ]]
}

@test "block-ansible-galaxy: rejects tag versions instead of commit hashes" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: v1.0.0
YAML

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[0] (ansible.posix): version must be a 40-character lowercase hex commit hash (got 'v1.0.0')"* ]]
}

@test "block-ansible-galaxy: rejects wrong collection type and role scm" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: galaxy
    source: https://github.com/ansible-collections/ansible.posix.git
    version: 0123456789abcdef0123456789abcdef01234567
roles:
  - name: geerlingguy.docker
    scm: hg
    src: https://github.com/geerlingguy/ansible-role-docker.git
    version: fedcba9876543210fedcba9876543210fedcba98
YAML

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[0] (ansible.posix): type must be 'git' (got 'galaxy')"* ]]
    [[ "$stderr" == *"roles[0] (geerlingguy.docker): scm must be 'git' (got 'hg')"* ]]
}

@test "block-ansible-galaxy: rejects duplicate collection and role names" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: 0123456789abcdef0123456789abcdef01234567
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: 0123456789abcdef0123456789abcdef01234567
roles:
  - name: geerlingguy.docker
    scm: git
    src: https://github.com/geerlingguy/ansible-role-docker.git
    version: fedcba9876543210fedcba9876543210fedcba98
  - name: geerlingguy.docker
    scm: git
    src: https://github.com/geerlingguy/ansible-role-docker.git
    version: fedcba9876543210fedcba9876543210fedcba98
YAML

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[1] (ansible.posix): duplicate collection name 'ansible.posix'"* ]]
    [[ "$stderr" == *"roles[1] (geerlingguy.docker): duplicate role name 'geerlingguy.docker'"* ]]
}

@test "block-ansible-galaxy: fails when one of multiple files fails" {
    cat > "$BATS_TEST_TMPDIR/good.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: 0123456789abcdef0123456789abcdef01234567
YAML
    cat > "$BATS_TEST_TMPDIR/bad.yml" <<'YAML'
roles:
  - src: geerlingguy.docker
    version: 8.0.1
YAML

    run --separate-stderr "$REPO_ROOT/hooks/block-ansible-galaxy.sh" \
        "$BATS_TEST_TMPDIR/good.yml" "$BATS_TEST_TMPDIR/bad.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"bad.yml: "* ]]
    [[ "$stderr" != *"good.yml: "* ]]
}

@test "block-ansible-galaxy: skips YAML without collections or roles" {
    printf 'foo: bar\n' > "$BATS_TEST_TMPDIR/requirements.yml"

    run --separate-stderr \
        "$REPO_ROOT/hooks/block-ansible-galaxy.sh" "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}
