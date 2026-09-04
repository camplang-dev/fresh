#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
if [ "${1:-}" = "--plan" ]; then
	echo 'camp-core'
	echo 'camp-build'
	echo 'camp-workspace'
	echo 'camp-service'
	echo 'wstn-core'
	exit 0
fi
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"
(cd "$repo_root/projects/camp-compiler/modules/camp-core" && "$tool" build camp-core.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-build" && "$tool" build camp-build.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-workspace" && "$tool" build camp-workspace.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-service" && "$tool" build camp-service.campbuild)
(cd "$repo_root/projects/wstn-waystone/modules/wstn-core" && "$tool" build wstn-core.campbuild)
printf '{"result":"passed","modules":["camp-core","camp-build","camp-workspace","camp-service","wstn-core"]}\n'
