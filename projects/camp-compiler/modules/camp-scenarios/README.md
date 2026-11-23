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
  editor/NN-area/         editor query goldens: NN-NN-name/ with .camp sources (markers) and .expected.txt
```

## Steps

`CAMPC ARGS`, `COPY A B`, `REMOVE P`, `ENV NAME=VALUE`, `FILES GLOB` and `STDLIB DIR`, in capitals; an unknown or
lower-case command is an error in the scenario. `STDLIB DIR` builds the in-tree standard library into `DIR/lib/std/std.wir`, the
image an installation holds, and points `CAMP_HOME` at it, for the scenarios that run on the real library; every other scenario
builds with `--nostdlib` or its own fixture library.

The scenario folder is copied to `tmp/camp-scenarios/NAME` below this module and becomes the current directory. The
transcript holds each step, the exit code and the output, with paths relative to that folder; hashes of twelve or more
hexadecimal digits, the compiler's install folder (`<compiler>`, its executable's folder `<compiler>/bin`) and parenthesized byte sizes are masked.

## Running

```sh
tools/run-tests.sh scenario cli/03        # one group
tools/run-tests.sh scenario cli-03-07     # one scenario
tools/accept.sh cli-03-07                 # accept the shown `NAME.actual.txt` after reading its diff
```

A mismatch writes `NAME.actual.txt` beside the expected file and fails; nothing is ever accepted by the harness.
