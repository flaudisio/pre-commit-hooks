#!/usr/bin/env bash

set -u
set -o pipefail

function main()
{
    local filepath
    local exit_code=0
    local has_keys
    local records
    local kind
    local index
    local name
    local field3
    local url
    local version
    local entry

    local -A seen_collections=()
    local -A seen_roles=()

    for filepath in "$@" ; do
        if ! has_keys="$( yq eval -r 'has("collections") or has("roles")' "$filepath" 2>&1 )" ; then
            printf '%s: could not parse YAML: %s\n' "$filepath" "$has_keys" >&2
            exit_code=1
            continue
        fi

        if [[ "$has_keys" != "true" ]] ; then
            continue
        fi

        if ! records="$( yq eval -r '
            ((.collections // []) | to_entries | .[] |
                ["collection", (.key | tostring), (.value.name // "" | tostring),
                 (.value.type // "" | tostring), (.value.source // "" | tostring),
                 (.value.version // "" | tostring)] | map("p" + .) | @tsv),
            ((.roles // []) | to_entries | .[] |
                ["role", (.key | tostring), (.value.name // "" | tostring),
                 (.value.scm // "" | tostring), (.value.src // "" | tostring),
                 (.value.version // "" | tostring)] | map("p" + .) | @tsv)
        ' "$filepath" 2>&1 )" ; then
            printf '%s: could not parse YAML: %s\n' "$filepath" "$records" >&2
            exit_code=1
            continue
        fi

        seen_collections=()
        seen_roles=()

        while IFS=$'\t' read -r kind index name field3 url version ; do
            [[ -z "$kind" ]] && continue

            # Prefix every field so bash read does not collapse empty TSV columns.
            kind="${kind#p}"
            index="${index#p}"
            name="${name#p}"
            field3="${field3#p}"
            url="${url#p}"
            version="${version#p}"

            if [[ "$kind" == "collection" ]] ; then
                if [[ -n "$name" ]] ; then
                    entry="collections[$index] ($name)"
                elif [[ -n "$url" ]] ; then
                    entry="collections[$index] ($url)"
                else
                    entry="collections[$index]"
                fi

                if [[ -z "$name" ]] ; then
                    printf "%s: %s: missing required field 'name'\n" "$filepath" "$entry" >&2
                    exit_code=1
                elif [[ -n "${seen_collections[$name]:-}" ]] ; then
                    printf "%s: %s: duplicate collection name '%s'\n" "$filepath" "$entry" "$name" >&2
                    exit_code=1
                else
                    seen_collections[$name]=1
                fi

                if [[ "$field3" != "git" ]] ; then
                    printf "%s: %s: type must be 'git' (got '%s')\n" \
                        "$filepath" "$entry" "$field3" >&2
                    exit_code=1
                fi

                if [[ ! "$url" =~ ^(https?://|git[+]https://|git@) ]] ; then
                    printf '%s: %s: source must be a Git URL (https://, http://, git+https://, or git@) (got '\''%s'\'')\n' \
                        "$filepath" "$entry" "$url" >&2
                    exit_code=1
                fi

                if [[ ! "$version" =~ ^[0-9a-f]{40}$ ]] ; then
                    printf "%s: %s: version must be a 40-character lowercase hex commit hash (got '%s')\n" \
                        "$filepath" "$entry" "$version" >&2
                    exit_code=1
                fi
            elif [[ "$kind" == "role" ]] ; then
                if [[ -n "$name" ]] ; then
                    entry="roles[$index] ($name)"
                elif [[ -n "$url" ]] ; then
                    entry="roles[$index] ($url)"
                else
                    entry="roles[$index]"
                fi

                if [[ -z "$name" ]] ; then
                    printf "%s: %s: missing required field 'name'\n" "$filepath" "$entry" >&2
                    exit_code=1
                elif [[ -n "${seen_roles[$name]:-}" ]] ; then
                    printf "%s: %s: duplicate role name '%s'\n" "$filepath" "$entry" "$name" >&2
                    exit_code=1
                else
                    seen_roles[$name]=1
                fi

                if [[ "$field3" != "git" ]] ; then
                    printf "%s: %s: scm must be 'git' (got '%s')\n" \
                        "$filepath" "$entry" "$field3" >&2
                    exit_code=1
                fi

                if [[ ! "$url" =~ ^(https?://|git[+]https://|git@) ]] ; then
                    printf '%s: %s: src must be a Git URL (https://, http://, git+https://, or git@) (got '\''%s'\'')\n' \
                        "$filepath" "$entry" "$url" >&2
                    exit_code=1
                fi

                if [[ ! "$version" =~ ^[0-9a-f]{40}$ ]] ; then
                    printf "%s: %s: version must be a 40-character lowercase hex commit hash (got '%s')\n" \
                        "$filepath" "$entry" "$version" >&2
                    exit_code=1
                fi
            fi
        done <<< "$records"
    done

    exit "$exit_code"
}


main "$@"
