#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
dry_run=0
[ "${1:-}" = "--dry-run" ] && dry_run=1
for root in "$repo_root/projects/camp-compiler/bin" "$repo_root/projects/wstn-waystone/bin"; do
	[ -e "$root" ] || continue
	if [ "$dry_run" = 1 ]; then echo "$root"; else mv "$root" "$repo_root/tmp/clean-$(basename "$(dirname "$root")")-$(date +%s)"; fi
done
printf '{"result":"passed","role":"clean"}\n'
