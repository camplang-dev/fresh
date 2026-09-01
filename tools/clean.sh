#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
dry_run=0
[ "${1:-}" = "--dry-run" ] && dry_run=1
for root in "$repo_root/projects/camp-compiler/bin" "$repo_root/projects/wstn-waystone/bin"; do
	if [ "$dry_run" = 1 ]; then echo "$root"; continue; fi
	[ -e "$root" ] || continue
	mv "$root" "$repo_root/tmp/clean-$(basename "$(dirname "$root")")-$(date +%s)"
done
printf '{"result":"passed","role":"clean"}\n'
