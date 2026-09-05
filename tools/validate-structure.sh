#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
edge_file="$repo_root/tmp/module-edges.tsv"
module_file="$repo_root/tmp/modules.actual.tsv"
: > "$edge_file"

validate_edges() {
	tsort "$edge_file" >/dev/null 2>"$repo_root/tmp/module-cycle.txt" || true
	if rg -q 'cycle' "$repo_root/tmp/module-cycle.txt"; then
		echo "STRUCT108 dependency-cycle" >&2
		exit 1
	fi
}

if [ "${1:-}" = "--graph-only" ]; then
	manifest="${2:?missing graph fixture}"
	if [ ! -f "$manifest" ]; then
		echo "STRUCT100 missing-manifest" >&2
		exit 1
	fi
	if tail -n +2 "$manifest" | cut -f2 | sort | uniq -d | rg -q .; then
		echo "STRUCT102 duplicate-module" >&2
		exit 1
	fi
	while IFS=$'\t' read -r _project module _build_file _namespace dependency_list; do
		[ "$module" = "module" ] && continue
		if [ -z "$module" ] || [ -z "$dependency_list" ]; then
			echo "STRUCT101 malformed-manifest-row" >&2
			exit 1
		fi
		[ "$dependency_list" = "-" ] && continue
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
		done
	done < "$manifest"
	validate_edges
	echo "structure validation: passed"
	exit 0
fi

printf 'module\tbuild_file\n' > "$module_file"
while IFS= read -r build_path; do
	build_file="${build_path#"$repo_root/"}"
	module="$(basename "$build_file" .campbuild)"
	module_dir="$(dirname "$build_path")"

	if [ "$(basename "$module_dir")" != "$module" ]; then
		echo "STRUCT103 missing-or-misnamed-build $module" >&2
		exit 1
	fi
	if [ ! -d "$module_dir/src" ]; then
		echo "STRUCT104 missing-source-root $module" >&2
		exit 1
	fi
	if awk -F '\t' -v expected="$module" 'NR > 1 && $1 == expected { found = 1 } END { exit found ? 0 : 1 }' "$module_file"; then
		echo "STRUCT102 duplicate-module $module" >&2
		exit 1
	fi

	case "$build_file" in
		projects/camp-compiler/*) namespace=Camp ;;
		projects/wstn-waystone/*) namespace=Wstn ;;
		projects/ext-*/*) namespace=Ext ;;
		projects/std-lib/*) namespace=Std ;;
		*) namespace= ;;
	esac
	if [ -n "$namespace" ] && rg -n "^namespace ${namespace}::" "$module_dir/src" "$module_dir/tests" 2>/dev/null >/dev/null; then
		echo "STRUCT105 nested-namespace $module" >&2
		exit 1
	fi

	printf '%s\t%s\n' "$module" "$build_path" >> "$module_file"
done < <(find "$repo_root/projects" -type f -name '*.campbuild' \
	-not -path '*/bin/*' \
	-not -path '*/pub/*' \
	-not -path '*/cache/*' \
	-not -path '*/tmp/*' \
	-not -path '*/tests/c_abi/*' | sort)

while IFS=$'\t' read -r module build_path; do
	[ "$module" = "module" ] && continue
	module_dir="$(dirname "$build_path")"
	while IFS= read -r reference; do
		reference="${reference#--project-reference }"
		case "$reference" in
			*:static) reference="${reference%:static}" ;;
			*)
				echo "STRUCT107 non-static-project-reference $module" >&2
				exit 1
				;;
		esac
		if ! dependency_path="$(cd "$module_dir" && realpath "$reference" 2>/dev/null)" || [ ! -f "$dependency_path" ]; then
			echo "STRUCT106 unknown-dependency $module:$reference" >&2
			exit 1
		fi
		dependency="$(awk -F '\t' -v expected="$dependency_path" 'NR > 1 && $2 == expected { print $1; exit }' "$module_file")"
		if [ -z "$dependency" ]; then
			echo "STRUCT106 unknown-dependency $module:$reference" >&2
			exit 1
		fi
		case "$module" in
			camp-core|camp-syntax|camp-build|camp-workspace|camp-cli)
				case "$dependency_path" in
					"$repo_root"/projects/wstn-waystone/*)
						echo "STRUCT111 frontend-waystone-dependency $module:$dependency" >&2
						exit 1
						;;
				esac
				;;
		esac
		printf '%s %s\n' "$dependency" "$module" >> "$edge_file"
	done < <(rg '^--project-reference ' "$build_path" || true)
done < "$module_file"

validate_edges

if rg -n '^\.\./.*\.camp$' "$repo_root/projects" --glob '*.campbuild' >/dev/null; then
	echo "STRUCT110 cross-module-source-inclusion" >&2
	exit 1
fi

echo "structure validation: passed"
