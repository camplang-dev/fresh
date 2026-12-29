#!/usr/bin/env bash
# Promotes the working tree to the installed release: builds the Release `campc` with the build compiler, builds the
# standard library image with it, checks that nothing is newly broken, and only then replaces bin/campc,
# bin/campc.stamp, the Camp and Waystone runtime libraries, lib/std/std.wir, the language server bin/camp-lsp and the debug adapter bin/camp-dap below the repository root. Afterwards
# `bin/campc` needs no environment variable: it
# finds `lib/std/std.wir` beside its own `bin` directory.
#
#   tools/build-release.sh [--tool-only DIR]
#
# --tool-only installs nothing and checks nothing: it builds only `campc` and the standard library image, into DIR/bin
# and DIR/lib/std. package-release.sh uses that compiler to build the tools it packages.
#
# It refuses a tree with uncommitted changes under projects/ or tools/, so a release stamp never says `+dirty`. Every
# release has a new compiler, so everything rebuilds; there is no cache. The checks are the standard library image, Hello
# World and a `List<int>` program built and run by the staged compiler with no CAMP_HOME, and the build and tests of
# ext-json, ext-argparser and ext-ansiterm with it (nothing of them is copied). The Release `camp-lsp` is built with the
# same compiler and must pass tools/smoke-lsp.sh over real pipes before it is installed; the Release `camp-dap` likewise passes tools/smoke-dap.sh. The build
# compiler (TESTING.md section 7) is the first of: CAMP_BOOTSTRAP_TOOL, the first line of local/bootstrap-tool, campc on
# the path.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool_only=''
if [ "${1:-}" = '--tool-only' ]; then
	tool_only="${2:?--tool-only needs a folder}"
elif [ "$#" -gt 0 ]; then
	echo "build-release: unknown option $1" >&2
	exit 2
fi

if git -C "$repo_root" rev-parse --git-dir > /dev/null 2>&1; then
	dirty="$(git -C "$repo_root" status --porcelain -- projects tools)"
	if [ -n "$dirty" ]; then
		echo "build-release: the tree has uncommitted changes under projects/ or tools/; commit or stash them first, so the release stamp names a commit:" >&2
		printf '%s\n' "$dirty" | head -20 >&2
		exit 1
	fi
else
	echo "build-release: note: $repo_root is not a git checkout, so the release stamp records no commit" >&2
fi

tool="${CAMP_BOOTSTRAP_TOOL:-}"
[ -n "$tool" ] || { [ -f "$repo_root/local/bootstrap-tool" ] && tool="$(head -n 1 "$repo_root/local/bootstrap-tool")"; }
[ -n "$tool" ] || tool="$(command -v campc 2> /dev/null || true)"
[ -x "$tool" ] && [ ! -d "$tool" ] || { echo "build-release: no build compiler (set CAMP_BOOTSTRAP_TOOL, or write its path in local/bootstrap-tool; TESTING.md section 7)" >&2; exit 2; }

modules="$repo_root/projects/camp-compiler/modules"
compiler_bin="$repo_root/projects/camp-compiler/bin"
source "$repo_root/tools/native-target.sh"
target="$(native_target_options "$tool")"
source "$repo_root/tools/camp-runtime.sh"
remove_copied_camp_runtime "$compiler_bin" RELEASE

# --- build the Release campc ------------------------------------------------------------------------------------
echo "build-release: Release campc"
(cd "$modules/campc" && "$tool" build campc.campbuild $target --profile RELEASE)
artifact=''
while IFS= read -r -d '' candidate; do
	if [ -z "$artifact" ] || [ "$candidate" -nt "$artifact" ]; then artifact="$candidate"; fi
done < <(find "$compiler_bin" -mindepth 2 -maxdepth 2 -type f \( -path '*_RELEASE/campc' -o -path '*_RELEASE/campc.exe' \) -print0)
[ -n "$artifact" ] || { echo "build-release: the Release build did not produce a campc under $compiler_bin" >&2; exit 1; }
case "$artifact" in *.exe) name='campc.exe' ;; *) name='campc' ;; esac
if [ -n "$tool_only" ]; then
	rm -rf "$tool_only"
	mkdir -p "$tool_only/bin" "$tool_only/lib/std"
	tool_only="$(CDPATH= cd -- "$tool_only" && pwd)"
	copy_camp_runtime "$repo_root" "$artifact" "$tool_only/bin"
	cp "$artifact" "$tool_only/bin/$name"
	relocate_camp_runtime "$artifact" "$tool_only/bin/$name"
	"$repo_root/tools/stamp-compiler.sh" "$tool_only/bin/$name"
	echo "build-release: standard library image"
	(cd "$repo_root/projects/std-lib" && env -u CAMP_HOME "$tool_only/bin/$name" build std-lib.campbuild -o "$tool_only/lib/std/std.wir")
	echo "build-release: $tool_only/bin/$name"
	exit 0
