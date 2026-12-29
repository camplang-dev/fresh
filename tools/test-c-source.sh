#!/usr/bin/env bash
# Checks the C source package as someone who builds from it does, on Linux or macOS; test-c-source.ps1 is the Windows
# twin. It verifies the SHA-256 file beside the archive, unpacks it into an empty folder, builds it with `make` and only
# the system's C toolchain on the path, and then builds campc from a fresh clone with the result.
#
#   tools/test-c-source.sh camp-TAG-c99.tar.gz [MAKE-VARIABLE...]
#
# Make variables reach the package's make, as CC="gcc -m32" does for the 32-bit tools on 64-bit Linux.
# The clone is of the repository this script is in, at the commit that the package names.
set -uo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
archive="${1:-}"
[ -f "$archive" ] || { echo "usage: tools/test-c-source.sh camp-TAG-c99.tar.gz [MAKE-VARIABLE...]" >&2; exit 2; }
shift
archive="$(cd "$(dirname "$archive")" && pwd)/$(basename "$archive")"
package="$(basename "$archive" .tar.gz)"
unset CAMP_HOME

stop() { echo "test-c-source: $*" >&2; exit 1; }

[ -f "$archive.sha256" ] || stop "no $archive.sha256"
if command -v sha256sum > /dev/null 2>&1; then actual="$(sha256sum "$archive" | cut -c1-64)"; else actual="$(shasum -a 256 "$archive" | cut -c1-64)"; fi
[ "$actual" = "$(cut -c1-64 "$archive.sha256")" ] || stop "the archive does not match its .sha256 file"

work="$(mktemp -d "${TMPDIR:-/tmp}/camp-c-source.XXXXXX")" || stop "no temporary folder"
trap 'rm -rf "$work"' EXIT
tar -xzf "$archive" -C "$work" || stop "cannot unpack"
root="$work/$package"
[ -f "$root/src/Makefile" ] && [ -f "$root/VERSION" ] && [ -f "$root/lib/std/std.wir" ] ||
	stop "the archive does not hold a source package in $package"
version="$(sed -n 1p "$root/VERSION")"
commit="$(sed -n 2p "$root/VERSION")"

jobs="$(getconf _NPROCESSORS_ONLN 2> /dev/null || echo 2)"
started=$(date +%s)
(cd "$root/src" && env -i HOME="$work" PATH=/usr/bin:/bin:/usr/sbin:/sbin make -j"$jobs" "$@" > "$work/make.log" 2>&1) ||
	{ tail -30 "$work/make.log" >&2; stop "make failed"; }
echo "test-c-source: built from C in $(( $(date +%s) - started ))s"
# bin/ holds everything that the tools load: nothing is taken from the folders they were built in.
mv "$root/src" "$work/src-built" || stop "cannot move the build folders away"
reported="$("$root/bin/campc" --version)" || stop "the built campc does not run"
[ "$reported" = "v${version#v}+$commit" ] || stop "campc --version printed '$reported', expected 'v${version#v}+$commit'"

git clone -q --no-checkout "$repo_root" "$work/clone" || stop "cannot clone $repo_root"
git -C "$work/clone" checkout -q --detach "$commit" || stop "$repo_root has no commit $commit"
started=$(date +%s)
(cd "$work/clone/projects/camp-compiler/modules/campc" && "$root/bin/campc" build campc.campbuild --target host --profile RELEASE > "$work/clone.log" 2>&1) ||
	{ tail -30 "$work/clone.log" >&2; stop "the built campc cannot build campc from the clone"; }
built="$(find "$work/clone/projects/camp-compiler/bin" -mindepth 2 -maxdepth 2 -type f -path '*_RELEASE/campc' | head -n 1)"
[ -n "$built" ] || stop "the clone's build produced no campc"
"$built" --version > /dev/null || stop "the campc built from the clone does not run"
echo "test-c-source: built campc from a clone in $(( $(date +%s) - started ))s"
echo "test-c-source: $package passed"
