#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

REPO_ROOT="$( cd "$BATS_TEST_DIRNAME/.." && pwd )"

run_check_ansible_galaxy_requirements() {
    run --separate-stderr uv run --quiet --no-project --with 'PyYAML>=6,<7' \
        "$REPO_ROOT/hooks/block_ansible_galaxy.py" "$@"
}

@test "check-ansible-galaxy-requirements: accepts Git-pinned collections and roles" {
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

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}

@test "check-ansible-galaxy-requirements: rejects Galaxy-style roles" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
roles:
  - src: geerlingguy.docker
    version: 8.0.1
YAML

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"requirements.yml: roles[0] (geerlingguy.docker): missing required field 'name'"* ]]
    [[ "$stderr" == *"scm must be 'git'"* ]]
    [[ "$stderr" == *"src must be a Git URL"* ]]
    [[ "$stderr" == *"version must be a 40-character lowercase hex commit hash"* ]]
}

@test "check-ansible-galaxy-requirements: rejects Galaxy-style collections" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: community.general
YAML

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[0] (community.general): type must be 'git'"* ]]
    [[ "$stderr" == *"source must be a Git URL"* ]]
    [[ "$stderr" == *"version must be a 40-character lowercase hex commit hash"* ]]
}

@test "check-ansible-galaxy-requirements: rejects tag versions instead of commit hashes" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: v1.0.0
YAML

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[0] (ansible.posix): version must be a 40-character lowercase hex commit hash (got 'v1.0.0')"* ]]
}

@test "check-ansible-galaxy-requirements: rejects wrong collection type and role scm" {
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

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[0] (ansible.posix): type must be 'git' (got 'galaxy')"* ]]
    [[ "$stderr" == *"roles[0] (geerlingguy.docker): scm must be 'git' (got 'hg')"* ]]
}

@test "check-ansible-galaxy-requirements: rejects duplicate collection and role names" {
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

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"collections[1] (ansible.posix): duplicate collection name 'ansible.posix'"* ]]
    [[ "$stderr" == *"roles[1] (geerlingguy.docker): duplicate role name 'geerlingguy.docker'"* ]]
}

@test "check-ansible-galaxy-requirements: fails when one of multiple files fails" {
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

    run_check_ansible_galaxy_requirements \
        "$BATS_TEST_TMPDIR/good.yml" "$BATS_TEST_TMPDIR/bad.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"bad.yml: "* ]]
    [[ "$stderr" != *"good.yml: "* ]]
}

@test "check-ansible-galaxy-requirements: skips YAML without collections or roles" {
    printf 'foo: bar\n' > "$BATS_TEST_TMPDIR/requirements.yml"

    run_check_ansible_galaxy_requirements "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}

@test "check-ansible-galaxy-requirements: allows disabling both checks" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
roles:
  - name: geerlingguy.docker
    src: geerlingguy.docker
    version: 8.0.1
YAML

    run_check_ansible_galaxy_requirements \
        --no-require-git-sources --no-require-version-hashes \
        "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}

@test "check-ansible-galaxy-requirements: allows non-Git sources with --no-require-git-sources" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: community.general
    type: galaxy
    version: 0123456789abcdef0123456789abcdef01234567
YAML

    run_check_ansible_galaxy_requirements \
        --no-require-git-sources "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}

@test "check-ansible-galaxy-requirements: allows tags with --no-require-version-hashes" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: ansible.posix
    type: git
    source: https://github.com/ansible-collections/ansible.posix.git
    version: v1.0.0
YAML

    run_check_ansible_galaxy_requirements \
        --no-require-version-hashes "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 0 ]
    [ -z "$stderr" ]
}

@test "check-ansible-galaxy-requirements: --no-require-git-sources still checks version hashes" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: community.general
    type: galaxy
    version: v1.0.0
YAML

    run_check_ansible_galaxy_requirements \
        --no-require-git-sources "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"version must be a 40-character lowercase hex commit hash"* ]]
    [[ "$stderr" != *"type must be 'git'"* ]]
    [[ "$stderr" != *"source must be a Git URL"* ]]
}

@test "check-ansible-galaxy-requirements: --no-require-version-hashes still checks Git sources" {
    cat > "$BATS_TEST_TMPDIR/requirements.yml" <<'YAML'
collections:
  - name: community.general
    type: galaxy
    version: v1.0.0
YAML

    run_check_ansible_galaxy_requirements \
        --no-require-version-hashes "$BATS_TEST_TMPDIR/requirements.yml"

    [ "$status" -eq 1 ]
    [[ "$stderr" == *"type must be 'git'"* ]]
    [[ "$stderr" == *"source must be a Git URL"* ]]
    [[ "$stderr" != *"version must be"* ]]
}
