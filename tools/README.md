# Beta Tools

Repository tools use paired shell and PowerShell entry points where supported.
They must keep
generated data within ignored `bin/`, `pub/`, `cache/`, or `tmp/` directories,
avoid machine-specific configuration, and produce stable diagnostics suitable
for automation.

`build.sh`/`build.ps1`, `test.sh`/`test.ps1`, and
`validate.sh`/`validate.ps1` provide the repository entry points. The bootstrap
wrappers require `CAMP_BOOTSTRAP_TOOL`; they never discover or modify alpha
implicitly. `validate-public-docs.sh` fails when a public or exported compiler declaration lacks a `///` comment
(destructors and one-line field accessors are exempt). Structure, source, style, seeded-world, and plan validators remain
individually callable so failures can be isolated without running a build.

`probe-limits.sh CAMPC STACK` (bash, also under Git bash on Windows) probes the language limits of a
compiler: 63 levels of expression nesting (parentheses, calls, indexes, casts, prefix operators, assignment right
operands, conditional true operands and so on), 127 levels of statement nesting and chains of 1024 operands, links or
arms, each at its maximum, plus the combined probes, one-past-the-limit probes and, with `--group stress`, 20,000-link
chains. It runs each probe with `CAMPC run` under the given stack size (`ulimit -s` in KB, or `native`, which Windows
needs) and prints one line per probe. Run `tools/probe-limits.sh` without arguments for the options.

`validate-structure.sh` derives the module graph from `.campbuild` static project
references. It rejects cycles, missing references, duplicate module names, and
direct inclusion of another module's Camp source. It also rejects direct
Waystone project references from frontend modules; only the compiler target and
service façades may cross that boundary.

The baseline orchestrator covers the registered B1–B5 compiler modules and the
Waystone core prerequisite. Complete product coverage remains in each module's
Camp `@test` suite. A successful build installs the host `campc` executable
directly in `projects/camp-compiler/bin/`; target-specific build intermediates
remain below that directory.

## Standard-library synchronization

`sync-std-lib.sh` and `sync-std-lib.ps1` keep `projects/std-lib` byte-identical
to the shared set of a bootstrap installation's library and write
`projects/std-lib/std-sync.stamp`. They take `--source`/`-Source` or derive the
library from the installation containing `CAMP_BOOTSTRAP_TOOL`, and offer update,
check and verify modes (see `projects/std-lib/README.md`). `validate.sh` runs the
stamp verification, which needs no bootstrap.

## Minimum bootstrap version

The B8 segment requires a bootstrap Release `campc` that carries the prepared
standard library (canonical configuration names, `@import`, the reserved atomic
identities, the shared and bootstrap-only build split, and the C-free library
code). The minimum version is
`v0.14.0-preview.1+8af3bede52db74238769da605d52c814258748a6`. Tools find the
bootstrap only through `CAMP_BOOTSTRAP_TOOL`; beta builds from a Release
installation alone and never needs a bootstrap source checkout.

## External test exceptions

Tests normally use Camp `@test`. The following boundary tests require an
external process or repository fixture and are retained with paired platform
entry points where the boundary is platform-sensitive:

- `run-bootstrap-fixtures.sh` checks bootstrap executable identity and stable
  process exit codes before Camp code can run. Revisit when bootstrap is removed.
- `run-std-sync-fixtures.sh` checks `sync-std-lib.sh` (update, check, verify, a
  missing source, a hand-edited file, added and removed files, and the excluded
  bootstrap-only files) against generated libraries; the tool's behavior
  is file-system and process-exit based, which an `@test` cannot launch. Owner:
  compiler maintainers. Revisit when the Camp test runner can launch external
  tools with captured streams. A PowerShell twin is not written; Windows runs it
  from a POSIX shell.
- `run-structure-fixtures.sh` checks malformed repository graphs that cannot be
  represented inside a module test. Revisit when repository validation is
  implemented by the self-hosted toolchain.
- `tests/style-fixtures/run-style-fixtures.sh` checks the repository style
  validator against intentionally invalid source trees. Revisit with the style
  validator's eventual portable replacement.
- Waystone's WIRS documentation tests execute published files through the real
  CLI, and its interruption tests exercise operating-system process signals.
  Their shell and PowerShell implementations are owned by Waystone and remain
  until the CLI exposes a portable process-test harness.
- `run-cli-parity.sh` runs every camp-testsuite output golden (`PER_GROUP=all`, about a
  minute on a laptop), or one per group folder by default, through the installed Release `campc run`
  executable and compares the program's log lines and exit status with the expected file. It also runs
  six smokes: Hello World through the real standard library (the implicit `std` reference), Hello World through a
  native import (stdout and exit status), `--arg`, a trap, `build -o`, and running a native-import WIR file.
  Goldens test the language without the library, so the script runs them with `--nostdlib`; it exports
  `CAMP_HOME` as a scratch root (`tmp/cli-parity-home`) whose `lib/std` is this checkout's `projects/std-lib` unless the caller already set it. This is the one place the OS argument vector, exit status and
  separate stdout/stderr streams of the real executable are checked, which an `@test` cannot launch.
  Owner: compiler maintainers. Revisit and remove when the Camp test runner can launch an installed
  executable with captured streams. `CAMPC` overrides the executable. Without `CAMPC` the script
  refuses to run (exit 2) when the Release binary is older than the newest tracked `.camp` file under
  `projects/camp-compiler/modules/`, because `tools/build.sh` installs the default profile and leaves
  that binary stale; build the Release profile first and state its path and build time with the result. A PowerShell twin is not written
  yet; Windows runs the script from a POSIX shell.
- `run-test-parity.sh` runs the `campc test` fixtures in `test-parity-fixtures/` (classes, factory, assertions; one run
  per line of each `cases.txt`) through beta's `campc` and the bootstrap named by `CAMP_BOOTSTRAP_TOOL`, and
  compares stdout, stderr, exit status and the parsed manifest and results JSON without durations. It is outside
  the `@test` runner for the same reason as `run-cli-parity.sh`: it compares two real executables' streams and
  exit statuses. Owner: compiler maintainers; revisit with `run-cli-parity.sh`. Intended differences are listed in
  the camp-cli README ("Test command parity"). `CAMPC` overrides beta's executable; `FIXTURES` selects fixtures.
  A fixture's `windows-pending.txt` lists whole `cases.txt` lines left out of the Windows run until a bootstrap fix is
  in a Release (reported as pending; `PARITY_INCLUDE_PENDING=1` runs them); `factory-storage` waits on BUG-587.
  A fixture with `rejection.txt` instead verifies that both compilers exit 1, write no test output, and name
  that rejected construct in stderr. Compiler diagnostic wording and generated-wrapper locations differ.
