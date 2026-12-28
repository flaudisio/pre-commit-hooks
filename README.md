# Hooks for pre-commit and prek

Miscellaneous hooks for [pre-commit](https://pre-commit.com/) and
[prek](https://github.com/j178/prek), its Rust drop-in replacement. Both consume the same
`.pre-commit-hooks.yaml` manifest, so every hook below works with either runner.

## Hooks available

### `check-ansible-galaxy-requirements`

Require Ansible `requirements.yml` collections and roles to use Git sources pinned to commit hashes
instead of Ansible Galaxy. Both checks are enabled by default.

- `--no-require-git-sources` - Allow non-Git sources.
- `--no-require-version-hashes` - Allow versions other than commit hashes.

### `check-zero-width-spaces`

Forbid files which have one or more zero width spaces (U+200B).

### `nomad-fmt`

Run [`nomad fmt`](https://developer.hashicorp.com/nomad/commands/fmt) on Nomad manifests.

### `packer-validate`

Run [`packer validate`](https://developer.hashicorp.com/packer/docs/commands/validate) on JSON
files.

## How to install

The steps are the same for both runners; substitute `prek` for `pre-commit` where you see it.

1. Install dependencies:
   - [pre-commit](https://pre-commit.com/#install) or
     [prek](https://github.com/j178/prek#installation)
   - [Nomad](https://developer.hashicorp.com/nomad/install) (for `nomad-fmt`)
   - [Packer](https://developer.hashicorp.com/packer/install) (for `packer-validate`)

1. Enable the hook. For global setup, configure Git's template directory:

    ```bash
    git config --global init.templateDir ~/.git-template
    ```

    With pre-commit, globally for future repos:

    ```bash
    pre-commit init-templatedir -t pre-commit ~/.git-template
    ```

    With prek, globally for future repos:

    ```bash
    prek install --git-dir ~/.git-template --allow-missing-config --force
    ```

    Or inside each repository:

    ```bash
    prek install
    ```

1. Create the `.pre-commit-config.yaml` file:

    ```bash
    cd /path/to/my/repo/
    vim .pre-commit-config.yaml
    ```

    **Tip:** use the example from the next section as a start point: prek reads it unchanged.

1. Run:

    ```bash
    pre-commit run -a
    # or
    prek run -a
    ```

## Full example

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/flaudisio/pre-commit-hooks
    rev: v0.12.0
    hooks:
      - id: check-ansible-galaxy-requirements
      - id: check-zero-width-spaces
      - id: nomad-fmt
      - id: packer-validate
        files: ^templates/.+\.json$
```

## Developing a hook

1. Install [mise](https://mise.jdx.dev/installing-mise.html).

1. Install required tools:

    ```bash
    mise install
    ```

1. Create the hook scripts and configuration in this repository.

1. Go to another repository and use the `try-repo` subcommand:

    ```bash
    cd ~/path/to/another/repo/

    # Using pre-commit
    pre-commit try-repo -a -v ~/path/to/pre-commit-hooks example-hook

    # Using prek
    prek try-repo -a -v ~/path/to/pre-commit-hooks example-hook
    ```

## License

[MIT](LICENSE).
