#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"
"$repo_root/tools/bootstrap.sh" --verify --tool "$tool"
printf '{"result":"passed","role":"bootstrap-compare"}\n'
