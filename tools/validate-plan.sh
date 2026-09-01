#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
plan_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"
inventory="$repo_root/docs/plan-inventory.tsv"
ledger="$repo_root/docs/plan-closure-ledger.tsv"
decision_inventory="$repo_root/docs/decision-inventory.tsv"
temporary_inventory="$repo_root/tmp/plan-inventory.actual.tsv"
temporary_hashes="$repo_root/tmp/plan-hashes.actual.tsv"

if [ "${1:-}" = "--inventory" ]; then

	inventory="$2"
	shift 2
fi

if [ "${1:-}" = "--ledger" ]; then

	ledger="$2"
	shift 2
fi

if [ "${1:-}" = "--fixture" ]; then

	fixture_mode=1
	else
	fixture_mode=0
fi

if [ "$fixture_mode" -eq 0 ]; then

	"$repo_root/tools/update-plan-inventory.sh" > "$temporary_inventory"
	if ! cmp -s "$inventory" "$temporary_inventory"; then

		echo "PLAN010 inventory-out-of-date" >&2
		exit 10
	fi

	"$repo_root/tools/record-plan-hashes.sh" "$temporary_hashes" >/dev/null
	if ! cmp -s "$repo_root/docs/plan-hashes.tsv" "$temporary_hashes"; then

		echo "PLAN011 plan-hashes-out-of-date" >&2
		exit 11
	fi
fi

if [ ! -f "$inventory" ] || [ ! -f "$ledger" ]; then

	echo "PLAN001 missing-ledger-input" >&2
	exit 1
fi

awk -F '\t' '
BEGIN {
	valid_status["OPEN"] = 1
	valid_status["COMPLETE"] = 1
	valid_status["NO_LONGER_RELEVANT"] = 1
	valid_status["SUBSUMED"] = 1
	valid_status["APPROVED_OMISSION"] = 1
}
FILENAME == ARGV[1] {
	if (FNR == 1) next
	if ($1 == "") next
	if (known[$1]++) { print "PLAN101 duplicate-inventory-id " $1 > "/dev/stderr"; failed = 1 }
	known[$1] = 1
	next
}
{
	if (FNR == 1) next
	if ($1 == "") next
	id = $1
	status = $2
	if (seen[id]++) { print "PLAN102 duplicate-closure-id " id > "/dev/stderr"; failed = 1 }
	seen[id] = 1
	if (!known[id]) { print "PLAN103 unrecognized-closure-id " id > "/dev/stderr"; failed = 1; next }
	if (!valid_status[status]) { print "PLAN104 invalid-closure-status " id > "/dev/stderr"; failed = 1 }
	if (status == "SUBSUMED" && ($5 == "" || !known[$5] || $5 == id)) {
		print "PLAN105 invalid-subsumption " id > "/dev/stderr"; failed = 1
	}
	if ((status == "NO_LONGER_RELEVANT" || status == "SUBSUMED" || status == "APPROVED_OMISSION") && ($3 == "" || $4 == "")) {
		print "PLAN106 incomplete-closure-record " id > "/dev/stderr"; failed = 1
	}
}
END {
	for (id in known) if (!seen[id]) { print "PLAN107 missing-closure-id " id > "/dev/stderr"; failed = 1 }
	exit failed ? 1 : 0
}' "$inventory" "$ledger"

if [ "$fixture_mode" -eq 0 ]; then

	for authority_file in \
		1-self-hosting-program-plan.md \
		2-waystone-product-plan.md \
		3-camp-compiler-architecture-plan.md \
		B0-self-hosting-implementation-index.md \
		B1-beta-repository-and-bootstrap.md; do

		if ! rg -q "$(basename "$authority_file")" "$repo_root/docs/plan-authority.md"; then

			echo "PLAN108 authority-document-not-recorded $authority_file" >&2
			exit 1
		fi
	done

	awk -F '\t' '
	BEGIN { expected = 31 }
	FNR == 1 { next }
	{
		if (seen[$1]++) { print "PLAN109 duplicate-decision-id " $1 > "/dev/stderr"; failed = 1 }
		if ($2 == "" || $3 == "" || $4 == "" || $5 == "") { print "PLAN110 incomplete-decision-record " $1 > "/dev/stderr"; failed = 1 }
		count++
	}
	END { if (count != expected) { print "PLAN111 decision-count " count > "/dev/stderr"; failed = 1 }; exit failed ? 1 : 0 }
	' "$decision_inventory"
fi

echo "plan validation: passed"
