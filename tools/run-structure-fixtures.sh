#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
validator="$repo_root/tools/validate-structure.sh"
scratch="$repo_root/tmp/run-structure-fixtures"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/run.XXXXXX")"
trap 'rm -rf "$work"' EXIT

"$validator" --graph-only "$repo_root/tools/structure-fixtures/good.tsv"

if "$validator" --graph-only "$repo_root/tools/structure-fixtures/cycle.tsv" >"$work/structure-cycle.txt" 2>&1; then

	echo "structure cycle fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT108 dependency-cycle' "$work/structure-cycle.txt"

"$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-good"

if "$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-bad-other-module" \
	>"$work/structure-source-inclusion-other.txt" 2>&1; then

	echo "structure source-inclusion-bad-other-module fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT110 cross-module-source-inclusion' "$work/structure-source-inclusion-other.txt"

if "$validator" --source-inclusion-only "$repo_root/tools/structure-fixtures/source-inclusion-bad-tests-dir" \
	>"$work/structure-source-inclusion-tests.txt" 2>&1; then

	echo "structure source-inclusion-bad-tests-dir fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT110 cross-module-source-inclusion' "$work/structure-source-inclusion-tests.txt"

# A missing tool must fail the validation (tix 9304): with no tool on the path the validator rejects at its first
# tool, grep, instead of running its checks against a tool that is not there.
empty_path="$work/empty-path"
mkdir -p "$empty_path"
if PATH="$empty_path" "$BASH" "$validator" --graph-only "$repo_root/tools/structure-fixtures/good.tsv" \
	>"$work/structure-missing-tool.txt" 2>&1; then

	echo "structure validation unexpectedly passed without grep" >&2
	exit 1
fi

grep -q 'STRUCT117 missing-tool grep' "$work/structure-missing-tool.txt"

echo "structure fixtures: passed"
