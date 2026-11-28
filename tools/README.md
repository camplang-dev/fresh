# Beta Tools

Repository tools use paired shell and PowerShell entry points where supported.
They must keep
generated data within ignored `bin/`, `pub/`, `cache/`, or `tmp/` directories,
avoid machine-specific configuration, and produce stable diagnostics suitable
for automation.

`install.sh`/`install.ps1` install beta from a fresh clone (see "Install"
below). `build-debug.sh`/`build-debug.ps1`, `build-release.sh`/`build-release.ps1` and
`validate.sh`/`validate.ps1` provide the repository entry points (see "Builds" below); `TESTING.md` says how to run tests. The bootstrap
wrappers require `CAMP_BOOTSTRAP_TOOL`; they never discover or modify alpha
implicitly. `run-tests` and `bootstrap-golden` take the bootstrap from, in order, `CAMP_BOOTSTRAP_TOOL`, the first line
of the ignored file `local/bootstrap-tool`, and `campc` on the path. `validate-public-docs.sh` fails when a public or exported compiler declaration lacks a `///` comment
(destructors and one-line field accessors are exempt). Structure, source, style, seeded-world, and plan validators remain
individually callable so failures can be isolated without running a build.

`run-tests.sh`/`run-tests.ps1` run tests by name (`golden`, `scenario`, `module`, `changed`, `bootstrap`, `gate`) with the
bootstrap compiler, always print the `campc test` command they ran and one line per group, and keep the log of a run in
`tmp/run-tests/` (`TESTING.md` section 7). `accept.sh ID...` shows the diff between the `NAME.actual.*` file a failing golden or
scenario wrote and its expected file, then copies actual to expected for the named IDs only. `bootstrap-golden.sh ID` runs one
golden through the bootstrap Release compiler first (`TESTING.md` section 3; `run-tests.sh bootstrap ID` calls it); it needs
bash, also under Git bash on Windows.

`probe-limits.sh CAMPC STACK` (bash, also under Git bash on Windows) probes the language limits of a
compiler: 63 levels of expression nesting (parentheses, calls, indexes, casts, prefix operators, assignment right
operands, conditional true operands and so on), 127 levels of statement nesting, chains of 1024 operands, links or
arms and 16 distinct atoms among the requirements the compiler compares at once (two declarations of one name, or a use and its
declaration; one more is a diagnostic, `REQUIREMENT_TOO_COMPLEX`; a build itself may name up to 192 flags and facts), 16 integer arms in one type-alias chain whose conditions name target facts (one more is a diagnostic, `ALIAS_TARGET_CHAIN_TOO_LONG`, reported at the alias) and 256 characters in one `configured(...)` condition on an alias arm or in the `requires(...)` conditions around one field joined together (one more is a diagnostic, `REQUIREMENT_TOO_LONG`, reported at the arm or the field) and 252 characters in the text of an argument captured by a `sourceof(...)` default, a quote or backslash counting twice (one more is a diagnostic, `SEMANTIC_SOURCE_CAPTURE_LIMIT`, reported at the call; the bootstrap has no such limit, owner ruling of 2026-11-22), each at its maximum, plus the combined probes, one-past-the-limit probes and, with `--group stress`, 20,000-link
chains. It runs each probe with `CAMPC run` under the given stack size (`ulimit -s` in KB, or `native`, which Windows
needs) and prints one line per probe. Run `tools/probe-limits.sh` without arguments for the options. A target catalog holds at most 64 targets, because proofs and diagnostic sweeps keep one bit per target; loading an extension that brings it past 64 is refused with a resource-limit diagnostic.

`probe-limits.sh --emit DIR` writes the probes it would run (`DIR/NAME/main.camp` and `probe.campbuild`) without running
them; `compare-outputs.sh` compiles those.

`generate-diagnostics.py [--check]` (Python 3, standard library only; `validate.sh` needs it on the path as `python3` or `python`) generates the compiler's diagnostic enumerations, catalog, message texts and code maps from
`projects/camp-compiler/diagnostics/diagnostics.def`; `validate.sh` runs it with `--check`. See the camp-service README,
"Adding a diagnostic code".

