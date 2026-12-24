#!/usr/bin/env bash
# Packs each sponsored Ext library from its own project, publishes it to a scratch directory feed, restores it into a clean
# consumer, and checks that a program using the library gives the same result from the package as from the library's source.
#
#   tools/smoke-ext-packages.sh                  use bin/campc below the repository root
#   tools/smoke-ext-packages.sh path/to/campc    use that compiler (a Debug build, say; it must find its standard library)
#
# Each project packs from its `package.campbuild` (the library alone, no tests) and `package.ini`; nothing in the repository is
# written (a package.ini without an identity is refused here, never edited). Scratch folder: tmp/smoke-ext-packages.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
# The path is written into the generated campbuild files, so Git Bash on Windows needs its `C:/...` form.
if command -v cygpath > /dev/null; then repo_root="$(cygpath -m "$repo_root")"; fi
campc="${1:-$repo_root/bin/campc}"
[ -x "$campc" ] || { echo "smoke-ext-packages: no executable at $campc (run tools/build-release.sh, or pass the path of a build)" >&2; exit 2; }
campc="$(CDPATH= cd -- "$(dirname -- "$campc")" && pwd)/$(basename -- "$campc")"

work="$repo_root/tmp/smoke-ext-packages"
rm -rf "$work"
mkdir -p "$work/feed"

program() {
	case "$1" in
	ext-ansiterm) printf 'using Ext;\n\nexport int main() { return AnsiStrings.moveTo(4, 2).compareTo("\\x1B[3;5H") == 0 ? 42 : 1; }\n' ;;
	ext-argparser) printf 'using Ext;\n\nexport int main()\n{\n\tstring[] args = default;\n\tconst ArgParseConfig* noConfig = null;\n\tnuint steps = 0;\n\tauto result = parseArgs(args, noConfig, step => { steps++; });\n\treturn result.status == OK && steps == 1 ? 42 : 1;\n}\n' ;;
	ext-json) printf 'using Ext;\n\nexport int main() { JsonView view = { " true " }; return view.isTrue() ? 42 : 1; }\n' ;;
	esac
}

for name in ext-ansiterm ext-argparser ext-json; do
	project="$repo_root/projects/$name"
	grep -q '^identity=' "$project/package.ini" || { echo "smoke-ext-packages: $name/package.ini has no identity; run campc package once and commit it" >&2; exit 1; }
	echo "smoke-ext-packages: $name"
	env -u CAMP_HOME "$campc" package "$project/package.campbuild" -o "$work/out-$name" < /dev/null
	package="$(ls "$work/out-$name"/*.zip)"
	env -u CAMP_HOME "$campc" package verify "$package" < /dev/null
	env -u CAMP_HOME "$campc" package publish "$package" --to "$work/feed" < /dev/null
	mkdir -p "$work/package-$name" "$work/source-$name"
	printf -- '--artifact exec\n--name app\n--use %s@0.16\napp.camp\n' "$name" > "$work/package-$name/app.campbuild"
	printf -- '--artifact exec\n--name app\n--project-reference %s/package.campbuild\napp.camp\n' "$project" > "$work/source-$name/app.campbuild"
	program "$name" > "$work/package-$name/app.camp"
	program "$name" > "$work/source-$name/app.camp"
	env -u CAMP_HOME "$campc" restore "$work/package-$name/app.campbuild" --use-source local "$work/feed" < /dev/null
	set +e
	(cd "$work/package-$name" && env -u CAMP_HOME "$campc" run app.campbuild < /dev/null > /dev/null); from_package=$?
	(cd "$work/source-$name" && env -u CAMP_HOME "$campc" run app.campbuild < /dev/null > /dev/null); from_source=$?
	set -e
	[ "$from_package" -eq 42 ] && [ "$from_source" -eq 42 ] || { echo "smoke-ext-packages: $name: package exit $from_package, source exit $from_source (expected 42 both)" >&2; exit 1; }
done
# The three libraries share `namespace Ext` by design (Q-16): one consumer that uses all of them, from packages and from source, must
# compile and run, so two libraries exporting the same symbol is caught here.
echo "smoke-ext-packages: all three together"
mkdir -p "$work/package-all" "$work/source-all"
printf -- '--artifact exec\n--name app\n--use ext-ansiterm@0.16\n--use ext-argparser@0.16\n--use ext-json@0.16\napp.camp\n' > "$work/package-all/app.campbuild"
{
	printf -- '--artifact exec\n--name app\n'
	for name in ext-ansiterm ext-argparser ext-json; do printf -- '--project-reference %s/projects/%s/package.campbuild\n' "$repo_root" "$name"; done
	printf 'app.camp\n'
} > "$work/source-all/app.campbuild"
for place in package-all source-all; do
	printf 'using Ext;\n\nexport int main()\n{\n\tstring[] args = default;\n\tconst ArgParseConfig* noConfig = null;\n\tnuint steps = 0;\n\tauto result = parseArgs(args, noConfig, step => { steps++; });\n\tJsonView view = { " true " };\n\tbool moved = AnsiStrings.moveTo(4, 2).compareTo("\\x1B[3;5H") == 0;\n\treturn result.status == OK && steps == 1 && view.isTrue() && moved ? 42 : 1;\n}\n' > "$work/$place/app.camp"
done
env -u CAMP_HOME "$campc" restore "$work/package-all/app.campbuild" --use-source local "$work/feed" < /dev/null
set +e
(cd "$work/package-all" && env -u CAMP_HOME "$campc" run app.campbuild < /dev/null > /dev/null); from_package=$?
(cd "$work/source-all" && env -u CAMP_HOME "$campc" run app.campbuild < /dev/null > /dev/null); from_source=$?
set -e
[ "$from_package" -eq 42 ] && [ "$from_source" -eq 42 ] || { echo "smoke-ext-packages: all three: package exit $from_package, source exit $from_source (expected 42 both)" >&2; exit 1; }
echo "smoke-ext-packages: passed"
