# camp-scenarios

The test-only module that runs scenarios: folders of real files and a script of command steps, compared with an
expected transcript (`TESTING.md` section 5). It links the distributed Camp and Waystone libraries.
A `CAMPC` step launches the installed `campc` and captures its output and exit status. The test module
is not shipped.

## Layout

```
camp-scenarios/
  camp-scenarios.campbuild
  CHECKLIST.md            one line per group
  src/                    editor query support
  tests/                  harness unit tests and one parent test per group
  cli/NN-area/            command, build-file, reference and standard-library scenarios
    CHECKLIST.md          one line per scenario ID
    NN-NN-name/NN-NN-name.scenario.txt, .expected.txt and the scenario's files
  targets/NN-area/        target-dependent behaviour that runs on any host
  host/<os>/NN-area/      scenarios that must execute on that host (later segments)
  editor/NN-area/         editor query goldens: NN-NN-name/ with .camp sources (markers) and .expected.txt
```

The guarded `camp-test-support` sources provide script reading, steps, discovery and transcript comparison.
Language-server transcripts live in the [camp-lsp test suite](../camp-lsp/README.md).

## Steps

`CAMPC ARGS`, `CAMPC_PROGRESS ARGS`, `CCLIENT SOURCE PROJECT NAME [PROJECT NAME ...]`, `COPY A B`, `REMOVE P`, `ENV NAME=VALUE`, `FILES GLOB`, `READ_TEXT FILE`, `SAME_BYTES A B`, `STDLIB DIR` and `WIR_DEBUG_LINES FILE`, in capitals; an unknown or
lower-case command is an error in the scenario. `CAMPC` passes `--quiet` for build/run/test/cover;
`CAMPC_PROGRESS` checks default progress, masking only valid timestamps and summary durations. `STDLIB DIR` builds the in-tree standard library into `DIR/lib/std/std.wir`, the
image an installation holds, and points `CAMP_HOME` at it, for the scenarios that run on the real library; every other scenario
builds with `--nostdlib` or its own fixture library.
A standalone `""` in a `CAMPC` or `CAMPC_PROGRESS` step passes one empty argument.
`CCLIENT` compiles and runs a separate C source against the named shared projects built for host Release in the same scenario. It invokes the host C compiler (`CC` or clang/GCC on Unix; `cl.exe` from a prepared MSVC environment on Windows), includes each delivered public-header directory, links each delivered library in the given order, and compares the client's exit status and output. The step needs at least one project/name pair; it is for delivered C clients, not a general-purpose build command.
`READ_TEXT` includes a generated text report in the expected transcript.
`SAME_BYTES` records whether two files have identical contents.

The scenario folder is copied to `tmp/scenarios/camp-scenarios/KIND/NAME` at the checkout root and becomes the current directory. The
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
