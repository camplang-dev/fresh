#!/usr/bin/env bash
# Checks one release archive as a downloader gets it, on Linux or macOS; test-release-archive.ps1 is the Windows twin.
# It verifies the SHA-256 file beside the archive, unpacks it into a temporary folder and, with no environment variable,
# runs `campc --version`, checks that `campc` can report its own crash, runs Hello World from WIR and as a native program, and smokes camp-lsp and camp-dap. Every
# check runs, and each failure is reported.
#
#   tools/test-release-archive.sh ARCHIVE.tar.gz
set -uo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
archive="${1:-}"
[ -f "$archive" ] || { echo "usage: tools/test-release-archive.sh ARCHIVE.tar.gz" >&2; exit 2; }
archive="$(cd "$(dirname "$archive")" && pwd)/$(basename "$archive")"
package="$(basename "$archive" .tar.gz)"
unset CAMP_HOME

failures=0
fail() { echo "test-release-archive: $*" >&2; failures=$((failures + 1)); }
stop() { fail "$@"; exit 1; }

[ -f "$archive.sha256" ] || stop "no $archive.sha256"
if command -v sha256sum > /dev/null 2>&1; then actual="$(sha256sum "$archive" | cut -c1-64)"; else actual="$(shasum -a 256 "$archive" | cut -c1-64)"; fi
[ "$actual" = "$(cut -c1-64 "$archive.sha256")" ] || stop "the archive does not match its .sha256 file"

work="$(mktemp -d "${TMPDIR:-/tmp}/camp-archive.XXXXXX")" || stop "no temporary folder"
trap 'rm -rf "$work"' EXIT
tar -xzf "$archive" -C "$work" || stop "cannot unpack"
root="$work/$package"
[ -d "$root" ] || stop "the archive does not hold one folder named $package"

case "$(uname -s)" in Darwin) libraries='libcamp.dylib libwaystone.dylib' ;; *) libraries='libcamp.so libwaystone.so' ;; esac
for file in bin/campc bin/camp-lsp bin/camp-dap bin/campc.stamp $(printf 'bin/%s ' $libraries) lib/std/std.wir VERSION LICENSE TRADEMARKS.md README.md \
	extras/addpath.sh extras/editors/README.md extras/editors/vscode/vscode-camp.vsix; do
	[ -f "$root/$file" ] || fail "missing $file"
done

version="$(sed -n 1p "$root/VERSION")"
commit="$(sed -n 2p "$root/VERSION")"
reported="$("$root/bin/campc" --version 2>&1)"
[ "$reported" = "v${version#v}+$commit" ] || fail "campc --version printed '$reported', expected 'v${version#v}+$commit'"

# A release is built by itself, so its own tools report where they crash. The report is in a program's entry code, which
# asks for this variable by name. The report's message is no sign of it: clang can turn that text into instructions.
grep -q 'CAMP_CRASH_REPORT_FILE' "$root/bin/campc" || fail "campc has no crash report of its own: it was not built by itself"

mkdir "$work/hello"
printf -- '--artifact exec\n--name hello\nhello.camp\n' > "$work/hello/hello.campbuild"
printf 'export int main()\n{\n\tConsole.writeLine("HELLO WORLD");\n\treturn 0;\n}\n' > "$work/hello/hello.camp"
for target in wir host; do
	option=''
	[ "$target" = wir ] || option="--target $target"
	printed="$(cd "$work/hello" && "$root/bin/campc" run hello.campbuild $option 2>&1)" || fail "campc run ($target) failed: $printed"
	case "$printed" in *'HELLO WORLD'*) ;; *) fail "campc run ($target) did not print HELLO WORLD: $printed" ;; esac
done

"$repo_root/tools/smoke-lsp.sh" "$root/bin/camp-lsp" || fail "the camp-lsp smoke test failed"
"$repo_root/tools/smoke-dap.sh" "$root/bin/camp-dap" || fail "the camp-dap smoke test failed"

[ "$failures" -eq 0 ] || { echo "test-release-archive: $failures check(s) failed for $package" >&2; exit 1; }
echo "test-release-archive: $package passed"
