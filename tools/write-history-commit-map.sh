#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then

	echo "usage: write-history-commit-map.sh <rehearsal-root> <output-file>" >&2
	exit 64
fi

rehearsal_root="$1"
output_file="$2"

{
	printf 'product\tsource_commit\trewritten_commit\n'
	for product in wstn-waystone ext-ansiterm ext-argparser ext-json; do

		repository="$rehearsal_root/$product"
		source_list="$repository/source-commits.txt"
		if [ ! -d "$repository/.git" ] || [ ! -f "$source_list" ]; then

			echo "missing rewritten rehearsal repository: $product" >&2
			exit 1
		fi

		rewritten_list="$repository/rewritten-commits.txt"
		git -C "$repository" rev-list --reverse master > "$rewritten_list"
		source_count="$(wc -l < "$source_list" | tr -d ' ')"
		rewritten_count="$(wc -l < "$rewritten_list" | tr -d ' ')"

		if [ "$source_count" -ne "$rewritten_count" ]; then

			echo "commit-count mismatch for $product: $source_count source, $rewritten_count rewritten" >&2
			exit 1
		fi

		paste -d '\t' "$source_list" "$rewritten_list" | while IFS=$'\t' read -r source_commit rewritten_commit; do

			printf '%s\t%s\t%s\n' "$product" "$source_commit" "$rewritten_commit"
		done
	done
} > "$output_file"

echo "wrote $output_file"
