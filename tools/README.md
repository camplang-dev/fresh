# Fresh tools

Scripts with both a shell and a PowerShell entry point are listed together. Keep tool
output in the repository's ignored build directories or in `tmp/<tool-name>/`.
Fixture runners build copies under their own `tmp/` directory. See
[`TESTING.md`](../TESTING.md) for the test workflow.

## Index

| Tool | Who runs it and when | Why it needs a tool | When to revisit |
| --- | --- | --- | --- |
| `install.sh`, `install.ps1` | Users install from a fresh clone with a bootstrap Release compiler. | Locates and checks the bootstrap and verifies the installation through its public CLI. A library test cannot install the compiler. | When a packaged installer owns this workflow. |
| `build-debug.sh`, `build-debug.ps1` | Compiler maintainers build modules in dependency order for local development. | Orchestrates several builds and configures the Debug compiler's library lookup. A single compiler invocation builds only its selected projects. | When a build entry point handles both the project graph and Debug installation. |
| `build-release.sh`, `build-release.ps1` | Compiler maintainers promote a committed tree to an installation. | Builds, stages and smoke-tests the compiler, library and servers before replacing installed artifacts. The build command alone has no promotion step. | When the release orchestrator can stage and verify the complete installation. |
| `stamp-compiler.sh`, `stamp-compiler.ps1` | Debug and Release builds stamp each compiler they produce. | Gets build identity from Git and the executable on disk outside the compiler. Tests can read the stamp but cannot create the identity. | When build publication writes the identity itself. |
| `run-tests.sh`, `run-tests.ps1` | Maintainers run targeted checks during development and orchestrate full gates when directed. | Selects project-level runs and gate checks, records combined output, and runs camp-cli natively in RELEASE with one executable hash. An isolated Camp test cannot share that computation with fresh test globals. | When the runner orchestrates repository-wide selections, or the compiler's build identity replaces the camp-cli launch hash. |
| `accept.sh` | Test authors review and accept actual output for explicitly named golden or scenario IDs. | Updating tracked expectations is a separate authoring action. The test runner writes actual output for review. | When the testsuite supports reviewing and accepting selected outputs. |
| `bootstrap-golden.sh` | Golden authors check a new or changed case against the bootstrap. The shell test wrapper also calls it. | Adapts fixtures for the bootstrap and shows its output or diagnostics before checking the fresh result. The regular golden runs only through fresh. | When the testsuite supports a bootstrap oracle for an individual golden. |
| `validate.sh`, `validate.ps1` | Maintainers and the test gate run repository checks before merging. | Coordinates checks spanning project manifests, generated files and sources across modules. An `@test` sees one built test project. | When a repository check command covers the same checks on each host. |
| `validate-structure.sh` | Validation checks the production module graph and source inclusion boundaries. | Reads build files across the tracked tree and rejects graph and ownership errors that can precede a successful build. | When the build model can validate the whole repository's graph and inclusion policy. |
| `validate-portability.sh` | Validation checks the portable compiler modules for forbidden use of concrete target details. | This is a source rule across module boundaries. A golden can pass even when source has acquired a target dependency. | When a portable compiler lint covers these boundaries and exceptions. |
| `validate-seeded-world.sh` | Validation checks the source and build boundaries of seeded trees. | Scans tracked source and metadata across the repository. These constraints are outside any one compiled test project. | When a maintained repository policy checker covers the seeded trees. |
| `validate-projection-coverage.sh` | Shell validation scans API golden comments in one Python process and checks the inventory with the existing extended-regexp matcher. | Matches the coverage inventory to the set of tracked golden declarations. Each golden exercises one projection case. | When golden discovery enforces the shared coverage inventory. |
| `validate-public-docs.sh` | Shell validation checks that public and exported compiler declarations have documentation. | API documentation is a source-level requirement beyond the result of a compiled test. | When compiler lint enforces this policy and its accessor and destructor exceptions. |
| `generate-diagnostics.py` | Compiler maintainers regenerate diagnostics after editing `diagnostics.def`. Shell validation runs `--check`. | Generates several sources and code maps from one input. The compiler needs the generated definitions to build before tests can run. | When the compiler build generates and checks these definitions. |
| `sync-std-lib.sh`, `sync-std-lib.ps1` | Library maintainers update or compare a bootstrap library snapshot. Validation checks the tracked stamp. | Reconciles a shared source tree with a separate installation and verifies file hashes before compilation. | When a package or build step can import and verify the shared source set and exclusions. |
| `smoke-lsp.sh`, `smoke-lsp.ps1` | Release builds and maintainers check a staged or installed language server. | Uses real process pipes to cover protocol framing, diagnostics, hover, shutdown and trace output. Unit tests stop at the server's in-process boundary. | When the Camp harness can exercise the installed server and capture its streams. |
| `smoke-dap.sh`, `smoke-dap.ps1` | Release builds and maintainers check a staged or installed debug adapter. | Uses real process pipes to cover a debug session from launch to disconnect, including the adapter's exit status. | When the Camp harness can drive a complete installed-adapter session. |
| `smoke-ext-packages.sh` | Maintainers check an installed compiler's external package workflow. | Packs, verifies, publishes and restores through a disposable feed and compares installed-package and source-reference execution. This spans several CLI processes and a real feed. | When package scenarios can drive that complete installed-compiler workflow. |
| `run-cli-parity.sh` | Compiler maintainers check the installed `campc run` CLI against output goldens and command-line smoke cases. | Covers the OS argument vector, exit status and separate stdout and stderr streams of the installed executable. The golden harness checks the language in process. | When the Camp test runner can launch the installed compiler and capture these outputs. |
| `run-test-parity.sh` | Compiler maintainers compare fresh and the bootstrap when changing `campc test`. | Runs both real executables and compares streams, status and normalized manifest and results JSON. A unit test cannot drive the two installed CLIs. | When the Camp harness can run both installed compilers with captured outputs. |
| `test-parity-fixtures/` | `run-test-parity.sh` copies these projects for its test cases. | The projects, arguments and expected rejections supply inputs shared by both installed compilers. | Retire with the parity runner if the replacement covers these cases. |
| `run-portability-fixtures.sh` | The test gate and maintainers changing the portability check run it against small generated module trees. | Verifies allowed and rejected source patterns at the validator's filesystem and exit-status boundary. | When the replacement portability lint tests the same examples directly. |
| `run-std-sync-fixtures.sh` | The test gate and maintainers changing the sync tool exercise its modes and failures on generated libraries. | Checks the sync process exit, tracked changes and file contents, including missing, changed and excluded files. | When the sync tool can be exercised through an equivalent file and process harness. |
| `run-tests.sh c-clients` | A person runs it when changing a public header or the library build; it joins `gate` once the `debug_test` exit-6 failure is fixed. | Builds the Camp and Waystone shared libraries and compiles the maintained C clients against the published headers with the system C compiler under `-std=c99 -pedantic-errors -Wall -Wextra -Werror`, then runs them. A Camp `@test` cannot compile external C against the published headers. | When the `debug_test` client passes on an unmodified build, then add it to `gate`; retire it if the Camp test runner can compile and run external C clients. |
| `run-structure-fixtures.sh` | The test gate and maintainers changing graph validation exercise valid and invalid manifests and a missing tool. | A project test cannot compile an invalid module graph or remove tools from the validator's process path. | When a replacement graph check can exercise the same negative cases. |
| `structure-fixtures/` | `run-structure-fixtures.sh` reads the graph and source-inclusion examples. | They supply intentionally malformed repository structures separate from the buildable source tree. | Retire with the structure runner if the replacement covers these cases. |
| `compare-outputs.sh` | Compiler maintainers record and compare compile artifacts and diagnostics across the golden corpus, standard library, Ext packages and generated limit inputs when merging changes that can affect compiler output. | The manifests compare two compiler installations and files emitted by multiple CLI commands, which a module test or a golden cannot represent. Default workspace: `tmp/compare-outputs/`. | When the testsuite can compare two installed compilers' diagnostics and artifacts over the same corpus. |
| `probe-limits.sh` | Compiler maintainers run it when parser or requirement limits change, and `compare-outputs.sh` calls its emit mode. | It generates paired at-limit and beyond-limit sources and can run the compiler at a constrained process stack size. Keep settled behavior in goldens. Default workspace: `tmp/probe-limits/`. | When goldens and the testsuite can generate the same boundary inputs and exercise stack limits. |

