#!/bin/sh
# Builds camp-service as a shared library and runs this Camp client of it, which sees the library only through its shared interface.
set -eu
campc="${1:?usage: run.sh /path/to/campc}"
here="$(cd "$(dirname "$0")" && pwd)"
(cd "$here" && env -u CAMP_HOME "$campc" test shared-consumer.campbuild --target host)
rm -rf "$here/bin"