`compare-outputs.sh` (bash with an embedded Python 3, so it also runs under Git bash on Windows; put Git's `bin` before System32 on the PATH, or the probe generator meets WSL's `bash`) is the output
comparison every beta commit of the codebase-health plan (`journals/plans/H-codebase-health.md`) is checked with. It
compiles a fixed corpus with the compiler under test, executes nothing, and records per input and per command the exit
status, a hash of stdout, the complete diagnostic text (stderr, in order) and a hash of every file written. Modes:
`record` writes a manifest under `tmp/BETA-022/outputs/<short-hash>/` (`-dirty` after a commit hash when tracked files
are modified; `--tag` overrides), `compare BASELINE` records again and lists every input whose record differs with the
diagnostic diff, and `list` prints the input ids. The corpus drives `campc` directly (no `camp-testsuite` change is
needed): every active golden as the testsuite compiles it (a standalone source in a one-source project, a project root
from a copy of its group folder, no standard library, the harness's global flags; commands `build -o`, `parse`,
`analyze`, `metadata json`, `metadata camp` and `metadata emit`), the standard library with its tests and the three Ext
packages (`build`, `test --list`, `metadata`), and the `probe-limits.sh` shapes (`build`). Each input is compiled in its
own fixed directory below `tmp/BETA-022/cmpwork`, so no output depends on a temporary name; the only normalization is that
the absolute repository and install-root paths in diagnostic text become `<repo>` and `<home>`. The compiler under test is the
installed `bin/campc` unless `--campc` names another; one that finds its own library (an installation beside its `bin`, or a
`campc.ini` beside it) runs with no `CAMP_HOME`, and only one that cannot gets the scratch root `tmp/BETA-022/home`, whose
`lib/std` links to the library (a record taken with an installed compiler differs from one taken through that scratch root in the `ext-*` inputs: the library image is found, so `build` and `test --list` succeed). Two records at one commit give identical manifests. The beta
compiler does not accept its own compiler and Waystone modules or the Ext sources yet (a rejection is recorded like any
other result), and concurrent `campc build` runs of one module graph can crash (tix e24a), so the module builds are
not in the corpus; `--with-modules` adds them for experiments. A full record takes about two minutes on macOS. The
generated C headers of the bootstrap-built modules are the bootstrap's output and are not part of this corpus.

`probe-performance.sh CAMPC` times the compiler and the interpreter: the size shapes of the scale journal (`stmts`,
`locals`, `localuse`, `funcs`, `structs`, `cleanups`, up to 20,000 where they compile) with a growth exponent per shape,
nested calls, parentheses and member calls at depths 4 to 63 with a ratio per depth (each case has a timeout, so an
exponential case reports `timeout`), and an interpreter benchmark: one fixed loop placed as the first and as the last
function of modules with 10, 1,000 and 10,000 functions, reporting loop iterations per second (one iteration is a fixed
instruction sequence, so ratios are instructions-per-second ratios; the CLI does not expose the instruction counter).
Lines are tab separated (`RESULT`, `SERIES`, `RATIO`) or `INTERP key=value`, and `--json FILE` writes the same data.
Run it on a quiet machine; it takes several minutes with the defaults.

`validate-portability.sh` is PC-1, run by `validate.sh`. It fails when `camp-syntax`, `camp-symbols`,
`camp-expansion`, `camp-semantics`, `camp-lowering`, `camp-wir`, `camp-metadata`, `camp-service`, `camp-build`,
`camp-workspace` or `camp-cli` names a selected or resolved target, a data layout or a target fact's value (the names
and the reason for each are in the script), outside a three-file allow-list (the Waystone execution file of `camp-wir`,
`camp_service_execution.camp`, `camp_cli_run.camp`); `DiagnosticLayout` may not reach lowering, emission or metadata.
Comments are not read. A new allow-list entry is reviewed by the owner. `run-portability-fixtures.sh` covers it.

