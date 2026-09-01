#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
validator="$repo_root/tools/validate-structure.sh"

"$validator" --graph-only "$repo_root/tools/structure-fixtures/good.tsv"

if "$validator" --graph-only "$repo_root/tools/structure-fixtures/cycle.tsv" >"$repo_root/tmp/structure-cycle.txt" 2>&1; then

	echo "structure cycle fixture unexpectedly passed" >&2
	exit 1
fi

rg -q 'STRUCT108 dependency-cycle' "$repo_root/tmp/structure-cycle.txt"
echo "structure fixtures: passed"
