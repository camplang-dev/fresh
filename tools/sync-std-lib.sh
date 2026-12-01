#!/usr/bin/env bash
# Keeps beta's standard-library copy (projects/std-lib) byte-identical to the shared set of a bootstrap
# installation's library, and records what was copied in a tracked stamp.
#
# Usage: sync-std-lib.sh [--check | --verify] [--source DIR] [--target DIR] [--version TEXT]
#
#   (default)   update: copy the shared set from the source and write the stamp.
#   --check     compare the source with the target and the stamp; change nothing.
#   --verify    compare the target with its stamp only; needs no bootstrap installation.
#   --source    the library directory holding std.campbuild, src/ and tests/. Default: lib/std of the
#               installation that contains CAMP_BOOTSTRAP_TOOL (<root>/bin/campc).
#   --target    beta's copy. Default: projects/std-lib.
#   --version   the bootstrap version text for the stamp. Default: `$CAMP_BOOTSTRAP_TOOL --version`.
#
# The shared set is the main build file (std.campbuild, held here as std-lib.campbuild), src/ and tests/.
# Bootstrap-only files (std-bootstrap.campbuild, native/) are never copied. std-beta.campbuild and the
# README are beta's own and are never touched. src/ and tests/ belong to the synchronization: any other
# file found there is reported by --check and removed by an update.
#
# Exit status: 0 success or no difference, 1 a difference or failed verification, 2 misuse or missing input.
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
mode=update
source_dir=''
target_dir="$repo_root/projects/std-lib"
version=''
stamp_name='std-sync.stamp'

fail() { echo "$1" >&2; exit "${2:-2}"; }

while [ "$#" -gt 0 ]; do
	case "$1" in
		--check) mode=check ;;
		--verify) mode=verify ;;
		--source) source_dir="${2:?STDSYNC090 --source needs a value}"; shift ;;
		--target) target_dir="${2:?STDSYNC090 --target needs a value}"; shift ;;
		--version) version="${2:?STDSYNC090 --version needs a value}"; shift ;;
		*) fail "STDSYNC090 invalid-argument $1" ;;
	esac
	shift
done

hash_file() {
	if command -v sha256sum >/dev/null 2>&1; then
		sha256sum "$1" | awk '{ print $1 }'
	else
		shasum -a 256 "$1" | awk '{ print $1 }'
	fi
}

# Writes "path<TAB>sha256" lines, sorted by path, for the shared set under a library directory.
# The first argument is the directory, the second the main build file's name in that directory.
manifest() {
	local dir="$1" main="$2" rel
	{
		if [ -f "$dir/$main" ]; then
			printf 'std-lib.campbuild\t%s\n' "$(hash_file "$dir/$main")"
		fi
		for sub in src tests; do
			if [ -d "$dir/$sub" ]; then
				(cd "$dir" && find "$sub" -type f -print) | while IFS= read -r rel; do
					printf '%s\t%s\n' "$rel" "$(hash_file "$dir/$rel")"
				done
			fi
		done
	} | LC_ALL=C sort
}

# Prints the differences between two manifests; returns 1 when any exist.
compare_manifests() {
	local left="$1" right="$2" left_label="$3" right_label="$4" status=0 path
	while IFS= read -r path; do
		echo "STDSYNC010 missing-in-$right_label $path"; status=1
	done < <(LC_ALL=C comm -23 <(cut -f1 "$left") <(cut -f1 "$right"))
	while IFS= read -r path; do
		echo "STDSYNC011 extra-in-$right_label $path"; status=1
	done < <(LC_ALL=C comm -13 <(cut -f1 "$left") <(cut -f1 "$right"))
	while IFS= read -r path; do
		echo "STDSYNC012 differs $path ($left_label vs $right_label)"; status=1
	done < <(LC_ALL=C join -t "$(printf '\t')" "$left" "$right" | awk -F '\t' '$2 != $3 { print $1 }')
	return "$status"
}

stamp_manifest() {
	local stamp="$1"
	grep -v -e '^#' -e '^bootstrap-version ' "$stamp" | awk -F '  ' 'NF == 2 { printf "%s\t%s\n", $2, $1 }' | LC_ALL=C sort
}

