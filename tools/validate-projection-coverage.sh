#!/usr/bin/env bash
# Checks the Camp source projection coverage list against the `// Covers:` lines
# of the `api` goldens. The coverage list lives beside the camp-metadata module.
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
list="$repo_root/projects/camp-compiler/modules/camp-metadata/projection-coverage.txt"
goldens="$repo_root/projects/camp-compiler/modules/camp-testsuite/goldens"
scratch="$repo_root/tmp/validate-projection-coverage"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/run.XXXXXX")"
trap 'rm -rf "$work"' EXIT
covers="$work/covers.txt"
: > "$covers"

if [ ! -f "$list" ] || [ ! -d "$goldens" ]; then
	echo "validate-projection-coverage: missing $list or $goldens" >&2
	exit 66
fi

golden_count=0
while IFS= read -r -d '' file; do
	case "$(head -n 1 "$file")" in
		"//!expected api"|"//!expected api "*) is_api=1 ;;
		*) is_api=0 ;;
	esac
	if [ "$is_api" = 1 ]; then
		golden_count=$((golden_count + 1))
		if ! grep -q '^// Covers:' "$file"; then
			echo "$file: an api golden needs a // Covers: line" >&2
			echo "missing-covers" > "$work/failed"
		fi
		grep '^// Covers:' "$file" >> "$covers" || true
	fi
done < <(find "$goldens" -type f -name '*.camp' -print0 | sort -z)

status=0
[ -f "$work/failed" ] && status=1
entry_count=0
deferred_count=0

while IFS= read -r line; do
	case "$line" in
		''|'#'*) continue ;;
	esac
	id="$(printf '%s\n' "$line" | awk -F' [|] ' '{print $1}')"
	pattern="$(printf '%s\n' "$line" | awk -F' [|] ' '{print $2}')"
	reason="$(printf '%s\n' "$line" | awk -F' [|] ' '{print $4}')"
	if [ -z "$id" ] || [ -z "$pattern" ]; then
		echo "projection-coverage.txt: malformed entry: $line" >&2
		status=1
		continue
	fi
	entry_count=$((entry_count + 1))
	if grep -E -i -q -e "$pattern" "$covers"; then
		found=1
	else
		found=0
	fi
	if [ -n "$reason" ]; then
		deferred_count=$((deferred_count + 1))
		if [ "$found" = 1 ]; then
			echo "$id: now covered; remove its deferred reason ($reason)" >&2
			status=1
		else
			echo "deferred: $id ($reason)"
		fi
	elif [ "$found" = 0 ]; then
		echo "$id: no api golden covers this (pattern: $pattern)" >&2
		status=1
	fi
done < "$list"

if [ "$golden_count" = 0 ]; then
	echo "validate-projection-coverage: no api goldens found" >&2
	status=1
fi

if [ "$status" = 0 ]; then
	echo "projection coverage: $entry_count entries, $deferred_count deferred, $golden_count api goldens"
fi
exit "$status"