## Tool reference

`run-tests.sh` and its PowerShell twin select `golden`, `scenario`, `module`,
`changed`, `bootstrap` or `gate`. They print the selected test command and
one line per group and keep the run log in `tmp/run-tests/`. Language goldens
and scenarios in `camp-scenarios` use the installed Fresh compiler. Tests
that still use Bootstrap, including language-server transcripts,
look for it in `CAMP_BOOTSTRAP_TOOL`,
the first line of the ignored `local/bootstrap-tool` and then `PATH`.

For the `camp-cli` unit suite only, the launcher hashes the selected compiler
executable once natively and supplies `CAMP_COMPILER_IDENTITY` to that child
invocation. It selects `--profile RELEASE` and uses `--target host` when the
selected compiler advertises that native selector in its test help; the bootstrap
already runs tests natively by default. Other suites and the CLI's own default
profile are unchanged. Native roots share their Std fixture once per runner
invocation, so the launcher does not prepare a second copy.
This preserves fresh globals in every test without hashing the same
executable again inside each test. The shell launcher uses Python 3;
PowerShell uses `Get-FileHash`. Other suites retain their caller's environment.
Tests that check computed, overridden or unknown identities must set or clear
the override themselves and restore it. Revisit this launch step when the
whole-compiler build identity is settled.

