#!/bin/sh
# Builds camp-service as a shared library and runs this Camp client of it, which sees the library only through its shared interface.
# It runs in its own process with its own time limit (default 900 s, set by CAMP_SHARED_CONSUMER_SECONDS) because the cold
# shared build of the whole service is far longer than a camp-cli test may take.
set -eu
campc="${1:?usage: run.sh /path/to/campc}"
here="$(cd "$(dirname "$0")" && pwd)"
limit="${CAMP_SHARED_CONSUMER_SECONDS:-900}"
status=0
python3 - "$limit" "$here" "$campc" <<'PY' || status=$?
import os, signal, subprocess, sys
limit, here, campc = int(sys.argv[1]), sys.argv[2], sys.argv[3]
env = {k: v for k, v in os.environ.items() if k != "CAMP_HOME"}
process = subprocess.Popen([campc, "test", "shared-consumer.campbuild", "--target", "host"], cwd=here, env=env, start_new_session=True)
try:
    sys.exit(process.wait(timeout=limit))
except subprocess.TimeoutExpired:
    os.killpg(process.pid, signal.SIGKILL)
    print(f"shared_consumer: timed out after {limit} s", file=sys.stderr)
    sys.exit(124)
PY
rm -rf "$here/bin"
exit "$status"
