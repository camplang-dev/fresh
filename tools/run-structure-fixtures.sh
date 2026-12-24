#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
validator="$repo_root/tools/validate-structure.sh"
scratch="$repo_root/tmp/run-structure-fixtures"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/run.XXXXXX")"
trap 'rm -rf "$work"' EXIT

"$validator" --graph-only "$repo_root/tools/validate-structure-fixtures/good.tsv"

if "$validator" --graph-only "$repo_root/tools/validate-structure-fixtures/cycle.tsv" >"$work/structure-cycle.txt" 2>&1; then

	echo "structure cycle fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT108 dependency-cycle' "$work/structure-cycle.txt"

"$validator" --source-inclusion-only "$repo_root/tools/validate-structure-fixtures/source-inclusion-good"

if "$validator" --source-inclusion-only "$repo_root/tools/validate-structure-fixtures/source-inclusion-bad-other-module" \
	>"$work/structure-source-inclusion-other.txt" 2>&1; then

	echo "structure source-inclusion-bad-other-module fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT110 cross-module-source-inclusion' "$work/structure-source-inclusion-other.txt"

if "$validator" --source-inclusion-only "$repo_root/tools/validate-structure-fixtures/source-inclusion-bad-tests-dir" \
	>"$work/structure-source-inclusion-tests.txt" 2>&1; then

	echo "structure source-inclusion-bad-tests-dir fixture unexpectedly passed" >&2
	exit 1
fi

grep -q 'STRUCT110 cross-module-source-inclusion' "$work/structure-source-inclusion-tests.txt"

# Run the full inventory inside tmp, where an absolute path filter used to hide every module.
checkout="$work/checkout"
mkdir -p "$checkout/tools"
cp "$validator" "$checkout/tools/validate-structure.sh"
git -C "$checkout" init -q
for module in camp-compiler/modules/camp-lib wstn-waystone/modules/wstn-lib app helper; do
	path="$checkout/projects/$module"
	mkdir -p "$path/src"
	: > "$path/${module##*/}.campbuild"
done
app="$checkout/projects/app/app.campbuild"
printf '%s\n' '--project-reference ../camp-compiler/modules/camp-lib/camp-lib.campbuild:shared' \
	'--project-reference ../wstn-waystone/modules/wstn-lib/wstn-lib.campbuild:shared' > "$app"
bash "$checkout/tools/validate-structure.sh"
printf '%s\n' '--project-reference ../helper/helper.campbuild:shared' >> "$app"
if bash "$checkout/tools/validate-structure.sh" > "$work/structure-shared.txt" 2>&1; then
	echo 'unapproved shared reference unexpectedly passed' >&2
	exit 1
fi
grep -q 'STRUCT107 unapproved-shared-project-reference app:helper' "$work/structure-shared.txt"

# A missing tool must fail the validation (tix 9304): with no tool on the path the validator rejects at its first
# tool, grep, instead of running its checks against a tool that is not there.
empty_path="$work/empty-path"
mkdir -p "$empty_path"
if PATH="$empty_path" "$BASH" "$validator" --graph-only "$repo_root/tools/validate-structure-fixtures/good.tsv" \
	>"$work/structure-missing-tool.txt" 2>&1; then

	echo "structure validation unexpectedly passed without grep" >&2
	exit 1
fi

grep -q 'STRUCT117 missing-tool grep' "$work/structure-missing-tool.txt"

echo "structure fixtures: passed"
