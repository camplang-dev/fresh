#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
inventory="$repo_root/tmp/plan-inventory.actual.tsv"

"$repo_root/tools/update-plan-inventory.sh" > "$inventory"

awk -F '\t' '
NR == 1 {
	if ($0 != "id\tsource\tline\ttext") {
		print "PLAN100 malformed-inventory-header" > "/dev/stderr"
		exit 1
	}
	next
}
$1 == "" || $2 == "" || $3 == "" || $4 == "" {
	print "PLAN101 malformed-plan-criterion line=" NR > "/dev/stderr"
	failed = 1
}
seen[$1]++ {
	print "PLAN102 duplicate-plan-criterion " $1 > "/dev/stderr"
	failed = 1
}
END { exit failed ? 1 : 0 }
' "$inventory"

echo "plan validation: passed"
