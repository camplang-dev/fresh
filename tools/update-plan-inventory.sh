#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
plan_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"

if [ "${1:-}" = "--write" ]; then

	"$0" > "$repo_root/docs/plan-inventory.tsv"
	exit 0
fi

for required_file in \
	1-self-hosting-program-plan.md \
	2-waystone-product-plan.md \
	3-camp-compiler-architecture-plan.md \
	B0-self-hosting-implementation-index.md; do

	if [ ! -f "$plan_root/$required_file" ]; then

		echo "PLAN001 missing-authority-file $required_file" >&2
		exit 1
	fi
done

for number in $(seq 1 11); do

	if ! find "$plan_root" -maxdepth 1 -type f -name "B$number-*.md" | grep -q .; then

		echo "PLAN001 missing-authority-file B$number-*.md" >&2
		exit 1
	fi
done

printf 'id\tsource\tline\ttext\n'

for plan_file in 1-self-hosting-program-plan.md 2-waystone-product-plan.md 3-camp-compiler-architecture-plan.md; do

	awk -v source="$plan_file" '
	/^- \[[ xX]\] \*\*[A-Za-z0-9.-]+\*\*/ {
		id = $0
		sub(/^- \[[ xX]\] \*\*/, "", id)
		sub(/\*\*.*/, "", id)
		text = $0
		sub(/^- \[[ xX]\] \*\*[A-Za-z0-9.-]+\*\* /, "", text)
		gsub(/\t/, " ", text)
		printf "%s\t%s\t%d\t%s\n", id, source, NR, text
	}' "$plan_root/$plan_file"
done

awk '
/^\| \[[ xX]\] \| B[0-9]+\.[0-9]+ \|/ {
	line = $0
	sub(/^\| \[[ xX]\] \| /, "", line)
	split(line, fields, " \\|")
	printf "%s\tB0-self-hosting-implementation-index.md\t%d\t%s\n", fields[1], NR, fields[2]
}
/^- \[[ xX]\] \*\*B[0-9]+ segment gate complete\*\*/ {
	line = $0
	sub(/^- \[[ xX]\] \*\*B/, "", line)
	sub(/ segment gate complete\*\*/, "", line)
	printf "B%s.GATE\tB0-self-hosting-implementation-index.md\t%d\tsegment gate complete\n", line, NR
}' "$plan_root/B0-self-hosting-implementation-index.md"

for plan_file in "$plan_root"/B[1-9]-*.md "$plan_root"/B1[0-1]-*.md; do

	base_name="$(basename "$plan_file")"
	awk -v source="$base_name" '
	/^## B[0-9]+\.[0-9]+ / {
		stage = $2
		criterion = 0
		in_criteria = 0
	}
	/^Completion criteria:/ { in_criteria = 1; next }
	/^## / { in_criteria = 0 }
	in_criteria && /^- \[[ xX]\]/ {
		criterion++
		text = $0
		sub(/^- \[[ xX]\] /, "", text)
		gsub(/\t/, " ", text)
		printf "%s.C%02d\t%s\t%d\t%s\n", stage, criterion, source, NR, text
	}' "$plan_file"
done
