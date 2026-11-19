#!/usr/bin/env bash
# Runs the `campc test` parity fixtures through beta's `campc` and through the bootstrap named by
# CAMP_BOOTSTRAP_TOOL and compares what a consumer reads: the text on stdout and stderr, the exit status, and the
# parsed manifest and results JSON (durations excepted). Each fixture directory holds one `.campbuild`, its sources
# and `cases.txt`, one run per line (the arguments after `test PROJECT`; `-` is a run with none).
#
# Environment:
#   CAMPC                 beta's executable (default: the Release build under projects/camp-compiler/bin/)
#   CAMP_BOOTSTRAP_TOOL   the bootstrap `campc` (required)
#   FIXTURES              space-separated fixture names (default: every fixture)
#   PARITY_INCLUDE_PENDING  set to 1 to run the cases listed in a fixture's `windows-pending.txt` on Windows too
#
# A fixture may hold `windows-pending.txt`, whole case lines from `cases.txt`, that are left out of the run on Windows
# until the bootstrap fix named in the file's `#` comment is in a Release. They are counted as pending, not as passed.
#
# The intended differences are listed in projects/camp-compiler/modules/camp-cli/README.md ("Test command parity").
# Exit status: 0 when every run matches, 1 on any mismatch, 2 on misuse.
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
if [ -z "${CAMP_HOME:-}" ]; then
	export CAMP_HOME="$repo_root/tmp/cli-parity-home"
	mkdir -p "$CAMP_HOME/lib"
	ln -sfn "$repo_root/projects/std-lib" "$CAMP_HOME/lib/std"
