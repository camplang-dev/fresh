#!/usr/bin/env bash
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"

if rg -n '^namespace (Camp|Wstn|Std|Ext)::' \
	"$repo_root/projects/camp-compiler" \
	"$repo_root/projects/wstn-waystone/modules" \
	"$repo_root/projects/std-lib" \
	"$repo_root/projects/ext-ansiterm" \
	"$repo_root/projects/ext-argparser" \
	"$repo_root/projects/ext-json" -g '*.camp' >/dev/null; then

	echo "SEED100 nested-beta-namespace" >&2
	exit 1
fi

if rg -n '(^|\.\./)(dev|packages|playground)(/|$)|/Users/|/home/' \
	"$repo_root/projects" -g '*.camp' -g '*.campbuild' -g '*.sh' -g '*.ps1' >/dev/null; then

	echo "SEED101 beta-reach-back" >&2
	exit 1
fi

if rg -n '^public (?:escaped )?(?:abstract )?(?:fixed )?(?:class|struct|enum|interface|newtype|delegate) (?!Ansi)' \
	"$repo_root/projects/ext-ansiterm/src" -g '*.camp' --pcre2 >/dev/null; then

	echo "SEED102 unprefixed-AnsiTerm-public-type" >&2
	exit 1
fi

echo "seeded beta world validation: passed"
