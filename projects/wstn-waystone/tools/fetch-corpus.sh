#!/usr/bin/env sh
set -eu

corpus_dir="${WAYSTONE_CORPUS_DIR:-tmp/corpus}"
mkdir -p "$corpus_dir"

fetch_archive() {
	name="$1"
	url="$2"
	sha256="$3"
	output="$corpus_dir/$name"

	if [ ! -f "$output" ]; then
		echo "fetch $name"
		curl -L --fail -o "$output" "$url"
	else
		echo "reuse $name"
	fi

	actual="$(shasum -a 256 "$output" | awk '{ print $1 }')"
	if [ "$actual" != "$sha256" ]; then
		echo "checksum mismatch for $name" >&2
		echo "expected $sha256" >&2
		echo "actual   $actual" >&2
		exit 1
	fi

	echo "verified $name"
}

fetch_archive \
	"zlib-1.3.2.tar.xz" \
	"https://zlib.net/zlib-1.3.2.tar.xz" \
	"d7a0654783a4da529d1bb793b7ad9c3318020af77667bcae35f95d0e42a792f3"

fetch_archive \
	"libpng-1.6.58.tar.xz" \
	"https://downloads.sourceforge.net/project/libpng/libpng16/1.6.58/libpng-1.6.58.tar.xz" \
	"28eb403f51f0f7405249132cecfe82ea5c0ef97f1b32c5a65828814ae0d34775"

echo "corpus archives are ready in $corpus_dir"
