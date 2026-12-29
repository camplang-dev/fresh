#!/usr/bin/env bash
# Packages a release of this host's targets on Linux or macOS; package-release.ps1 is the Windows twin. It builds the
# host's Release tools twice with build-release.sh, first a `campc` with the build compiler and then the tools with that
# `campc`, so that every release is built by itself. Only the second build is checked and packaged. It then builds the other architecture's tools with them, and writes one archive for
# each, its SHA-256 file, the portable campc.wir and checksums.txt into the output folder. On Linux it also writes the
# C source package (package-c-source.py).
#
#   tools/package-release.sh --version v0.16.0 [--arch x64|x86|all] [--output-dir DIR] [--skip-build]
#   tools/package-release.sh --checksums DIR
#
# --skip-build packages the tools that build-release.sh has installed from this commit. --checksums only rewrites
# DIR/checksums.txt, for a folder that gathers the archives of several hosts. The build compiler is found as
# build-release.sh finds it. tools/test-release-archive.sh checks an archive.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"

fail() { echo "package-release: $*" >&2; exit 1; }

hash_of() {
	if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -c1-64
}

# The release's files in a folder: the archives and the portable image.
write_checksums() {
	local folder="$1" file
	: > "$folder/checksums.txt"
	for file in "$folder"/camp-*.tar.gz "$folder"/camp-*.zip "$folder"/campc.wir; do
		[ -f "$file" ] || continue
		printf '%s  %s\n' "$(hash_of "$file")" "${file##*/}" >> "$folder/checksums.txt"
	done
	echo "package-release: $folder/checksums.txt"
}

version=''
arch='all'
output=''
skip_build=0
while [ "$#" -gt 0 ]; do
	case "$1" in
		--version) version="${2:-}"; shift 2 ;;
		--arch) arch="${2:-}"; shift 2 ;;
		--output-dir) output="${2:-}"; shift 2 ;;
		--skip-build) skip_build=1; shift ;;
		--checksums) write_checksums "${2:?--checksums needs a folder}"; exit 0 ;;
		-h|--help) sed -n '2,12s/^# \{0,1\}//p' "$0"; exit 0 ;;
		*) fail "unknown option $1" ;;
	esac
done
[[ "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] || fail "--version must be the release's tag, such as v0.16.0"

case "$(uname -s)" in
	Linux) os=linux; host_arches=(x64 x86) ;;
	Darwin) os=osx; host_arches=(x64) ;;
	*) fail "use tools/package-release.ps1 on Windows" ;;
esac
case "$arch" in
	all) arches=("${host_arches[@]}") ;;
	x64|x86)
		case " ${host_arches[*]} " in *" $arch "*) ;; *) fail "this host does not package $os-$arch" ;; esac
		arches=("$arch") ;;
	*) fail "--arch is x64, x86 or all" ;;
esac

commit="$(git -C "$repo_root" rev-parse HEAD 2> /dev/null)" || fail "$repo_root is not a git checkout, so a release could not name its commit"
[ -z "$(git -C "$repo_root" status --porcelain -- projects tools extras)" ] || fail "the tree has uncommitted changes under projects/, tools/ or extras/"
output="${output:-$repo_root/tmp/package-release/out}"
mkdir -p "$output"
output="$(cd "$output" && pwd)"

