#!/usr/bin/env bash
# The one entry point for beta's tests (TESTING.md section 7). It always prints the `campc test` command it ran, so the
# run can be repeated by hand, and ends with one line per group plus a summary to paste into a commit or a ticket.
#
#   tools/run-tests.sh golden 12              one golden group
#   tools/run-tests.sh golden 12-1-26         one golden (a longer ID selects one cross-module golden too)
#   tools/run-tests.sh scenario cli/03        one scenario group
#   tools/run-tests.sh scenario cli-03-07     one scenario
#   tools/run-tests.sh module camp-semantics  one module's unit tests
#   tools/run-tests.sh changed                unit tests of the modules changed since HEAD (never the golden suite)
#   tools/run-tests.sh c-clients              the C clients of the Camp and Waystone public headers, strict C99
#   tools/run-tests.sh x86                    the 32-bit Windows runtime tests (Windows only, through run-tests.ps1)
#   tools/run-tests.sh cross [CAMPC]          Bootstrap still builds Fresh (tools/cross-compile-check.sh)
#   tools/run-tests.sh gate                   everything this host runs; only when steering asks
#
# The golden suite, camp-scenarios, language-server, standard-library and test-support tests use the installed Fresh
# compiler.
# Other unit tests use the build compiler (TESTING.md section 7) from CAMP_BOOTSTRAP_TOOL, the first line of
# local/bootstrap-tool, or campc on the path. The log of a run is
# tmp/run-tests/LAST.log; `gate` keeps its own log, so a first full run is never repeated for more detail.
set -uo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:-}"
[ -n "$tool" ] || { [ -f "$repo_root/local/bootstrap-tool" ] && tool="$(head -n 1 "$repo_root/local/bootstrap-tool")"; }
[ -n "$tool" ] || tool="$(command -v campc 2> /dev/null || true)"
modules="projects/camp-compiler/modules"
logdir="$repo_root/tmp/run-tests"
mkdir -p "$logdir"
log="$logdir/LAST.log"
: > "$log"
failed_groups=0
passed_lines=()

usage() { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
source "$repo_root/tools/native-target.sh"
need_tool() { [ -x "$tool" ] || { echo "run-tests: no build compiler (set CAMP_BOOTSTRAP_TOOL, or write its path in local/bootstrap-tool; TESTING.md section 7)" >&2; exit 2; }; }

# ensure_target_fixtures DIR: the target-catalog tests load shared libraries built from wstn-target's fixture source, which
# no build step makes. Builds them for the host architecture when they are missing or older than their source, so a
# fresh clone (or a pre-12-21 flat fixture folder) does not make the catalog tests fail or abort.
ensure_target_fixtures() {
	case "$1" in */camp-semantics|*/camp-metadata|*/camp-target|*/wstn-target) ;; *) return 0 ;; esac
	local target="$repo_root/projects/wstn-waystone/modules/wstn-target" arch suffix
	case "$(uname -s):$(uname -m)" in
		Darwin:arm64) arch=arm64; suffix=dylib ;;
		Darwin:*) arch=x64; suffix=dylib ;;
		Linux:x86_64) arch=x64; suffix=so ;;
		*) return 0 ;;
	esac
	local built="$target/bin/fixtures/$arch/camp-catalog.$suffix"
	if [ ! -f "$built" ] || [ "$target/fixtures/target_extension_fixture.c" -nt "$built" ]; then
		echo "+ $target/tools/build-extension-fixtures.sh $arch" | tee -a "$log"
		"$target/tools/build-extension-fixtures.sh" "$arch" >> "$log" 2>&1 || echo "run-tests: could not build the target fixtures" >&2
	fi
}

