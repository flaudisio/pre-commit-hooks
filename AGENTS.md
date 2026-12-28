# AGENTS.md

Published hook collection for `pre-commit` and its Rust drop-in `prek`
(`flaudisio/pre-commit-hooks`). Both runners consume the same `.pre-commit-hooks.yaml`; hook
entrypoints live in `hooks/` and consumers pin the manifest by git tag (`rev: vX.Y.Z`).

## Layout

- `hooks/*.sh` — shell hook entrypoints (`language: script`). pre-commit appends the selected
  filenames as trailing argv, after any `args:` the consumer configured.
- `hooks/block_ansible_galaxy.py` — Python hook entrypoint installed as the `block-ansible-galaxy`
  console script via `pyproject.toml`; its PyYAML dependency is declared in
  `.pre-commit-hooks.yaml`.
- `.pre-commit-hooks.yaml` — the published contract (id, entry, `types`/`files` filters,
  `additional_dependencies`). Editing it changes behavior for downstream repos.
- `pyproject.toml` — minimal packaging and console-script registration required by
  `language: python`; its version is read dynamically from `VERSION`.
- `.pre-commit-config.yaml` — lints *this* repo, not consumers: shellcheck, `yamllint --strict`,
  and pre-commit-hooks.
- `VERSION`, `.bumpversion.toml` (`current_version`), README `rev:` example — one version in three
  places, kept in sync only by the bump tool.

## Checks

- `mise run test` — bats suites in `tests/`. `hooks.bats` runs each shell script against the stub
  binaries in `tests/stubs/` (records argv + cwd, exits via `STUB_EXIT`), so no hadolint, packer or
  nomad install is needed, and runs the Python hook with `uv` plus PyYAML. `manifest.bats` installs
  hooks from `.pre-commit-hooks.yaml` via both `pre-commit try-repo` and `prek try-repo` to check
  the `types`/`files` filters and dependencies.
- `mise run lint` — lints this repo with prek; CI runs it before the tests.
- The runners and `uv` are pinned in `mise.toml` (`pipx:pre-commit`, `prek`, `uv`), so
  `mise install` is all a fresh checkout needs before `mise run test`.
- `yamllint` runs with `--strict`, so its warnings fail the build.
- Add a case for any new script behavior or manifest filter. Fixtures must be committed in the
  test's scratch repo: `--all-files` reads `git ls-files`, so untracked files are silently skipped.
- Assertions on hook messages use `run --separate-stderr` and `$stderr`; bats captures stdout only
  for plain `run`.
- `nomad-fmt.sh` is deliberately POSIX `sh`; the other shell scripts are `bash` with
  `set -u -o pipefail` (via separate `set` lines). `block_ansible_galaxy.py` is Python and imports
  PyYAML.

## Hook script conventions

- Exit non-zero on any failure but keep scanning the remaining files; `hadolint.sh`,
  `check-zero-width-spaces.sh`, `packer-validate.sh` and `block_ansible_galaxy.py` accumulate
  failures instead of exiting early.
- `hadolint.sh` parses leading `-*` arguments because the runner passes consumer `args:` before the
  file list; `add_hadolint_arg` splits a single `"--param value"` token into two argv entries.
- `packer-validate.sh` `pushd`s into each template's directory because Packer resolves relative
  paths from there.
- New shell hooks need the executable bit — `language: script` fails without it — plus an entry
  in `.pre-commit-hooks.yaml` and a bullet in the README hook list. Python hooks are registered as
  console scripts in `pyproject.toml`, with third-party imports listed under
  `additional_dependencies` in `.pre-commit-hooks.yaml` and pinned to a major version.
- Hook behavior must stay runner-neutral: pre-commit and prek both invoke the same manifest, so keep
  documented commands paired (`pre-commit run -a` / `prek run -a`) when editing the README.

## Releases

- `mise run bump-version:patch` (or `:minor`, `:major`) bumps `VERSION` and the README `rev:` line,
  commits, and tags `vX.Y.Z`. Do not hand-edit those files.
- `mise run git-push` pushes the branch with tags. Only push or open a PR when asked.
- Dependabot covers GitHub Actions only; `rev:` pins in `.pre-commit-config.yaml` are bumped
  manually with `prek autoupdate`.
