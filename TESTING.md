# Testing beta

This is the complete testing policy for beta: what test to write, where it
goes, how to run it, how to keep it, and how old tests move to the new
kinds. It stands alone. `AGENTS.md` points here. Where one of
them disagrees with this file, this file is right and the other is fixed.

The policy was approved by the owner on 2026-11-22. Stage B9.T built the
language-golden, cross-module-golden, scenario, target-scenario and
editor-query-golden kinds. Parts marked *(later)* are not built yet: write
that kind of test the old way and tag it for moving (section 9), and remove
the mark in the commit that builds the part.

## 1. The goals

- **Fast suites.** Fewer, broader tests, cheap kinds first, nothing run
  twice.
- **Few rebuilds while iterating.** Editing a fixture rebuilds nothing.
  Editing the compiler rebuilds one shared library, not every test binary.
- **Focused runs.** Any group, or any single test, runs on its own with one
  command.
- **Readable tests.** Each test shows its input and its expected result as
  plain files, so a cheaper agent can write, run and repair it without
  reading a harness.

## 2. Which kind of test

Go down the table and take the first row that fits.

| The behaviour is... | Kind | Lives in |
|---|---|---|
| Language, in one module: what a program means, prints or is rejected for | **Language golden** | `projects/camp-compiler/modules/camp-testsuite/goldens/NN-group/` |
| Language across modules: visibility, symbol collisions, imports, values and types that cross a module | **Cross-module golden** | the same group as its topic |
| Compiler behaviour that does not depend on the target: commands, options, build files, references, reuse and rebuild, configured `-d` facts, messages, exit codes, files written | **Scenario** | `projects/camp-compiler/modules/camp-scenarios/cli/` |
| Depends on the target, runs on any host: layouts, `nint` widths, target facts, `--target` builds, metadata per target | **Target scenario** | `camp-scenarios/targets/` |
| Needs a particular host to run: native artifacts, FFI, linking, signals, installers | **Host scenario** *(later)* | `camp-scenarios/host/macos/`, `host/windows/`, `host/linux/` |
| Editor queries and language-server or debugger traffic | **Editor golden** | `camp-scenarios/editor/` for queries and `camp-lsp/editor/` for LSP transcripts |
| An internal API that no program, command or query can observe: data structures, the WIR reader and writer, the loader on hand-made modules, the line index, runtime internals, a crash that only one environment shows | **Unit test** | the owning module's `tests/` |
| Waystone | Waystone's own tests (Waystone never depends on Camp) | `wstn-*` modules |
| The standard library and the Ext packages | their own `@test` | the library |

The rules that go with the table:

1. **Expand before adding.** This rule matters more than any other here.
   - A bug fix or a regression gets a new row, case or step in an existing
     golden or scenario whose purpose already covers it.
   - A new ID is only for behaviour that no existing test is about.
   - A golden or scenario may grow until it can no longer be read in one
     sitting; then a new ID is right.
   - Fewer, broader tests give the same coverage in less time. A suite of
     1,000 tests that needed only 600 is the failure this rule prevents.
   - If you cannot decide between expanding and adding, ask the
     orchestrator (a RULING queue entry), who will decide. Do not default to
     a new ID.
   - Handoffs and steering say, per stage, where new tests are expected and
     where existing tests should take regression rows.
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
   A test outside the runner needs a written exception in its owning README:
   - the external boundary it crosses;
   - why an `@test` cannot cover it;
   - its invocation;
   - an owner and a trigger for revisiting it.

   Existing exceptions are listed in `tools/README.md`, "External test
   exceptions".

## 3. Language goldens

**Files.** A golden lives in `camp-testsuite/goldens/NN-group/` and is one
of two things:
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
fix the compiler. If they do not, ask.

**Checklists.**
- Every golden ID has a line in its group's checklist: state, purpose and
  ticket notes.
- The module root `CHECKLIST.md` keeps the numbering contract and a summary
  with one checklist line per **group**:
  - group and folder;
  - passing, partial and skipped counts;
  - a link to the group's own `CHECKLIST.md`.
