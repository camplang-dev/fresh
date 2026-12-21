#!/usr/bin/env bash
set -euo pipefail

module_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
source_file="$module_root/fixtures/target_extension_fixture.c"
architecture=${1:-x64}

case "$(uname -s):$architecture" in
	Darwin:x64) flags=(-dynamiclib -fPIC -arch x86_64); suffix=dylib ;;
	Darwin:arm64) flags=(-dynamiclib -fPIC -arch arm64); suffix=dylib ;;
	Linux:x64) flags=(-shared -fPIC -m64); suffix=so ;;
	Linux:x86) flags=(-shared -fPIC -m32); suffix=so ;;
	*) echo "unsupported fixture architecture '$architecture' on $(uname -s)" >&2; exit 2 ;;
esac
output_root="$module_root/bin/fixtures/$architecture"
mkdir -p "$output_root"

names=(valid wrong-abi truncated missing-callback callback-failure malicious-count wrong-host missing-entrypoint camp-catalog)
for index in "${!names[@]}"; do
	cc -std=c11 "${flags[@]}" -DWSTN_FIXTURE_KIND="$index" \
		"$source_file" -o "$output_root/${names[$index]}.$suffix"
done