`validate-structure.sh` derives the module graph from `.campbuild` static project
references. It rejects cycles, missing references, duplicate module names, and
direct inclusion of another module's Camp source. It also rejects direct
Waystone project references from frontend modules; only the compiler target and
service façades may cross that boundary. It needs `rg`, `tsort` and the usual
POSIX tools on the path and fails with `STRUCT117 missing-tool <name>` when one
is absent (Git bash on Windows has no `rg`).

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

## Compiler stamp

`build-debug.sh`, `build-release.sh` and their PowerShell twins write `campc.stamp` beside each compiler they produce, through
`stamp-compiler.sh` (`stamp-compiler.ps1`): the commit the compiler was built from, `+dirty` when `projects/camp-compiler`
or `projects/wstn-waystone` had uncommitted changes, and the compiler file's size. `campc` reads it as its identity in a
build fingerprint (module loading contract, section 9). A compiler with no stamp, a `+dirty` stamp or a stamp of another
size is of unknown identity, and a build with it never reuses a project `.wir`; it rebuilds and says why. Set
`CAMP_COMPILER_IDENTITY` to a fixed text to run one compiler as a known one (`compare-outputs.sh` does).

## Builds

Debug output stays under `projects/*/bin`; `bin/` and `lib/std/std.wir` below the repository root hold the release
artifacts only (`campc`, `campc.stamp`, `std.wir`), and `lib/std` holds nothing else.

- `build-debug.sh [MODULE...]` builds the Debug profile of the named modules, or all of them, in dependency order
  (`--plan` prints the order, which ends with `std-lib`). It copies the Debug compiler to
  `projects/camp-compiler/bin/campc` and stamps it, builds `projects/std-lib/bin/std.wir` with that compiler, and writes a
  `campc.ini` beside each Debug compiler (`[std]` / `wir = ../../std-lib/bin/std.wir`, relative to the file), so a Debug
  `campc` finds its library with no `CAMP_HOME`. It writes nothing outside `projects/*/bin`. Test builds stay with
  `run-tests.sh`.
- `build-release.sh` builds the Release `campc` and `std.wir` with it, then runs the staged compiler on Hello World and a
  `List<int>` program with no `CAMP_HOME` and builds and tests `ext-json`, `ext-argparser` and `ext-ansiterm` with it (a
  check that nothing is newly broken; they are not copied). Only when all of that passes does it replace `bin/campc`,
  `bin/campc.stamp` and `lib/std/std.wir`. It refuses a tree with uncommitted changes under `projects/` or `tools/`, so a
  release stamp never says `+dirty`, and needs no cache: every release has a new compiler, so everything rebuilds.
- `campc.ini` is an ini file: `[section]` headers, `key = value` lines and `;` or `#` comment lines; blank lines are
  ignored. `campc` reads it beside the running executable, after `CAMP_HOME` and before the layout lookup. The only setting
  is `wir` in `[std]`; any other section or key is an error that names the file and the line. It is never written beside a
  release compiler, which finds `lib/std/std.wir` from its layout.

- `smoke-lsp.sh [PATH]` (`smoke-lsp.ps1 -Server PATH`) drives a `camp-lsp` executable over real pipes: initialize, open a
  document with an error, wait for its diagnostics, hover, shut down, exit code 0, and a non-empty trace file in a scratch
  folder (`tmp/smoke-lsp`). With no argument it tests `bin/camp-lsp`. `build-release` builds the Release `camp-lsp`, runs
  this on the staged copy, and installs it as `bin/camp-lsp` only when it passes. The `.sh` needs `python3`.

- `smoke-ext-packages.sh [CAMPC]` packs each sponsored Ext library from its `package.campbuild` and `package.ini`, verifies and
  publishes it to a scratch directory feed (`tmp/smoke-ext-packages`), restores it into a clean consumer, and checks that a program
  using the library exits 42 both from the package and from the library's source (`--project-reference`). It needs a compiler
  that finds its standard library (the Release `bin/campc`, or a Debug one with its `campc.ini`) and writes nothing in the
  repository.
