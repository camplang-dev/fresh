#!/usr/bin/env bash
set -euo pipefail

waystone="${WAYSTONE:-bin/waystone}"
if [[ ! -x "${waystone}" ]]; then
	echo "test-wirs-docs: set WAYSTONE to the Waystone executable" >&2
	exit 64
fi

mkdir -p tmp
run_dir="$(mktemp -d tmp/wirs-docs.XXXXXX)"

set +e
"${waystone}" verify no-such-probe.wir > "${run_dir}/missing.out" 2> "${run_dir}/missing.err"
missing_status=$?
set -e
if [[ "${missing_status}" -ne 1 ]]; then
	echo "test-wirs-docs: missing input returned ${missing_status}, expected 1" >&2
	exit 1
fi
test ! -s "${run_dir}/missing.out"
printf "waystone: cannot read 'no-such-probe.wir': file not found\n" > "${run_dir}/missing.expected"
cmp "${run_dir}/missing.expected" "${run_dir}/missing.err"

"${waystone}" assemble --help > "${run_dir}/assemble-help.txt"
grep -F 'Usage: waystone assemble INPUT.wirs -o OUTPUT.wir' "${run_dir}/assemble-help.txt" > /dev/null
grep -F 'Exit codes:' "${run_dir}/assemble-help.txt" > /dev/null
"${waystone}" disassemble --help > "${run_dir}/disassemble-help.txt"
grep -F 'Usage: waystone disassemble INPUT.wir -o OUTPUT.wirs' "${run_dir}/disassemble-help.txt" > /dev/null
grep -F 'Exit codes:' "${run_dir}/disassemble-help.txt" > /dev/null

for source in docs/wirs/examples/*.wirs; do
	name="$(basename "${source}" .wirs)"
	"${waystone}" assemble "${source}" -o "${run_dir}/${name}.wir"
	"${waystone}" verify "${run_dir}/${name}.wir"
	"${waystone}" disassemble "${run_dir}/${name}.wir" -o "${run_dir}/${name}.1.wirs"
	"${waystone}" assemble "${run_dir}/${name}.1.wirs" -o "${run_dir}/${name}.2.wir"
	"${waystone}" disassemble "${run_dir}/${name}.2.wir" -o "${run_dir}/${name}.2.wirs"
	cmp "${run_dir}/${name}.1.wirs" "${run_dir}/${name}.2.wirs"
	cmp "${run_dir}/${name}.wir" "${run_dir}/${name}.2.wir"
done

"${waystone}" run "${run_dir}/control-flow.wir" --target host
"${waystone}" run "${run_dir}/data-structures.wir" --target host

set +e
"${waystone}" run "${run_dir}/calls.wir" --target host
calls_status=$?
"${waystone}" run "${run_dir}/native-call.wir" --target host
native_status=$?
"${waystone}" run "${run_dir}/multi-module-provider.wir" --target host
provider_status=$?
set -e
if [[ "${calls_status}" -ne 41 || "${native_status}" -ne 7 || "${provider_status}" -ne 42 ]]; then
	echo "test-wirs-docs: executable example return value differed" >&2
	exit 1
fi

set +e
hello_output="$("${waystone}" run "${run_dir}/hello-world.wir" --target host)"
hello_status=$?
set -e
if [[ "${hello_output}" != "Hello, world!" || "${hello_status}" -ne 14 ]]; then
	echo "test-wirs-docs: Hello World output or return value differed" >&2
	exit 1
fi

cat docs/wirs/examples/hello-world.wirs \
	| "${waystone}" assemble - -o - \
	| "${waystone}" disassemble - -o "${run_dir}/pipe.wirs"
"${waystone}" assemble "${run_dir}/pipe.wirs" -o "${run_dir}/pipe.wir"
"${waystone}" verify "${run_dir}/pipe.wir"

printf 'T1 TYPE c_int\nmain PROC () -> T1\nREGISTERS T1\nINST ADD.W ABC 0, 256, 0\nmain ENDP\n' > "${run_dir}/malformed.wirs"
if "${waystone}" assemble "${run_dir}/malformed.wirs" -o "${run_dir}/malformed.wir" 2> "${run_dir}/malformed.err"; then
	echo "test-wirs-docs: malformed source unexpectedly assembled" >&2
	exit 1
fi
test ! -e "${run_dir}/malformed.wir"
grep -F "${run_dir}/malformed.wirs:4:19" "${run_dir}/malformed.err" > /dev/null

{
	awk 'BEGIN { for (i = 0; i < 20000; i++) print "; 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef" }'
	printf 'T1 TYPE void\nmain PROC () -> T1\nREGISTERS T1\nRET.VOID\nmain ENDP\n'
} > "${run_dir}/large.wirs"
"${waystone}" assemble "${run_dir}/large.wirs" -o "${run_dir}/large.wir"
"${waystone}" verify "${run_dir}/large.wir"

echo "WIRS documentation examples passed in ${run_dir}"