fi
echo "build-release: Release camp-lsp"
(cd "$modules/camp-lsp-main" && "$tool" build camp-lsp-main.campbuild $target --profile RELEASE)
lsp_artifact=''
while IFS= read -r -d '' candidate; do
	if [ -z "$lsp_artifact" ] || [ "$candidate" -nt "$lsp_artifact" ]; then lsp_artifact="$candidate"; fi
done < <(find "$compiler_bin" -mindepth 2 -maxdepth 2 -type f \( -path '*_RELEASE/camp-lsp' -o -path '*_RELEASE/camp-lsp.exe' \) -print0)
[ -n "$lsp_artifact" ] || { echo "build-release: the Release build did not produce a camp-lsp under $compiler_bin" >&2; exit 1; }
case "$lsp_artifact" in *.exe) lsp_name='camp-lsp.exe' ;; *) lsp_name='camp-lsp' ;; esac

echo "build-release: Release camp-dap"
(cd "$modules/camp-dap-main" && "$tool" build camp-dap-main.campbuild $target --profile RELEASE)
dap_artifact=''
while IFS= read -r -d '' candidate; do
	if [ -z "$dap_artifact" ] || [ "$candidate" -nt "$dap_artifact" ]; then dap_artifact="$candidate"; fi
done < <(find "$compiler_bin" -mindepth 2 -maxdepth 2 -type f \( -path '*_RELEASE/camp-dap' -o -path '*_RELEASE/camp-dap.exe' \) -print0)
[ -n "$dap_artifact" ] || { echo "build-release: the Release build did not produce a camp-dap under $compiler_bin" >&2; exit 1; }
case "$dap_artifact" in *.exe) dap_name='camp-dap.exe' ;; *) dap_name='camp-dap' ;; esac

# --- stage it as an installation --------------------------------------------------------------------------------
staging="$repo_root/tmp/build-release/staging"
rm -rf "$staging"
mkdir -p "$staging/bin" "$staging/lib/std"
copy_camp_runtime "$repo_root" "$artifact" "$staging/bin"
cp "$artifact" "$staging/bin/$name"
cp "$lsp_artifact" "$staging/bin/$lsp_name"
cp "$dap_artifact" "$staging/bin/$dap_name"
relocate_camp_runtime "$artifact" "$staging/bin/$name" "$staging/bin/$lsp_name" "$staging/bin/$dap_name"
"$repo_root/tools/stamp-compiler.sh" "$staging/bin/$name"
echo "build-release: standard library image"
(cd "$repo_root/projects/std-lib" && env -u CAMP_HOME "$staging/bin/$name" build std-lib.campbuild -o "$staging/lib/std/std.wir")

# --- check that nothing is newly broken -------------------------------------------------------------------------
check="$repo_root/tmp/build-release/check"
rm -rf "$check"
mkdir -p "$check"
printf -- '--artifact exec\n--name hello\nhello.camp\n' > "$check/hello.campbuild"
printf 'export int main()\n{\n\tConsole.writeLine("HELLO WORLD");\n\treturn 0;\n}\n' > "$check/hello.camp"
printf -- '--artifact exec\n--name listint\nlistint.camp\n' > "$check/listint.campbuild"
printf 'export int main()\n{\n\tList<int>* values = new List<int>() finally delete;\n\tvalues.add(40);\n\tvalues.add(2);\n\treturn values.getItem(0) + values.getItem(1);\n}\n' > "$check/listint.camp"
if ! env -u CAMP_HOME "$staging/bin/$name" run "$check/hello.campbuild" 2>&1 | grep -q 'HELLO WORLD'; then
	echo "build-release: the staged campc did not run Hello World; nothing was installed" >&2
	exit 1
fi
set +e
env -u CAMP_HOME "$staging/bin/$name" run "$check/listint.campbuild" > "$check/listint.out" 2>&1
status=$?
set -e
if [ "$status" -ne 42 ]; then
	echo "build-release: the staged campc ran a List<int> program with exit status $status, not 42; nothing was installed" >&2
	cat "$check/listint.out" >&2
	exit 1
