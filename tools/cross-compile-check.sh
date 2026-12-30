#!/usr/bin/env bash
# Checks that Bootstrap still builds Fresh and the shared standard library (TESTING.md section 7). It builds the
# committed tree in a scratch copy under tmp/cross-compile, so nothing installed or built here is touched.
#
#   tools/cross-compile-check.sh [BOOTSTRAP_CAMPC]
#
# The Bootstrap compiler is the argument, else CAMP_CROSS_TOOL. There is no default: Camp installs into the folder that
# Bootstrap used. It must be v0.15.0-preview.1 or later. The shared library is its sources built with Bootstrap's own
# build inputs (std-bootstrap.campbuild and native/), taken from that installation; the library's tests are not built.
# Fresh is built with that library, not with Bootstrap's: the programs are built by a copy of the installation, in the
# scratch folder, whose lib/std is the prepared one. The installation that the caller names is only read.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
source "$repo_root/tools/native-target.sh"
tool="${1:-${CAMP_CROSS_TOOL:-}}"
[ -n "$tool" ] || { echo "cross-compile-check: name the Bootstrap compiler: pass its path, or set CAMP_CROSS_TOOL" >&2; exit 2; }
tool="${tool//\\//}" # a Windows path
[ -x "$tool" ] || [ ! -x "$tool.exe" ] || tool="$tool.exe"
[ -x "$tool" ] && [ ! -d "$tool" ] || { echo "cross-compile-check: no Bootstrap compiler at $tool (pass its path, or set CAMP_CROSS_TOOL)" >&2; exit 2; }
[ -z "$(native_target_options "$tool")" ] || { echo "cross-compile-check: $tool is a Fresh compiler, not Bootstrap" >&2; exit 2; }
bootstrap_home="$(CDPATH= cd -- "$(dirname -- "$tool")/.." && pwd)"
bootstrap_std="$bootstrap_home/lib/std"
[ -f "$bootstrap_std/std-bootstrap.campbuild" ] && [ -d "$bootstrap_std/native" ] || { echo "cross-compile-check: no Bootstrap standard library at $bootstrap_std" >&2; exit 2; }

[ -z "$(git -C "$repo_root" status --porcelain -- projects)" ] || echo "cross-compile-check: note: uncommitted changes under projects/ are not checked"
scratch="$repo_root/tmp/cross-compile"
rm -rf "$scratch"
mkdir -p "$scratch/tree"
git -C "$repo_root" archive HEAD projects | tar -xf - -C "$scratch/tree"
echo "cross-compile-check: $("$tool" --version | head -n 1) on $(git -C "$repo_root" rev-parse --short HEAD)"

std="$scratch/tree/projects/std-lib"
rm "$std/std-beta.campbuild"
cp "$bootstrap_std/std-bootstrap.campbuild" "$std/"
cp -R "$bootstrap_std/native" "$std/native"
grep -v -e '^tests/' -e 'std-beta' "$std/std-lib.campbuild" > "$std/cross.campbuild"

# The copy of the installation: what it reads from its home, without its library and caches.
home="$scratch/bootstrap"
mkdir -p "$home/bin" "$home/lib/std"
cp -RL "$bootstrap_home/bin/." "$home/bin/"
cp -RL "$bootstrap_home/targets" "$home/targets"
for defaults in base.campbuild global.campbuild; do
	[ ! -f "$bootstrap_home/$defaults" ] || cp "$bootstrap_home/$defaults" "$home/"
done
cp -R "$std/src" "$std/native" "$std/std-bootstrap.campbuild" "$home/lib/std/"
cp "$std/cross.campbuild" "$home/lib/std/std.campbuild"
tool="$home/bin/$(basename -- "$tool")"

failed=0
check() { # check NAME DIRECTORY BUILDFILE
	if (cd "$2" && CAMP_HOME="$home" "$tool" build "$3" --profile RELEASE) > "$scratch/$1.log" 2>&1; then
		echo "cross-compile-check: $1: passed"
	else
		echo "cross-compile-check: $1: FAILED ($scratch/$1.log)"
		grep -m 10 -E 'error' "$scratch/$1.log" || true # a log without that word must not end the run
		failed=1
	fi
}
modules="$scratch/tree/projects/camp-compiler/modules"
# The library first: the programs are built with it.
check std "$std" cross.campbuild
check campc "$modules/campc" campc.campbuild
check camp-lsp "$modules/camp-lsp-main" camp-lsp-main.campbuild
check camp-dap "$modules/camp-dap-main" camp-dap-main.campbuild
[ "$failed" -eq 0 ] && echo "cross-compile-check: passed" || { echo "cross-compile-check: FAILED" >&2; exit 1; }
