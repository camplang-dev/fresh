#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
workspace_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"
output="$repo_root/docs/migration/beta-source-provenance.tsv"

{
	printf 'beta_path\tsource_path\tsource_sha256\tstatus\tplanned_resolution\n'
	for source_path in "$workspace_root"/dev/lib/std/src/* "$workspace_root"/dev/lib/std/tests/*; do

		[ -f "$source_path" ] || continue
		relative_path="${source_path#$workspace_root/dev/lib/std/}"
		case "$source_path" in
			*.c) status='RETAINED_C_MIGRATION_INPUT'; resolution='B8 Camp rewrite/intrinsic/private SYSABI binding' ;;
			*) status='COPIED_PENDING_SELF_HOSTING_COMPATIBILITY'; resolution='B8 beta standard-library migration' ;;
		esac
		printf 'projects/std-lib/%s\tdev/lib/std/%s\t%s\t%s\t%s\n' \
			"$relative_path" "$relative_path" \
			"$(shasum -a 256 "$source_path" | awk '{ print $1 }')" "$status" "$resolution"
	done
	for project in ext-ansiterm ext-argparser ext-json; do

		for source_path in "$workspace_root"/packages/$project/src/* "$workspace_root"/packages/$project/tests/*; do

			[ -f "$source_path" ] || continue
			relative_path="${source_path#$workspace_root/packages/$project/}"
			printf 'projects/%s/%s\tpackages/%s/%s\t%s\t%s\t%s\n' \
				"$project" "$relative_path" "$project" "$relative_path" \
				"$(shasum -a 256 "$source_path" | awk '{ print $1 }')" \
				'IMPORTED_OR_BETA_ADAPTED' 'B8 sponsored package completion'
		done
	done
} > "$output"

echo "wrote $output"
