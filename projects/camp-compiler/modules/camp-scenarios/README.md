# camp-scenarios

The test-only module that runs scenarios: folders of real files and a script of command steps, compared with an
expected transcript (`TESTING.md` section 5). It links the command-line library `camp-cli`, so a `CAMPC` step runs
`campc` in process; nothing here is shipped.

## Layout

```
camp-scenarios/
  camp-scenarios.campbuild
  CHECKLIST.md            one line per group
  src/                    the runner (script reading, steps, discovery)
  tests/                  harness unit tests and one parent test per group
  cli/NN-area/            command, build-file, reference and standard-library scenarios
    CHECKLIST.md          one line per scenario ID
    NN-NN-name/NN-NN-name.scenario.txt, .expected.txt and the scenario's files
  targets/NN-area/        target-dependent behaviour that runs on any host
  host/<os>/NN-area/      scenarios that must execute on that host (later segments)
  editor/NN-area/         editor query goldens: NN-NN-name/ with .camp sources (markers) and .expected.txt, or language-server transcripts: NN-NN-name/ with .scenario.txt, request files and .expected.txt
```

## Steps

`CAMPC ARGS`, `CAMPC_PROGRESS ARGS`, `COPY A B`, `REMOVE P`, `ENV NAME=VALUE`, `FILES GLOB`, `STDLIB DIR` and `LSP FILE`, in capitals; an unknown or
lower-case command is an error in the scenario. `CAMPC` passes `--quiet` for build/run/test/cover;
`CAMPC_PROGRESS` checks default progress, masking only valid timestamps and summary durations. `STDLIB DIR` builds the in-tree standard library into `DIR/lib/std/std.wir`, the
image an installation holds, and points `CAMP_HOME` at it, for the scenarios that run on the real library; every other scenario
builds with `--nostdlib` or its own fixture library.
`LSP FILE` feeds a request file to a fresh language server in process and records both directions: one message per line, `{...}` for a framed JSON message and `RAW TEXT` (with `\r`, `\n` and `\\` escapes) for bytes that are not a well-formed frame, then `-> ` for each message sent and `<- ` for each one the server answered The messages between a `BATCH` line and an `END` line reach the server in one read, so a request can be cancelled or made stale by a message that follows it. A `CLOCK +N` line advances the fake clock by N milliseconds and ticks the server, so debounced analyses run; `${ROOT}` in a request line is the scenario's directory, and the transcript shows it the same way (`editor/02-protocol`, `design/LSP_DESIGN.md`).

The scenario folder is copied to `tmp/camp-scenarios/NAME` below this module and becomes the current directory. The
transcript holds each step, the exit code and the output, with paths relative to that folder; hashes of twelve or more
hexadecimal digits, the compiler's install folder (`<compiler>`, its executable's folder `<compiler>/bin`) and parenthesized byte sizes are masked.
In a final CLI `--timing` report, well-formed nonnegative seconds are masked as `<seconds>`; module and phase names,
reuse and success/failure remain checked. Diagnostics before that report and program output are not time-masked.

## Running

```sh
tools/run-tests.sh scenario cli/03        # one group
tools/run-tests.sh scenario cli-03-07     # one scenario
tools/accept.sh cli-03-07                 # accept the shown `NAME.actual.txt` after reading its diff
```

A mismatch writes `NAME.actual.txt` beside the expected file and fails; nothing is ever accepted by the harness.
