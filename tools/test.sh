#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"
(cd "$repo_root/projects/camp-compiler/modules/camp-core" && "$tool" test camp-core.campbuild)
(cd "$repo_root/projects/wstn-waystone/modules/wstn-core" && "$tool" test wstn-core.campbuild)
printf '{"result":"passed","suite":"baseline"}\n'