# campc_test DIR BUILDFILE [campc test options...]: runs one module's tests and records its group lines.
campc_test() {
	local dir="$1" build="$2"
	shift 2
	ensure_target_fixtures "$dir"
	# The library's `std-beta.campbuild` uses the beta's own options, and only the beta compiler ever builds the test
	# support module (through camp-scenarios and camp-lsp), so the installed beta campc runs both suites.
	local builder="$tool"
	local tool="$tool"
	case "$build" in
		std-lib.campbuild|camp-test-support.campbuild) [ -x "$repo_root/bin/campc" ] && tool="$repo_root/bin/campc" ;;
	esac
	# Some wstn-toolchain tests run the Visual Studio tools, and are skipped without them.
	if [ "$build" = wstn-toolchain.campbuild ] && [ "${OS:-}" = Windows_NT ]; then
		if command -v cl.exe > /dev/null 2>&1; then set -- --configure MSVC_AVAILABLE=true "$@"
		else echo "run-tests: cl.exe is not on PATH (no Visual Studio environment); the MSVC tests are skipped" | tee -a "$log"; fi
	fi
	local scenario_compiler=""
	if [ "$dir/$build" = "$modules/camp-testsuite/camp-testsuite.campbuild" ] ||
		[ "$dir/$build" = "$modules/camp-scenarios/camp-scenarios.campbuild" ] ||
		[ "$dir/$build" = "$modules/camp-lsp/camp-lsp.campbuild" ]; then
		tool="$repo_root/bin/campc"
		if [ ! -x "$tool" ] && [ -x "$tool.exe" ]; then tool="$tool.exe"; fi
		if [ ! -x "$tool" ]; then
			echo "run-tests: no installed Fresh compiler at $tool (run tools/build-release.sh)" | tee -a "$log" >&2
			failed_groups=$((failed_groups + 1))
			passed_lines+=("$dir: no installed Fresh compiler")
			return 2
		fi
		set -- --target host --profile RELEASE "$@"
		if [ "$build" = camp-scenarios.campbuild ] || [ "$build" = camp-lsp.campbuild ]; then
			scenario_compiler="$tool"
		fi
	else
		need_tool
		# The build compiler builds WIR by default; unit tests run as native programs.
		[ "$tool" != "$builder" ] || set -- $(native_target_options "$tool") "$@"
	fi
	# Debugger collection tests need the Std image the current tree produces, rather than the test executable's
	# inferred installation. The image belongs to the test scratch and is built by the same compiler as the tests.
	local dap_home=""
	if [ "$build" = camp-dap.campbuild ]; then
		dap_home="$logdir/dap-home"
		mkdir -p "$dap_home/lib/std"
		if ! (cd "$repo_root/projects/std-lib" && env -u CAMP_HOME "$tool" build std-lib.campbuild --profile RELEASE \
			-o "$dap_home/lib/std/std.wir") >> "$log" 2>&1; then
			echo "run-tests: could not build Std for the debugger tests" | tee -a "$log" >&2
			failed_groups=$((failed_groups + 1))
			passed_lines+=("$dir: Std build failed")
			return 1
		fi
	fi
	local out="$logdir/run.$$.txt"
	if [ -n "$dap_home" ]; then
		echo "+ (cd $dir && CAMP_HOME=$dap_home $tool test $build $*)" | tee -a "$log"
		(cd "$repo_root/$dir" && CAMP_HOME="$dap_home" "$tool" test "$build" "$@") > "$out" 2>&1
	elif [ -n "$scenario_compiler" ]; then
		echo "+ (cd $dir && env -u CAMP_HOME CAMP_SCENARIO_COMPILER=$scenario_compiler $tool test $build $*)" | tee -a "$log"
		(cd "$repo_root/$dir" && env -u CAMP_HOME CAMP_SCENARIO_COMPILER="$scenario_compiler" "$tool" test "$build" "$@") > "$out" 2>&1
	else
		echo "+ (cd $dir && env -u CAMP_HOME $tool test $build $*)" | tee -a "$log"
		(cd "$repo_root/$dir" && env -u CAMP_HOME "$tool" test "$build" "$@") > "$out" 2>&1
	fi
	local status=$?
	cat "$out" >> "$log"
	local group_lines
	group_lines="$(grep -E '^(passed|failed): Camp::|^> failed' "$out" || true)"
	if [ -n "$group_lines" ]; then printf '%s\n' "$group_lines"; else grep -E 'error|failed|not found' "$out" | head -20; fi
	local summary
	summary="$(grep -E '^test summary:' "$out" | tail -n 1)"
	[ -n "$summary" ] && echo "$dir: $summary"
	passed_lines+=("$dir ${*:-all}: ${summary:-no summary (status $status)}")
	if [ "$status" -ne 0 ]; then failed_groups=$((failed_groups + 1)); echo "  full output: $log"; fi
	rm -f "$out"
	return "$status"
}

