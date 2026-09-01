#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
manifest="${1:-$repo_root/docs/module-graph.tsv}"
graph_only=0

if [ "${1:-}" = "--graph-only" ]; then

	graph_only=1
	manifest="$2"
fi

if [ ! -f "$manifest" ]; then

	echo "STRUCT100 missing-manifest" >&2
	exit 1
fi

if tail -n +2 "$manifest" | cut -f2 | sort | uniq -d | grep -q .; then

	echo "STRUCT102 duplicate-module" >&2
	exit 1
fi

edge_file="$repo_root/tmp/module-edges.tsv"
: > "$edge_file"

while IFS=$'\t' read -r project module build_file namespace dependency_list; do

	[ "$module" = "module" ] && continue
	if [ -z "$module" ] || [ -z "$build_file" ] || [ -z "$namespace" ]; then

		echo "STRUCT101 malformed-manifest-row" >&2
		exit 1
	fi

	if [ "$graph_only" -eq 0 ]; then

		module_dir="$repo_root/$(dirname "$build_file")"
		if [ ! -f "$repo_root/$build_file" ] || [ "$(basename "$build_file" .campbuild)" != "$module" ]; then

			echo "STRUCT103 missing-or-misnamed-build $module" >&2
			exit 1
		fi
		if [ ! -d "$module_dir/src" ]; then

			echo "STRUCT104 missing-source-root $module" >&2
			exit 1
		fi
		if rg -n "^namespace ${namespace}::" "$module_dir/src" "$module_dir/tests" 2>/dev/null >/dev/null; then

			echo "STRUCT105 nested-namespace $module" >&2
			exit 1
		fi
	fi

	if [ "$dependency_list" = "-" ]; then

		continue
	fi

	old_ifs="$IFS"
	IFS=','
	set -- $dependency_list
	IFS="$old_ifs"
	for dependency in "$@"; do

		if ! awk -F '\t' -v expected="$dependency" 'NR > 1 && $2 == expected { found = 1 } END { exit found ? 0 : 1 }' "$manifest"; then

			echo "STRUCT106 unknown-dependency $module:$dependency" >&2
			exit 1
		fi
		printf '%s %s\n' "$dependency" "$module" >> "$edge_file"

		if [ "$graph_only" -eq 0 ] && ! rg -F "../$dependency/src/*.camp" "$repo_root/$build_file" >/dev/null; then

			echo "STRUCT107 implicit-or-missing-direct-reference $module:$dependency" >&2
			exit 1
		fi
	done
done < "$manifest"

tsort "$edge_file" >/dev/null 2>"$repo_root/tmp/module-cycle.txt" || true

if rg -q 'cycle' "$repo_root/tmp/module-cycle.txt"; then

	echo "STRUCT108 dependency-cycle" >&2
	exit 1
fi

if [ "$graph_only" -eq 0 ]; then

	for module_dir in "$repo_root"/projects/*/modules/*; do

		[ -d "$module_dir" ] || continue
		module="$(basename "$module_dir")"
		if ! awk -F '\t' -v expected="$module" 'NR > 1 && $2 == expected { found = 1 } END { exit found ? 0 : 1 }' "$manifest"; then

			echo "STRUCT109 unlisted-module $module" >&2
			exit 1
		fi
	done
fi

echo "structure validation: passed"
