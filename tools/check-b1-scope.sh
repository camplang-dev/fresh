#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
workspace_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"
before_manifest="$repo_root/tmp/B1.1-before-outside-beta.sha256"
after_manifest="$repo_root/tmp/B1.1-after-outside-beta.sha256"
evidence="$repo_root/docs/evidence/B1.1-scope-manifest.sha256"

if [ ! -f "$before_manifest" ]; then

	echo "B1.1 scope check: missing initial manifest" >&2
	exit 20
fi

(
	cd "$workspace_root"
	find . \
		-path './beta' -prune -o \
		-path '*/.git' -prune -o \
		-path '*/bin' -prune -o \
		-path '*/cache' -prune -o \
		-path '*/tmp' -prune -o \
		-type f -print0 |
		sort -z |
		xargs -0 shasum -a 256
) > "$after_manifest"

if ! cmp -s "$before_manifest" "$after_manifest"; then

	echo "B1.1 scope check: a file outside beta changed" >&2
	diff -u "$before_manifest" "$after_manifest" | sed -n '1,160p' >&2 || true
	exit 21
fi

cp "$after_manifest" "$evidence"
echo "B1.1 scope check: no files outside beta changed"
