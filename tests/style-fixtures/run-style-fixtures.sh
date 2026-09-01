#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
validator="$repo_root/tools/validate-style.sh"

"$validator" "$repo_root/tests/style-fixtures/valid"

for fixture in invalid-namespace invalid-filename invalid-indentation invalid-docs; do

	if "$validator" "$repo_root/tests/style-fixtures/$fixture" >/dev/null 2>&1; then

		echo "style fixture unexpectedly passed: $fixture" >&2
		exit 1
	fi
done

echo "style fixtures: passed"
