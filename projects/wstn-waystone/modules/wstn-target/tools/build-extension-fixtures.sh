#!/usr/bin/env bash
set -euo pipefail

module_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
output_root="$module_root/bin/fixtures"
source_file="$module_root/fixtures/target_extension_fixture.c"
mkdir -p "$output_root"

case "$(uname -s)" in
	Darwin) shared_flags=(-dynamiclib -fPIC); suffix=dylib ;;
	Linux) shared_flags=(-shared -fPIC); suffix=so ;;
	*) echo "unsupported POSIX fixture host" >&2; exit 2 ;;
esac

names=(valid wrong-abi truncated missing-callback callback-failure malicious-count wrong-host missing-entrypoint)
for index in "${!names[@]}"; do
	cc -std=c11 "${shared_flags[@]}" -DWSTN_FIXTURE_KIND="$index" \
		"$source_file" -o "$output_root/${names[$index]}.$suffix"
done