scratch="$repo_root/tmp/sync-std-lib"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/run.XXXXXX")"
trap 'rm -rf "$work"' EXIT

[ -d "$target_dir" ] || fail "STDSYNC001 missing-target $target_dir"
stamp_file="$target_dir/$stamp_name"

if [ "$mode" = verify ]; then
	[ -f "$stamp_file" ] || fail "STDSYNC002 missing-stamp $stamp_name" 1
	manifest "$target_dir" std-lib.campbuild > "$work/target.tsv"
	stamp_manifest "$stamp_file" > "$work/stamp.tsv"
	if compare_manifests "$work/stamp.tsv" "$work/target.tsv" stamp copy; then
		echo "std-lib synchronization stamp: passed"
		exit 0
	fi
	exit 1
fi

if [ -z "$source_dir" ]; then
	tool="${CAMP_BOOTSTRAP_TOOL:-}"
	[ -n "$tool" ] || fail "STDSYNC003 no-source: pass --source or set CAMP_BOOTSTRAP_TOOL"
	tool_dir="$(CDPATH= cd -- "$(dirname -- "$tool")" && pwd)"
	source_dir="$(dirname "$tool_dir")/lib/std"
fi
[ -d "$source_dir" ] || fail "STDSYNC004 missing-source $source_dir"
[ -f "$source_dir/std.campbuild" ] || fail "STDSYNC005 missing-source-build-file $source_dir/std.campbuild"
[ -d "$source_dir/src" ] || fail "STDSYNC006 missing-source-src $source_dir/src"

if [ -z "$version" ]; then
	tool="${CAMP_BOOTSTRAP_TOOL:-}"
	[ -n "$tool" ] || fail "STDSYNC007 no-version: pass --version or set CAMP_BOOTSTRAP_TOOL"
	version="$("$tool" --version | head -n 1)"
fi

manifest "$source_dir" std.campbuild > "$work/source.tsv"

write_stamp() {
	{
		echo '# Standard-library synchronization stamp, written by tools/sync-std-lib.sh. Do not edit.'
		echo "bootstrap-version $version"
		awk -F '\t' '{ printf "%s  %s\n", $2, $1 }' "$work/source.tsv"
	} > "$1"
}

if [ "$mode" = check ]; then
	manifest "$target_dir" std-lib.campbuild > "$work/target.tsv"
	status=0
	compare_manifests "$work/source.tsv" "$work/target.tsv" source copy || status=1
	if [ -f "$stamp_file" ]; then
		write_stamp "$work/expected.stamp"
		if ! cmp -s "$work/expected.stamp" "$stamp_file"; then
			echo "STDSYNC013 stamp-differs $stamp_name"; status=1
		fi
	else
		echo "STDSYNC002 missing-stamp $stamp_name"; status=1
	fi
	[ "$status" -eq 0 ] && echo "std-lib is synchronized with $source_dir"
	exit "$status"
fi

# Update: replace src/ and tests/ contents, copy the main build file, write the stamp.
for sub in src tests; do
	mkdir -p "$target_dir/$sub"
	(cd "$target_dir" && find "$sub" -type f -print) | while IFS= read -r rel; do
		if ! awk -F '\t' -v p="$rel" '$1 == p { found = 1 } END { exit !found }' "$work/source.tsv"; then
			rm -f "$target_dir/$rel"
		fi
	done
	find "$target_dir/$sub" -type d -empty -not -path "$target_dir/$sub" -delete
done
while IFS="$(printf '\t')" read -r rel _; do
	if [ "$rel" = std-lib.campbuild ]; then
		cp "$source_dir/std.campbuild" "$target_dir/std-lib.campbuild"
	else
		mkdir -p "$target_dir/$(dirname "$rel")"
		cp "$source_dir/$rel" "$target_dir/$rel"
	fi
done < "$work/source.tsv"
write_stamp "$stamp_file"
echo "std-lib synchronized: $(wc -l < "$work/source.tsv" | tr -d ' ') files, $version"
