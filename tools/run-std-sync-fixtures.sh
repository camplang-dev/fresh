#!/usr/bin/env bash
# Exercises sync-std-lib.sh against generated fixture libraries: update, check, a missing source, a hand-edited
# synchronized file, an added and a removed source file, and the excluded bootstrap-only files.
set -uo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
sync="$repo_root/tools/sync-std-lib.sh"
scratch="$repo_root/tmp/run-std-sync-fixtures"
mkdir -p "$scratch" || exit 2
work="$(mktemp -d "$scratch/run.XXXXXX")" || exit 2
trap 'rm -rf "$work"' EXIT
failures=0

expect() { # name expected-status command...
	local name="$1" want="$2" out status
	shift 2
	out="$("$@" 2>&1)"; status=$?
	if [ "$status" -ne "$want" ]; then
		echo "FAIL $name: status $status, expected $want"; echo "$out" | sed 's/^/    /'; failures=$((failures + 1))
	fi
	last_output="$out"
}
expect_text() { # name pattern
	if ! printf '%s\n' "$last_output" | grep -q -e "$2"; then
		echo "FAIL $1: output lacks '$2'"; echo "$last_output" | sed 's/^/    /'; failures=$((failures + 1))
	fi
}

make_source() { # dir
	mkdir -p "$1/src" "$1/tests" "$1/native"
	printf -- '--name std\nsrc/*.camp\ntests/*.camp\n@?std-bootstrap.campbuild\n@?std-beta.campbuild\n' > "$1/std.campbuild"
	printf '@?native\n' > "$1/std-bootstrap.campbuild"
	printf 'namespace Std;\r\nint one() => 1;\n' > "$1/src/one.camp"
	printf 'namespace Std;\nint two() => 2;\n' > "$1/src/two.camp"
	printf 'requires (TEST_MODULE);\n' > "$1/tests/one_tests.camp"
	printf 'int helper(void) { return 0; }\n' > "$1/native/helper.c"
}
make_target() { # dir
	mkdir -p "$1/src" "$1/tests"
	printf 'beta only\n' > "$1/std-beta.campbuild"
	printf 'readme\n' > "$1/README.md"
	printf 'int old(void);\n' > "$1/src/old.c"
	printf 'int old(void);\n' > "$1/src/old.h"
}

src="$work/source"; tgt="$work/target"; make_source "$src"; make_target "$tgt"
v='v0.0.0-fixture'

expect 'check before the first sync reports differences' 1 "$sync" --check --source "$src" --target "$tgt" --version "$v"
expect_text 'check before the first sync' 'STDSYNC010 missing-in-copy src/one.camp'
expect_text 'check before the first sync' 'STDSYNC011 extra-in-copy src/old.c'

expect 'first update' 0 "$sync" --source "$src" --target "$tgt" --version "$v"
expect 'update copies byte-identical files' 0 cmp "$src/src/one.camp" "$tgt/src/one.camp"
expect 'update maps the main build file' 0 cmp "$src/std.campbuild" "$tgt/std-lib.campbuild"
[ ! -e "$tgt/src/old.c" ] && [ ! -e "$tgt/src/old.h" ] || { echo "FAIL update leaves retained C files"; failures=$((failures + 1)); }
[ ! -e "$tgt/std-bootstrap.campbuild" ] && [ ! -e "$tgt/native" ] || { echo "FAIL update copied bootstrap-only files"; failures=$((failures + 1)); }
[ "$(cat "$tgt/std-beta.campbuild")" = 'beta only' ] && [ "$(cat "$tgt/README.md")" = readme ] || { echo "FAIL update touched beta-only files"; failures=$((failures + 1)); }
grep -q "^bootstrap-version $v\$" "$tgt/std-sync.stamp" || { echo "FAIL stamp lacks the version"; failures=$((failures + 1)); }
if grep -q -e '/' -e '\\' <(grep -v -e '^#' -e '^bootstrap-version' "$tgt/std-sync.stamp" | awk -F '  ' '{ print $2 }' | grep -v -e '^src/' -e '^tests/'); then
	echo "FAIL stamp holds a path outside the library"; failures=$((failures + 1))
fi

expect 'check after sync' 0 "$sync" --check --source "$src" --target "$tgt" --version "$v"
expect 'verify after sync needs no source' 0 env -u CAMP_BOOTSTRAP_TOOL "$sync" --verify --target "$tgt"

printf 'edited\n' >> "$tgt/src/one.camp"
expect 'verify rejects a hand-edited file' 1 "$sync" --verify --target "$tgt"
expect_text 'hand edit' 'STDSYNC012 differs src/one.camp'
expect 'check reports a hand-edited file' 1 "$sync" --check --source "$src" --target "$tgt" --version "$v"
expect 'update repairs a hand-edited file' 0 "$sync" --source "$src" --target "$tgt" --version "$v"
expect 'verify after repair' 0 "$sync" --verify --target "$tgt"

printf 'x\n' > "$tgt/src/extra.camp"
expect 'verify rejects an added target file' 1 "$sync" --verify --target "$tgt"
expect_text 'added target file' 'STDSYNC011 extra-in-copy src/extra.camp'
expect 'update removes an added target file' 0 "$sync" --source "$src" --target "$tgt" --version "$v"
[ ! -e "$tgt/src/extra.camp" ] || { echo "FAIL update kept an extra file"; failures=$((failures + 1)); }

rm "$tgt/src/two.camp"
expect 'verify rejects a removed target file' 1 "$sync" --verify --target "$tgt"
expect_text 'removed target file' 'STDSYNC010 missing-in-copy src/two.camp'
"$sync" --source "$src" --target "$tgt" --version "$v" >/dev/null

printf 'namespace Std;\nint three() => 3;\n' > "$src/src/three.camp"
expect 'check reports an added source file' 1 "$sync" --check --source "$src" --target "$tgt" --version "$v"
expect_text 'added source file' 'STDSYNC010 missing-in-copy src/three.camp'
expect 'update copies an added source file' 0 "$sync" --source "$src" --target "$tgt" --version "$v"
rm "$src/src/two.camp"
expect 'check reports a removed source file' 1 "$sync" --check --source "$src" --target "$tgt" --version "$v"
expect_text 'removed source file' 'STDSYNC011 extra-in-copy src/two.camp'
expect 'update drops a removed source file' 0 "$sync" --source "$src" --target "$tgt" --version "$v"
[ ! -e "$tgt/src/two.camp" ] || { echo "FAIL update kept a removed source file"; failures=$((failures + 1)); }

expect 'a missing source is an error' 2 "$sync" --check --source "$work/nowhere" --target "$tgt" --version "$v"
expect_text 'missing source' 'STDSYNC004 missing-source'
expect 'a missing target is an error' 2 "$sync" --verify --target "$work/nowhere"
expect 'an unknown source layout is an error' 2 "$sync" --check --source "$tgt" --target "$tgt" --version "$v"

if [ "$failures" -ne 0 ]; then
	echo "std-sync fixtures: $failures failure(s)" >&2
	exit 1
fi
echo "std-sync fixtures: passed"
