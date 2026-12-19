#!/bin/sh
# Builds the shared library `layout`, compiles the C client under strict C99 against its generated header and runs
# it, then builds and runs the Camp client of the same library.
set -eu
campc="${1:?usage: run.sh /path/to/campc}"
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/out"
rm -rf "$out"
case "$(uname -s)" in
Darwin) library="$out/liblayout.dylib"; search="DYLD_LIBRARY_PATH" ;;
*) library="$out/liblayout.so"; search="LD_LIBRARY_PATH" ;;
esac
(cd "$here" && "$campc" build shared.campbuild --target host -o "$library")
cc -std=c99 -pedantic-errors -Wall -Wextra -Werror -I"$out" "$here/client.c" -L"$out" -llayout -o "$out/client"
env "$search=$out" "$out/client"
(cd "$here" && "$campc" run client.campbuild --target host)
