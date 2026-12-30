# Testing Camp

This is the testing policy for the Camp repository: which kind of test to write, where it goes, how to run it and how to
keep it. Sections 1 to 6 are about writing tests, and sections 7 and 8 about running and keeping them.

## 1. The goals

- **Fast suites.** Fewer, broader tests, cheap kinds first, nothing run
  twice.
- **Few rebuilds while iterating.** Editing a fixture rebuilds nothing.
  Editing the compiler rebuilds one shared library, not every test binary.
- **Focused runs.** Any group, or any single test, runs on its own with one
  command.
- **Readable tests.** Each test shows its input and its expected result as
  plain files, so you can write, run and repair it without reading a
  harness.

## 2. Which kind of test

Go down the table and take the first row that fits. Paths without a project are under `projects/camp-compiler/modules/`.

| The behaviour is... | Kind | Lives in |
|---|---|---|
| Language, in one module: what a program means, prints or is rejected for | **Language golden** | `camp-testsuite/goldens/NN-group/` |
| Language across modules: visibility, symbol collisions, imports, values and types that cross a module | **Cross-module golden** | the same group as its topic |
| Compiler behaviour that does not depend on the target: commands, options, build files, references, reuse and rebuild, configured `-d` facts, messages, exit codes, files written | **Scenario** | `camp-scenarios/cli/` |
| Depends on the target, runs on any host: layouts, `nint` widths, target facts, `--target` builds, metadata per target | **Target scenario** | `camp-scenarios/targets/` |
| Editor queries and language-server or debugger traffic | **Editor golden** | `camp-scenarios/editor/` for queries and `camp-lsp/editor/` for LSP transcripts |
| An internal API that no program, command or query can observe: data structures, the WIR reader and writer, the loader on hand-made modules, the line index, runtime internals, a crash that only one environment shows | **Unit test** | the owning module's `tests/` |
| Waystone | **Unit test** | the owning `wstn-*` module's `tests/`, under `projects/wstn-waystone/modules/` |
| The standard library and the Ext packages | **Unit test** | the library's own `tests/` |

The rules that go with the table:

1. **Expand before adding.** This rule matters more than any other here.
   - A bug fix or a regression gets a new row, case or step in an existing
     golden or scenario whose purpose already covers it.
   - A new ID is only for behaviour that no existing test is about.
   - A golden or scenario may grow until it can no longer be read in one
     sitting; then a new ID is right.
   - Fewer, broader tests give the same coverage in less time. A suite of
     1,000 tests that needed only 600 is the failure this rule prevents.
   - If you cannot decide between expanding and adding, ask in the issue or
     pull request. Do not default to a new ID.
2. **A unit test may not embed Camp source longer than one short line.** If
   it needs more, the source goes in a fixture file under the module's
   `tests/assets/`, or the test belongs in a golden kind.
3. **An assertion about a diagnostic, an output or an exit code belongs in a
   golden or scenario**, not a unit test.
4. **Prefer a language golden over a scenario.** It runs in memory; a
   scenario touches disk.
5. **Language features get goldens, never unit tests.** Unit tests at a
   module are for its API and internal contracts. They do not stand in for
   golden evidence.
6. **Write maintained tests as Camp `@test` (or `@factorytest` children).**
   A test outside the runner needs a written exception in its project's
   README or in `tools/README.md`:
   - the external boundary it crosses;
   - why an `@test` cannot cover it;
   - its invocation;
   - an owner and a trigger for revisiting it.

   `tools/README.md`, "External test commands", lists the ones that the
   repository's tools run.

## 3. Language goldens

**Files.** A golden lives in `camp-testsuite/goldens/NN-group/` and is one
of three things:
- a standalone source, `ID-name.camp`;
- a project, a root `ID-name.campbuild` with same-stem helpers such as
  `ID-name-main.camp`;
- a cross-module golden, a folder named with the ID (section 4).

Its expected file sits beside it: `ID-name.expected.txt`, or `.json` for
tokens and CST. IDs have the form `NN-S-NN-lowerCamelCase`. They are
permanent: never renumbered, never reused.

