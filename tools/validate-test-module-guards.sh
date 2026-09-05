#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
status=0

while IFS= read -r -d '' source_file; do

	first_declaration="$(awk 'NF && $1 !~ /^\/\// { print; exit }' "$source_file")"
	if [ "$first_declaration" != 'requires (TEST_MODULE);' ]; then

		echo "${source_file#$repo_root/}: test source must begin with requires (TEST_MODULE);" >&2
		status=1
	fi
done < <(find "$repo_root/projects" -path '*/tests/*.camp' -type f \
	-not -path '*/cache/*' \
	-not -path '*/tests/c_abi/*' -print0 | sort -z)

if [ "$status" -eq 0 ]; then

	echo "test module guard validation: passed"
fi

exit "$status"
