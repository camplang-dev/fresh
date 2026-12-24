#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
git -C "$repo_root" rev-parse --show-toplevel >/dev/null

if git -C "$repo_root" grep --untracked -IqE '^namespace (Camp|Wstn|Std|Ext)::' -- \
	':(glob)projects/camp-compiler/**/*.camp' \
	':(glob)projects/wstn-waystone/modules/**/*.camp' \
	':(glob)projects/std-lib/**/*.camp' \
	':(glob)projects/ext-ansiterm/**/*.camp' \
	':(glob)projects/ext-argparser/**/*.camp' \
	':(glob)projects/ext-json/**/*.camp'; then

	echo "SEED100 nested-beta-namespace" >&2
	exit 1
fi

if git -C "$repo_root" grep --untracked -IqE '(^|\.\./)(dev|packages|playground)(/|$)|/Users/|/home/' -- \
	':(glob)projects/**/*.camp' ':(glob)projects/**/*.campbuild' \
	':(glob)projects/**/*.sh' ':(glob)projects/**/*.ps1'; then

	echo "SEED101 beta-reach-back" >&2
	exit 1
fi

# No tracked file may name a path into a bootstrap checkout or a machine-specific home directory.
seed_paths=(README.md)
for directory in tools docs/contributing projects; do
	for extension in md tsv sh ps1 camp campbuild; do
		seed_paths+=(":(glob)$directory/**/*.$extension")
	done
done
if git -C "$repo_root" grep --untracked -IqE '\.\./dev/|/Users/|/home/[a-z]' -- \
	"${seed_paths[@]}" ':(exclude,glob)**/tmp/**' ':(exclude,glob)**/bin/**' \
	':(exclude)tools/validate-seeded-world.sh'; then

	echo "SEED103 bootstrap-or-machine-path" >&2
	exit 1
fi

public_type='^public (escaped )?(abstract )?(fixed )?(class|struct|enum|interface|newtype|delegate) '
if git -C "$repo_root" grep --untracked -IhE "$public_type" -- ':(glob)projects/ext-ansiterm/src/**/*.camp' \
	| grep -Ev "${public_type}Ansi" >/dev/null; then

	echo "SEED102 unprefixed-AnsiTerm-public-type" >&2
	exit 1
fi

echo "seeded beta world validation: passed"
