#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
if [ "${1:-}" = "--plan" ]; then
	echo 'camp-core'
	echo 'camp-syntax'
	echo 'camp-build'
	echo 'camp-target'
	echo 'camp-workspace'
	echo 'camp-service'
	echo 'camp-cli'
	echo 'campc'
	echo 'wstn-core'
	exit 0
fi
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"
(cd "$repo_root/projects/camp-compiler/modules/camp-core" && "$tool" build camp-core.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-syntax" && "$tool" build camp-syntax.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-build" && "$tool" build camp-build.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-target" && "$tool" build camp-target.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-workspace" && "$tool" build camp-workspace.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-service" && "$tool" build camp-service.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-cli" && "$tool" build camp-cli.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/campc" && "$tool" build campc.campbuild)
# The Release profile too, so the Release binary that run-cli-parity.sh and install.sh use is never older than the source.
(cd "$repo_root/projects/camp-compiler/modules/camp-cli" && "$tool" build camp-cli.campbuild --profile RELEASE)
(cd "$repo_root/projects/camp-compiler/modules/campc" && "$tool" build campc.campbuild --profile RELEASE)
compiler_bin="$repo_root/projects/camp-compiler/bin"
compiler_artifact=''
while IFS= read -r -d '' candidate; do
	case "$candidate" in *_TEST/*|*_COVER/*) continue ;; esac
	if [ -z "$compiler_artifact" ] || [ "$candidate" -nt "$compiler_artifact" ]; then
		compiler_artifact="$candidate"
	fi
done < <(find "$compiler_bin" -mindepth 2 -type f \( -name campc -o -name campc.exe \) -print0)
if [ -z "$compiler_artifact" ]; then
	echo 'campc product artifact was not emitted' >&2
	exit 1
fi
case "$compiler_artifact" in *.exe) compiler_name='campc.exe' ;; *) compiler_name='campc' ;; esac
cp "$compiler_artifact" "$compiler_bin/$compiler_name"
# The compiler's identity for the build fingerprint (module loading contract section 9): the commit it was built
# from, beside each compiler as `campc.stamp`. See stamp-compiler.sh.
while IFS= read -r -d '' stamped; do
	"$repo_root/tools/stamp-compiler.sh" "$stamped"
done < <(find "$compiler_bin" -type f \( -name campc -o -name campc.exe \) -print0)
(cd "$repo_root/projects/wstn-waystone/modules/wstn-core" && "$tool" build wstn-core.campbuild)
printf '{"result":"passed","modules":["camp-core","camp-syntax","camp-build","camp-target","camp-workspace","camp-service","camp-cli","campc","wstn-core"]}\n'
