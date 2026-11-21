#!/usr/bin/env bash
# Writes `campc.stamp` beside the compiler named by $1: the beta commit the compiler was built from, `+dirty` when the
# compiler's sources had uncommitted changes, and the byte size of the compiler file, on one line.
# The compiler reads the stamp for its identity in a build fingerprint (module loading contract, section 9). A compiler
# with no stamp, a `+dirty` stamp, or a size that does not match the file is of unknown identity, so a project `.wir` is
# never reused with it. The size catches a compiler rebuilt by hand after the stamp was written.
set -euo pipefail
compiler="${1:?usage: stamp-compiler.sh PATH-TO-CAMPC}"
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
commit="$(git -C "$repo_root" rev-parse HEAD 2>/dev/null || true)"
if [ -z "$commit" ]; then
	commit='unknown'
elif [ -n "$(git -C "$repo_root" status --porcelain -- projects/camp-compiler projects/wstn-waystone 2>/dev/null)" ]; then
	commit="$commit+dirty"
fi
size="$(wc -c < "$compiler" | tr -d ' ')"
printf '%s %s\n' "$commit" "$size" > "$(dirname "$compiler")/campc.stamp"
