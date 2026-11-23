#!/usr/bin/env bash
# Smoke test of the installed language server over real pipes: initialize, open a document with an error, wait for its
# diagnostics, ask for a hover, shut down and exit, and check that the process ends with exit code 0.
#
#   tools/smoke-lsp.sh                  test bin/camp-lsp below the repository root
#   tools/smoke-lsp.sh path/to/camp-lsp test that executable instead (a Debug build, say)
#
# Traces go to a scratch folder (CAMP_LSP_TRACE_DIR), never to the user's application data folder. Needs python3 for
# the pipe conversation. tools/smoke-lsp.ps1 is the Windows twin.
set -euo pipefail
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
server="${1:-$repo_root/bin/camp-lsp}"
[ -x "$server" ] || { echo "smoke-lsp: no executable at $server (run tools/build-release.sh, or pass the path of a build)" >&2; exit 2; }
command -v python3 > /dev/null || { echo "smoke-lsp: python3 is needed to drive the pipes" >&2; exit 2; }

work="$repo_root/tmp/smoke-lsp"
rm -rf "$work"
mkdir -p "$work/project" "$work/traces"
printf -- '--artifact exec\n--name app\n--nostdlib\nmain.camp\n' > "$work/project/app.campbuild"
printf 'namespace App;\n\nint main()\n{\n\treturn missing;\n}\n' > "$work/project/main.camp"

CAMP_LSP_TRACE_DIR="$work/traces" python3 -I - "$server" "$work/project/main.camp" << 'PY'
import json, subprocess, sys, threading, time

server, source = sys.argv[1], sys.argv[2]
process = subprocess.Popen([server], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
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

def send(message):
    body = json.dumps(message).encode()
    process.stdin.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
    process.stdin.flush()

def wait(match, seconds=20):
    deadline = time.time() + seconds
    while time.time() < deadline:
        with lock:
            for message in messages:
                if match(message):
                    return message
        time.sleep(0.05)
    print("smoke-lsp: timed out waiting for a message; saw:", messages, file=sys.stderr)
    sys.exit(1)

uri = "file://" + source
text = open(source).read()
send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"processId": None, "rootUri": None, "capabilities": {}}})
capabilities = wait(lambda m: m.get("id") == 1)["result"]["capabilities"]
assert capabilities.get("hoverProvider"), capabilities
send({"jsonrpc": "2.0", "method": "initialized", "params": {}})
send({"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {"textDocument": {"uri": uri, "languageId": "camp", "version": 1, "text": text}}})
published = wait(lambda m: m.get("method") == "textDocument/publishDiagnostics")
codes = [d.get("code") for d in published["params"]["diagnostics"]]
assert "SEMANTIC_UNRESOLVED_NAME" in codes, published
send({"jsonrpc": "2.0", "id": 2, "method": "textDocument/hover", "params": {"textDocument": {"uri": uri}, "position": {"line": 2, "character": 5}}})
hover = wait(lambda m: m.get("id") == 2)
assert "error" not in hover, hover
send({"jsonrpc": "2.0", "id": 3, "method": "shutdown"})
wait(lambda m: m.get("id") == 3)
send({"jsonrpc": "2.0", "method": "exit"})
try:
    code = process.wait(timeout=20)
except subprocess.TimeoutExpired:
    process.kill()
    print("smoke-lsp: the server did not end after exit", file=sys.stderr)
    sys.exit(1)
if code != 0:
    print("smoke-lsp: the server ended with exit code %d; stderr: %s" % (code, process.stderr.read().decode()), file=sys.stderr)
    sys.exit(1)
PY

trace_count="$(find "$work/traces" -name 'camp-lsp-*.jsonl' -size +0c | wc -l | tr -d ' ')"
[ "$trace_count" -ge 1 ] || { echo "smoke-lsp: the server wrote no trace file under $work/traces" >&2; exit 1; }
echo "smoke-lsp: passed ($server)"
