#!/usr/bin/env bash
set -euo pipefail

if (( $# != 3 )); then
	echo "usage: package-native.sh exe|lib SOURCE.c OUTPUT" >&2
	exit 2
fi

kind="$1"
source="$2"
output="$3"
cc_bin="${CC:-cc}"

mkdir -p "$(dirname "$output")"

case "$kind" in
	exe)
		"${cc_bin}" -std=c11 -O2 "$source" -o "$output"
		;;
	lib)
		if [[ "$(uname -s)" == "Darwin" ]]; then
			"${cc_bin}" -std=c11 -O2 -dynamiclib "$source" -o "$output"
		else
			"${cc_bin}" -std=c11 -O2 -shared -fPIC "$source" -o "$output"
		fi
		;;
	*)
		echo "package-native.sh: kind must be exe or lib" >&2
		exit 2
		;;
esac
