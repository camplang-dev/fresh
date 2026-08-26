#!/usr/bin/env bash
set -euo pipefail

campc="${CAMP:-../dev/bin/campc}"
profile="${PROFILE:-DEBUG}"
stamp="$(date +%Y%m%d-%H%M%S)"

mkdir -p bin tmp
shopt -s nullglob
stale=(bin/*)
if (( ${#stale[@]} > 0 )); then
	mkdir -p "tmp/stale-bin-${stamp}"
	for path in "${stale[@]}"; do
		mv "$path" "tmp/stale-bin-${stamp}/"
	done
fi

"${campc}" restore src/waystone/waystone.campbuild
"${campc}" restore src/waystone-cli/waystone-cli.campbuild
"${campc}" restore src/waystone-lib/waystone-lib.campbuild

"${campc}" build src/waystone/waystone.campbuild
"${campc}" build src/waystone-c99-cli/waystone-c99-cli.campbuild
"${campc}" build src/waystone-aot-cli/waystone-aot-cli.campbuild
"${campc}" build src/waystone-lib/waystone-lib.campbuild

exec_dir="$(find bin -maxdepth 1 -type d -name "*_${profile}" ! -name "*_shared_${profile}" | sort | head -n 1)"
shared_dir="$(find bin -maxdepth 1 -type d -name "*_shared_${profile}" | sort | head -n 1)"

if [[ -z "${exec_dir}" || -z "${shared_dir}" ]]; then
	echo "build-deliverables: expected artifact directories were not produced" >&2
	exit 1
fi

ln -sf "${exec_dir#bin/}/waystone" bin/waystone
ln -sf "${exec_dir#bin/}/waystone-c99" bin/waystone-c99
ln -sf "${exec_dir#bin/}/waystone-aot" bin/waystone-aot
ln -sf ../tools/package-native.sh bin/waystone-package-native

shared_file="$(find "${shared_dir}" -maxdepth 1 -type f \( -name "libwaystone.*" -o -name "waystone.*" \) | sort | head -n 1)"
if [[ -z "${shared_file}" ]]; then
	echo "build-deliverables: expected shared library was not produced" >&2
	exit 1
fi
ln -sf "${shared_file#bin/}" "bin/$(basename "${shared_file}")"

echo "Built Waystone deliverables in bin/"
