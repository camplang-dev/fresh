#!/usr/bin/env bash
# Installs beta from a fresh clone: finds and checks the bootstrap compiler, then runs build-release.sh, which builds the
# Release `campc` into bin/campc and the standard library image into lib/std/std.wir, both below the repository root.
# Afterwards `bin/campc` needs no environment variable: it finds `lib/std/std.wir` beside its own `bin` directory.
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
	v[0-9]* | [0-9]*) ;;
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

# --- build and install ---------------------------------------------------------------------------------------
# build-release.sh builds the Release campc and the standard library image, checks them, and installs bin/campc,
# bin/campc.stamp and lib/std/std.wir. It refuses a tree with uncommitted changes under projects/ or tools/.
CAMP_BOOTSTRAP_TOOL="$bootstrap" exec "$repo_root/tools/build-release.sh"