fi
beta_home="$CAMP_HOME"
campc="${CAMPC:-}"
if [ -z "$campc" ]; then
	for candidate in "$repo_root"/projects/camp-compiler/bin/*_RELEASE/campc "$repo_root"/projects/camp-compiler/bin/*_RELEASE/campc.exe; do
		[ -x "$candidate" ] && campc="$candidate" && break
	done
fi
bootstrap="${CAMP_BOOTSTRAP_TOOL:-}"
if [ -z "$campc" ] || [ ! -x "$campc" ] || [ -z "$bootstrap" ] || [ ! -x "$bootstrap" ]; then
	echo "set CAMPC and CAMP_BOOTSTRAP_TOOL to executables" >&2
	exit 2
fi
fixtures_root="$repo_root/tools/test-parity-fixtures"
selected="${FIXTURES:-$(ls "$fixtures_root")}"
work="$(mktemp -d "${TMPDIR:-/tmp}/campc-test-parity.XXXXXX")"
trap 'rm -rf "$work"' EXIT

passed=0
failed=0
pending=0
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) windows_host=1 ;; *) windows_host=0 ;; esac

# run_one <label> <tool> <fixture> <arguments...>: runs one case in a fresh copy of the fixture; the output lands in $work/<label>.
run_one() {
	local label="$1" tool="$2" fixture="$3"
	shift 3
	local dir="$work/$label"
	rm -rf "$dir"
	mkdir -p "$dir"
	cp -R "$fixtures_root/$fixture/." "$dir/"
	local build
	build="$(ls "$dir"/*.campbuild | head -1)"
	local status=0
	# A plain run writes the manifest and results files into the tool's default artifact directory (`bin/*_TEST/`
	# beside the build file; the directory names differ by design, the files must not). A `--list` run writes its
	# manifest only into the directory named by `--test-output-dir`.
	local outarg=() listed=0 argument
	for argument in "$@"; do
		if [ "$argument" = "--list" ]; then listed=1; fi
	done
	if [ "$listed" = 1 ]; then outarg=(--test-output-dir "$dir/out"); fi
	# The bootstrap must not see beta's library root, and beta needs it.
	if [ "$tool" = "$bootstrap" ]; then
		(cd "$dir" && env -u CAMP_HOME "$tool" test "$(basename "$build")" "$@" ${outarg[@]+"${outarg[@]}"} >"$dir/stdout.txt" 2>"$dir/stderr.txt") || status=$?
	else
		(cd "$dir" && CAMP_HOME="$beta_home" "$tool" test "$(basename "$build")" "$@" ${outarg[@]+"${outarg[@]}"} >"$dir/stdout.txt" 2>"$dir/stderr.txt") || status=$?
	fi
	echo "$status" >"$dir/status.txt"
	if [ "$listed" = 0 ]; then
		mkdir -p "$dir/out"
		local written
		for written in "$dir"/bin/*_TEST/*.camp-test-manifest.json "$dir"/bin/*_TEST/*.camp-test-results.json; do
			if [ -e "$written" ]; then cp "$written" "$dir/out/"; fi
		done
	fi
}

# normalize <dir>: writes the parsed JSON of every result file, without the measured durations, next to it.
normalize() {
	python3 - "$1" <<'EOF'
import glob, json, os, sys
root = sys.argv[1]
def scrub(value):
    if isinstance(value, dict):
        return {k: scrub(v) for k, v in value.items() if k != "durationMs"}
    if isinstance(value, list):
        return [scrub(v) for v in value]
    return value
for path in sorted(glob.glob(os.path.join(root, "out", "*.json"))):
    # Result files are UTF-8 (or ASCII with escapes); Python's default would be the Windows locale code page.
    with open(path, encoding="utf-8") as handle:
        data = scrub(json.load(handle))
    with open(path + ".norm", "w", encoding="utf-8") as handle:
        json.dump(data, handle, indent=1, sort_keys=True)
EOF
}

for fixture in $selected; do
	[ -f "$fixtures_root/$fixture/cases.txt" ] || continue
	number=0
	while IFS= read -r line || [ -n "$line" ]; do
		case "$line" in ''|'#'*) continue ;; esac
		number=$((number + 1))
		if [ "$windows_host" = 1 ] && [ "${PARITY_INCLUDE_PENDING:-0}" != 1 ] && [ -f "$fixtures_root/$fixture/windows-pending.txt" ] && \
			grep -v '^#' "$fixtures_root/$fixture/windows-pending.txt" | grep -qxF -- "$line"; then
			echo "PENDING $fixture [$line] (windows-pending.txt)"
			pending=$((pending + 1))
			continue
		fi
		args=()
		if [ "$line" != "-" ]; then
			# shellcheck disable=SC2206
			set -f; args=($line); set +f
		fi
		run_one "$fixture-$number-beta" "$campc" "$fixture" ${args[@]+"${args[@]}"}
		run_one "$fixture-$number-boot" "$bootstrap" "$fixture" ${args[@]+"${args[@]}"}
		# Rejection fixtures compare the rejected construct and failure exit, since compiler diagnostics differ.
		# Each executable must report the named cause, produce no test output and exit 1.
		if [ -f "$fixtures_root/$fixture/rejection.txt" ]; then
			ok=1
			rejection="$(cat "$fixtures_root/$fixture/rejection.txt")"
			for label in beta boot; do
				dir="$work/$fixture-$number-$label"
				if [ "$(cat "$dir/status.txt")" != 1 ] || [ -s "$dir/stdout.txt" ] || \
					! grep -qiF "$rejection" "$dir/stderr.txt"; then
					ok=0
					echo "MISMATCH $fixture [$line] $label: expected rejection of $rejection"
					cat "$dir/stderr.txt"
				fi
			done
			if [ "$ok" = 1 ]; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
			continue
		fi
		normalize "$work/$fixture-$number-beta"
		normalize "$work/$fixture-$number-boot"
		ok=1
		for part in stdout.txt stderr.txt status.txt; do
			if ! diff -u "$work/$fixture-$number-boot/$part" "$work/$fixture-$number-beta/$part" >"$work/diff.txt"; then
				ok=0
				echo "MISMATCH $fixture [$line] $part (bootstrap vs beta)"
				head -40 "$work/diff.txt"
			fi
		done
		for norm in "$work/$fixture-$number-boot"/out/*.json.norm; do
			[ -e "$norm" ] || continue
			other="$work/$fixture-$number-beta/out/$(basename "$norm")"
			if [ ! -e "$other" ] || ! diff -u "$norm" "$other" >"$work/diff.txt"; then
				ok=0
				echo "MISMATCH $fixture [$line] $(basename "$norm" .norm) (bootstrap vs beta)"
				head -60 "$work/diff.txt" 2>/dev/null || true
			fi
		done
		if [ "$ok" = 1 ]; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
	done <"$fixtures_root/$fixture/cases.txt"
done

echo "{\"result\":\"$([ "$failed" = 0 ] && echo passed || echo failed)\",\"role\":\"test-parity\",\"passed\":$passed,\"failed\":$failed,\"pending\":$pending}"
[ "$failed" = 0 ]
