#!/bin/sh
# Packs C trees into one archive, byte for byte. Each directory directly under
# TREES holds one tree, its tree.manifest and its qualification.record.
#
# usage: pack.sh TREES BUNDLE.tar
set -eu
[ $# -eq 2 ] || { echo "usage: $0 TREES BUNDLE.tar" >&2; exit 2; }
for tree in "$1"/*/; do
	[ -f "$tree/tree.manifest" ] && [ -f "$tree/qualification.record" ] || { echo "$tree: not a tree with a record" >&2; exit 1; }
done
COPYFILE_DISABLE=1 tar --no-xattrs -cf "$2" -C "$1" .
