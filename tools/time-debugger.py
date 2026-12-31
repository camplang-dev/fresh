#!/usr/bin/env python3
"""Times the debugger: the start, a breakpoint, a step, expanding a value, evaluating and a run without stops.

    tools/time-debugger.py [--bin DIR]

DIR holds the campc and camp-dap to measure; the default is bin/ of this repository. The first five times come from the
program of debugging session 1, over the debug adapter's own protocol. A run's time is a loop program's, run by
`campc run` from its image and by the adapter with no breakpoint and with breakpoints it never reaches. It prints medians
in milliseconds and takes about a minute. Times are comparable only on one quiet host.
"""
import argparse
import json
import os
import queue
import shutil
import statistics
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SESSION = ROOT / "projects/camp-compiler/modules/camp-dap/tests/sessions/1-wrong-total"
WORK = ROOT / "tmp/time-debugger"
ITERATIONS = 3_000_000
UNREACHED = 32


class Adapter:
    def __init__(self, path):
        self.process = subprocess.Popen([str(path)], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.messages = queue.Queue()
        self.seq = 0
        self.held = []
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        output = self.process.stdout
        while True:
            length = 0
            while True:
                line = output.readline()
                if not line:
                    self.messages.put(None)
                    return
                if not line.strip():
                    break
                if line.lower().startswith(b"content-length:"):
                    length = int(line.split(b":")[1])
            self.messages.put(json.loads(output.read(length).decode("utf-8", "replace")))

    def _wait(self, match):
        for index, message in enumerate(self.held):
            if match(message):
                return self.held.pop(index)
        while True:
            message = self.messages.get(timeout=300)
            if message is None:
                raise SystemExit("the adapter exited with code %s" % self.process.wait())
            if match(message):
                return message
            self.held.append(message)

    def request(self, command, arguments=None):
        self.seq += 1
        number = self.seq
        message = {"seq": number, "type": "request", "command": command}
        if arguments is not None:
            message["arguments"] = arguments
        body = json.dumps(message).encode()
        self.process.stdin.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
        self.process.stdin.flush()
        reply = self._wait(lambda m: m.get("type") == "response" and m.get("request_seq") == number)
        if not reply.get("success"):
            raise SystemExit("%s failed: %s" % (command, reply.get("message")))
        return reply.get("body", {})

    def event(self, name):
        return self._wait(lambda m: m.get("type") == "event" and m.get("event") == name).get("body", {})

    def launch(self, project, source=None, lines=()):
        self.request("initialize", {"adapterID": "camp"})
        self.request("launch", {"project": project.as_posix()})
        if source is not None:
            placed = self.request("setBreakpoints", {"source": {"path": source.as_posix()},
                                                     "breakpoints": [{"line": line} for line in lines]})
            if not all(item["verified"] for item in placed["breakpoints"]):
                raise SystemExit("a breakpoint did not bind in " + source.name)

    def ready(self):
        """Waits for a stop and reads what an editor shows: the stack and the top frame's variables."""
        self.event("stopped")
        frame = self.request("stackTrace", {"threadId": 1})["stackFrames"][0]
        scope = self.request("scopes", {"frameId": frame["id"]})["scopes"][0]
        return frame, self.request("variables", {"variablesReference": scope["variablesReference"]})["variables"]

    def close(self):
        if self.process.poll() is None:
            self.request("disconnect")
            self.process.wait(timeout=60)


def timed(times, name, action):
    started = time.perf_counter()
    result = action()
    times.setdefault(name, []).append(1000 * (time.perf_counter() - started))
    return result


def line_of(path, text):
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if text in line:
            return number
    raise SystemExit("%s holds no line with %r" % (path.name, text))


def interaction(adapter_path, times):
    project = WORK / "session"
    shutil.copytree(SESSION, project, ignore=shutil.ignore_patterns("bin"))
    source = project / "main.camp"
    line = line_of(source, "total += price")
    for _ in range(5):
        adapter = Adapter(adapter_path)

        def start():
            adapter.launch(project / "app.campbuild", source, [line])
            adapter.request("configurationDone")
            return adapter.ready()

        timed(times, "start to the first stop", start)
        for _ in range(3):
            def reach():
                adapter.request("continue", {"threadId": 1})
                return adapter.ready()

            frame, variables = timed(times, "breakpoint", reach)
            array = next(item for item in variables if item["name"] == "quantities")
            timed(times, "expand a value",
                  lambda: adapter.request("variables", {"variablesReference": array["variablesReference"]}))
            timed(times, "evaluate", lambda: adapter.request("evaluate", {"expression": "total + price", "frameId": frame["id"]}))
        adapter.request("setBreakpoints", {"source": {"path": source.as_posix()}, "breakpoints": []})
        for _ in range(2):
            def step():
                adapter.request("next", {"threadId": 1})
                return adapter.ready()

            timed(times, "step", step)

        adapter.request("setBreakpoints", {"source": {"path": source.as_posix()}, "breakpoints": [{"line": line}]})

        def again():
            adapter.request("restart")
            return adapter.ready()

        timed(times, "restart to the first stop", again)
        adapter.close()


def loop_project():
    project = WORK / "loop"
    project.mkdir(parents=True)
    (project / "app.campbuild").write_bytes(b"--artifact exec\n--name app\n--nostdlib\nmain.camp\n")
    unreached = "".join("\tvalue = value + %d;\n" % index for index in range(UNREACHED))
    source = ("namespace App;\n\nint mix(int value)\n{\n\treturn (value * 31 + 7) % 1000;\n}\n\n"
              "int unreached(int value)\n{\n" + unreached + "\treturn value;\n}\n\n"
              "public int main()\n{\n\tint total = 0;\n\tfor (int index = 0; index < ITERATIONS; index++)\n"
              "\t\ttotal = mix(total + index % 7);\n\tif (total < 0)\n\t\ttotal = unreached(total);\n\treturn 0;\n}\n")
    (project / "main.camp").write_bytes(source.replace("ITERATIONS", str(ITERATIONS)).encode())
    return project


def runs(campc, adapter_path, times):
    project = loop_project()
    image = project / "app.wir"
    subprocess.run([str(campc), "build", str(project / "app.campbuild"), "-o", str(image)], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    source = project / "main.camp"
    first = line_of(source, "value = value + 0;")
    for _ in range(3):
        timed(times, "run without a debugger", lambda: subprocess.run([str(campc), "run", str(image)], check=True,
                                                                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
        for name, lines in [("run in a session", []), ("run with %d breakpoints" % UNREACHED,
                                                       list(range(first, first + UNREACHED)))]:
            adapter = Adapter(adapter_path)
            adapter.launch(project / "app.campbuild", source if lines else None, lines)

            def run():
                adapter.request("configurationDone")
                adapter.event("terminated")

            timed(times, name, run)
            adapter.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--bin", default=str(ROOT / "bin"), help="the folder that holds campc and camp-dap")
    arguments = parser.parse_args()
    suffix = ".exe" if os.name == "nt" else ""
    campc = Path(arguments.bin).resolve() / ("campc" + suffix)
    adapter_path = Path(arguments.bin).resolve() / ("camp-dap" + suffix)
    for program in (campc, adapter_path):
        if not program.is_file():
            raise SystemExit("no program at %s" % program)
    os.environ.pop("CAMP_HOME", None)
    shutil.rmtree(WORK, ignore_errors=True)
    WORK.mkdir(parents=True)
    times = {}
    interaction(adapter_path, times)
    runs(campc, adapter_path, times)
    print("| What | Median ms | Samples |")
    print("|---|---|---|")
    for name, values in times.items():
        middle = statistics.median(values)
        print("| %s | %s | %d |" % (name, "%.1f" % middle if middle < 10 else "%.0f" % middle, len(values)))


if __name__ == "__main__":
    sys.exit(main())
