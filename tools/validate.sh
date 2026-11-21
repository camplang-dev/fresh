#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
"$repo_root/tools/validate-plan.sh"
"$repo_root/tools/validate-structure.sh"
"$repo_root/tools/validate-portability.sh"
"$repo_root/tools/validate-seeded-world.sh"
"$repo_root/tools/sync-std-lib.sh" --verify
"$repo_root/tools/validate-projection-coverage.sh"
"$repo_root/tools/validate-public-docs.sh"
PY=python3; command -v python3 > /dev/null 2>&1 || PY=python
"$PY" "$repo_root/tools/generate-diagnostics.py" --check
printf '{"result":"passed","role":"validate"}\n'
