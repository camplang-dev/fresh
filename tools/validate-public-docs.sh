#!/usr/bin/env bash
# Fails when a public or exported compiler declaration has no `///` documentation comment.
# A destructor and a one-line accessor over a field (`getX() => this.x;`, `isX`, `hasX`, `succeeded`,
# `raw`) are exempt: the documented type already says what they return.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
status=0
for source_file in "$repo_root"/projects/camp-compiler/modules/*/src/*.camp; do
	awk -v file="${source_file#"$repo_root"/}" '
		function exempt(line) {
			if (line ~ /~[A-Za-z_]+\(/) return 1
			if (line ~ /(get[A-Za-z0-9_]*|is[A-Z][A-Za-z0-9_]*|has[A-Z][A-Za-z0-9_]*|raw|succeeded)\(\) =>/) return 1
			return 0
		}
		{ lines[NR] = $0 }
		END {
			for (i = 1; i <= NR; i++) {
				if (lines[i] !~ /^\t?(public|export)[ \t]/) continue
				if (exempt(lines[i])) continue
				k = i - 1
				while (k > 0 && (lines[k] ~ /^[ \t]*@/ || lines[k] ~ /^[ \t]*requires[ \t]*\(.*\)[ \t\r]*$/)) k--
				if (k < 1 || lines[k] !~ /^[ \t]*\/\/\//) {
					gsub(/^[ \t]+/, "", lines[i])
					printf "%s:%d: public declaration without documentation: %s\n", file, i, substr(lines[i], 1, 80)
					bad = 1
				}
			}
			exit bad
		}' "$source_file" || status=1
done
if [ "$status" -ne 0 ]; then
	exit 1
fi
printf '{"result":"passed","role":"public-docs"}\n'
