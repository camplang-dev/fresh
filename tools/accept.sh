#!/usr/bin/env bash
# Accepts the produced result of named goldens or scenarios (TESTING.md section 8): shows the diff between the expected
# file and the `.actual.` file a failing run wrote beside it, then copies actual to expected. There is no bulk accept.
#
#   tools/accept.sh 12-1-26 01-1-40-visibleAcrossProjectReference cli-03-07
#
# A golden ID may be a prefix (`12-1-26`); a scenario ID is `KIND-NN-NN` or the full `KIND-NN-NN-name`. An ID that
# matches nothing, or more than one file, is an error. Review every changed expected file in the commit as code.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
goldens="$repo_root/projects/camp-compiler/modules/camp-testsuite/goldens"
scenarios="$repo_root/projects/camp-compiler/modules/camp-scenarios"
lsp="$repo_root/projects/camp-compiler/modules/camp-lsp"
[ $# -ge 1 ] || { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
for id in "$@"; do
	case "$id" in
		editor-*)
			rest="${id#editor-}"
			mapfile_actuals=()
			while IFS= read -r path; do mapfile_actuals+=("$path"); done < <(find "$scenarios/editor" "$lsp/editor" -mindepth 3 -maxdepth 3 -name "$rest*.actual.*" 2>/dev/null | sort) ;;
		cli-*|targets-*|host-*)
			kind="${id%%-*}"; rest="${id#*-}"
			mapfile_actuals=()
			while IFS= read -r path; do mapfile_actuals+=("$path"); done < <(find "$scenarios/$kind" -mindepth 3 -maxdepth 3 -name "$rest*.actual.*" 2>/dev/null | sort) ;;
		*)
			mapfile_actuals=()
			while IFS= read -r path; do mapfile_actuals+=("$path"); done < <(find "$goldens" -name "$id*.actual.*" -not -path '*/bin/*' 2>/dev/null | sort) ;;
	esac
	if [ "${#mapfile_actuals[@]}" -ne 1 ]; then
		echo "accept: '$id' matches ${#mapfile_actuals[@]} actual file(s); name one golden or scenario (a failing run writes the actual file)" >&2
		printf '  %s\n' "${mapfile_actuals[@]:-}" >&2
		exit 1
	fi
	actual="${mapfile_actuals[0]}"
	expected="${actual/.actual./.expected.}"
	echo "== $id: ${expected#"$repo_root"/}"
	if [ -f "$expected" ]; then diff -u "$expected" "$actual" || true; else echo "(new expected file)"; head -40 "$actual"; fi
	cp "$actual" "$expected"
	mv "$actual" "$repo_root/tmp/accepted-$(basename "$actual")" 2>/dev/null || rm -f "$actual"
done
