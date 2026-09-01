#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
manifest="$repo_root/docs/migration/wstn-waystone-provenance.tsv"
destination="projects/wstn-waystone"

field_value() {
	awk -F '\t' -v key="$1" '$1 == key { print $2; exit }' "$manifest"
}

expected_tree="$(field_value source_tree)"
expected_tip="$(field_value rewritten_import_tip)"
actual_tree="$(git -C "$repo_root" rev-parse "HEAD:$destination")"

if [ "$actual_tree" != "$expected_tree" ]; then

	echo "IMPORT101 Waystone tree mismatch: expected $expected_tree, got $actual_tree" >&2
	exit 1
fi

if ! git -C "$repo_root" merge-base --is-ancestor "$expected_tip" HEAD; then

	echo "IMPORT102 rewritten Waystone ancestry is not reachable" >&2
	exit 1
fi

if rg -n -i 'camp[-_ ]?version|camp version' "$repo_root/$destination" \
	--glob '!*AGENTS.md' --glob '!docs/segment-*.md' >/dev/null; then

	echo "IMPORT103 Waystone release metadata is coupled to a Camp version" >&2
	exit 1
fi

echo "Waystone import verification: passed"
