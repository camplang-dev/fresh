#!/usr/bin/env bash
set -euo pipefail

waystone="${WAYSTONE:-bin/waystone}"
if [[ ! -x "${waystone}" ]]; then
	echo "test-wirs-interruption: set WAYSTONE to the Waystone executable" >&2
	exit 64
fi

mkdir -p tmp
run_dir="$(mktemp -d tmp/wirs-interruption.XXXXXX)"
awk 'BEGIN { for (i = 0; i < 200000; i++) print "; 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef" }' > "${run_dir}/large.wirs"
printf 'T1 TYPE void\nmain PROC () -> T1\nREGISTERS T1\nRET.VOID\nmain ENDP\n' >> "${run_dir}/large.wirs"

"${waystone}" assemble "${run_dir}/large.wirs" -o "${run_dir}/interrupted.wir" &
child=$!
sleep 0.02
if ! kill -TERM "${child}" 2> /dev/null; then
	echo "test-wirs-interruption: assembler completed before interruption" >&2
	exit 1
fi
set +e
wait "${child}"
status=$?
set -e
if [[ "${status}" -eq 0 || -e "${run_dir}/interrupted.wir" ]]; then
	echo "test-wirs-interruption: interrupted output was published" >&2
	exit 1
fi

echo "WIRS interrupted publication passed in ${run_dir}"
