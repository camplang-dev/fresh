#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"

"$repo_root/tools/validate-style.sh" "$repo_root/projects/camp-compiler"
"$repo_root/tools/validate-test-module-guards.sh"

if rg -n '^namespace Wstn::' "$repo_root/projects/wstn-waystone/modules" >/dev/null; then

	echo "SOURCE100 nested-Wstn-namespace" >&2
	exit 1
fi

echo "beta source validation: passed"
