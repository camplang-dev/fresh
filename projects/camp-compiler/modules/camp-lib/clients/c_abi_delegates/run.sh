#!/bin/sh
# Builds the delegates library, compiles the C client under strict C99 against its generated header, and runs it.
set -eu
campc="${1:?usage: run.sh /path/to/campc}"
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/out"
rm -rf "$out"
case "$(uname -s)" in
Darwin) library="$out/libdelegates.dylib"; search="DYLD_LIBRARY_PATH" ;;
*) library="$out/libdelegates.so"; search="LD_LIBRARY_PATH" ;;
esac
(cd "$here" && "$campc" build delegates.campbuild --target host -o "$library")
cc -std=c99 -pedantic-errors -Wall -Wextra -Werror -I"$out" "$here/client.c" -L"$out" -ldelegates -o "$out/client"
env "$search=$out" "$out/client"
