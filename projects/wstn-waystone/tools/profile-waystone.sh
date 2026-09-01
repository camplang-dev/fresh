#!/usr/bin/env bash
set -euo pipefail

campc="${CAMP:-}"
if [[ -z "${campc}" ]]; then
	echo "profile-waystone: set CAMP to a compatible compiler executable" >&2
	exit 64
fi
mkdir -p tmp

if [[ ! -x bin/waystone || ! -x bin/waystone-c99 || ! -x bin/waystone-aot ]]; then
	tools/build-deliverables.sh >/dev/null
fi

source_file="tmp/profile-checksum.c"
wir_file="tmp/profile-checksum.wir"
asm_file="tmp/profile-checksum.asm"
pack_file="tmp/profile-checksum-package.c"

printf '%s\n' \
	'int checksum(int n) {' \
	'    int i = 0;' \
	'    int sum = 0;' \
	'    while (i < n) {' \
	'        sum += (i * 3) ^ (i + 7);' \
	'        i++;' \
	'    }' \
	'    return sum;' \
	'}' \
	'int main() { return checksum(16); }' \
	> "$source_file"

echo "profile: c99 compile"
time bin/waystone-c99 compile -o "$wir_file" "$source_file"

echo "profile: verify"
time bin/waystone verify "$wir_file"

echo "profile: run"
set +e
time bin/waystone run "$wir_file"
run_status=$?
set -e
echo "profile: run exit ${run_status}"

echo "profile: aot assembly"
time bin/waystone-aot emit-asm -o "$asm_file" "$wir_file"

echo "profile: package executable stub"
time bin/waystone package-exe -o "$pack_file" "$wir_file"

echo "profile: targeted runtime tests"
time "$campc" test modules/wstn-runtime/wstn-runtime.campbuild >/dev/null