- Update a group's line and the summary in the same commit as any change to
  them.
- **New language golden IDs need the owner's approval.** Activating a
  reserved placeholder within assigned scope does not.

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
  `ERRORLEVEL n`. Warnings come first, followed by a line `OUTPUT`.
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

- **Two runs, one expected file.** The harness runs the root once for each
  reference kind:
  - **source**: each helper is a project reference, built to its own `.wir`
    in memory;
  - **wir**: each helper is built first and passed with `-r`.

  Either way the program is linked as separate modules, the way `campc run`
  loads it. Both runs must match the one expected file, and a difference
  names the kind.
- **The reference kinds.** A header line `# //!references source wir`
  limits them; both kinds is the default.
- **One ID covers both kinds.** Never write twin IDs per kind.
- **Modes.** `output` and `errors`. An `api` cross-module golden is not
  supported yet.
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
| `CAMPC ARGS` | run beta's command line in process; record stdout, stderr and the exit code |
| `COPY A B` | copy a file inside the scratch folder |
| `REMOVE P` | remove a file inside the scratch folder |
| `ENV NAME=VALUE` | set a variable for the following steps |
| `FILES GLOB` | list the files that exist (names only, never sizes or times) |
| `READ_TEXT FILE` | include a generated text report in the transcript |
| `SAME_BYTES A B` | record whether two files have identical contents |
| `WIR_DEBUG_LINES FILE` | check that a built WIR image contains source line mappings |
| `STDLIB DIR` | build the in-tree standard library into `DIR/lib/std/std.wir`, as an installation holds it, and point `CAMP_HOME` at it |
| `LSP FILE` | feed a request file to a fresh language server in process, one message per line (`{...}` framed, `RAW TEXT` unframed), and record each message sent (`-> `) and answered (`<- `) and the server's final state. `BATCH` and `END` deliver several messages in one read, `CLOCK +N` advances the test clock N milliseconds, and `${ROOT}` stands for the scenario folder (`editor/02-protocol`) |
| `DAP FILE` *(later)* | the same for the debugger |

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

  These run on macOS like everything else.
- `host/<os>/NN-area/`: anything that must execute on that host. A header
  line `# Hosts: windows-x64 windows-x86` *(lands with the first host
  scenario)* makes other hosts report the
  scenario as skipped, with a reason, so a macOS run never builds or runs
  Windows work.
- `editor/NN-area/`: editor goldens (section 6).

**Groups and IDs:**
- Each numbered group is one parent `@test`, and each scenario is a child
  you can filter, as with goldens.
- IDs have the form `cli-03-07-name` or `targets-02-01-name`. They are
  permanent, never renumbered, and separate from the language golden IDs.
- **New scenario IDs need no owner approval.** Rule 1 of section 2 applies
  to them all the same.
- Each group has a `CHECKLIST.md` with one line per ID. The module root has
  a summary with one line per group.
- `tools/run-cli-parity.sh` stays as the check of the installed executable's
  arguments, streams and exit status.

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
  `diagnostics`, `outline` and `workspace=TEXT` (a workspace symbol search).
  The runner answers each in order against one analysis of all the `.camp`
  files in the folder, as one module, and writes one result per query to the
  expected file. A project that does not analyze prints
  `no analysis; diagnostics:` and the diagnostics.
- Declarations used from another file of the golden must be `internal` or
  `public`, as in any module.
- Accept with `tools/accept.sh editor-01-01` after reading the actual file,
  as for any scenario. Add the line to the group's `CHECKLIST.md`.
- Hover and completion goldens come with their service slices (B9.8).

**Transcript goldens** (language server, debugger). The language server's are built (B9.9): a folder of `editor/02-protocol` holds a script with an `LSP` step, the request file (one JSON-RPC message per line) and the expected transcript; the debugger's come later with a `DAP` step. Request ids and paths are normalized as slices that carry them land.

## 7. Running tests

**What to run:**
- **While iterating,** run only what the change touches: the module's unit
  tests, and the golden groups or single goldens and scenarios it concerns.
  Never the whole suite.
