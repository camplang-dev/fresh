#!/bin/sh
# Qualifies every tree of a bundle on this macOS or glibc host. Nothing is
# generated here: each tree is checked against its record's digest and built.
#
# usage: qualify.sh CAMPC BUNDLE.tar WORK
#   CAMPC       the bootstrap compiler
#   BUNDLE.tar  an archive pack.sh wrote
#   WORK        a directory that does not exist yet
# On glibc, WSTN_FIXTURE_ARCH=x86 qualifies the 32-bit target instead of x64.
set -u
[ $# -eq 3 ] || { echo "usage: $0 CAMPC BUNDLE.tar WORK" >&2; exit 2; }
campc=$1
bundle=$2
work=$3
lanes=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
[ ! -e "$work" ] || { echo "$work already exists" >&2; exit 2; }
mkdir -p "$work/trees" "$work/out" || exit 1
work=$(CDPATH= cd -- "$work" && pwd)
tar -xf "$bundle" -C "$work/trees" || exit 1
"$campc" --version
failed=0
count=0
for tree in "$work"/trees/*/; do
	tree=${tree%/}
	name=${tree##*/}
	count=$((count + 1))
	echo "== $name"
	bad=0
	WSTN_QUALIFY_TREE=$tree WSTN_QUALIFY_WORK=$work/out/$name "$campc" test "$lanes/../wstn-toolchain.campbuild" \
		--filter theLaneTreeAgreesWithItsRecord > "$work/out/$name.log" 2>&1 || { bad=1; cat "$work/out/$name.log"; }
	cat "$work/out/$name/qualification.txt" || bad=1
	failed=$((failed + bad))
done
echo "qualified $count trees, $failed failed"
[ "$failed" -eq 0 ] && [ "$count" -ne 0 ]
