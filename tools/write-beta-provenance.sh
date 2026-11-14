#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
workspace_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"
output="$repo_root/journals/provenance/source-files.tsv"

{
	printf 'beta_path\tsource_path\tsource_sha256\tstatus\tplanned_resolution\n'
	for project in ext-ansiterm ext-argparser ext-json; do

		for source_path in "$workspace_root"/packages/$project/src/* "$workspace_root"/packages/$project/tests/*; do

			[ -f "$source_path" ] || continue
			relative_path="${source_path#$workspace_root/packages/$project/}"
			printf 'projects/%s/%s\tpackages/%s/%s\t%s\t%s\t%s\n' \
				"$project" "$relative_path" "$project" "$relative_path" \
				"$(shasum -a 256 "$source_path" | awk '{ print $1 }')" \
				'IMPORTED_OR_BETA_ADAPTED' 'B9 sponsored package completion'
		done
	done
} > "$output"

echo "wrote $output"
