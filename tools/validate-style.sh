#!/usr/bin/env bash
set -euo pipefail

input_root="${1:-}"

if [ -z "$input_root" ] || [ ! -d "$input_root" ]; then

	echo "usage: validate-style.sh <source-root>" >&2
	exit 64
fi

status=0

# Factorytest fixture sources use the golden testing standard's names and
# shape (factorytest-golden-testing.md), rather than maintained-source names.
while IFS= read -r -d '' source_file; do

	base_name="$(basename "$source_file")"
	case "$base_name" in
		[a-z]*_[a-z0-9_]*.camp) ;;
		*)
			echo "$source_file: source filename must be <namespace>_<lower_snake_case_feature>.camp" >&2
			status=1
			;;
	esac

	if rg -n '^ +[^ ]' "$source_file" >/dev/null; then

		echo "$source_file: leading indentation must use tabs, not spaces" >&2
		status=1
	fi

	if rg -n '^namespace (Camp|Wstn|Std|Ext)::' "$source_file" >/dev/null; then

		echo "$source_file: namespaces must be flat" >&2
		status=1
	fi

	if rg -n '^/// @remarks' "$source_file" >/dev/null && ! rg -n '^/// [^@].*[.!?]$' "$source_file" >/dev/null; then

		echo "$source_file: a remarks block requires a one- or two-sentence summary" >&2
		status=1
	fi

	if rg -n '^/// - [^:]+$|^/// @returns$' "$source_file" >/dev/null; then

		echo "$source_file: malformed documentation tag" >&2
		status=1
	fi
done < <(find "$input_root" -type f -name '*.camp' \
	-not -path '*/bin/*' \
	-not -path '*/cache/*' \
	-not -path '*/pub/*' \
	-not -path '*/tmp/*' \
	-not -path '*/modules/camp-testsuite/goldens/*' \
	-not -path '*/modules/camp-scenarios/*/*/*' \
	-not -path '*/tests/assets/*' -print0 | sort -z)

exit "$status"
