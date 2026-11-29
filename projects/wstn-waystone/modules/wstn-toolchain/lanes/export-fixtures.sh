#!/bin/sh
# Writes the fixture C trees and their records, and packs them for the other lanes.
# Run on macOS.
#
# usage: export-fixtures.sh CAMPC BUNDLE.tar
#   CAMPC       the bootstrap compiler
#   BUNDLE.tar  the archive to write
set -eu
[ $# -eq 2 ] || { echo "usage: $0 CAMPC BUNDLE.tar" >&2; exit 2; }
campc=$1
bundle=$2
lanes=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
trees=$(mktemp -d)
WSTN_QUALIFY_EXPORT=$trees "$campc" test "$lanes/../wstn-toolchain.campbuild" --filter theFixtureTreesAreWritten
"$lanes/pack.sh" "$trees" "$bundle"