if [ "$skip_build" -eq 0 ]; then
	first="$repo_root/tmp/package-release/first"
	"$repo_root/tools/build-release.sh" --tool-only "$first"
	# The second build starts from nothing, so that no output of the first is taken for its own: not the tools, and not
	# the camp and waystone libraries under bin/lib, which hold most of the compiler.
	for project in camp-compiler wstn-waystone; do
		rm -rf "$repo_root/projects/$project"/bin/*_RELEASE "$repo_root/projects/$project"/bin/lib/*_RELEASE
	done
	CAMP_BOOTSTRAP_TOOL="$first/bin/campc" "$repo_root/tools/build-release.sh"
	rm -rf "$first"
fi
campc="$repo_root/bin/campc"
[ -x "$campc" ] || fail "no bin/campc; run without --skip-build"
installed="$(cut -d' ' -f1 "$repo_root/bin/campc.stamp" 2> /dev/null || true)"
[ "$installed" = "$commit" ] || fail "bin/campc was built from ${installed:-an unknown commit}, not $commit; run without --skip-build"

modules="$repo_root/projects/camp-compiler/modules"
compiler_bin="$repo_root/projects/camp-compiler/bin"
source "$repo_root/tools/camp-runtime.sh"
work="$repo_root/tmp/package-release/stage"
export COPYFILE_DISABLE=1

# Builds the three tools of another architecture with the installed compiler, and puts them and their standard library
# below $1.
build_cross() {
	local layout="$1" arch="$2" module artifact name
	remove_copied_camp_runtime "$compiler_bin" RELEASE
	for module in campc camp-lsp-main camp-dap-main; do
		echo "package-release: Release $module for $os-$arch"
		(cd "$modules/$module" && env -u CAMP_HOME "$campc" build "$module.campbuild" --target "gcc-linux-$arch" --profile RELEASE)
	done
	for name in campc camp-lsp camp-dap; do
		artifact="$(find "$compiler_bin" -mindepth 2 -maxdepth 2 -type f -path "*-linux-${arch}_RELEASE/$name" | head -n 1)"
		[ -n "$artifact" ] || fail "the $os-$arch build produced no $name"
		cp "$artifact" "$layout/bin/$name"
		[ "$name" != campc ] || copy_camp_runtime "$repo_root" "$artifact" "$layout/bin"
	done
	echo "package-release: standard library image for $os-$arch"
	(cd "$repo_root/projects/std-lib" && env -u CAMP_HOME "$layout/bin/campc" build std-lib.campbuild -o "$layout/lib/std/std.wir")
}

for arch in "${arches[@]}"; do
	package="camp-$version-$os-$arch"
	layout="$work/$package"
	rm -rf "$work"
	mkdir -p "$layout/bin" "$layout/lib/std" "$layout/extras"
	if [ "$arch" = x64 ]; then
		for name in campc camp-lsp camp-dap; do cp "$repo_root/bin/$name" "$layout/bin/$name"; done
		for library in "$repo_root"/bin/*.so "$repo_root"/bin/*.dylib; do
			[ ! -f "$library" ] || cp "$library" "$layout/bin/"
		done
		cp "$repo_root/lib/std/std.wir" "$layout/lib/std/std.wir"
	else
		build_cross "$layout" "$arch"
	fi
	"$repo_root/tools/stamp-compiler.sh" "$layout/bin/campc" "$version"
	cp -R "$repo_root/extras/editors" "$layout/extras/editors"
	cp "$repo_root/extras/addpath.sh" "$layout/extras/"
	chmod +x "$layout/extras/addpath.sh"
	find "$layout/extras" -name .DS_Store -delete
	find "$layout/extras/editors" -name install.sh -exec chmod +x {} +
	cp "$repo_root/tools/release-readme.md" "$layout/README.md"
	cp "$repo_root/LICENSE" "$repo_root/TRADEMARKS.md" "$layout/"
	printf '%s\n%s\n%s\n' "$version" "$commit" "$os-$arch" > "$layout/VERSION"
	rm -f "$output/$package.tar.gz" "$output/$package.tar.gz.sha256"
	tar -czf "$output/$package.tar.gz" -C "$work" "$package"
	printf '%s  %s\n' "$(hash_of "$output/$package.tar.gz")" "$package.tar.gz" > "$output/$package.tar.gz.sha256"
	echo "package-release: $output/$package.tar.gz"
done
# The C source package serves every target, so one host of a release writes it.
if [ "$os" = linux ]; then
	python3 "$repo_root/tools/package-c-source.py" --campc "$campc" --version "$version" --output-dir "$output"
fi

# The portable image of the compiler is the same for every target.
echo "package-release: portable campc.wir"
# It is built apart, so that the build's own side files stay out of the release.
rm -rf "$work"
mkdir -p "$work"
(cd "$modules/campc" && env -u CAMP_HOME "$campc" build campc.campbuild --profile RELEASE -o "$work/campc.wir")
cp "$work/campc.wir" "$output/campc.wir"
rm -rf "$work"
write_checksums "$output"
