#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
workspace_root="$(CDPATH= cd -- "$repo_root/.." && pwd)"
before_manifest="$repo_root/tmp/B1.1-before-outside-beta.sha256"
after_manifest="$repo_root/tmp/B1.1-after-outside-beta.sha256"
evidence="$repo_root/docs/evidence/B1.1-scope-manifest.sha256"

write_manifest() {
	for project_root in dev waystone packages playground; do

		project_path="$workspace_root/$project_root"
		if [ ! -d "$project_path/.git" ]; then

			continue
		fi

		if [ -n "$(git -C "$project_path" status --porcelain --untracked-files=all)" ]; then

			echo "B1.1 scope check: dirty protected worktree $project_root" >&2
			exit 22
		fi

		# A Git tree object is a content-addressed hash of every tracked path and
		# blob. The status check above additionally catches unstaged/untracked work.
		printf '%s\t%s\n' "$project_root" "$(git -C "$project_path" rev-parse HEAD^{tree})"
	done
}

if [ "${1:-}" = "--record" ]; then

	write_manifest > "$before_manifest"
	mkdir -p "$(dirname "$evidence")"
	cp "$before_manifest" "$evidence"
	echo "B1.1 scope check: protected-worktree baseline recorded"
	exit 0
fi

if [ ! -f "$before_manifest" ]; then

	echo "B1.1 scope check: missing initial manifest" >&2
	exit 20
fi

write_manifest > "$after_manifest"

if ! cmp -s "$before_manifest" "$after_manifest"; then

	echo "B1.1 scope check: protected source content changed" >&2
	diff -u "$before_manifest" "$after_manifest" >&2 || true
	exit 21
fi

echo "B1.1 scope check: protected worktrees unchanged"
