#!/usr/bin/env bash
# Writes `campc.stamp` beside the compiler named by $1: the Fresh commit the compiler was built from, `+dirty` when the
# compiler's sources had uncommitted changes, and the byte size of the compiler file, on one line. A release version, given
# as $2 by the packaging script, is a third field.
# `--version` reads the commit and the release version. Build reuse independently hashes the compiler executable's bytes (module loading
# contract, section 9); a missing or changed stamp does not affect that identity. The size remains provenance.
set -euo pipefail
compiler="${1:?usage: stamp-compiler.sh PATH-TO-CAMPC [RELEASE-VERSION]}"
release="${2:-}"
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
commit="$(git -C "$repo_root" rev-parse HEAD 2>/dev/null || true)"
if [ -z "$commit" ]; then
	commit='unknown'
elif [ -n "$(git -C "$repo_root" status --porcelain -- projects/camp-compiler projects/wstn-waystone 2>/dev/null)" ]; then
	commit="$commit+dirty"
fi
size="$(wc -c < "$compiler" | tr -d ' ')"
printf '%s %s%s\n' "$commit" "$size" "${release:+ ${release#v}}" > "$(dirname "$compiler")/campc.stamp"
