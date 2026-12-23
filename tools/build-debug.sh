#!/usr/bin/env bash
# Builds the Debug profile of beta's modules with the pinned compiler: the everyday build loop.
#
#   tools/build-debug.sh                build every module, then the Debug compiler's standard library
#   tools/build-debug.sh camp-core campc build only the named modules, in dependency order
#   tools/build-debug.sh --plan         print the module order and stop
#
# `campc` is copied to projects/camp-compiler/bin/campc and stamped (tools/stamp-compiler.sh). The standard library is
# built with that compiler to projects/std-lib/bin/std.wir, and a campc.ini beside each Debug compiler names it, so the
# Debug compiler finds its library with no CAMP_HOME. Nothing is written outside projects/*/bin. Test builds stay with
# tools/run-tests.sh. tools/build-release.sh is the promotion to bin/ and lib/.
#
# The pinned compiler (TESTING.md section 7) is the first of: CAMP_BOOTSTRAP_TOOL, the first line of local/bootstrap-tool, campc on the path.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
plan=(camp-core camp-syntax camp-build camp-target camp-workspace campc camp-lsp camp-lsp-main camp-dap camp-dap-main wstn-core std-lib)
if [ "${1:-}" = "--plan" ]; then
	printf '%s\n' "${plan[@]}"
	exit 0
fi
selected=("$@")
[ "${#selected[@]}" -ne 0 ] || selected=("${plan[@]}")
for name in "${selected[@]}"; do
	known=0
	for candidate in "${plan[@]}"; do [ "$candidate" = "$name" ] && known=1; done
	[ "$known" -eq 1 ] || { echo "build-debug: unknown module '$name'; the modules are: ${plan[*]}" >&2; exit 2; }
done
wanted() {
	local name
	for name in "${selected[@]}"; do [ "$name" = "$1" ] && return 0; done
	return 1
}

tool="${CAMP_BOOTSTRAP_TOOL:-}"
[ -n "$tool" ] || { [ -f "$repo_root/local/bootstrap-tool" ] && tool="$(head -n 1 "$repo_root/local/bootstrap-tool")"; }
[ -n "$tool" ] || tool="$(command -v campc 2> /dev/null || true)"
[ -x "$tool" ] || { echo "build-debug: no pinned compiler (set CAMP_BOOTSTRAP_TOOL, or write its path in local/bootstrap-tool; TESTING.md section 7)" >&2; exit 2; }

modules="$repo_root/projects/camp-compiler/modules"
source "$repo_root/tools/native-target.sh"
target="$(native_target_options "$tool")"
source "$repo_root/tools/camp-runtime.sh"
! wanted campc || remove_copied_camp_runtime "$repo_root/projects/camp-compiler/bin" DEBUG
for name in "${plan[@]}"; do
	wanted "$name" || continue
	case "$name" in
		std-lib) continue ;;
		wstn-core) directory="$repo_root/projects/wstn-waystone/modules/wstn-core" ;;
		*) directory="$modules/$name" ;;
	esac
	echo "build-debug: $name"
	# Only the executables are built for the host: a Fresh compiler cannot build a library's build file natively on its
	# own, so a library named here is checked to WIR, and its native code is built with the programs that use it.
	options=''
	! grep -q '^--artifact exec' "$directory/$name.campbuild" || options="$target"
	(cd "$directory" && "$tool" build "$name.campbuild" $options)
done

compiler_bin="$repo_root/projects/camp-compiler/bin"
debug_compiler() {
	local candidate artifact=''
	while IFS= read -r -d '' candidate; do
		case "$candidate" in *_TEST/*|*_COVER/*|*_RELEASE/*) continue ;; esac
		if [ -z "$artifact" ] || [ "$candidate" -nt "$artifact" ]; then artifact="$candidate"; fi
	done < <(find "$compiler_bin" -mindepth 2 -maxdepth 2 -type f \( -name campc -o -name campc.exe \) -print0)
	printf '%s' "$artifact"
}
write_ini() {
	# $1 is a Debug compiler and $2 the image path relative to the folder of the ini file written beside it.
	printf '; Written by tools/build-debug.sh. Paths are relative to this file.\n[std]\nwir = %s\n' "$2" > "$(dirname "$1")/campc.ini"
}

if wanted campc || wanted std-lib; then
	artifact="$(debug_compiler)"
	[ -n "$artifact" ] || { echo "build-debug: no Debug campc under $compiler_bin; build the campc module first" >&2; exit 1; }
	case "$artifact" in *.exe) name='campc.exe' ;; *) name='campc' ;; esac
	if wanted campc; then
		copy_camp_runtime "$repo_root" "$artifact" "$compiler_bin"
		cp "$artifact" "$compiler_bin/$name"
		relocate_camp_runtime "$artifact" "$compiler_bin/$name"
		"$repo_root/tools/stamp-compiler.sh" "$compiler_bin/$name"
		"$repo_root/tools/stamp-compiler.sh" "$artifact"
	fi
	if wanted std-lib; then
		echo "build-debug: std-lib"
		mkdir -p "$repo_root/projects/std-lib/bin"
		(cd "$repo_root/projects/std-lib" && env -u CAMP_HOME "$compiler_bin/$name" build std-lib.campbuild -o bin/std.wir)
	fi
	write_ini "$compiler_bin/$name" ../../std-lib/bin/std.wir
	write_ini "$artifact" ../../../std-lib/bin/std.wir
fi
joined=''
for name in "${selected[@]}"; do joined="$joined${joined:+,}\"$name\""; done
printf '{"result":"passed","role":"build-debug","modules":[%s]}\n' "$joined"