suite="$modules/camp-testsuite"
scenarios="$modules/camp-scenarios"
lsp="$modules/camp-lsp"

summary() {
	echo "--- summary"
	printf '%s\n' "${passed_lines[@]:-}"
	if [ "$failed_groups" -eq 0 ]; then echo "result: passed"; else echo "result: $failed_groups group(s) failed"; fi
	[ "$failed_groups" -eq 0 ]
}

kind_name() { local k="$1"; printf '%s%s' "$(printf '%s' "${k:0:1}" | tr '[:lower:]' '[:upper:]')" "${k:1}"; }

command="${1:-}"
[ -n "$command" ] || usage
shift
case "$command" in
	golden)
		[ $# -eq 1 ] || usage
		case "$1" in
			[0-9][0-9]) campc_test "$suite" camp-testsuite.campbuild --filter "testsuite$1*" ;;
			*) campc_test "$suite" camp-testsuite.campbuild --filter "*/$1*" ;;
		esac
		summary ;;
	scenario)
		[ $# -eq 1 ] || usage
		case "$1" in
			editor/0[234]*) group="${1#*/}"; campc_test "$lsp" camp-lsp.campbuild --filter "scenariosEditor$group*" ;;
			editor-0[234]*) campc_test "$lsp" camp-lsp.campbuild --filter "*/$1*" ;;
			*/*) kind="${1%%/*}"; group="${1#*/}"; campc_test "$scenarios" camp-scenarios.campbuild --filter "scenarios$(kind_name "$kind")$group*" ;;
			editor|editor-|editor-0)
				campc_test "$scenarios" camp-scenarios.campbuild --filter "*/$1*"
				campc_test "$lsp" camp-lsp.campbuild --filter "*/$1*" ;;
			*) campc_test "$scenarios" camp-scenarios.campbuild --filter "*/$1*" ;;
		esac
		summary ;;
	module)
		[ $# -eq 1 ] || usage
		for root in "$modules" projects/wstn-waystone/modules projects; do
			if [ -f "$repo_root/$root/$1/$1.campbuild" ]; then campc_test "$root/$1" "$1.campbuild"; summary; exit $?; fi
		done
		echo "run-tests: no module named $1" >&2; exit 2 ;;
	changed)
		need_tool
		changed="$( (git -C "$repo_root" diff --name-only HEAD; git -C "$repo_root" ls-files --others --exclude-standard) | sort -u)"
		found=0
		for dir in $(printf '%s\n' "$changed" | sed -n 's#^\(projects/[^/]*/modules/[^/]*\)/.*#\1#p; s#^\(projects/[^/]*\)/\(src\|tests\)/.*#\1#p' | sort -u); do
			name="$(basename "$dir")"
			case "$name" in camp-testsuite|camp-scenarios) continue ;; esac
			[ -f "$repo_root/$dir/$name.campbuild" ] || continue
			[ -d "$repo_root/$dir/tests" ] || continue
			found=1
			campc_test "$dir" "$name.campbuild"
		done
		[ "$found" -eq 1 ] || echo "run-tests: no module with unit tests changed since HEAD"
		echo "(the golden suite is never part of 'changed'; add the groups your change concerns)"
		summary ;;
	c-clients)
		# Builds the Camp and Waystone shared libraries with the installed Fresh compiler, the one the other Fresh suites use,
		# then compiles and runs the maintained C clients of their public headers with -std=c99 -pedantic-errors -Wall -Wextra -Werror and both headers (test_clients.py). Unix hosts only.
		case "$(uname -s)" in Darwin|Linux) ;; *) echo "run-tests: c-clients is skipped on $(uname -s)"; exit 0 ;; esac
		fresh="$repo_root/bin/campc"
		[ -x "$fresh" ] || { echo "run-tests: no installed Fresh compiler at $fresh (run tools/build-release.sh)" >&2; exit 2; }
		std_image="$repo_root/lib/std/std.wir"
		[ -f "$std_image" ] || { echo "run-tests: no installed standard-library image at $std_image (run tools/build-release.sh)" >&2; exit 2; }
		echo "+ build camp-lib and wstn-lib (shared, RELEASE), then test_clients.py $fresh" | tee -a "$log"
		clients_ok=1
		for build in "$modules/camp-lib/camp-lib.campbuild" "projects/wstn-waystone/modules/wstn-lib/wstn-lib.campbuild"; do
			(cd "$repo_root/$(dirname "$build")" && env -u CAMP_HOME "$fresh" build "$(basename "$build")" --target host --profile RELEASE) >> "$log" 2>&1 || clients_ok=0
		done
		if [ "$clients_ok" -eq 1 ]; then
			camp_dist="$(ls -d "$repo_root"/projects/camp-compiler/bin/lib/*_shared_RELEASE | head -n 1)"
			waystone_dist="$(ls -d "$repo_root"/projects/wstn-waystone/bin/lib/*_shared_RELEASE | head -n 1)"
			# No bytecode cache beside the clients: build-release.sh refuses a tree with untracked files.
			PYTHONDONTWRITEBYTECODE=1 python3 "$repo_root/$modules/camp-lib/clients/test_clients.py" \
				"$fresh" "$camp_dist" "$waystone_dist" --stdlib "$std_image" >> "$log" 2>&1 || clients_ok=0
		fi
		if [ "$clients_ok" -eq 1 ]; then
			passed_lines+=("c-clients: passed")
		else
			passed_lines+=("c-clients: FAILED"); failed_groups=$((failed_groups + 1)); echo "  full output: $log"
		fi
		summary ;;
	x86)
		case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) ;; *) echo "run-tests: the 32-bit tests are skipped (they run on Windows)"; exit 0 ;; esac
		need_tool
		# One implementation: the PowerShell twin builds the fixtures and finds the 32-bit tools.
		CAMP_BOOTSTRAP_TOOL="$(cygpath -w "$tool")" exec powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$repo_root/tools/run-tests.ps1")" x86 ;;
	cross)
		[ $# -le 1 ] || usage
		exec "$repo_root/tools/cross-compile-check.sh" "$@" ;;
	gate)
		need_tool
		log="$logdir/gate-$(date +%Y%m%d-%H%M%S).log"
		: > "$log"
		echo "gate log: $log"
		step() { # step NAME COMMAND...
			local name="$1"; shift
			echo "+ $*" | tee -a "$log"
			if "$@" >> "$log" 2>&1; then echo "$name: passed"; passed_lines+=("$name: passed"); else echo "$name: FAILED"; passed_lines+=("$name: FAILED"); failed_groups=$((failed_groups + 1)); fi
		}
		# validations, then the fixture scripts
		step validate "$repo_root/tools/validate.sh"
		step structure-fixtures "$repo_root/tools/run-structure-fixtures.sh"
		step portability-fixtures "$repo_root/tools/run-portability-fixtures.sh"
		step cross-compile "$repo_root/tools/cross-compile-check.sh"
		# unit tests of every module that has some, then the goldens and the scenarios
		for dir in "$repo_root"/$modules/*/ "$repo_root"/projects/wstn-waystone/modules/*/ "$repo_root"/projects/ext-*/ "$repo_root"/projects/std-lib/; do
			name="$(basename "$dir")"; rel="${dir#"$repo_root"/}"; rel="${rel%/}"
			case "$name" in camp-testsuite|camp-scenarios) continue ;; esac
			[ -d "$dir/tests" ] || continue
			build="$name.campbuild"; [ -f "$dir/$build" ] || continue
			campc_test "$rel" "$build" > /dev/null
		done
		campc_test "$suite" camp-testsuite.campbuild
		campc_test "$scenarios" camp-scenarios.campbuild
		case "$(uname -s)" in
			Darwin|Linux) step c-clients "$repo_root/tools/run-tests.sh" c-clients ;;
			MINGW*|MSYS*|CYGWIN*) step x86 "$repo_root/tools/run-tests.sh" x86 ;;
		esac
		summary ;;
	*) usage ;;
esac
