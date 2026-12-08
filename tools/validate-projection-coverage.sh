#!/usr/bin/env bash
# Checks the Camp source projection coverage list against the `// Covers:` lines
# of the `api` goldens. The coverage list lives beside the camp-metadata module.
set -euo pipefail

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
PY=python3; command -v python3 > /dev/null 2>&1 || PY=python
exec "$PY" -X utf8 - "$repo_root" <<'PY'
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(sys.argv[1])
inventory = root / "projects/camp-compiler/modules/camp-metadata/projection-coverage.txt"
goldens = root / "projects/camp-compiler/modules/camp-testsuite/goldens"
if not inventory.is_file() or not goldens.is_dir():
    print(f"validate-projection-coverage: missing {inventory} or {goldens}", file=sys.stderr)
    sys.exit(66)

# Reading the marker and Covers lines in one process avoids a head/grep child per golden.
status = 0
golden_count = 0
covers = bytearray()
for file in sorted(goldens.rglob("*.camp")):
    if not file.name.endswith(".camp") or file.is_symlink() or not file.is_file():
        continue
    with file.open("rb") as source:
        first = source.readline().rstrip(b"\n")
        if first != b"//!expected api" and not first.startswith(b"//!expected api "):
            continue
        golden_count += 1
        lines = [line for line in source if line.startswith(b"// Covers:")]
    if not lines:
        print(f"{file}: an api golden needs a // Covers: line", file=sys.stderr)
        status = 1
    for line in lines:
        covers.extend(line)
        if not line.endswith(b"\n"):
            covers.extend(b"\n")

entry_count = 0
deferred_count = 0
# Feed patterns through stdin: Windows MSYS grep otherwise expands unquoted
# wildcard characters in a native Python child's command line.
scratch = root / "tmp/validate-projection-coverage"
scratch.mkdir(parents=True, exist_ok=True)
work = tempfile.TemporaryDirectory(prefix="run.", dir=scratch)
covers_file = Path(work.name) / "covers.txt"
covers_file.write_bytes(covers)
# As with the shell read loop, only newline-terminated inventory rows are processed.
for raw in inventory.read_bytes().split(b"\n")[:-1]:
    line = raw.decode("utf-8", errors="surrogateescape")
    if not line or line.startswith("#"):
        continue
    fields = line.split(" | ")
    identifier = fields[0]
    pattern = fields[1] if len(fields) > 1 else ""
    reason = fields[3] if len(fields) > 3 else ""
    if not identifier or not pattern:
        print(f"projection-coverage.txt: malformed entry: {line}", file=sys.stderr)
        status = 1
        continue
    entry_count += 1
    # Keep the documented extended-regexp engine, including POSIX classes and word boundaries.
    found = subprocess.run(
        ["grep", "-E", "-i", "-q", "-f", "-", str(covers_file)], input=raw.split(b" | ")[1] + b"\n"
    ).returncode == 0
    if reason:
        deferred_count += 1
        if found:
            print(f"{identifier}: now covered; remove its deferred reason ({reason})", file=sys.stderr)
            status = 1
        else:
            print(f"deferred: {identifier} ({reason})")
    elif not found:
        print(f"{identifier}: no api golden covers this (pattern: {pattern})", file=sys.stderr)
        status = 1

if golden_count == 0:
    print("validate-projection-coverage: no api goldens found", file=sys.stderr)
    status = 1
if status == 0:
    print(f"projection coverage: {entry_count} entries, {deferred_count} deferred, {golden_count} api goldens")
work.cleanup()
sys.exit(status)
PY
