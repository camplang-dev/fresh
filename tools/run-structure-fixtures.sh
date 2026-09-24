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

"$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-good"

if "$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-bad-other-module" \
	>"$repo_root/tmp/structure-source-inclusion-other.txt" 2>&1; then

	echo "structure source-inclusion-bad-other-module fixture unexpectedly passed" >&2
	exit 1
fi

rg -q 'STRUCT110 cross-module-source-inclusion' "$repo_root/tmp/structure-source-inclusion-other.txt"

if "$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-bad-tests-dir" \
	>"$repo_root/tmp/structure-source-inclusion-tests.txt" 2>&1; then

	echo "structure source-inclusion-bad-tests-dir fixture unexpectedly passed" >&2
	exit 1
fi

rg -q 'STRUCT110 cross-module-source-inclusion' "$repo_root/tmp/structure-source-inclusion-tests.txt"

echo "structure fixtures: passed"
