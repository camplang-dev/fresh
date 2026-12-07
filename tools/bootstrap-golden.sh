#!/usr/bin/env bash
# The bootstrap-first check of one language golden: runs it through the bootstrap compiler and prints what it did,
# so a new or changed row can be compared with the expected file before beta's own run (TESTING.md sections 3 and 7).
#
#   tools/bootstrap-golden.sh ID        e.g. 12-1-26 or 01-1-40-visibleAcrossProjectReference
#
# An `output` golden prints the bootstrap's output beside a diff against the expected file (the intrinsic log functions for
# `int` and `string` are replaced by `Std` console output, as the bootstrap has no such intrinsics). An `errors` golden prints the bootstrap's
# diagnostics beside the expected file's. A cross-module golden folder is built as one project (the `source` kind).
# The bootstrap compiler is the first of: CAMP_BOOTSTRAP_TOOL, the first line of local/bootstrap-tool, campc on the path.
set -uo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:-}"
[ -n "$tool" ] || { [ -f "$repo_root/local/bootstrap-tool" ] && tool="$(head -n 1 "$repo_root/local/bootstrap-tool")"; }
[ -n "$tool" ] || tool="$(command -v campc 2> /dev/null || true)"
goldens="$repo_root/projects/camp-compiler/modules/camp-testsuite/goldens"
[ -x "$tool" ] || { echo "bootstrap-golden: no bootstrap compiler (set CAMP_BOOTSTRAP_TOOL, or write its path in local/bootstrap-tool)" >&2; exit 2; }
[ $# -eq 1 ] || { echo "usage: tools/bootstrap-golden.sh ID" >&2; exit 2; }
id="$1"
matches=()
while IFS= read -r path; do matches+=("$path"); done < <(find "$goldens" -mindepth 2 -maxdepth 2 \( -name "$id*.camp" -o -name "$id*.campbuild" -o -type d -name "$id*" \) \
	-not -name '*.skip.*' -not -name '*-*-*-*-*' -not -path '*/bin' 2>/dev/null | sort)
roots=()
for path in "${matches[@]:-}"; do
	[ -n "$path" ] || continue
	case "$path" in
		*.camp) base="$(basename "$path" .camp)"; case "$base" in *-main|*-producer|*-ext|*-helper) continue ;; esac; roots+=("$path") ;;
		*.campbuild) base="$(basename "$path" .campbuild)"; [ -f "$(dirname "$path")/$base.expected.txt" ] && roots+=("$path") ;;
		*) [ -f "$path/$(basename "$path").campbuild" ] && roots+=("$path") ;;
	esac
done
[ "${#roots[@]}" -eq 1 ] || { echo "bootstrap-golden: '$id' names ${#roots[@]} goldens; give a longer ID" >&2; printf '  %s\n' "${roots[@]:-}" >&2; exit 2; }
root="${roots[0]}"
scratch="$repo_root/tmp/bootstrap-golden"
mkdir -p "$scratch" || exit 2
work="$(mktemp -d "$scratch/run.XXXXXX")" || exit 2
trap 'rm -rf "$work"' EXIT
flags=$'-d TEST_TRUE=true\n-d TEST_TRUE_2=true\n-d TEST_FALSE=false\n-d TEST_FALSE_2=false'
swap() { # the log intrinsic and the allocator externs become `Std`
	perl -ne 'print unless /^(export )?extern (escaped )?void\*? (malloc|free)\(/' "$1" \
		| perl -0pe 'my $has = /^extern void __intrinsic_log_i32\(int value\);/m; s/^extern void __intrinsic_log_i32\(int value\);/using Std;\nvoid __intrinsic_log_i32(int v) { Console.writeLine(v); }/m; s/^extern void __intrinsic_log_string\(string value\);/($has ? "" : "using Std;\n") . "void __intrinsic_log_string(string v) { Console.writeLine(v); }"/me'
}
if [ -d "$root" ]; then
	name="$(basename "$root")"; expected="$root/$name.expected.txt"; mode="$(head -n 1 "$root/$name.campbuild")"
	cp -R "$root" "$work/$name"
	find "$work/$name" -name '*.camp' | while IFS= read -r file; do swap "$file" > "$file.new" && mv "$file.new" "$file"; done
	build="$work/$name/$name.campbuild"
	{ [ -z "$(tail -c 1 "$build")" ] || echo; printf '%s\n' "$flags"; } >> "$build"
elif [ "${root%.camp}" != "$root" ]; then
	name="$(basename "$root" .camp)"; expected="$(dirname "$root")/$name.expected.txt"; mode="$(head -n 1 "$root")"
	swap "$root" > "$work/$name.camp"
	build="$work/$name.campbuild"
	printf -- '--name golden\n--nostdlib\n%s\n%s.camp\n' "$flags" "$name" > "$build"
	# the swap needs `Std`, so the standalone build keeps the standard library unless the golden has no log call
	grep -q 'using Std;' "$work/$name.camp" && sed -i.bak '/--nostdlib/d' "$build"
else
	name="$(basename "$root" .campbuild)"; group="$(dirname "$root")"; expected="$group/$name.expected.txt"; mode="$(head -n 1 "$root")"
	mkdir -p "$work/g"; cp -R "$group/." "$work/g"
	find "$work/g" -name '*.camp' | while IFS= read -r file; do swap "$file" > "$file.new" && mv "$file.new" "$file"; done
	build="$work/g/$name.campbuild"
	{ [ -z "$(tail -c 1 "$build")" ] || echo; printf '%s\n' "$flags"; } >> "$build"
fi
case "$mode" in
	*"expected output"*)
		printf -- '--artifact exec\n' >> "$build"
		( cd "$(dirname "$build")" && "$tool" run --quiet "$(basename "$build")" > "$work/out.txt" 2> "$work/err.txt"; echo "ERRORLEVEL $?" >> "$work/out.txt" )
		cat "$work/err.txt" "$work/out.txt" > "$work/actual.txt"
		if diff -u <(cat "$expected"; [ -z "$(tail -c 1 "$expected")" ] || echo) "$work/actual.txt" > "$work/diff.txt"; then
			echo "bootstrap-golden: $name: the bootstrap's output equals the expected file"
		else
			echo "bootstrap-golden: $name: the bootstrap's output differs from the expected file:"; head -60 "$work/diff.txt"
		fi ;;
	*"expected errors"*)
		( cd "$(dirname "$build")" && "$tool" build --quiet "$(basename "$build")" 2>&1 | sed "s#$work/##" ) > "$work/diagnostics.txt"
		echo "bootstrap-golden: $name: the bootstrap's diagnostics (file, line, column and message; the expected file follows):"
		if grep -qE 'error|failed' "$work/diagnostics.txt"; then grep -E 'error|failed' "$work/diagnostics.txt" | cut -c1-220 | head -40; else head -15 "$work/diagnostics.txt" | cut -c1-220; fi
		echo "--- expected:"; grep -E 'error' "$expected" | cut -c1-220 | head -40 ;;
	*) echo "bootstrap-golden: $name: mode '$mode' has no bootstrap check here (tokens, cst and api goldens have no oracle)" ;;
esac
