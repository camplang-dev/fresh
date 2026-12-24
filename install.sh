#!/usr/bin/env sh
# Installs a release of Camp on Linux or macOS; install.ps1 is the Windows installer.
set -eu

version=latest
install_dir="${HOME:-}/.camp"
repo=camplang-dev/fresh
download_base=''
no_path=0
dry_run=0

usage() {
	cat <<'USAGE'
Usage: install.sh [options]

Options:
  --version <tag>          Release to install, such as v0.16.0. Defaults to the latest.
  --install-dir <path>     Install folder. Defaults to ~/.camp.
  --no-path                Don't add the bin folder to your shell profile.
  --repo <owner/name>      GitHub repository. Defaults to camplang-dev/fresh.
  --download-base <from>   A folder or URL that holds the release's archive and its .sha256 file,
                           in place of the GitHub release. Needs --version.
  --dry-run                Say what would be installed, and change nothing.
  -h, --help               Show this help.
USAGE
}

fail() { echo "install: $*" >&2; exit 1; }

while [ "$#" -gt 0 ]; do
	case "$1" in
		--version) version="${2:?--version needs a release tag}"; shift 2 ;;
		--install-dir) install_dir="${2:?--install-dir needs a folder}"; shift 2 ;;
		--no-path) no_path=1; shift ;;
		--repo) repo="${2:?--repo needs owner/name}"; shift 2 ;;
		--download-base) download_base="${2:?--download-base needs a folder or URL}"; shift 2 ;;
		--dry-run) dry_run=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "install: unknown option: $1" >&2; usage >&2; exit 2 ;;
	esac
done

need() { command -v "$1" > /dev/null 2>&1 || fail "required tool is missing: $1"; }

case "$(uname -s):$(uname -m)" in
	Linux:x86_64|Linux:amd64) rid=linux-x64 ;;
	Linux:i386|Linux:i686) rid=linux-x86 ;;
	Darwin:x86_64) rid=osx-x64 ;;
	Darwin:arm64)
		rid=osx-x64
		echo "Camp has no arm64 macOS release yet; installing the x64 one, which runs under Rosetta." ;;
	*) fail "unsupported platform: $(uname -s) $(uname -m)" ;;
esac

if [ "$version" = latest ]; then
	[ -z "$download_base" ] || fail "--download-base needs --version"
	need curl
	tag="$(curl -fsSL "https://api.github.com/repos/$repo/releases?per_page=20" 2> /dev/null | tr '{,' '\n\n' |
		sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
	[ -n "$tag" ] || fail "could not find a published release of $repo"
	version="$tag"
fi
[ -n "$download_base" ] || download_base="https://github.com/$repo/releases/download/$version"
asset="camp-$version-$rid.tar.gz"

case "$install_dir" in /*) ;; *) install_dir="$(pwd)/$install_dir" ;; esac
install_dir="${install_dir%/}"
[ -n "$install_dir" ] || fail "the install folder can't be /"

echo "Camp $version"
echo "platform: $rid"
echo "install:  $install_dir"
if [ "$dry_run" -eq 1 ]; then
	echo "dry run: would install $download_base/$asset"
	exit 0
fi

# Only an earlier installation of Camp, or an empty folder, is replaced.
if [ -e "$install_dir" ]; then
	[ -d "$install_dir" ] || fail "$install_dir is not a folder"
	if [ -n "$(ls -A "$install_dir")" ] && { [ ! -f "$install_dir/VERSION" ] || [ ! -f "$install_dir/bin/campc" ]; }; then
		fail "$install_dir holds files that are not a Camp installation; choose another --install-dir"
	fi
fi

need tar
parent="$(dirname "$install_dir")"
mkdir -p "$parent"
# The archive is unpacked beside the install folder, so that moving it into place is one rename.
staging="$(mktemp -d "$parent/.camp-install.XXXXXX")" || fail "cannot write to $parent"
trap 'rm -rf "$staging"' EXIT

fetch() {
	case "$download_base" in
		*://*) need curl; curl -fsSL "$download_base/$1" -o "$staging/$1" || fail "could not download $download_base/$1" ;;
		*) cp "$download_base/$1" "$staging/$1" || fail "could not copy $download_base/$1" ;;
	esac
}
fetch "$asset"
fetch "$asset.sha256"

if command -v sha256sum > /dev/null 2>&1; then
	actual="$(sha256sum "$staging/$asset" | cut -c1-64)"
elif command -v shasum > /dev/null 2>&1; then
	actual="$(shasum -a 256 "$staging/$asset" | cut -c1-64)"
else
	fail "neither sha256sum nor shasum is available, so the download can't be checked"
fi
expected="$(cut -c1-64 "$staging/$asset.sha256")"
[ "$actual" = "$expected" ] || fail "checksum mismatch for $asset: expected $expected, got $actual"

tar -xzf "$staging/$asset" -C "$staging"
unpacked="$staging/camp-$version-$rid"
[ -f "$unpacked/bin/campc" ] && [ -f "$unpacked/VERSION" ] || fail "$asset does not hold a Camp installation"
chmod +x "$unpacked/bin/campc" "$unpacked/bin/camp-lsp" "$unpacked/bin/camp-dap"
# The new compiler must run here before it replaces anything.
reported="$(env -u CAMP_HOME "$unpacked/bin/campc" --version)" || fail "the downloaded campc does not run on this machine"

if [ -e "$install_dir" ]; then
	mv "$install_dir" "$staging/previous" || fail "could not move the earlier installation aside"
fi
if ! mv "$unpacked" "$install_dir"; then
	[ ! -e "$staging/previous" ] || mv "$staging/previous" "$install_dir"
	fail "could not install into $install_dir"
fi

bin_dir="$install_dir/bin"
# The bin folder as one single-quoted shell word.
quoted="'$(printf '%s' "$bin_dir" | sed "s/'/'\\\\''/g")'"
line="export PATH=$quoted:\"\$PATH\""
if [ "$no_path" -eq 1 ]; then
	echo ""
	echo "Add Camp to your path with:"
	echo "  $line"
else
	case "$(basename "${SHELL:-sh}")" in
		zsh) profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
		bash) if [ "$(uname -s)" = Darwin ]; then profile="$HOME/.bash_profile"; else profile="$HOME/.bashrc"; fi ;;
		*) profile="$HOME/.profile" ;;
	esac
	if [ -f "$profile" ] && grep -qxF -- "$line" "$profile"; then
		echo "$profile already adds Camp to your path."
	else
		printf '\n# Camp language tools\n%s\n' "$line" >> "$profile"
		echo "Added Camp to your path in $profile. Open a new shell to use campc."
	fi
fi
if [ -n "${CAMP_HOME:-}" ] && [ "$CAMP_HOME" != "$install_dir" ]; then
	echo "warning: CAMP_HOME is set to $CAMP_HOME, so campc takes the standard library from there. Unset it to use this release." >&2
fi

echo ""
echo "Camp $version installed: $reported"
echo ""
echo "Optional editor setup:"
echo "  VS Code:  $install_dir/extras/editors/vscode/install.sh"
echo "  Sublime:  $install_dir/extras/editors/sublime/install.sh"
echo "  micro:    $install_dir/extras/editors/micro/install.sh"
echo "  Vim:      $install_dir/extras/editors/vim/install.sh"
echo "  Fresh:    $install_dir/extras/editors/fresh/install.sh"
