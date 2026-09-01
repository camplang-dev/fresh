#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
inventory="$repo_root/docs/plan-inventory.tsv"
ledger="$repo_root/docs/plan-closure-ledger.tsv"

if [ ! -f "$inventory" ]; then

	echo "PLAN001 missing-inventory" >&2
	exit 1
fi

{
	printf 'id\tstatus\trationale\tapproval_or_evidence\tsubsumed_by\n'
	tail -n +2 "$inventory" | cut -f1 | while IFS= read -r criterion_id; do

		printf '%s\tOPEN\t\t\t\n' "$criterion_id"
	done
} > "$ledger"

echo "initialized $ledger"
