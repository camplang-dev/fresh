#!/usr/bin/env bash
set -euo pipefail

# Every check below runs through these tools. A missing one must fail the validation: in a pipeline or a
# `|| true` guard it would only make its check find nothing, and the validation would still pass.
for required_tool in grep git tsort awk find realpath sort uniq cut basename dirname mkdir mktemp rm tail; do
	if ! command -v "$required_tool" >/dev/null 2>&1; then
		echo "STRUCT117 missing-tool $required_tool" >&2
		exit 1
	fi
done

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
scratch="$repo_root/tmp/validate-structure"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/run.XXXXXX")"
trap 'rm -rf "$work"' EXIT
edge_file="$work/module-edges.tsv"
module_file="$work/modules.actual.tsv"
cycle_file="$work/module-cycle.txt"
: > "$edge_file"

validate_edges() {
	# BSD tsort can report a cycle on stderr and return success.
	if ! tsort "$edge_file" >/dev/null 2>"$cycle_file" \
		|| grep -Eq 'cycle|loop' "$cycle_file"; then
		echo "STRUCT108 dependency-cycle" >&2
		exit 1
	fi
}

# Rejects cross-module Camp source inclusions in the listed build files except the one
# approved guarded factorytest golden shared-support exception
# (beta/AGENTS.md): "../camp-test-support/src/*.camp". This does not check
# that the referenced files exist or are guarded; see the unguarded-shared-
# test-support check in the main body for that.
check_cross_module_source_inclusion() {
	local source_build_file source_pattern
	while IFS= read -r -d '' source_build_file; do
		[ -f "$source_build_file" ] || continue
		while IFS= read -r source_pattern || [ -n "$source_pattern" ]; do
			source_pattern="${source_pattern%$'\r'}"
			if [[ "$source_pattern" == ../*.camp && "$source_pattern" != '../camp-test-support/src/*.camp' ]]; then
				echo "STRUCT110 cross-module-source-inclusion ${source_build_file#"$repo_root/"}" >&2
				exit 1
			fi
		done < "$source_build_file"
	done
}

if [ "${1:-}" = "--source-inclusion-only" ]; then
	scan_root="${2:?missing source-inclusion fixture root}"
	if [ ! -d "$scan_root" ]; then
		echo "STRUCT100 missing-manifest" >&2
		exit 1
	fi
	check_cross_module_source_inclusion < <(find "$scan_root" -type f -name '*.campbuild' -print0)
	echo "structure validation: passed"
	exit 0
fi

if [ "${1:-}" = "--graph-only" ]; then
	manifest="${2:?missing graph fixture}"
	if [ ! -f "$manifest" ]; then
		echo "STRUCT100 missing-manifest" >&2
		exit 1
	fi
	if [ -n "$(tail -n +2 "$manifest" | cut -f2 | sort | uniq -d)" ]; then
		echo "STRUCT102 duplicate-module" >&2
		exit 1
	fi
	while IFS=$'\t' read -r _project module _build_file _namespace dependency_list; do
		[ "$module" = "module" ] && continue
		dependency_list="${dependency_list%$'\r'}"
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

git -C "$repo_root" rev-parse --show-toplevel >/dev/null
printf 'module\tbuild_file\n' > "$module_file"
is_c1_transition_build() {
	# hq#1139 removes these secondary builds when campc moves to the shared Camp API.
	case "$1" in
		projects/camp-compiler/modules/camp-expansion/camp-expansion-shared.campbuild|\
		projects/camp-compiler/modules/camp-frontend/camp-frontend-shared.campbuild|\
		projects/camp-compiler/modules/camp-lowering/camp-lowering-shared.campbuild|\
		projects/camp-compiler/modules/camp-metadata/camp-metadata-shared.campbuild|\
		projects/camp-compiler/modules/camp-packages/camp-packages-shared.campbuild|\
		projects/camp-compiler/modules/camp-semantics/camp-semantics-shared.campbuild|\
		projects/camp-compiler/modules/camp-target/camp-target-shared.campbuild|\
		projects/camp-compiler/modules/camp-target-waystone/camp-target-waystone-shared.campbuild|\
		projects/camp-compiler/modules/camp-wir/camp-wir-shared.campbuild) return 0 ;;
		*) return 1 ;;
	esac
}

while IFS= read -r build_file; do
	build_path="$repo_root/$build_file"
	module="$(basename "$build_file" .campbuild)"
	module_dir="$(dirname "$build_path")"

	if [ "$(basename "$module_dir")" != "$module" ] && ! is_c1_transition_build "$build_file"; then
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
	relative_module_dir="${module_dir#"$repo_root/"}"
	if [ -n "$namespace" ] && git -C "$repo_root" grep --untracked -IqE "^namespace ${namespace}::" -- \
		"$relative_module_dir/src" "$relative_module_dir/tests"; then
		echo "STRUCT105 nested-namespace $module" >&2
		exit 1
	fi

	printf '%s\t%s\n' "$module" "$build_path" >> "$module_file"
# External boundary fixtures and in-memory testsuite project roots are test
# inputs, not modules in the compiler dependency manifest. The cross-module
# source-inclusion scan below still checks every .campbuild under projects.
# std-beta.campbuild is an include of the standard library's build file, not a module. package.campbuild is the library-only
# build file of a package, beside its package.ini and the project's own NAME.campbuild (B10P.4).
done < <(cd "$repo_root" && find projects -type f -name '*.campbuild' \
	-not -name 'std-beta.campbuild' \
	-not -name 'package.campbuild' \
	-not -path '*/bin/*' \
	-not -path '*/pub/*' \
	-not -path '*/cache/*' \
	-not -path '*/tmp/*' \
	-not -path '*/tests/c_abi_delegates/*' \
	-not -path '*/tests/shared_consumer/*' \
	-not -path '*/modules/camp-testsuite/goldens/*' \
	-not -path '*/modules/camp-lsp/editor/*' \
	-not -path '*/modules/camp-scenarios/*/*' | sort)

while IFS=$'\t' read -r module build_path; do
	[ "$module" = "module" ] && continue
	module_dir="$(dirname "$build_path")"
	while IFS= read -r reference; do
		reference="${reference%$'\r'}"
		reference="${reference#--project-reference }"
		linkage="${reference##*:}"
	case "$reference" in
		*:static|*:shared) reference="${reference%:*}" ;;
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
		if [ "$linkage" = shared ]; then
			case "$dependency_path" in
				"$repo_root"/projects/camp-compiler/modules/camp-lib/camp-lib.campbuild|\
				"$repo_root"/projects/wstn-waystone/modules/wstn-lib/wstn-lib.campbuild) ;;
				*)
					echo "STRUCT107 unapproved-shared-project-reference $module:$dependency" >&2
					exit 1
					;;
			esac
		fi
		case "$module" in
			camp-core|camp-syntax|camp-build|camp-workspace|camp-cli|campc)
				case "$dependency_path" in
					"$repo_root"/projects/wstn-waystone/*)
						echo "STRUCT111 frontend-waystone-dependency $module:$dependency" >&2
						exit 1
						;;
				esac
				;;
		esac
		# `camp-native` is the command line's one bridge to the native pipeline (portable C and the host toolchain); the
		# language server and the debug adapter run no native build and must not take it.
		case "$module:$dependency" in
			camp-lsp:camp-native|camp-dap:camp-native|camp-lsp-main:camp-native|camp-dap-main:camp-native)
				echo "STRUCT111 frontend-waystone-dependency $module:$dependency" >&2
				exit 1
				;;
		esac
		printf '%s %s\n' "$dependency" "$module" >> "$edge_file"
	done < <(grep '^--project-reference ' "$build_path" || true)
done < "$module_file"

validate_edges

(
	cd "$repo_root"
	check_cross_module_source_inclusion < <(git ls-files -z --cached --others --exclude-standard -- ':(glob)projects/**/*.campbuild')
)

support_src_dir="$repo_root/projects/camp-compiler/modules/camp-test-support/src"
if [ -d "$support_src_dir" ]; then
	for support_file in "$support_src_dir"/*.camp; do
		[ -e "$support_file" ] || continue
		first_declaration="$(awk 'NF && $1 !~ /^\/\// { print; exit }' "$support_file")"
		first_declaration="${first_declaration%$'\r'}"
		if [ "$first_declaration" != 'requires (TEST_MODULE);' ]; then
			echo "STRUCT112 unguarded-shared-test-support ${support_file#$repo_root/}" >&2
			exit 1
		fi
	done
fi

golden_dir="$repo_root/projects/camp-compiler/modules/camp-testsuite/goldens"
if [ -d "$golden_dir" ]; then
	golden_builds=":(glob)${golden_dir#"$repo_root/"}/**/*.campbuild"
	golden_sources=":(glob)${golden_dir#"$repo_root/"}/**/*.camp"
	golden_expected=":(glob)${golden_dir#"$repo_root/"}/**/*.expected.txt"
	if git -C "$repo_root" grep --untracked -InE '^[[:space:]]*(--target|--variant|-t)([[:space:]={]|$)' -- "$golden_builds"; then
		echo "STRUCT113 target-selected-language-golden" >&2
		exit 1
	fi
	if git -C "$repo_root" grep --untracked -InE '(^|[^[:alnum:]_])(OS_[A-Z0-9_]+|SYSABI_[A-Z0-9_]+|ARCH_[A-Z0-9_]+|HAS_INT64|HAS_ATOMIC|UNICODE)([^[:alnum:]_]|$)' -- \
		"$golden_sources" "$golden_builds"; then
		echo "STRUCT114 waystone-fact-in-language-golden" >&2
		exit 1
	fi
	while IFS= read -r -d '' build_path; do
		build_path="$repo_root/$build_path"
		[ -f "$build_path" ] || continue
		build_name="${build_path##*/}"
		if [[ "$build_name" =~ ^([0-9]{2}-[0-9]-[0-9]{2}-[a-z][A-Za-z0-9]*)-[a-z][A-Za-z0-9]*\.campbuild$ ]]; then
			root_stem="${BASH_REMATCH[1]}"
			family_dir="$(dirname "$build_path")"
			# The harness checks root reachability in its closed build graph. Here
			# require the one root and an explicit same-family helper reference.
			if [ ! -f "$family_dir/$root_stem.campbuild" ] \
				|| ! grep -qE -- "^[[:space:]]*--project-reference[[:space:]]+(\\./)?${build_name//./\\.}(:static|:shared)?[[:space:]]*$" \
					"$family_dir/$root_stem"*.campbuild; then
				echo "STRUCT115 orphan-build-helper-for-golden $build_name" >&2
				exit 1
			fi
		fi
	done < <(git -C "$repo_root" ls-files -z --cached --others --exclude-standard -- "$golden_builds")
	# A cross-module golden is a folder named with its ID: it holds the root build file and the expected file
	# named like it, and one subfolder per module.
	while IFS= read -r folder_path; do
		folder_name="${folder_path##*/}"
		[ "$folder_name" = bin ] && continue
		if [ ! -f "$folder_path/$folder_name.campbuild" ] || [ ! -f "$folder_path/$folder_name.expected.txt" ]; then
			echo "STRUCT117 cross-module-golden-folder-incomplete ${folder_path#$repo_root/}" >&2
			exit 1
		fi
	done < <(find "$golden_dir" -mindepth 2 -maxdepth 2 -type d)
	# Existing generic transcripts are grandfathered only until their own
	# diagnostics are migrated. New error goldens must assert a useful cause
	# and a precise source span, never the fallback SEMANTIC_INVALID code.
	while IFS= read -r -d '' expected_path; do
		case "${expected_path##*/}" in
			02-2-04-unknownRequirementFlag.expected.txt|\
			05-1-05-missingRequiredArgument.expected.txt|\
			17-2-05-storageModifierPlacement.expected.txt) ;;
			*)
				echo "STRUCT116 generic-semantic-golden ${expected_path#$repo_root/}" >&2
				exit 1
				;;
		esac
	done < <(git -C "$repo_root" grep --untracked -IlzF '[SEMANTIC_INVALID]' -- "$golden_expected" || true)
fi

echo "structure validation: passed"