**First line**, exactly one mode:

```camp
//!expected output
//!expected errors
//!expected tokens
//!expected cst
//!expected api
//!expected api export
```

A project root writes the mode as a build-file comment:
`# //!expected output`.

**Requirement mode.** A standalone golden has no build file, so the runner builds it with
`--explicit-requires`: an unproven use of a gated declaration is a build error, as in a library. A golden with a build
file (a project root, or a cross-module golden's build files) uses the mode its build file names, or the default of its
artifact kind when it names none. A golden that depends on the mode names it in its build file. Editor goldens and the
language server keep the user's default mode.

**Header**, right after the mode line. `Regressions:` and `Incomplete:` are
left out when empty.

```camp
// Purpose: Ensures the selected behaviour.
// Regressions:
// - one short line per case added later
// Incomplete:
// - a known shortfall within the purpose
```

`Purpose` is one stable, verb-first line: "Ensures ..." for output,
"Rejects ..." for errors. Read the code before you write it.

**Modes:**
- `output` runs the program and records what it prints and its exit status.
- `errors` records the diagnostics. A new error golden must assert a
  cause-specific, helpful diagnostic covering the exact offending tokens;
  `SEMANTIC_INVALID` is never an acceptable new result.
- `tokens` and `cst` record syntax projections. Projects do not support
  them.
- `api` and `api export` print the module's metadata as Camp source. Each
  one runs three self-checks, and each has a `// Covers:` line, which
  `tools/validate-projection-coverage.sh` checks.

**Rules:**
- **Goldens are target-neutral.**
  - No `--target`, no target variant, no host branch.
  - No target fact name (`OS_*`, `SYSABI_*`, `ARCH_*`); `validate-structure.sh`
    rule STRUCT114 enforces this.
  - No platform specifier such as `_near` or `_far`. Use the compiler-defined
    `_targettype` and `_targetcall`.
  - Target behaviour goes in target scenarios.
- **Custom facts** come from one project root with `-d NAME=true|false`.
  The harness always supplies `TEST_TRUE`, `TEST_TRUE_2`, `TEST_FALSE` and
  `TEST_FALSE_2`.
- **No standard library.** Goldens build with `--nostdlib`.
- **One golden ID is one independently compiled case.** A second build is a
  second ID, not a same-stem variant. The one exception is a cross-module
  golden's two reference kinds (section 4).
- **Skipped placeholders** (`ID-name.skip.camp`) keep the ID and a one-line
  Purpose, with no code and no expected file.

**Checking a result.** Read the actual output before you accept it. If it
surprises you, re-read the semantics documents; never guess. If they settle it,
fix the compiler. If they do not, ask in an issue. The language reference is in
`docs/semantics/`.

**Checklists.**
- Every golden ID has a line in its group's checklist: state, purpose and
  notes.
- The module root `CHECKLIST.md` keeps the numbering contract and a summary
  with one checklist line per **group**:
  - group and folder;
  - passing, partial and skipped counts;
  - a link to the group's own `CHECKLIST.md`.
- Update a group's line and the summary in the same commit as any change to
  them.
- **A new language golden ID needs a maintainer's approval.** Activating a
  reserved placeholder does not.

**Discovery.** The suite has one `@test` per numbered group. It runs each golden in the group folder as a child test
that can be filtered by ID.
- A root is `ID-name.camp`, `ID-name.campbuild`, or either with `.skip` before the extension. A skipped golden is
  reported without being opened, and needs no expected file.
- A project's helper files have the same stem, and every helper build file must be reachable from the root through
  project references. A project takes at most 64 helpers.
- A malformed or duplicate ID, a golden that is both active and skipped, an expected file or helper with no root, and a
  stem that has both a standalone and a project root are all failures.

**Expected and actual files.**
- Text is compared after CRLF and CR are converted to LF.
- A missing expected file writes `ID-name.actual.*` and fails; inspect the file before renaming it. A mismatch writes the
  actual file and reports the first difference. A pass deletes a stale actual file.
- Compiler crashes, malformed fixtures, a successful compile in `errors` mode and a failed one in `output` mode are
  failures of the run, never output that can be accepted.

**What the output holds.**
- `output`: a program records values only by calling the `__intrinsic_log_*` functions it declares, one line each, then
  `ERRORLEVEL n`. Warnings come first, followed by a line `OUTPUT`. A program that traps ends with `TRAP` and
  `ERRORLEVEL 1`.
- `errors`: one line per diagnostic, with its file, range, severity, message and code, then `ERRORLEVEL 1`.
- `api` and `api export`: the module's `export` declarations (`api export`), or its `export` and `public` declarations
  (`api`), printed as Camp declarations without bodies. Each `api` golden also checks that the printed text analyzes on
  its own, that printing it again gives the same text, and that `campc api compare` finds no difference from the
  original.

## 4. Cross-module goldens

A cross-module golden is a **folder** named with its ID, holding one
subfolder per module and the root build file:

```
01-structure/01-1-41-hiddenAcrossModules/
  01-1-41-hiddenAcrossModules.campbuild      # line 1: # //!expected errors; names app/app.camp
  01-1-41-hiddenAcrossModules.expected.txt
  app/app.camp
  lib/lib.campbuild  lib/lib.camp           # lib.campbuild: --name lib, then lib.camp
```

The root build file lists the root module's sources and a
`--project-reference lib/lib.campbuild:static` line for each helper. A helper
build file carries `--name`, which is the module name of its `.wir`.

- **The harness flags.** A program declares a flag in one module only, so the harness puts `TEST_TRUE` and the others
  on one build file: that of the first helper in dependency order, which references no other. The root can use them,
  and so can a helper that references that one; any other helper can't.
- **Two runs, one expected file.** The harness runs the root once for each
  reference kind:
  - **source**: each helper is a project reference, built to its own `.wir`
    in memory;
  - **wir**: each helper is built first and passed with `-r`. The build doesn't
    see the helper's build file, so the helper's flags come from its `.wir`.

  Either way the program is linked as separate modules, the way `campc run`
  loads it. Both runs must match the one expected file, and a difference
  names the kind.
- **Positions in another module.** A diagnostic in a helper's interface prints as
  `campc` prints it: `<interface of lib>(3,19): error: ...`.
- **The reference kinds.** A header line `# //!references source wir`
  limits them; both kinds is the default.
- **One ID covers both kinds.** Never write twin IDs per kind.
- **Modes.** `output` and `errors` only.
- **Locations** print relative to the golden folder (`lib/lib.camp(3,5)`).
- **Expand first.** A project golden about crossing a module is converted to
  this mode rather than given a twin.

## 5. Scenarios

A scenario is a folder of real files plus a script of steps. Its files carry
the scenario's name, as golden files do:

```
camp-scenarios/cli/03-references/03-07-staleReferenceRebuilds/
  03-07-staleReferenceRebuilds.scenario.txt
  03-07-staleReferenceRebuilds.expected.txt
  app/app.campbuild  app/app.camp
  lib/lib.campbuild  lib/lib.camp  lib/lib-v2.camp
```

The script starts with its header and then lists steps. Step commands are
written in capitals, so that nobody mistakes the script for a shell script:

```
# Purpose: A changed library source rebuilds the library and its consumer and nothing else.
# Regressions:
# - one short line per case added later
CAMPC build app/app.campbuild -o out/app.wir
COPY  lib/lib-v2.camp lib/lib.camp
CAMPC build app/app.campbuild -o out/app.wir
CAMPC run app/app.campbuild
```

| Command | Meaning |
|---|---|
| `CAMPC ARGS` | run the installed `campc`; record stdout, stderr and the exit code |
| `CAMPC_PROGRESS ARGS` | the same, for a build that reports progress; times are masked |
| `CCLIENT FILE.c DIR NAME ...` | compile a C client against the libraries `NAME` in the folders `DIR`, and run it |
| `COPY A B` | copy a file inside the scratch folder |
| `REMOVE P` | remove a file inside the scratch folder |
| `ENV NAME=VALUE` | set a variable for the following steps |
| `FILES GLOB` | list the files that exist (names only, never sizes or times) |
| `READ_TEXT FILE` | include a generated text report in the transcript |
| `SAME_BYTES A B` | record whether two files have identical contents |
| `WIR_DEBUG_LINES FILE` | check that a built WIR image contains source line mappings |
| `STDLIB DIR` | build the in-tree standard library into `DIR/lib/std/std.wir`, as an installation holds it, and point `CAMP_HOME` at it |
| `LSP FILE` | feed a request file to a fresh language server in process, one message per line (`{...}` framed, `RAW TEXT` unframed), and record each message sent (`-> `) and answered (`<- `) and the server's final state. `BATCH` and `END` deliver several messages in one read, `CLOCK +N` advances the test clock N milliseconds, and `${ROOT}` stands for the scenario folder (`editor/02-protocol`) |

**How a scenario runs:**
- The runner copies the folder to a scratch directory and runs the steps in
  order.
- An unknown or lower-case command is an error in the scenario, never a
  skipped line.
- `NAME.expected.txt` is the whole transcript: each step, its output and its
  exit code. Paths are relative to the scratch root, and versions, times and
  hashes are normalized.
- A failure prints:
  - the first step that differs;
  - a diff against the expected file;
  - the command that re-runs only this scenario.
- A scenario's folders hold only what its steps use. Scenarios never share
  files: each must read correctly on its own.

**Folders:**
- `cli/NN-area/`: commands, options, build files, references, reuse and
  rebuild, configured facts, the standard library as a module, `init`,
  `help`, error messages.
- `targets/NN-area/`: target-dependent behaviour that runs on any host,
  such as:
  - `--target X --artifact none` builds;
  - `metadata` per target;
  - `nint` and `nuint` widths;
  - layouts;
  - configured and `sizeof` values bound at startup.
- `editor/NN-area/`: editor goldens (section 6).

**Groups and IDs:**
- Each numbered group is one parent `@test`, and each scenario is a child
  you can filter, as with goldens.
- IDs have the form `cli-03-07-name` or `targets-02-01-name`. They are
  permanent, never renumbered, and separate from the language golden IDs.
- **A new scenario ID needs no approval,** but rule 1 of section 2 applies to
  it all the same.
- Each group has a `CHECKLIST.md` with one line per ID. The module root has
  a summary with one line per group.
- `tools/run-cli-parity.sh` also checks the installed executable's arguments,
  streams and exit status, by running goldens through it.

## 6. Editor goldens

**Query goldens** (editor queries, `camp-scenarios/editor/NN-area/`). A
golden is a folder `NN-NN-lowerCamelCase/` holding one or more `.camp`
files and `NN-NN-lowerCamelCase.expected.txt`; the file named like the
folder carries the markers. A source file marks query positions with
inline comments:

```camp
int twice(int x) => x * 2;
int main() => tw/*^symbol^definition^documentation^references*/ice(4);
/*^outline*/
/*^workspace=tw*/
```

- A marker is `/*^query^query...*/`. It is removed before analysis, so
  positions in the expected file refer to the unmarked text, as
  `file:line:column`.
- The queries are `symbol`, `definition`, `documentation`, `references`,
  `signature`, `hover`, `completion`, `diagnostics`, `outline` and
  `workspace=TEXT` (a workspace symbol search).
  The runner answers each in order against one analysis of all the `.camp`
  files in the folder, as one module, and writes one result per query to the
  expected file. A project that does not analyze prints
  `no analysis; diagnostics:` and the diagnostics.
- Declarations used from another file of the golden must be `internal` or
  `public`, as in any module.
- Accept with `tools/accept.sh editor-01-01` after reading the actual file,
  as for any scenario. Add the line to the group's `CHECKLIST.md`.

**Transcript goldens** (language server, `camp-lsp/editor/NN-area/`). A folder
holds a script with an `LSP` step, the request file (one JSON-RPC message per
line) and the expected transcript. The debug adapter is tested by
`tools/smoke-dap.sh` and its module's unit tests.

## 7. Running tests

**What to run:**
- **While iterating,** run only what the change touches: the module's unit
  tests, and the golden groups or single goldens and scenarios it concerns.
- **Before a commit,** run the module tests and golden groups the change
  touches. `tools/compare-outputs.sh` compares what two compilers produce for
  the whole corpus, and shows a change you did not expect.
- **Build Camp with the changed compiler** for every change that adds or
  changes a language rule: run `tools/build-release.sh`, then run it again with
  `CAMP_BOOTSTRAP_TOOL` set to the `campc` in a copy of `bin/` and `lib/`.
- **Run `c-clients`** before landing a change in `camp-lowering`. It needs a Unix host.
- **Run the full suite** (`gate`) for a release or a change that reaches
  everywhere. For a release, follow "The release gate" below. It writes a log; read that instead of running it
  again. After a fix, rerun only the groups that the fix affects.
- **One host is enough** for goldens, scenarios and unit tests that do not
  depend on the platform. A change to platform code (native output, the
  standard library's system calls, scripts) is tested on each platform it
  touches.

**Builds.** `tools/build-debug.sh` is the everyday build and needs no test
run; `tools/build-release.sh` installs a committed tree's tools in `bin/` and
`lib/` (`tools/README.md`, "Builds"). The goldens, the scenarios, and the
language-server and standard-library tests use those installed tools, so run
`build-release` before them. Builds and the other unit tests use the build
compiler (below).

**Without the script.** Run these commands from the repository root. The module
example uses `CAMP_BOOTSTRAP_TOOL` set to the build compiler.

```sh
# one golden group (parents are testsuite01Structure ... testsuite24Attributes)
bin/campc test projects/camp-compiler/modules/camp-testsuite/camp-testsuite.campbuild --target host --profile RELEASE --filter 'testsuite12Lifetimes'
# one golden
bin/campc test projects/camp-compiler/modules/camp-testsuite/camp-testsuite.campbuild --target host --profile RELEASE --filter 'testsuite12Lifetimes/12-1-26-localScopeOutlives'
# one module's unit tests
"$CAMP_BOOTSTRAP_TOOL" test projects/camp-compiler/modules/camp-semantics/camp-semantics.campbuild --target host
```

`--filter` matches a test's manifest ID, qualified name or simple name, and
takes wildcards. `--list` prints the IDs a filter can name. Changing only
the filter does not rebuild the test harness.

**Commands.** `tools/run-tests.sh`, or `tools/run-tests.ps1` on Windows, runs
each kind and prints the `campc test` command it ran, so you can repeat it by
hand:

```sh
tools/run-tests.sh golden 12              # one golden group
tools/run-tests.sh golden 12-1-26         # one golden
tools/run-tests.sh scenario cli/03        # one scenario group
tools/run-tests.sh scenario cli-03-07     # one scenario
tools/run-tests.sh module camp-semantics  # one module's unit tests
tools/run-tests.sh c-clients              # C clients of the Camp and Waystone public headers (strict C99, both headers)
tools/run-tests.sh x86                    # the 32-bit Windows runtime tests
tools/run-tests.sh changed                # unit tests of the modules changed since HEAD
tools/run-tests.sh cross                  # Bootstrap still builds Camp (below)
tools/run-tests.sh gate                   # everything this host runs
```

- `gate` includes the fixture scripts (`run-structure-fixtures.sh`,
  `run-portability-fixtures.sh`), the
  validations and the cross-compile check. `c-clients` needs a Unix host, so on Windows `gate` says that it
  skips it.
- `x86` runs the unit tests of `wstn-runtime`, `wstn-target` and `wstn-aot` as 32-bit Windows programs
  (`--target msvc-windows-x86`), after building the x86 extension fixtures. `gate` includes it on Windows. Without
  Windows or the 32-bit MSVC tools it says why and is skipped.
- `changed` never expands to the golden suite. Add the groups your change
  concerns yourself.
- Results are one line per group, plus a summary to paste into a commit or
  pull request.

### The build compiler

Camp is built by a released Camp, the **build compiler**: the latest release, or
a later compiler when `BUILDING.md` names one. The build and test scripts take it
from `CAMP_BOOTSTRAP_TOOL`, else from the first line of the ignored file
`local/bootstrap-tool`, else from `campc` on your path. So with Camp installed as
the `README.md` says, there is nothing to set up.

To keep a release for building only, unpack its archive anywhere outside the
clone and name its `campc`:

```sh
mkdir -p local
printf '%s\n' "$HOME/camp-v0.17.0-osx-x64/bin/campc" > local/bootstrap-tool
```

```powershell
New-Item -ItemType Directory -Force local | Out-Null
Set-Content local\bootstrap-tool "$HOME\camp-v0.17.0-win-x64\bin\campc.exe"
```

- The build compiler compiles Camp with its own standard library. Source that
  needs a newer compiler or library waits for the next release.
- Don't use the `campc` that you build in this clone as its build compiler: when
  a change breaks it, it can't build the repair.

### The release gate

A release ships a compiler that was built twice: `package-release` builds `campc` with the build compiler, then builds
all the tools again with that `campc`. The two can behave differently, because the first one still holds the build
compiler's standard library. So the gate for a release runs with the second one, on each host, in a clean worktree of
the release commit:

```sh
git worktree add --detach ../release-gate COMMIT
cd ../release-gate
tools/package-release.sh --version vX.Y.Z    # builds twice and leaves the second build in bin/ and lib/
CAMP_BOOTSTRAP_TOOL="$PWD/bin/campc" tools/run-tests.sh gate
```

```powershell
git worktree add --detach ..\release-gate COMMIT
Set-Location ..\release-gate
tools\package-release.ps1 -Version vX.Y.Z
$env:CAMP_BOOTSTRAP_TOOL = "$PWD\bin\campc.exe"
tools\run-tests.ps1 gate
```

`package-release.sh` on Linux also writes the C source package, `camp-vX.Y.Z-c99.tar.gz`, which the next release is
built from, and `gate` does not check it. Run `test-c-source` on it on each host, with the archive and its `.sha256`
file copied to macOS and Windows:

```sh
tools/test-c-source.sh tmp/package-release/out/camp-vX.Y.Z-c99.tar.gz                  # Linux and macOS
tools/test-c-source.sh tmp/package-release/out/camp-vX.Y.Z-c99.tar.gz CC="gcc -m32"    # the 32-bit tools, on Linux
```

```powershell
tools\test-c-source.ps1 camp-vX.Y.Z-c99.tar.gz    # from a Visual Studio developer prompt
```

This is the one case where a `campc` built from the clone is the build compiler. A new worktree has no
`local/bootstrap-tool`, so set the build compiler for `package-release` in one of the other ways above.

### The cross-compile check

Bootstrap `v0.15.0-preview.1` or later must still build Camp and the standard
library. `gate` includes the check; to run it alone:

```sh
tools/run-tests.sh cross [BOOTSTRAP_CAMPC]
```

It builds the committed tree in a scratch copy: the shared library sources, then
`campc`, `camp-lsp` and `camp-dap` with that library, not with Bootstrap's own, in
a scratch copy of the Bootstrap installation. The Bootstrap compiler is the
argument, else `CAMP_CROSS_TOOL`; without either, the check stops and says so.
Set the variable for `gate`, which runs this check too. Camp's installer uses
the folder that Bootstrap's did (`~/.camp`), so keep Bootstrap somewhere else.
The check covers only that the build succeeds, not that both compilers behave
the same.

**Keeping rebuilds down:**
- `camp-testsuite` and `camp-scenarios` link the distributed Camp and
  Waystone libraries. A fixture edit rebuilds nothing because the harnesses
  find fixtures on disk at run time.
- `campc` handles command-line dispatch and calls the distributed Camp API.
  `camp-scenarios` launches the installed `campc` for command-line steps.
- Run the cheap kinds first: language goldens run in memory, scenarios touch
  disk.

## 8. Keeping tests

- **Accepting a result.**
  - A failing golden or scenario writes `NAME.actual.*` beside its expected
    file. The harness never accepts anything itself.
  - `tools/accept.sh ID...` shows the diff and copies actual to
    expected for the named IDs only. There is no bulk accept.
  - Review every changed expected file in the commit as you would code.
- **Headers.** Every golden, scenario and editor golden starts with
  `Purpose` and optional `Regressions`, as above. When a test's scope
  changes, update its header and its checklist line together.
  `tools/validate-structure.sh` checks them.
- **Determinism.** Expected text never holds times, sizes, absolute paths or
  hashes; the runner normalizes them. A flaky test is a bug: report it.
- **Name the tests** in the commit or pull request that they cover: golden IDs,
  scenario IDs or unit test names, with the result.

## 9. Windows CPU profiles

Profile an optimized compiler that has debug information. After
`tools\build-release.ps1`, from the repository root:

```powershell
bin\campc.exe build projects\camp-compiler\modules\campc\campc.campbuild --target host --profile RELEASE --debug-info
$env:CAMP_HOME = (Get-Location).Path
```

It is written to `projects\camp-compiler\bin\msvc-windows-x64_RELEASE`, with a
`.pdb` beside `campc.exe`, `camp.dll` and `waystone.dll`. Most of the compiler
is in `camp.dll`, so keep every binary with its PDB. Record the source commits
of the compiler and of the project it builds, the command, whether the build was
cold or warm, elapsed time and peak memory. A profile is a measurement, not a
test run; do not run anything else on the machine meanwhile.

For a cold build, use a fresh copy of the sources with no build outputs, and say
whether the system's file cache was warm. A failed build leaves partial outputs,
so start the next cold measurement from another copy.

Windows Performance Toolkit supplies `wpr.exe` and `xperf.exe`. Recording
needs an elevated prompt or profiling rights. Set `$symbols` to the folder with
the compiler and its PDBs, and `$scratch` to an empty folder, then run:

```powershell
$wpt = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Windows Performance Toolkit'
$env:_NT_SYMBOL_PATH = $symbols
$env:_NT_SYMCACHE_PATH = Join-Path $scratch 'symcache'
& "$wpt\xperf.exe" -on PROC_THREAD+LOADER+PROFILE -stackwalk Profile -BufferSize 1024 -MinBuffers 256 -MaxBuffers 1024 -f "$scratch\kernel.etl"
& "$symbols\campc.exe" build path/to/project.campbuild --profile RELEASE --timing
& "$wpt\xperf.exe" -d "$scratch\run.etl"
& "$wpt\xperf.exe" -i "$scratch\run.etl" -symbols -o "$scratch\exclusive.txt" -a profile -detail
& "$wpt\xperf.exe" -i "$scratch\run.etl" -symbols -o "$scratch\inclusive.html" -a stack -butterfly 1 -process '.*campc[.]exe.*' -event '.*Sample.*'
& "$wpt\xperf.exe" -i "$scratch\run.etl" -o "$scratch\trace-stats.txt" -a tracestats
```

This records process, thread and image-load events with sampled stacks, for the
whole run. Long captures need free disk space, and stopping one merges the trace,
which can take several minutes. Check each command's exit status.

Read `tracestats` before quoting sample percentages. Both lost-event and lost-buffer
counts must be zero; with losses, keep the elapsed time but not the percentages.
If the build failed, its profile is of a partial run and cannot stand in for a
complete one.

The exclusive report contains all processes: select the measured `campc.exe`
PID or PIDs and rank their function weights. Its usage percentages are for
the whole machine. The inclusive HTML report has tables for unique inclusive
hits, exclusive hits, and callers/callees; the process regex includes the
executable's full path, and the event regex selects sampled CPU stacks. Both
exports must contain resolved compiler function names before relying on
them. With several compiler processes in the trace, `-pid` can replace the
inclusive report's `-process` filter to select one invocation.
Check callers and source before treating a tiny accessor's displayed name as an
independent hotspot in an optimized build.

Keep the command, the top functions and the small exports with your results. The
same ETL file opens in Windows Performance Analyzer.
