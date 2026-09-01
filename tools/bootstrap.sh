#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
lock_file="$repo_root/bootstrap.lock"
tool_path="${CAMP_BOOTSTRAP_TOOL:-}"
mode='verify'

while [ "$#" -gt 0 ]; do

	case "$1" in
		--verify) mode='verify' ;;
		--build-smoke) mode='build-smoke' ;;
		--lock) lock_file="$2"; shift ;;
		--tool) tool_path="$2"; shift ;;
		*) echo "BOOT099 invalid-argument $1" >&2; exit 99 ;;
	esac
	shift
done

value() {
	awk -F '=' -v key="$1" '$1 == key { print $2; exit }' "$lock_file"
}

if [ ! -f "$lock_file" ] || [ -z "$tool_path" ] || [ ! -x "$tool_path" ]; then

	echo "BOOT100 missing-bootstrap-tool" >&2
	exit 100
fi

if [ "$(uname -s)" != "$(value host_system)" ] || [ "$(uname -m)" != "$(value host_arch)" ]; then

	echo "BOOT103 unsupported-bootstrap-host" >&2
	exit 103
fi

if [ "$("$tool_path" --version)" != "$(value version)" ]; then

	echo "BOOT101 bootstrap-version-mismatch" >&2
	exit 101
fi

if [ "$(shasum -a 256 "$tool_path" | awk '{ print $1 }')" != "$(value sha256)" ]; then

	echo "BOOT102 bootstrap-checksum-mismatch" >&2
	exit 102
fi

if [ "$mode" = 'build-smoke' ]; then

	(
		cd "$repo_root/projects/camp-compiler/modules/camp-core"
		"$tool_path" build camp-core.campbuild
	)
fi

echo "bootstrap $mode: passed"
