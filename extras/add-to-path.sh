#!/usr/bin/env sh
# Adds this release's bin folder to the path in your shell profile. --dry-run says what it would add.
set -eu

dry_run=0
case "${1:-}" in
	'') ;;
	--dry-run) dry_run=1 ;;
	*) echo "usage: add-to-path.sh [--dry-run]" >&2; exit 2 ;;
esac

root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
bin_dir="$root/bin"
if [ ! -f "$bin_dir/campc" ]; then
	echo "add-to-path: there is no $bin_dir/campc. Build Camp first (see README.md). Nothing was changed." >&2
	exit 1
fi

# The bin folder as one single-quoted shell word.
quoted="'$(printf '%s' "$bin_dir" | sed "s/'/'\\\\''/g")'"
line="export PATH=$quoted:\"\$PATH\""
case "$(basename "${SHELL:-sh}")" in
	zsh) profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
	bash) if [ "$(uname -s)" = Darwin ]; then profile="$HOME/.bash_profile"; else profile="$HOME/.bashrc"; fi ;;
	*) profile="$HOME/.profile" ;;
esac
if [ -f "$profile" ] && grep -qxF -- "$line" "$profile"; then
	echo "$profile already adds $bin_dir to your path."
elif [ "$dry_run" -eq 1 ]; then
	echo "dry run: would add this line to $profile:"
	echo "  $line"
else
	printf '\n# Camp language tools\n%s\n' "$line" >> "$profile"
	echo "Added $bin_dir to your path in $profile. Open a new shell to use campc."
fi
if [ -n "${CAMP_HOME:-}" ] && [ "$CAMP_HOME" != "$root" ]; then
	echo "warning: CAMP_HOME is set to $CAMP_HOME, so campc takes the standard library from there. Unset it to use this release." >&2
fi