`accept.sh ID...` shows the diff and copies actual to expected for the named
golden or scenario IDs. `bootstrap-golden.sh ID` needs Bash (including Git Bash
on Windows). See [the language golden workflow](../TESTING.md#3-language-goldens).

`generate-diagnostics.py [--check]` uses the Python 3 standard library.
`validate.sh` looks for Python as `python3` or `python`. See
[Adding a diagnostic code](../projects/camp-compiler/modules/camp-service/README.md#adding-a-diagnostic-code).

`probe-limits.sh CAMPC STACK` (bash, also under Git bash on Windows) probes the language limits of a
compiler: 63 levels of expression nesting (parentheses, calls, indexes, casts, prefix operators, assignment right
operands, conditional true operands and so on), 127 levels of statement nesting, chains of 1024 operands, links or
arms and 16 distinct atoms among the requirements the compiler compares at once (two declarations of one name, or a use and its
declaration; one more is a diagnostic, `REQUIREMENT_TOO_COMPLEX`; a build itself may name up to 192 flags and facts), 16 integer arms in one type-alias chain whose conditions name target facts (one more is a diagnostic, `ALIAS_TARGET_CHAIN_TOO_LONG`, reported at the alias) and 256 characters in one `configured(...)` condition on an alias arm or in the `requires(...)` conditions around one field joined together (one more is a diagnostic, `REQUIREMENT_TOO_LONG`, reported at the arm or the field), each at its maximum, plus the combined probes, one-past-the-limit probes and, with `--group stress`, 20,000-link
chains. It runs each probe with `CAMPC run` under the given stack size (`ulimit -s` in KB, or `native`, which Windows
needs) and prints one line per probe. Run `tools/probe-limits.sh` without arguments for the options. A target catalog holds at most 64 targets, because proofs and diagnostic sweeps keep one bit per target; loading an extension that brings it past 64 is refused with a resource-limit diagnostic.

`probe-limits.sh --emit DIR` writes the probes it would run (`DIR/NAME/main.camp` and `probe.campbuild`) without running
them; `compare-outputs.sh` compiles those.

`compare-outputs.sh` (bash with an embedded Python 3, so it also runs under Git bash on Windows; put Git's `bin` before System32 on the PATH, or the probe generator meets WSL's `bash`) records and compares compiler output. It
compiles a fixed corpus with the compiler under test, executes nothing, and records per input and per command the exit
status, a hash of stdout, the complete diagnostic text (stderr, in order) and a hash of every file written. Modes:
`record` writes a manifest under `tmp/compare-outputs/outputs/<short-hash>/` (`-dirty` after a commit hash when tracked files
are modified; `--tag` overrides), `compare BASELINE` records again and lists every input whose record differs with the
diagnostic diff, and `list` prints the input ids. The corpus drives `campc` directly (no `camp-testsuite` change is
needed): every active golden as the testsuite compiles it (a standalone source in a one-source project, a project root
or a cross-module golden folder, found as the harness finds it, from a copy of its group folder and built through its source
references, no standard library, the harness's global flags; commands `build -o`, `parse`,
`analyze`, `metadata json`, `metadata camp` and `metadata emit`), the standard library with its tests and the three Ext
packages (`build`, `test --list`, `metadata`), and the `probe-limits.sh` shapes (`build`). Each input is compiled in its
own fixed directory below `tmp/compare-outputs/cmpwork`, so no output depends on a temporary name; the only normalizations are that
the absolute repository and install-root paths in diagnostic text become `<repo>` and `<home>`, that the wall-clock time and the
duration of a build progress line (printed when a build has several projects) become `<time>` and `<seconds>` (build steps also pass `--quiet`, so a progress line is rare), and that the compiler and build identity fields of a WIR image are zeroed before the file is hashed: the container's content hash, the build fingerprint text of the `module` metadata row, and the compile digest, full-input digest and checksum of the `BUILD_RECORD` section. They are named in one list (`EXCLUDED_WIR_FIELDS` in the script), both modes print them in one line, and every other byte of an image still counts. A manifest recorded before this change hashes whole images and differs from a new one in every successful `build`. The compiler under test is the
installed `bin/campc` unless `--campc` names another; one that finds its own library (an installation beside its `bin`, or a
`campc.ini` beside it) runs with no `CAMP_HOME`, and only one that cannot gets the scratch root `tmp/compare-outputs/home`, whose
`lib/std` links to the library (a record taken with an installed compiler differs from one taken through that scratch root in the `ext-*` inputs: the library image is found, so `build` and `test --list` succeed). Two records at one commit give identical manifests. Compiler and Waystone module builds are excluded from the default corpus.
`--with-modules` adds them for experiments. A full record takes about two minutes on macOS. The
generated C headers of the bootstrap-built modules are the bootstrap's output and are not part of this corpus.

`validate-portability.sh` is PC-1, run by `validate.sh`. It fails when `camp-syntax`, `camp-symbols`,
`camp-expansion`, `camp-semantics`, `camp-lowering`, `camp-wir`, `camp-metadata`, `camp-service`, `camp-build`,
`camp-workspace` or `camp-cli` names a selected or resolved target, a data layout or a target fact's value (the names
and the reason for each are in the script), outside a three-file allow-list (the Waystone execution file of `camp-wir`,
`camp_service_execution.camp`, `camp_cli_run.camp`); `DiagnosticLayout` may not reach lowering, emission or metadata.
Comments are not read. A new allow-list entry is reviewed by the owner. `run-portability-fixtures.sh` covers it.

`validate-structure.sh` inventories `.campbuild` files by repository-relative
path and derives the module graph from their project references. Shared references
are permitted to `camp-lib` and `wstn-lib`, the C1 shared-library roots. The
validator rejects cycles, missing references, duplicate module names, and
direct inclusion of another module's Camp source. It also rejects direct
Waystone project references from frontend modules; only the compiler target and
service façades may cross that boundary. It uses Git and the POSIX tools shipped
with Git for Windows, including `grep` and `tsort`. It reports
`STRUCT117 missing-tool <name>` when a required tool is absent.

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
or `projects/wstn-waystone` had uncommitted changes, and the compiler file's size. `campc --version` reads its commit.
Build fingerprints use the SHA-256 of the compiler executable instead (module loading contract, section 9), read once
per process. Changing or removing the stamp leaves reuse intact; changing the executable bytes invalidates it.
An unreadable executable has unknown identity and prevents reuse. `CAMP_COMPILER_IDENTITY` still overrides the hash
for tools that vouch for an identity (`compare-outputs.sh` does).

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
  that finds its standard library (the Release `bin/campc`, or a Debug one with its `campc.ini`). Its scratch data stays
  in the ignored directory above.
- `smoke-dap.sh [PATH]` (`smoke-dap.ps1 -Adapter PATH`) drives a `camp-dap` executable over real pipes: initialize, launch a
  small project, set a breakpoint, run to it, read the stack, the locals and an evaluation, continue to the program's exit,
  disconnect, exit code 0 (scratch folder `tmp/smoke-dap`). With no argument it tests `bin/camp-dap`. `build-release`
  builds the Release `camp-dap`, runs this on the staged copy, and installs it as `bin/camp-dap` only when it passes. The
  `.sh` needs `python3`.

### Which build to run

- `build-debug` is for everyday loops: after a change, build the modules you touched and use the Debug compiler.
- `build-release` is a promotion. Run it after an accepted stage commit, or when the owner asks for a fix, and only when
  the focused tests pass and nothing is newly known to be broken. Record the version it installed on the board.
- `campc.stamp`, beside each compiler, is one line: the commit the compiler was built from, `+dirty` when that tree had
  uncommitted changes, and the compiler file's size. `campc --version` uses its commit; project `.wir` reuse uses the
  compiler executable's SHA-256 independently of that stamp.

## Install

`install.sh [BOOTSTRAP_CAMPC]` (`install.ps1 [-Bootstrap PATH]` on Windows) turns a fresh clone and a bootstrap Release
`campc` into a working fresh installation, with no environment variable set by the user. It finds and checks the
bootstrap, then runs `build-release.sh`.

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
`v0.14.0-preview.1+7fd7affe4fe36d2aa83fa2410e58c83c2aba3abc`, with fixes for
BUG-644 and BUG-651 through BUG-663. The build wrappers take the bootstrap from
`CAMP_BOOTSTRAP_TOOL`. Fresh builds from a Release installation alone.

## External test commands

- Waystone's WIRS documentation tests execute published files through the real
  CLI, and its interruption tests exercise operating-system process signals.
  Their shell and PowerShell implementations are owned by Waystone and remain
  until the CLI exposes a portable process-test harness.
- `run-cli-parity.sh` runs every camp-testsuite output golden (`PER_GROUP=all`, about a
  minute on a laptop), or one per group folder by default, through the installed Release `campc run`
  executable and compares the program's log lines and exit status with the expected file. It also checks standard
  library and native-import programs from source and WIR, the exit status, trap reporting, `build -o`, a repeated output
  directory, and project references split across command-line and response-file arguments.
  Goldens test the language without the library, so the script runs them with `--nostdlib`; the default executable is the installed `bin/campc`, which finds its own library. This is the one place the OS argument vector, exit status and
  separate stdout/stderr streams of the real executable are checked, which an `@test` cannot launch.
  Owner: compiler maintainers. Revisit and remove when the Camp test runner can launch an installed
  executable with captured streams. `CAMPC` overrides the executable. Without `CAMPC` the script
  refuses to run (exit 2) when the Release binary is older than the newest tracked `.camp` file under
  `projects/camp-compiler/modules/`; `tools/build-release.sh` rebuilds it, so run that first, and state the binary's path and build time with the result. A PowerShell twin is not written
  yet; Windows runs the script from a POSIX shell.
- `run-test-parity.sh` runs the `campc test` fixtures in `test-parity-fixtures/` (classes, factory, assertions; one run
  per line of each `cases.txt`) through fresh's `campc` and the bootstrap named by `CAMP_BOOTSTRAP_TOOL`, and
  compares stdout, stderr, exit status and the parsed manifest and results JSON without durations. It is outside
  the `@test` runner for the same reason as `run-cli-parity.sh`: it compares two real executables' streams and
  exit statuses. Owner: compiler maintainers; revisit with `run-cli-parity.sh`. Intended differences are listed in
  the camp-cli README ("Test command parity"). `CAMPC` overrides the installed Release executable and
  `FIXTURES` selects fixtures. Set `CAMP_HOME` if the selected fresh executable needs an explicit library root.
  A fixture's `windows-pending.txt` lists whole `cases.txt` lines left out of the Windows run until a bootstrap fix is
  in a Release (reported as pending; `PARITY_INCLUDE_PENDING=1` runs them); `factory-storage` waits on BUG-587.
  A fixture with `rejection.txt` instead verifies that both compilers exit 1, write no test output, and name
  that rejected construct in stderr. Compiler diagnostic wording and generated-wrapper locations differ.
