#!/usr/bin/env bash
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
tool="${CAMP_BOOTSTRAP_TOOL:?set CAMP_BOOTSTRAP_TOOL}"
platform=''
suite='baseline'
while [ "$#" -gt 0 ]; do
	case "$1" in
		--platform) platform="$2"; shift ;;
		--suite) suite="$2"; shift ;;
		*) echo "TEST099 invalid-argument $1" >&2; exit 99 ;;
	esac
	shift
done
case "$platform" in ''|macos|windows|linux) ;; *) echo "TEST098 invalid-platform $platform" >&2; exit 98 ;; esac
if [ "$suite" != 'baseline' ]; then echo "TEST097 unsupported-suite $suite" >&2; exit 97; fi
(cd "$repo_root/projects/camp-compiler/modules/camp-core" && "$tool" test camp-core.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-test-support" && "$tool" test camp-test-support.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-syntax" && "$tool" test camp-syntax.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-build" && "$tool" test camp-build.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-target" && "$tool" test camp-target.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-workspace" && "$tool" test camp-workspace.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-service" && "$tool" test camp-service.campbuild)
(cd "$repo_root/projects/camp-compiler/modules/camp-cli" && "$tool" test camp-cli.campbuild)
(cd "$repo_root/projects/wstn-waystone/modules/wstn-core" && "$tool" test wstn-core.campbuild)
printf '{"result":"passed","suite":"baseline","platform":"%s"}\n' "$platform"
