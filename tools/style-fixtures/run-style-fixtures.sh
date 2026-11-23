#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
validator="$repo_root/tools/validate-style.sh"

"$validator" "$repo_root/tools/style-fixtures/valid"

# tests/assets/*.camp holds factorytest golden fixture sources, not maintained
# style-checked source; a malformed filename there must not fail the style
# validator (factorytest-golden-testing.md).
"$validator" "$repo_root/tools/style-fixtures/exempt-tests-assets"

for fixture in invalid-namespace invalid-filename invalid-indentation invalid-docs; do

	if "$validator" "$repo_root/tools/style-fixtures/$fixture" >/dev/null 2>&1; then

		echo "style fixture unexpectedly passed: $fixture" >&2
		exit 1
	fi
done

echo "style fixtures: passed"