- **Before a commit,** run the module tests and golden groups the change
  touches, plus `tools/compare-outputs.sh` against the newest record. These
  checks show nothing obvious is broken; they are not exhaustive.
- **Run a Fresh self-build** for every change that adds or changes a
  language rule.
- **Full suites run only at a gate, or when steering asks.** After a fix
  found by a full run, rerun only the affected groups, not the whole suite
  again, and only on hosts that already had a full run.
- **On a first full run, capture verbose output to a file.** Never rerun
  just to get more detail.

**Hosts:**
- Platform-independent tests run on **macOS only**: language and
  cross-module goldens, `cli`, `targets` and `editor` scenarios, and unit
  tests.
- Windows and WSL get builds only, plus their own `host/` scenarios when a
  stage names them.
- Never sweep Windows or WSL unless asked.

**Builds.** `tools/build-debug.sh` is the everyday build and needs no test
run; `tools/build-release.sh` promotes a committed tree to `bin/` and `lib/`
(`tools/README.md`, "Builds"). The golden suite uses the installed Fresh
compiler and runs natively against the shared Camp and Waystone libraries.
Builds and the other unit tests use the pinned compiler (below).

**Without the script.** Run these commands from the beta root. The module
example uses `CAMP_BOOTSTRAP_TOOL` set to the pinned compiler, which needs
`--target host` because Fresh builds WIR by default.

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

**Commands.** One script, `tools/run-tests.sh`, with a
`tools/run-tests.ps1` twin. It replaces `tools/test.sh` and the ad hoc lists
under `tmp/`, and always prints the `campc test` command it ran so the run
can be repeated by hand:

```sh
tools/run-tests.sh golden 12              # one golden group
tools/run-tests.sh golden 12-1-26         # one golden
tools/run-tests.sh scenario cli/03        # one scenario group
tools/run-tests.sh scenario cli-03-07     # one scenario
tools/run-tests.sh module camp-semantics  # one module's unit tests
tools/run-tests.sh c-clients              # C clients of the Camp and Waystone public headers (strict C99, both headers)
tools/run-tests.sh changed                # unit tests of the modules changed since HEAD
tools/run-tests.sh cross                  # Bootstrap still builds Fresh and the shared Std
tools/run-tests.sh gate                   # everything this host runs; only when steering asks
```

- `gate` includes the fixture scripts (`run-structure-fixtures.sh`,
  `run-portability-fixtures.sh`), the
  validations and the cross-compile check, so the list of what a gate runs lives in one place, in the
  repository. `c-clients` needs a Unix host, so on Windows `gate` says that it
  skips it.
- `changed` never expands to the golden suite. Add the groups your change
  concerns yourself.
- Results are one line per group, plus a summary to paste into a commit or
  ticket.

### The pinned compiler

Fresh is built by a **pinned Fresh compiler**: a Release build of the Gitea
tag `pin/2026-12-23`. It stays until Fresh has its own release on GitHub.
The build and test scripts take it from `CAMP_BOOTSTRAP_TOOL`, else from the
first line of the ignored `local/bootstrap-tool` (the names are kept from the
time Bootstrap did this job).

Build it once per machine, from your Fresh clone, in a worktree of its own.
Bootstrap builds the tag, then the result builds the tag again:

```sh
git fetch --tags
git worktree add --detach ../pin pin/2026-12-23
CAMP_BOOTSTRAP_TOOL="$HOME/.camp/bin/campc" ../pin/tools/build-release.sh
CAMP_BOOTSTRAP_TOOL="$(cd ../pin && pwd)/bin/campc" ../pin/tools/build-release.sh
printf '%s\n' "$(cd ../pin && pwd)/bin/campc" > local/bootstrap-tool
```

