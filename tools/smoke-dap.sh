#!/usr/bin/env bash
# Smoke test of the installed debug adapter over real pipes: initialize, launch a small project, set a breakpoint,
# run to it, read the stack and the locals, evaluate an expression, continue to the program's exit, disconnect, and check
# that the process ends with exit code 0.
#
#   tools/smoke-dap.sh                  test bin/camp-dap below the repository root
#   tools/smoke-dap.sh path/to/camp-dap test that executable instead (a Debug build, say)
#
# Needs python3 for the pipe conversation. The project is built with --nostdlib, so no standard library is needed.
# tools/smoke-dap.ps1 is the Windows twin.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
adapter="${1:-$repo_root/bin/camp-dap}"
[ -x "$adapter" ] || { echo "smoke-dap: no executable at $adapter (run tools/build-release.sh, or pass the path of a build)" >&2; exit 2; }
command -v python3 > /dev/null || { echo "smoke-dap: python3 is needed to drive the pipes" >&2; exit 2; }

work="$repo_root/tmp/smoke-dap"
rm -rf "$work"
mkdir -p "$work/project"
printf -- '--artifact exec\n--name app\n--nostdlib\nmain.camp\n' > "$work/project/app.campbuild"
printf 'namespace App;\n\nint add(int a, int b)\n{\n\tint sum = a + b;\n\treturn sum;\n}\n\nexport int main()\n{\n\tint x = 4;\n\tint y = add(x, 5);\n\treturn y;\n}\n' > "$work/project/main.camp"

python3 -I - "$adapter" "$work/project" << 'PY'
import json, subprocess, sys, threading, time

adapter, project = sys.argv[1], sys.argv[2]
process = subprocess.Popen([adapter], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
messages, lock = [], threading.Lock()

def reader():
    stream = process.stdout
    while True:
        length = None
        while True:
            line = stream.readline()
            if not line:
                return
            line = line.strip()
            if not line:
                break
            if line.lower().startswith(b"content-length:"):
                length = int(line.split(b":")[1])
        body = stream.read(length)
        with lock:
            messages.append(json.loads(body))

threading.Thread(target=reader, daemon=True).start()
sequence = [0]

def request(command, arguments=None):
    sequence[0] += 1
    message = {"seq": sequence[0], "type": "request", "command": command}
    if arguments is not None:
        message["arguments"] = arguments
    body = json.dumps(message).encode()
    process.stdin.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
    process.stdin.flush()
    return sequence[0]

def wait(match, seconds=60):
    deadline = time.time() + seconds
    while time.time() < deadline:
        with lock:
            for message in messages:
                if match(message):
                    return message
        time.sleep(0.05)
    print("smoke-dap: timed out waiting for a message; saw:", messages, file=sys.stderr)
    sys.exit(1)

def answer(command, arguments=None):
    seq = request(command, arguments)
    reply = wait(lambda m: m.get("type") == "response" and m.get("request_seq") == seq)
    assert reply["success"], reply
    return reply.get("body", {})

capabilities = answer("initialize", {"adapterID": "camp"})
assert capabilities.get("supportsConfigurationDoneRequest"), capabilities
answer("launch", {"project": project + "/app.campbuild"})
wait(lambda m: m.get("event") == "initialized")
source = project + "/main.camp"
set_result = answer("setBreakpoints", {"source": {"path": source}, "breakpoints": [{"line": 6}]})
assert set_result["breakpoints"][0]["verified"], set_result
answer("configurationDone")
stopped = wait(lambda m: m.get("event") == "stopped")
assert stopped["body"]["reason"] == "breakpoint", stopped
frames = answer("stackTrace", {"threadId": 1})["stackFrames"]
assert frames[0]["name"] == "App::add" and frames[0]["line"] == 6, frames
scopes = answer("scopes", {"frameId": frames[0]["id"]})["scopes"]
variables = answer("variables", {"variablesReference": scopes[0]["variablesReference"]})["variables"]
assert any(v["name"] == "sum" and v["value"] == "9" for v in variables), variables
result = answer("evaluate", {"expression": "sum + 1", "frameId": frames[0]["id"]})
assert result["result"] == "10", result
answer("continue", {"threadId": 1})
exited = wait(lambda m: m.get("event") == "exited")
assert exited["body"]["exitCode"] == 9, exited
wait(lambda m: m.get("event") == "terminated")
answer("disconnect")
try:
    code = process.wait(timeout=20)
except subprocess.TimeoutExpired:
    process.kill()
    print("smoke-dap: the adapter did not end after disconnect", file=sys.stderr)
    sys.exit(1)
if code != 0:
    print("smoke-dap: the adapter ended with exit code %d; stderr: %s" % (code, process.stderr.read().decode()), file=sys.stderr)
    sys.exit(1)
PY

echo "smoke-dap: passed ($adapter)"
