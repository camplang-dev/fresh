#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"

expect_code() {
	expected="$1"
	shift
	set +e
	output="$($@ 2>&1)"
	actual=$?
	set -e
	if [ "$actual" -ne "$expected" ]; then
		echo "BOOTFIX001 expected exit $expected, got $actual: $output" >&2
		exit 1
	fi
	case "$output" in
		BOOT${expected}\ *) ;;
		*) echo "BOOTFIX002 missing stable BOOT${expected} diagnostic: $output" >&2; exit 1 ;;
	esac
}

"$repo_root/tools/bootstrap.sh" --verify --tool "$tool"
expect_code 100 "$repo_root/tools/bootstrap.sh" --verify --tool "$repo_root/tmp/no-bootstrap-tool"
expect_code 101 "$repo_root/tools/bootstrap.sh" --verify --tool "$tool" --lock "$repo_root/tools/bootstrap-fixtures/wrong-version.lock"
expect_code 102 "$repo_root/tools/bootstrap.sh" --verify --tool "$tool" --lock "$repo_root/tools/bootstrap-fixtures/wrong-checksum.lock"
expect_code 103 "$repo_root/tools/bootstrap.sh" --verify --tool "$tool" --lock "$repo_root/tools/bootstrap-fixtures/unsupported-host.lock"
echo 'bootstrap fixtures: passed'