fi
for project in ext-json ext-argparser ext-ansiterm; do
	echo "build-release: $project"
	(cd "$repo_root/projects/$project" && env -u CAMP_HOME "$staging/bin/$name" build -o "$check/$project.wir" "$project.campbuild" && env -u CAMP_HOME "$staging/bin/$name" test "$project.campbuild") \
		|| { echo "build-release: $project failed with the staged campc; nothing was installed" >&2; exit 1; }
done

echo "build-release: camp-lsp smoke"
"$repo_root/tools/smoke-lsp.sh" "$staging/bin/$lsp_name" || { echo "build-release: the staged camp-lsp failed its smoke test; nothing was installed" >&2; exit 1; }

echo "build-release: camp-dap smoke"
"$repo_root/tools/smoke-dap.sh" "$staging/bin/$dap_name" || { echo "build-release: the staged camp-dap failed its smoke test; nothing was installed" >&2; exit 1; }

# --- replace the installation ------------------------------------------------------------------------------------
mkdir -p "$repo_root/bin" "$repo_root/lib"
for runtime in "$staging/bin"/*.dylib "$staging/bin"/*.so "$staging/bin"/*.dll; do
	[ ! -f "$runtime" ] || cp "$runtime" "$repo_root/bin/${runtime##*/}.installing"
done
for runtime in "$staging/bin"/*.dylib "$staging/bin"/*.so "$staging/bin"/*.dll; do
	[ ! -f "$runtime" ] || mv -f "$repo_root/bin/${runtime##*/}.installing" "$repo_root/bin/${runtime##*/}"
done
cp "$staging/bin/$name" "$repo_root/bin/$name.installing"
mv -f "$repo_root/bin/$name.installing" "$repo_root/bin/$name"
cp "$staging/bin/campc.stamp" "$repo_root/bin/campc.stamp"
cp "$staging/bin/$lsp_name" "$repo_root/bin/$lsp_name.installing"
mv -f "$repo_root/bin/$lsp_name.installing" "$repo_root/bin/$lsp_name"
cp "$staging/bin/$dap_name" "$repo_root/bin/$dap_name.installing"
mv -f "$repo_root/bin/$dap_name.installing" "$repo_root/bin/$dap_name"
rm -rf "$repo_root/lib/std.previous"
[ ! -e "$repo_root/lib/std" ] || mv "$repo_root/lib/std" "$repo_root/lib/std.previous"
mv "$staging/lib/std" "$repo_root/lib/std"
rm -rf "$repo_root/lib/std.previous" "$staging"

# --- the installed result, with no environment variable ----------------------------------------------------------
env -u CAMP_HOME "$repo_root/bin/$name" run "$check/hello.campbuild" 2>&1 | grep -q 'HELLO WORLD' \
	|| { echo "build-release: the installed campc did not run Hello World; run it by hand: bin/$name run <project>.campbuild" >&2; exit 1; }
# The shipped macOS libraries must name each other through @rpath and carry an @loader_path rpath, so an external C client
# in any directory loads them with a plain -L/-rpath link.
for library in "$repo_root"/bin/libcamp.dylib "$repo_root"/bin/libwaystone.dylib; do
	[ -f "$library" ] || continue
	if otool -L "$library" | tail -n +2 | grep -q '@loader_path/lib'; then
		echo "build-release: ${library##*/} still names a sibling through @loader_path; external C clients cannot load it" >&2
		exit 1
	fi
	otool -l "$library" | grep -A2 LC_RPATH | grep -q 'path @loader_path ' \
		|| { echo "build-release: ${library##*/} has no @loader_path rpath" >&2; exit 1; }
done
# An installed macOS image must not name a build folder, or it would load the libraries there instead of its own.
if [ -f "$repo_root/bin/libcamp.dylib" ]; then
	for image in "$repo_root/bin/$name" "$repo_root/bin/$lsp_name" "$repo_root/bin/$dap_name" \
		"$repo_root/bin/libcamp.dylib" "$repo_root/bin/libwaystone.dylib"; do
		if otool -l "$image" | grep -A2 LC_RPATH | grep -q 'path /'; then
			echo "build-release: ${image##*/} keeps a build-folder rpath" >&2
			exit 1
		fi
	done
fi
echo "build-release: installed $repo_root/bin/$name ($(cat "$repo_root/bin/campc.stamp"))"
echo "build-release: installed $repo_root/bin/$lsp_name"
echo "build-release: installed $repo_root/bin/$dap_name"
echo "build-release: $repo_root/lib/std/std.wir"
echo "build-release: Hello World ran with no environment variables"
