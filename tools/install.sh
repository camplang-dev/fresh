#!/usr/bin/env bash
# Installs beta from a fresh clone: builds the Release `campc` into bin/campc and installs the standard library
# into lib/std, both below the repository root. Afterwards `bin/campc` needs no environment variable: it finds
# `lib/std` beside its own `bin` directory.
#
# usage: tools/install.sh [BOOTSTRAP_CAMPC]
#
# The bootstrap Release `campc` that builds beta is the first of these that is given:
#   1. the command-line argument;
#   2. the CAMP_BOOTSTRAP_TOOL environment variable;
#   3. `campc` on the path.
# It must report at least the minimum version recorded in tools/README.md ("Minimum bootstrap version").
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
compiler_bin="$repo_root/projects/camp-compiler/bin"

# The minimum version, read from the one place that records it.
minimum="$(tr '\n' ' ' < "$repo_root/tools/README.md" | sed -n 's/.*The minimum version is *`\([^`]*\)`.*/\1/p')"
if [ -z "$minimum" ]; then
	echo "install: cannot read the minimum bootstrap version from tools/README.md" >&2
	exit 1
fi

# --- find the bootstrap -------------------------------------------------------------------------------------
argument="${1:-}"
environment="${CAMP_BOOTSTRAP_TOOL:-}"
on_path="$(command -v campc 2> /dev/null || true)"

describe_searched() {
	echo "install: a bootstrap Release campc is needed to build beta. It is looked for in this order:" >&2
	echo "  1. the command-line argument:  ${argument:-not given}" >&2
	echo "  2. CAMP_BOOTSTRAP_TOOL:        ${environment:-not set}" >&2
	echo "  3. campc on the path:          ${on_path:-not found}" >&2
	echo "The minimum version is $minimum." >&2
	echo "usage: tools/install.sh [BOOTSTRAP_CAMPC]" >&2
}

if [ -n "$argument" ]; then bootstrap="$argument"
elif [ -n "$environment" ]; then bootstrap="$environment"
elif [ -n "$on_path" ]; then bootstrap="$on_path"
else
	describe_searched
	exit 1
fi
if [ ! -x "$bootstrap" ] || [ -d "$bootstrap" ]; then
	echo "install: $bootstrap is not an executable file." >&2
	describe_searched
	exit 1
fi

# --- check its version --------------------------------------------------------------------------------------
found="$("$bootstrap" --version 2> /dev/null | head -n 1 || true)"
case "$found" in
	v[0-9]*) ;;
	*)
		echo "install: $bootstrap did not report a version for --version (got: ${found:-nothing}). It is not a bootstrap campc." >&2
		describe_searched
		exit 1 ;;
esac
found_base="${found%%+*}"; found_base="${found_base#v}"
minimum_base="${minimum%%+*}"; minimum_base="${minimum_base#v}"
if [ "$found" = "$minimum" ]; then
	:
elif [ "$found_base" = "$minimum_base" ]; then
	echo "install: note: $bootstrap reports $found; the minimum is $minimum. The two builds of one version cannot be ordered, so it is accepted." >&2
else
	lowest="$(printf '%s\n%s\n' "$minimum_base" "$found_base" | sort -V | head -n 1)"
	if [ "$lowest" != "$minimum_base" ]; then
		echo "install: $bootstrap reports $found, which is older than the minimum $minimum." >&2
		describe_searched
		exit 1
	fi
fi
echo "install: bootstrap $bootstrap ($found)"

# --- build the Release campc --------------------------------------------------------------------------------
(cd "$repo_root/projects/camp-compiler/modules/camp-cli" && "$bootstrap" build camp-cli.campbuild --profile RELEASE)
(cd "$repo_root/projects/camp-compiler/modules/campc" && "$bootstrap" build campc.campbuild --profile RELEASE)
artifact=''
while IFS= read -r -d '' candidate; do
	if [ -z "$artifact" ] || [ "$candidate" -nt "$artifact" ]; then artifact="$candidate"; fi
done < <(find "$compiler_bin" -mindepth 2 -maxdepth 2 -type f \( -path '*_RELEASE/campc' -o -path '*_RELEASE/campc.exe' \) -print0)
if [ -z "$artifact" ]; then
	echo "install: the Release build did not produce a campc under $compiler_bin" >&2
	exit 1
fi
case "$artifact" in *.exe) name='campc.exe' ;; *) name='campc' ;; esac
mkdir -p "$repo_root/bin"
rm -f "$repo_root/bin/$name"
cp "$artifact" "$repo_root/bin/$name"
# The installed compiler's identity for the build fingerprint is the commit it was built from, stamped beside it.
"$repo_root/tools/stamp-compiler.sh" "$artifact"
cp "$(dirname "$artifact")/campc.stamp" "$repo_root/bin/campc.stamp"
echo "install: $repo_root/bin/$name"

# --- install the standard library ---------------------------------------------------------------------------
# Sources, with the build files that name them, and the library built to one portable `std.wir`. The library is
# installed beside bin, where campc looks for it. The `.wir` names no target: the same file installs on every host.
library="$repo_root/projects/std-lib"
staging="$repo_root/lib/std.installing"
rm -rf "$staging"
mkdir -p "$staging"
cp "$library/std-lib.campbuild" "$library/std-beta.campbuild" "$library/std-sync.stamp" "$staging/"
cp -R "$library/src" "$library/tests" "$staging/"
if ! (cd "$staging" && env -u CAMP_HOME "$repo_root/bin/$name" build std-lib.campbuild -o std.wir); then
	echo "install: the installed campc could not build the standard library to std.wir" >&2
	rm -rf "$staging"
	exit 1
fi
rm -rf "$repo_root/lib/std"
mv "$staging" "$repo_root/lib/std"
echo "install: $repo_root/lib/std"

# --- check the result with no environment variable ----------------------------------------------------------
smoke="$(mktemp -d "${TMPDIR:-/tmp}/beta-install.XXXXXX")"
trap 'rm -rf "$smoke"' EXIT
printf -- '--artifact exec\n--name hello\nhello.camp\n' > "$smoke/hello.campbuild"
printf 'export int main()\n{\n\tConsole.writeLine("HELLO WORLD");\n\treturn 0;\n}\n' > "$smoke/hello.camp"
if ! env -u CAMP_HOME "$repo_root/bin/$name" run "$smoke/hello.campbuild" 2>&1 | grep -q 'HELLO WORLD'; then
	echo "install: the installed campc did not run Hello World; run it by hand to see why: bin/$name run <project>.campbuild" >&2
	exit 1
fi
echo "install: Hello World ran with no environment variables"
