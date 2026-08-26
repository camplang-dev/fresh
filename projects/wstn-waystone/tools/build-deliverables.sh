#!/usr/bin/env bash
set -euo pipefail

campc="${CAMP:-../dev/bin/campc}"
if [[ "${campc}" == */* ]]; then
	campc_dir="$(cd "$(dirname "${campc}")" && pwd)"
	campc="${campc_dir}/$(basename "${campc}")"
fi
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

(cd src/waystone && "${campc}" restore waystone.campbuild)
(cd src/waystone-cli && "${campc}" restore waystone-cli.campbuild)
(cd src/waystone-lib && "${campc}" restore waystone-lib.campbuild)

(cd src/waystone && "${campc}" build waystone.campbuild)
(cd src/waystone-c99-cli && "${campc}" build waystone-c99-cli.campbuild)
(cd src/waystone-aot-cli && "${campc}" build waystone-aot-cli.campbuild)
(cd src/waystone-lib && "${campc}" build waystone-lib.campbuild)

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
