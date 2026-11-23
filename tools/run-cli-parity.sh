#!/usr/bin/env bash
# Runs camp-testsuite output goldens through the installed `campc run` executable and compares each
# result with the golden's expected file: the program's log lines (stderr) and `ERRORLEVEL <exit>`.
#
# Environment:
#   CAMPC       the executable to run (default: the Release build under projects/camp-compiler/bin/)
#   PER_GROUP   goldens to run per group folder: a number (default 1) or `all`
#   GROUPS_ONLY space-separated group prefixes (for example "01 05"); default every group
#
# Exit status: 0 when every selected golden matches, 1 on any mismatch, 2 on misuse.
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
campc="${CAMPC:-}"
if [ -z "$campc" ]; then
	for candidate in "$repo_root"/projects/camp-compiler/bin/*_RELEASE/campc "$repo_root"/projects/camp-compiler/bin/*_RELEASE/campc.exe; do
		[ -x "$candidate" ] && campc="$candidate" && break
	done
fi
goldens="$repo_root/projects/camp-compiler/modules/camp-testsuite/goldens"

# The implicit `std` reference loads `lib/std/std.wir` below `CAMP_HOME`; unless the caller chose a root, use a scratch root
# whose image this checkout's library is built into by the compiler under test, again when that compiler is newer.
if [ -z "${CAMP_HOME:-}" ]; then
	export CAMP_HOME="$repo_root/tmp/cli-parity-home"
	mkdir -p "$CAMP_HOME/lib/std"
	if [ -x "$campc" ] && { [ ! -f "$CAMP_HOME/lib/std/std.wir" ] || [ "$campc" -nt "$CAMP_HOME/lib/std/std.wir" ]; }; then
		(cd "$repo_root/projects/std-lib" && "$campc" build std-lib.campbuild -o "$CAMP_HOME/lib/std/std.wir") >&2 \
			|| { echo "cannot build the standard library image with $campc" >&2; exit 2; }
	fi
fi

# The default binary is the installed Release build, which `tools/build.sh` does not refresh (it installs
# the default profile). Refuse to report parity for a binary older than the source it should reflect.
if [ -z "${CAMPC:-}" ] && [ -n "$campc" ] && [ -x "$campc" ]; then
	while IFS= read -r newer; do
		if [ -n "$(git -C "$repo_root" ls-files -- "$newer" 2>/dev/null)" ]; then
			echo "stale campc: $campc is older than the tracked source ${newer#"$repo_root"/}." >&2
			echo "Rebuild the Release profile (camp-cli and the modules it needs, with the bootstrap's --profile RELEASE) or set CAMPC." >&2
			exit 2
		fi
	done < <(find "$repo_root/projects/camp-compiler/modules" -name '*.camp' -newer "$campc" 2>/dev/null)
fi
per_group="${PER_GROUP:-1}"
groups_only="${GROUPS_ONLY:-}"

if [ -z "$campc" ] || [ ! -x "$campc" ]; then
	echo "campc not found or not executable: $campc" >&2
	exit 2
fi
case "$per_group" in
	all|[1-9]|[1-9][0-9]*) ;;
	*) echo "PER_GROUP must be a positive number or 'all'" >&2; exit 2 ;;
esac

work="$(mktemp -d "${TMPDIR:-/tmp}/campc-parity.XXXXXX")"
trap 'rm -rf "$work"' EXIT

passed=0
failed=0

# check_golden <root file> <expected file>
check_golden() {
	local root="$1" expected="$2" project="$root" status
	if [ "${root%.campbuild}" = "$root" ]; then
		# A standalone source runs as a one-source executable project; a build file names sources relatively.
		project="$work/standalone.campbuild"
		# The source keeps its own file name: goldens such as 05-2-01 compare the captured `caller(sourcefile)` with it.
		source_name="$(basename "$root")"
		cp "$root" "$work/$source_name"
		# The harness builds every golden with these flags (testsuiteGlobalFlags), so availability goldens need none of their own.
		# Goldens test the language without the standard library, so they opt out of the CLI's implicit `std` reference.
		printf -- '--artifact exec\n--name golden\n--nostdlib\n-d TEST_TRUE=true\n-d TEST_TRUE_2=true\n-d TEST_FALSE=false\n-d TEST_FALSE_2=false\n%s\n' "$source_name" > "$project"
	elif [ "$(basename "$(dirname "$root")")" = "$(basename "${root%.campbuild}")" ]; then
		# A cross-module golden is a folder of projects; it runs from a copy whose build files opt out of `std`.
		local folder_dir folder_name
		folder_dir="$(dirname "$root")"
		folder_name="$(basename "$folder_dir")"
		if [ ! -d "$work/folders/$folder_name" ]; then
			mkdir -p "$work/folders"
			cp -R "$folder_dir" "$work/folders/$folder_name"
			while IFS= read -r file; do
				grep -qx -- '--nostdlib' "$file" || { [ -z "$(tail -c 1 "$file")" ] || echo >> "$file"; echo '--nostdlib' >> "$file"; }
			done < <(find "$work/folders/$folder_name" -name '*.campbuild')
		fi
		project="$work/folders/$folder_name/$folder_name.campbuild"
	else
		# A project golden runs from a copy of its group folder whose build files opt out of the implicit `std` reference.
		local group_dir group_name
		group_dir="$(dirname "$root")"
		group_name="$(basename "$group_dir")"
		if [ ! -d "$work/groups/$group_name" ]; then
			mkdir -p "$work/groups"
			cp -R "$group_dir" "$work/groups/$group_name"
			for file in "$work/groups/$group_name"/*.campbuild; do
				[ -e "$file" ] || continue
				grep -qx -- '--nostdlib' "$file" || { [ -z "$(tail -c 1 "$file")" ] || echo >> "$file"; echo '--nostdlib' >> "$file"; }
			done
		fi
		project="$work/groups/$group_name/$(basename "$root")"
	fi
	set +e
	"$campc" run "$project" > "$work/stdout.txt" 2> "$work/stderr.txt"
	status=$?
	set -e
	{ cat "$work/stderr.txt"; printf 'ERRORLEVEL %s\n' "$status"; } > "$work/actual.txt"
	# The harness ignores a missing final newline in an expected file, so this does too.
	{ cat "$expected"; [ -z "$(tail -c 1 "$expected")" ] || echo; } > "$work/expected.txt"
	if diff -u "$work/expected.txt" "$work/actual.txt" > "$work/diff.txt"; then
		passed=$((passed + 1))
	else
		failed=$((failed + 1))
		echo "MISMATCH ${root#"$goldens"/}" >&2
		head -20 "$work/diff.txt" >&2
	fi
}

# smoke <label> <expected stdout> <expected exit> <expect stderr: yes|no|any> <command...>
smoke() {
	local label="$1" want_out="$2" want_exit="$3" want_err="$4" status
	shift 4
	set +e
	(cd "$work" && "$@" > stdout.txt 2> stderr.txt)
	status=$?
	set -e
	if [ "$(tr -d '\r' < "$work/stdout.txt")" = "$want_out" ] && [ "$status" = "$want_exit" ] \
		&& { [ "$want_err" = any ] || { [ "$want_err" = yes ] && [ -s "$work/stderr.txt" ]; } \
			|| { [ "$want_err" = no ] && [ ! -s "$work/stderr.txt" ]; }; }; then
		passed=$((passed + 1))
	else
		failed=$((failed + 1))
		echo "SMOKE FAILED $label (exit $status, stdout '$(cat "$work/stdout.txt")')" >&2
		head -5 "$work/stderr.txt" >&2
	fi
}

# Hello World through the real standard library (implicit `std` reference), then through a native import, the argument vector, the exit status, a trap, and a WIR file round trip.
mkdir -p "$work/smoke"
printf -- '--artifact exec\n--name stdhello\nstdhello.camp\n' > "$work/smoke/stdhello.campbuild"
printf 'export int main()\n{\n\tConsole.writeLine("HELLO WORLD");\n\treturn 0;\n}\n' > "$work/smoke/stdhello.camp"
printf -- '--artifact exec\n--name hello\n--nostdlib\n--import c\nhello.camp\n' > "$work/smoke/hello.campbuild"
printf '@import("c") @symbol("puts") extern int writeNativeLine(string text);\nexport int main()\n{\n\twriteNativeLine("Hello, World!");\n\treturn 42;\n}\n' > "$work/smoke/hello.camp"
printf -- '--artifact exec\n--name arg\narg.camp\n' > "$work/smoke/arg.campbuild"
printf 'export int main(int value)\n{\n\treturn value + 1;\n}\n' > "$work/smoke/arg.camp"
printf -- '--artifact exec\n--name trap\ntrap.camp\n' > "$work/smoke/trap.campbuild"
printf 'export int main()\n{\n\tint zero = 0;\n\treturn 7 / zero;\n}\n' > "$work/smoke/trap.camp"
smoke std-hello 'HELLO WORLD' 0 no "$campc" run smoke/stdhello.campbuild
smoke hello 'Hello, World!' 42 no "$campc" run smoke/hello.campbuild
smoke arguments '' 7 no "$campc" run smoke/arg.campbuild --arg 6
smoke trap '' 1 yes "$campc" run smoke/trap.campbuild
smoke build-hello '' 0 no "$campc" build -o smoke/hello.wir smoke/hello.campbuild
# A WIR file has no native provider, so the import must trap rather than crash.
smoke run-wir-native '' 1 yes "$campc" run smoke/hello.wir

for group in "$goldens"/*/; do
	name="$(basename "$group")"
	if [ -n "$groups_only" ]; then
		case " $groups_only " in
			*" ${name%%-*} "*) ;;
			*) continue ;;
		esac
	fi
	taken=0
	for root in "$group"*.camp "$group"*.campbuild "$group"[0-9]*/[0-9]*.campbuild; do
		[ -e "$root" ] || continue
		case "$root" in *.skip.camp|*.skip.campbuild) continue ;; esac
		first="$(head -n 1 "$root")"
		case "$first" in
			"//!expected output"|"# //!expected output") ;;
			*) continue ;;
		esac
		stem="${root%.*}"
		[ -f "$stem.expected.txt" ] || continue
		# An `OUTPUT` marker means the golden also records compiler warnings, which the CLI prints in its own shape.
		if grep -qx 'OUTPUT' "$stem.expected.txt"; then continue; fi
		check_golden "$root" "$stem.expected.txt"
		taken=$((taken + 1))
		[ "$per_group" = all ] || [ "$taken" -lt "$per_group" ] || break
	done
done

printf '{"result":"%s","role":"cli-parity","passed":%s,"failed":%s}\n' \
	"$([ "$failed" -eq 0 ] && echo passed || echo failed)" "$passed" "$failed"
[ "$failed" -eq 0 ]