- `smoke-dap.sh [PATH]` (`smoke-dap.ps1 -Adapter PATH`) drives a `camp-dap` executable over real pipes: initialize, launch a
  small project, set a breakpoint, run to it, read the stack, the locals and an evaluation, continue to the program's exit,
  disconnect, exit code 0 (scratch folder `tmp/smoke-dap`). With no argument it tests `bin/camp-dap`. `build-release`
  builds the Release `camp-dap`, runs this on the staged copy, and installs it as `bin/camp-dap` only when it passes. The
  `.sh` needs `python3`.

- `lsp-pass-project.sh DIR` (`lsp-pass-project.ps1 DIR`) writes the project of the hands-on language server pass into `DIR`,
  which must be outside the checkout and must not exist: an app and a library it references, a test source with
  `TEST_MODULE` (one passing test, one failing, one the runner cannot call), a documented function, a generator, and a
  source no build file lists. It builds the project once with the installed `bin/campc` and the real `std.wir`, then prints
  the commands to open it and to run its tests with JSON results.

### Which build to run

- `build-debug` is for everyday loops: after a change, build the modules you touched and use the Debug compiler.
- `build-release` is a promotion. Run it after an accepted stage commit, or when the owner asks for a fix, and only when
  the focused tests pass and nothing is newly known to be broken. Record the version it installed on the board.
- `campc.stamp`, beside each compiler, is one line: the commit the compiler was built from, `+dirty` when that tree had
  uncommitted changes, and the compiler file's size. `campc` uses it as its identity to decide whether a project `.wir`
  can be reused.

## Install

`install.sh [BOOTSTRAP_CAMPC]` (`install.ps1 [-Bootstrap PATH]` on Windows) turns a fresh clone and a bootstrap Release
`campc` into a working beta, with no environment variable set by the user. It finds and checks the bootstrap, then runs
`build-release.sh`:

- It finds the bootstrap from, in order, the argument, `CAMP_BOOTSTRAP_TOOL` and `campc` on the path, and checks its
  `--version` against the minimum version below. A missing, unusable or too-old bootstrap gets a message that names the
  three places searched and the minimum.
- It builds the Release `campc` with that bootstrap and installs it as `bin/campc` (`bin/campc.exe` on Windows).
- It installs the standard library as `lib/std/std.wir`, the library built by the new `campc` to one portable image (no
  target, so the file is the same on every host), and nothing else: no sources. A library that does not build stops the
  install. `campc` loads that image as a compiled reference and finds `lib/std` beside its own `bin` directory, so
  `CAMP_HOME` is not needed.
- It runs Hello World with `bin/campc` and no `CAMP_HOME` as a last check.

`bin/` and `lib/` are generated and ignored. A cold install on macOS takes about four minutes.

## Minimum bootstrap version

The B8 segment requires a bootstrap Release `campc` that carries the prepared
standard library (canonical configuration names, `@import`, the reserved atomic
identities, the shared and bootstrap-only build split, and the C-free library
code), and whose library is the one `projects/std-lib` was synchronized from
(its fixes for BUG-586 and BUG-588 changed library tests, so an older
installation fails `sync-std-lib.sh --check`). The minimum version is
`v0.14.0-preview.1+4396337e9fb5e6349f9065f35695f07a18bba391` (BUG-623 to BUG-630 fixed, DEV-025's target-selected aliases implemented, and BUG-638 module requirements and requirement modes with BUG-639 and BUG-640 fixed; the three hosts carry it). Tools find the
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
- `tools/style-fixtures/run-style-fixtures.sh` checks the repository style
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
  Goldens test the language without the library, so the script runs them with `--nostdlib`; the default executable is the installed `bin/campc`, which finds its own library. This is the one place the OS argument vector, exit status and
  separate stdout/stderr streams of the real executable are checked, which an `@test` cannot launch.
  Owner: compiler maintainers. Revisit and remove when the Camp test runner can launch an installed
  executable with captured streams. `CAMPC` overrides the executable. Without `CAMPC` the script
  refuses to run (exit 2) when the Release binary is older than the newest tracked `.camp` file under
  `projects/camp-compiler/modules/`; `tools/build-release.sh` rebuilds it, so run that first, and state the binary's path and build time with the result. A PowerShell twin is not written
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
