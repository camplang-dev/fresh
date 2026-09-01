#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
validator="$repo_root/tools/validate-plan.sh"
inventory="$repo_root/tools/plan-fixtures/inventory.tsv"

"$validator" --inventory "$inventory" --ledger "$repo_root/tools/plan-fixtures/valid.tsv" --fixture

check_failure() {
	ledger="$1"
	expected_code="$2"
	output="$repo_root/tmp/plan-fixture-output.txt"

	if "$validator" --inventory "$inventory" --ledger "$ledger" --fixture >"$output" 2>&1; then

		echo "plan fixture unexpectedly passed: $(basename "$ledger")" >&2
		exit 1
	fi

	if ! rg -q "$expected_code" "$output"; then

		echo "plan fixture did not emit $expected_code: $(basename "$ledger")" >&2
		cat "$output" >&2
		exit 1
	fi
}

check_failure "$repo_root/tools/plan-fixtures/duplicate.tsv" PLAN102
check_failure "$repo_root/tools/plan-fixtures/missing.tsv" PLAN107
check_failure "$repo_root/tools/plan-fixtures/invalid-subsumption.tsv" PLAN105

echo "plan ledger fixtures: passed"
