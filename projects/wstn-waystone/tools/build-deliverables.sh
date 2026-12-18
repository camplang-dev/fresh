#!/usr/bin/env bash
set -euo pipefail

campc="${CAMP:-}"
if [[ -z "${campc}" ]]; then
	echo "build-deliverables: set CAMP to a compatible compiler executable" >&2
	exit 64
fi
if [[ "${campc}" == */* ]]; then
	campc_dir="$(cd "$(dirname "${campc}")" && pwd)"
	campc="${campc_dir}/$(basename "${campc}")"
fi
profile="${PROFILE:-DEBUG}"
case "$profile" in
	DEBUG|RELEASE) ;;
	*) echo "build-deliverables: PROFILE must be DEBUG or RELEASE" >&2; exit 64 ;;
esac

case "$(uname -s):$(uname -m)" in
	Darwin:x86_64) target=clang-macos-x64 ;;
	Darwin:arm64) target=clang-macos-arm64 ;;
	Linux:x86_64) target=gcc-linux-x64 ;;
	MSYS*:x86_64|MINGW*:x86_64|CYGWIN*:x86_64) target=msvc-windows-x64 ;;
	*) echo "build-deliverables: unsupported build host" >&2; exit 64 ;;
esac

cd -- "$(dirname -- "$0")/.."
for module in wstn-tool wstn-cli wstn-lib; do
	(cd "modules/$module" && "$campc" restore "$module.campbuild")
done
for module in wstn-tool wstn-c99-cli wstn-aot-cli wstn-lib; do
	(cd "modules/$module" && "$campc" build "$module.campbuild" --target "$target" --profile "$profile")
done

exec_dir="${target}_${profile}"
shared_dir="lib/${target}_shared_${profile}"
exe_suffix=''
case "$target" in
	*-windows-*) exe_suffix=.exe; library_file=waystone.dll ;;
	*-macos-*) library_file=libwaystone.dylib ;;
	*) library_file=libwaystone.so ;;
esac
tools=(waystone waystone-c99 waystone-aot)
publication=("$library_file" waystone.h waystone.shared.wir waystone.shared.manifest)
if [[ -f "bin/$shared_dir/waystone.lib" ]]; then
	publication+=(waystone.lib)
fi
for program in "${tools[@]}"; do
	if [[ ! -f "bin/$exec_dir/$program$exe_suffix" ]]; then
		echo "build-deliverables: missing bin/$exec_dir/$program$exe_suffix" >&2
		exit 1
	fi
done
for file in "${publication[@]}"; do
	if [[ ! -f "bin/$shared_dir/$file" ]]; then
		echo "build-deliverables: missing bin/$shared_dir/$file" >&2
		exit 1
	fi
done
for program in "${tools[@]}"; do
	ln -sf "$exec_dir/$program$exe_suffix" "bin/$program$exe_suffix"
done
for file in "${publication[@]}"; do
	ln -sf "$shared_dir/$file" "bin/$file"
done
ln -sf ../tools/package-native.sh bin/waystone-package-native

echo "Built Waystone deliverables in bin/"
