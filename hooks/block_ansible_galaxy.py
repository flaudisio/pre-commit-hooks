#!/usr/bin/env python3

import re
import sys

import yaml

GIT_URL_RE = re.compile(r"^(https?://|git\+https://|git@)")
COMMIT_RE = re.compile(r"^[0-9a-f]{40}$")


def field(entry, key):
    if not isinstance(entry, dict):
        return ""
    value = entry.get(key)
    return "" if value is None else str(value)


def report(filepath, entry, message):
    print(f"{filepath}: {entry}: {message}", file=sys.stderr)


def validate_section(filepath, kind, entries, field_name, url_field):
    failed = False
    singular = kind[:-1]
    seen = set()

    for index, raw_entry in enumerate(entries):
        entry = raw_entry if isinstance(raw_entry, dict) else {}
        name = field(entry, "name")
        field_value = field(entry, field_name)
        url = field(entry, url_field)
        version = field(entry, "version")

        if name:
            label = f"{kind}[{index}] ({name})"
        elif url:
            label = f"{kind}[{index}] ({url})"
        else:
            label = f"{kind}[{index}]"

        if not name:
            report(filepath, label, "missing required field 'name'")
            failed = True
        elif name in seen:
            report(filepath, label, f"duplicate {singular} name '{name}'")
            failed = True
        else:
            seen.add(name)

        if field_value != "git":
            report(filepath, label, f"{field_name} must be 'git' (got '{field_value}')")
            failed = True

        if not GIT_URL_RE.match(url):
            report(
                filepath,
                label,
                f"{url_field} must be a Git URL "
                f"(https://, http://, git+https://, or git@) (got '{url}')",
            )
            failed = True

        if not COMMIT_RE.fullmatch(version):
            report(
                filepath,
                label,
                f"version must be a 40-character lowercase hex commit hash (got '{version}')",
            )
            failed = True

    return failed


def main(argv=None):
    filepaths = sys.argv[1:] if argv is None else argv
    exit_code = 0

    for filepath in filepaths:
        try:
            with open(filepath, encoding="utf-8") as stream:
                data = yaml.safe_load(stream)
        except (OSError, yaml.YAMLError) as exc:
            print(f"{filepath}: could not parse YAML: {exc}", file=sys.stderr)
            exit_code = 1
            continue

        if not isinstance(data, dict):
            continue
        if "collections" not in data and "roles" not in data:
            continue

        for kind, field_name, url_field in (
            ("collections", "type", "source"),
            ("roles", "scm", "src"),
        ):
            entries = data.get(kind)
            if entries is None:
                continue
            if not isinstance(entries, list):
                entries = [entries]

            if validate_section(filepath, kind, entries, field_name, url_field):
                exit_code = 1

    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