```powershell
git fetch --tags
git worktree add --detach ..\pin pin/2026-12-23
$env:CAMP_BOOTSTRAP_TOOL = "$HOME\.camp\bin\campc.exe"; ..\pin\tools\build-release.ps1
$env:CAMP_BOOTSTRAP_TOOL = (Resolve-Path ..\pin\bin\campc.exe).Path; ..\pin\tools\build-release.ps1
Set-Content local\bootstrap-tool $env:CAMP_BOOTSTRAP_TOOL
Remove-Item Env:CAMP_BOOTSTRAP_TOOL
```

The first command of each pair names a Bootstrap release, here the one its
installer puts in `.camp`; any Bootstrap `v0.15.0-preview.1` or later does.

- The pin compiles Fresh with its own standard library. Source that needs a
  newer compiler or library waits for a new pin.
- Never update the pin worktree in place. A new pin is a new tag, named in
  this section, and each machine builds it again.

### The cross-compile check

Bootstrap `v0.15.0-preview.1` or later must still build Fresh and the shared
standard library. Run the check at gates, and when a ticket asks:

```sh
tools/run-tests.sh cross [BOOTSTRAP_CAMPC]
```

It builds the committed tree in a scratch copy: `campc`, `camp-lsp`,
`camp-dap` and the shared library sources. The Bootstrap compiler is the
argument, else `CAMP_CROSS_TOOL`, else `~/.camp/bin/campc`. It replaces the
parity runs and the bootstrap-first goldens; differences in behaviour are no
longer compared or recorded.

**Keeping rebuilds down:**
- `camp-testsuite` and `camp-scenarios` link the distributed Camp and
  Waystone libraries. A fixture edit rebuilds nothing because the harnesses
  find fixtures on disk at run time.
- `campc` handles command-line dispatch and calls the distributed Camp API.
  `camp-scenarios` launches the installed `campc` for command-line steps.
- Two loop times are recorded in the B9.T outcome and must not get worse
  without a stated reason:
  - "edit one camp-semantics file, then run one golden";
  - "edit one camp-semantics file, then run one scenario".
- Cheap kinds run first: language goldens run in memory, scenarios touch
  disk, and host scenarios run only on their host.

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
  hashes; the runner normalizes them. A flaky test is a bug, with a ticket.
- **Tickets name their tests:** golden IDs, scenario IDs or unit test
  names, with the result, in the completion note.
- **After a full-suite failure is fixed,** rerun the targeted groups only.

## 9. Moving existing tests

Many existing unit tests put Camp source in string literals and assert an
exit code or a diagnostic. About 330 of some 550 compiler-module tests do,
mostly in camp-service, camp-cli, camp-semantics, camp-wir, camp-metadata
and camp-lowering. They move to the kinds above, incrementally.

1. **The inventory.** `test-migration.md` in `camp/hq` (see `camp/hq#700`) tags every
   compiler-module `@test` with one of:
   - **K**: keep as a unit test;
   - **G**: becomes a language golden row;
   - **X**: becomes a cross-module golden;
   - **S**: becomes a scenario;
   - **D**: duplicates existing coverage; remove it.
2. **Order:**
   1. camp-cli's references and standard-library tests, as scenarios
      (done in B9.T);
   2. the rest of camp-cli and camp-service's compilation tests;
   3. camp-semantics diagnostic tests, as `errors` rows in existing goldens.
      Tests that inspect the model stay, with fixture files where the source
      is long.
   4. camp-lowering and camp-wir: an `output` golden where one shows the
      same fact. Unit tests stay for register and layout internals.
3. **Consolidate while moving.** Moving is the chance to cut duplicate
   coverage. Related tests go into one golden or scenario while it stays
   readable, not one new test per old one.
4. **How one test moves:**
   - write the golden row or scenario, or add it to an existing one;
   - prove it can fail, by breaking its expected file once;
   - remove the old test in the same commit;
   - name the old test, and where each of its facts went, in the commit
     message.

   Every fact the old test asserted is asserted by the new test, kept, or
   already covered by another golden. For that last case a cursory check is
   enough: name the golden. No exhaustive search is expected.
