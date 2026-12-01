#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
validator="$repo_root/tools/validate-structure.sh"

"$validator" --graph-only "$repo_root/tools/structure-fixtures/good.tsv"

if "$validator" --graph-only "$repo_root/tools/structure-fixtures/cycle.tsv" >"$repo_root/tmp/structure-cycle.txt" 2>&1; then

	echo "structure cycle fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT108 dependency-cycle' "$repo_root/tmp/structure-cycle.txt"

"$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-good"

if "$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-bad-other-module" \
	>"$repo_root/tmp/structure-source-inclusion-other.txt" 2>&1; then

	echo "structure source-inclusion-bad-other-module fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT110 cross-module-source-inclusion' "$repo_root/tmp/structure-source-inclusion-other.txt"

if "$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-bad-tests-dir" \
	>"$repo_root/tmp/structure-source-inclusion-tests.txt" 2>&1; then

	echo "structure source-inclusion-bad-tests-dir fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT110 cross-module-source-inclusion' "$repo_root/tmp/structure-source-inclusion-tests.txt"

# A missing tool must fail the validation (tix 9304): with no tool on the path the validator rejects at its first
# tool, grep, instead of running its checks against a tool that is not there.
empty_path="$repo_root/tmp/structure-empty-path"
mkdir -p "$empty_path"
if PATH="$empty_path" "$BASH" "$validator" --graph-only "$repo_root/tools/structure-fixtures/good.tsv" \
	>"$repo_root/tmp/structure-missing-tool.txt" 2>&1; then

	echo "structure validation unexpectedly passed without grep" >&2
	exit 1
fi

grep -q 'STRUCT117 missing-tool grep' "$repo_root/tmp/structure-missing-tool.txt"

echo "structure fixtures: passed"