5. **Pace:**
   - every new test follows this file from now on;
   - a unit test tagged G, X or S that you touch for another reason moves
     in the same commit;
   - steering sets a share of each later stage for dedicated moves, until
     the inventory has no G, X, S or D rows left;
   - this should finish before the command line and API freeze in B10F.

## 10. Tests the later segments add

| Segment | Tests it adds | Kind |
|---|---|---|
| B9.8, B9.9 editor queries, language server | queries, transcripts | editor goldens |
| B9.10 gate | cross-host byte comparison, one run of macOS-built `.wir` on Windows and WSL | `host/` scenarios |
| B10N native artifacts | inspect, link and run per OS and architecture; FFI, callbacks, unwind, duplicate symbols | host scenarios |
| B10D debugging and coverage | debug sessions across `.wir` modules, coverage runs, protocol transcripts | transcript goldens, cross-module goldens |
| B10P packages | restore, lock, integrity, offline use, source-or-package equivalence | scenarios with a local repository folder |
| B10P packages: network sources | the credential rule, retries, a cut or oversized body, a changed body, no transport | unit tests of `camp-packages` over a fake transport (the standard library has no network API; queue Q-12) |
| B10F clients and hardening | API and ABI snapshots, command-line parity, malformed input | `api` goldens, scenarios |
| B10F profiles, B11 reproducibility | time, memory, byte comparisons across hosts | measurement scripts, not goldens; results go in plan outcomes |

## 11. Windows CPU profiles

Use an optimized compiler built by Fresh with debug information. After
`tools\build-release.ps1`, from the repository root:

```powershell
bin\campc.exe build projects\camp-compiler\modules\campc\campc.campbuild --target host --profile RELEASE --debug-info
$env:CAMP_HOME = (Get-Location).Path
```

It is written to `projects\camp-compiler\bin\msvc-windows-x64_RELEASE`, with a
`.pdb` beside `campc.exe`, `camp.dll` and `waystone.dll`. Most of the compiler
is in `camp.dll`, so keep every binary with its PDB. Record
both source commits, the command, cold or warm state, elapsed time and peak
process memory on the owning issue. A profile is a measurement, not an
additional test run. Take both host locks on a machine shared with WSL.

For a cold build, use a pinned source snapshot with project outputs absent;
state whether OS and tool caches were retained. Record the measured source
commit separately from the compiler executable's commit and hash. Prepare
the driver, standard library and native toolchain environment before starting
the build timer, and report that exclusion. A failed build leaves partial
outputs: use a new output-free snapshot for a subsequent cold measurement.

Windows Performance Toolkit supplies `wpr.exe` and `xperf.exe`. Recording
requires profiling rights; use the host's approved capture mechanism, or ask
for one. Do not install software or change privileges as part of a run. Set
`$symbols` to the compiler/PDB directory and `$scratch` to the issue's scratch
directory before these PowerShell commands:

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

This CPU sampling recipe records process/thread and image-load events with sampled
stacks. On a host with managed capture tasks, use those approved tasks
for Start and Stop, with their configured output paths and options; do not edit them.
Move their completed output and intermediate trace to the issue's scratch after Stop.
Sequential file capture keeps the complete run instead of a circular buffer's recent tail.
Check free disk space during long captures and leave room for Stop's merge.
Check each command's exit status. If capture uses scheduled tasks, wait for
the task to finish and check its result; successful task submission is not
successful capture. Stop includes trace merging and can take several minutes.
On a failed workload, cancel the recording through the approved mechanism
before releasing the locks. Never overwrite an existing, unowned trace.

Read `tracestats` before quoting sample percentages. Both lost-event and lost-buffer
counts must be zero. Keep the counts with the report; a trace with losses can still
accompany phase timings, but its percentages do not qualify a performance claim.
Report losses and seek an approved recipe change rather than retrying the same capture.
If the workload fails, label its profile and timing as a partial failed run: it cannot
stand in for a completed cold-build result.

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

Keep the command, top functions and useful small exports on the issue. The
owner can open the same ETL in WPA. Delete the raw trace after inspection and
export, then clean the issue's scratch when its work is delivered.
