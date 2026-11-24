# B9. Day-to-Day Beta

Status: implementation segment 9 of 11 (rewritten by owner decision,
2026-11-19; the previous B9 plan is in `superseded/`)  
Depends on: B8 and B8N  
Canonical references: program Sections 5–9 and 12, gates P3 and P4.1–P4.2;
compiler Sections 9–12, 16–18 and 20; Waystone Sections 8–10 and 12;
WIR specification Sections 6, 13, 14, 16, 45 and 52.1

## Segment outcome

Beta becomes the owner's day-to-day compiler:

- **Install.** A fresh clone, one script and a bootstrap Release `campc`
  give `beta/bin/campc`, `beta/bin/camp-lsp` and the standard library in
  `beta/lib/std`, with no environment variables.
- **Everyday use.** That `campc` builds, runs and tests ordinary programs
  that use the standard library. Its command line makes sense, and every
  configuration mistake gets a message that names the file and the fix.
- **Portable output.** Every `.wir` it writes is portable, as the canonical
  plans have always required.
- **Separate modules.** A program can reference compiled `.wir` files and
  other projects. Each stays a separate module, loaded at startup.
- **The editor.** `camp-lsp` gives the owner's editor a language server no
  worse than the bootstrap's.

Packages, debugging and coverage, native artifacts and public clients are
B10's four sub-segments. None of them is needed for day-to-day use.

## Owner decisions

These are settled. They are the segment's invariants, and they bind B10 and
B11 too.

1. **Every `.wir` is portable.** In the owner's words:

   > A `.wir` file is never built for a target. It is run on a target. Every
   > `.wir` that `campc` writes is portable: it holds every platform
   > alternative, and it is the same file whichever machine builds it.
   > `configured(...)`, `sizeof`, alignment, field offsets, array strides and
   > struct layouts are settled at startup, when the program is loaded on the
   > machine that runs it, through Waystone's load-time constants, bound
   > branches, conditions and startup facts. They are never settled when the
   > `.wir` is built.

   - This is what plan 2 section 8, plan 3 sections 9.3, 10.4 and 17.6, the
     WIR specification (sections 6, 14, 45.2 and 52.1) and dev semantics 12
     and 14 already require.
   - Beta's output before B9 did not meet it. The evidence is in
     `handoffs/B9-B10-planning/waystone-usage-audit.md`. B9.4 fixes it as a
     defect.
   - There is one kind of `.wir`. No document describes `campc build` output
     as "target-selected", as "package WIR" in a separate "package mode", as
     built "for" a target, or as analyzed "per layout family". The records
     that did are history (audit, section 4) and are never cited as
     authority.
   - Only the owner can grant an exception to this decision. A request for
     one may be refused without the owner by naming the Waystone mechanism
     to use instead.
2. **Words.**
   - **Startup** is when `campc run` or `campc test` loads the program's
     `.wir` files on the running machine, before `main` runs.
   - **Materialization** is Waystone selecting the host target for a
     portable image at startup. It is never a build output of `campc`.
   - Only the host target is interpreted (B8N decision 4).
3. **Targets.** `build`, `analyze`, `parse`, `metadata` and `api compare`
   take no `--target`. They reject it with a message that targets are
   chosen when the program runs. `run` and `test` accept only the host target
   and its variants. Inspecting another target's layout is
   `waystone materialize --target`.
4. **Project flags.** A flag declared with `-d` and configured with `-c` is
   recorded in the `.wir` as its formula. The formula is evaluated at startup
   against the host's target facts, and cannot be changed at run time in B9.
5. **References.**

   | Option | Meaning |
   |---|---|
   | `--project-reference x.campbuild` | A source project. It is part of the build graph, builds to its own `.wir`, and is rebuilt when its inputs change. An up-to-date `.wir` is reused. It accepts only `.campbuild`. |
   | `-r` / `--reference x.wir` | A compiled portable `.wir`, used as it is and never rebuilt. It accepts only `.wir`. |
   | `--import`, `--link`, `--framework` | Native libraries. `-r` given a native library is an error naming these options; this differs from the bootstrap, and the difference is documented. |
   | `--use` | Packages, in B10P. |

   - Each of `-r` and `--project-reference` rejects the other's file kind
     with a message naming the right option.
   - `-r` is given at build time, to bind against the file's declarations,
     and again at run and test time, to load it. A `.campbuild` carries it,
     so a user writes it once.
   - **Nothing is merged.** The program, each referenced project and each
     `.wir` reference stay separate modules at build and at run. Merging is
     for packages and AOT later.
6. **The standard library** builds to one portable `.wir` in `beta/lib/std`.
   - The implicit `std` reference resolves to that file when it is present
     and up to date, and to the library sources otherwise.
   - `--nostdlib` only removes the implicit reference.
   - The standard library is never a special case: it is a library referenced
     by default.
7. **Visibility across references.**

   | Declaration | Visible across project and `.wir` references |
   |---|---|
   | no visibility keyword | never |
   | `internal` | never; only inside its own project |
   | `public` | yes; it becomes a WIR module export |
   | `export` | yes; it becomes a WIR module export, and is also on the native API and ABI boundary |

   - Binding filters by visibility itself and never assumes a `.wir` leaves
     `internal` declarations out.
   - An `internal` type in a `public` signature is opaque to the consumer,
     as a file-local type is across project references today (golden
     `01-1-27`).
   - The loader resolves imports only to `public` and `export` declarations.
8. **The language server.**
   - **Parity** means the bootstrap's `dev/src/camp-lsp/README.md` list:
     - diagnostics;
     - hover text and hover documentation;
     - go-to-definition;
     - references;
     - document and workspace symbols;
     - signature help;
     - completion;
     - the run CodeLens on `@test` functions;
     - runner diagnostics for invalid test signatures;
     - imported test-result diagnostics;
     - per-session trace logs (`CAMP_LSP_TRACE`, `CAMP_LSP_TRACE_DIR`).
   - The debug and cover CodeLens and coverage decorations are B10D.
     Rename, formatting and semantic tokens are B10F.
   - `camp-lsp` is a separate executable in `beta/bin`, speaking LSP over
     stdio, so an editor set up for the bootstrap's server needs only a path
     change.
   - It is a protocol adapter over compiler-service queries. It contains no
     parser, binder, resolver, index or lowering of its own.
9. **Install.** One script with a PowerShell twin. It finds the bootstrap
   from, in order:
   1. a command-line argument;
   2. `CAMP_BOOTSTRAP_TOOL`;
   3. `campc` on the path.

   It checks that bootstrap against the minimum version in
   `tools/README.md`. A user never sets an environment variable.
10. **Command set.** Beta has no `check` command. `init` is added. `cover`
    comes in B10D, and `restore` and `package` in B10P. `help` lists every
    command and option.
11. **Testing.**
    - **Platforms.** Platform-independent tests, goldens above all, run on
      macOS only. Windows and WSL get builds only.
    - **Per commit.** Each commit runs the module tests and golden groups it
      touches, plus `tools/compare-outputs.sh` against the newest record. The
      checks show that nothing obvious is broken; they are not exhaustive.
    - **Full macOS golden suite: twice in B9.** Once at the end of B9.4,
      whose change reaches every input, and once at the gate.
    - **Exceptions:** the cross-host checks of B9.10 (a byte comparison of
      builds, and one run of macOS-built `.wir` files on Windows and on WSL).
12. **Waystone never depends on Camp.** The Waystone work in this segment is
    language-neutral and lives in `wstn-*` modules, with their documents
    updated.
13. **Goldens named or described by this plan are approved.**

## Entry requirements

- The B8 and B8N gates are checked in B0.
- The bootstrap Release named in `tools/README.md` ("Minimum bootstrap
  version") is installed on every host.

## Portability checks

Owner decision 1 is checked mechanically, not by memory. Every stage that
writes, reads, loads or inspects WIR keeps these passing from the commit that
introduces them, and names them in its own criteria. The progress file of
every B9 handoff keeps one line: "Portability checks: last run, commit,
result".

- **PC-1, structural validator.** A script in `tools/`, run by
  `tools/validate.sh`, fails when `camp-syntax`, `camp-symbols`,
  `camp-semantics`, `camp-expansion`, `camp-lowering`, `camp-wir` or
  `camp-metadata` refers to a selected or resolved target, a target data
  layout, or a fact or configuration value. Catalog lookups of names (facts,
  type specs, call specs) are allowed through a short allow-list in the
  script, reviewed at B9.4.
- **PC-2, one file, several targets.** A test builds one `.wir` and
  materializes it for a target with 4-byte pointers and one with 8-byte
  pointers. It checks for each:
  - a struct's size and its field offsets;
  - a fixed array's stride;
  - which `configured(...)` branch is selected;
  - that a field under a false `requires` takes no space.
- **PC-3, the library keeps every platform.** The standard library's `.wir`
  holds its Windows and POSIX alternatives under conditions of the kinds the
  B9.4 design note names.
- **PC-4, disk and memory agree.** Running a program from its `.wir` on disk
  and running it in-process give the same output and exit status.
- **PC-5, byte-identical across hosts.** The standard library and a fixed set
  of golden outputs build to identical bytes on Windows, WSL and macOS.
- **PC-6, cross-host run.** `.wir` files built on macOS run on Windows and on
  WSL with the expected output.

PC-1 to PC-4 run on macOS from B9.4 on. PC-5 and PC-6 run at the B9.10 gate.

## B9.1 — Install

Work:

- Add `tools/install.sh` and `tools/install.ps1`. Each one:
  - finds the bootstrap (owner decision 9);
  - builds the Release `campc` into `beta/bin/campc` (`.exe` on Windows);
  - installs the standard library into `beta/lib/std`, as sources until
    B9.4, then as its portable `.wir` beside the sources;
  - from B9.9 on, builds `camp-lsp` into `beta/bin`.
- `campc` already finds `<exe root>/lib/std` when `CAMP_HOME` is not set.
  Keep that, and make the error for a missing library name both places it
  looked.
- Make `tools/build.sh` stop leaving a stale Release binary that
  `run-cli-parity.sh` refuses, or document why it stays.
- Write a README quick start: clone, run the script, run Hello World.

Tests:

- On macOS, from a clean checkout: run the script, then build, run and test
  Hello World and a small library-using program with no environment
  variables set.
- Build with the script on Windows and WSL.

Completion criteria:

- [x] One script turns a fresh clone plus a bootstrap Release into a working
  `beta/bin/campc` and `beta/lib/std` with no environment variables, on macOS,
  Windows and WSL.
- [x] A missing or too-old bootstrap gets a message naming the three places
  searched and the minimum version.
- [x] The README quick start works as written.
- [x] A commit with trailer `Beta-Stage: B9.1` is reachable from `HEAD`.

Outcome: `tools/install.sh` and `tools/install.ps1` build the Release `campc` into
`bin/` and install the library sources into `lib/std` (both ignored), then run
Hello World with no `CAMP_HOME`. A cold install on macOS takes about four
minutes. The script ran from a clean copy on macOS, and on Windows and WSL from
the same tree, with the bootstrap `v0.14.0-preview.1+d3bbd8a2`; the README quick
start ran as written on macOS. The missing-library message names the
`CAMP_HOME` place and the place beside the compiler. `tools/build.sh` and
`build.ps1` now also build the Release profile of `camp-cli`, so that binary is
never stale. `lib/std` holds sources only until B9.4 adds the portable `.wir`;
`camp-lsp` joins the script in B9.9. The library-using check ran with no environment variable from a
copy holding only `bin/campc` and `lib/std`: a program that allocates a `List<int>` built, ran (exit 3) and
tested with the installed `campc`. It first crashed `campc run` (tix 000a: a constructor's `within`
parameter got no argument, so `sizeof(T)` took its place); `7a196c8e` fixed it.

## B9.2 — Command line

Work:

- Settle the command set (owner decision 10) and write a `campc help` that
  lists every command and option, with each option's stage when it is not
  available yet.
- Add `init`, which writes a minimal project: a `.campbuild` file, a `main`
  and a test.
- Implement owner decision 3. Remove `--target` from the build-path
  commands and restrict it on `run` and `test`.
- Give the reference options their names, file-kind checks and messages
  (owner decision 5). Implementing `-r` is B9.5. Until then its message, and
  `--use`'s, name the stage that delivers it.
- Give every configuration failure one message that names the file and the
  fix: a missing library, a bad `CAMP_HOME`, a missing or unreadable build
  file, a bad reference, the wrong file kind, an unknown option, a
  conflicting flag. This closes tickets 672e, 9d63, ad69, 7167 and c937, or
  records why one stays open.
- Update the camp-cli and camp-build READMEs, including every statement that
  ties `--reference` or `--use` to a stage, and list the documented
  differences from the bootstrap's command line.

Tests:

- On macOS: a golden or CLI test per message; `help` output; `init` then
  build, run and test; the camp-cli module tests.

Completion criteria:

- [x] `campc help` and each command's help list exactly the implemented
  commands and options; nothing advertised fails as unknown.
- [x] Every configuration failure in the list above has one message naming
  the file and the fix, with a test.
- [x] Build-path commands reject `--target`, and `run` and `test` accept only
  the host target and its variants.
- [x] The documented differences from the bootstrap include `-r` and the
  missing `check`.
- [x] A commit with trailer `Beta-Stage: B9.2` is reachable from `HEAD`.

Outcome: `campc help [COMMAND]`, `campc COMMAND --help` and `campc init NAME` exist; help lists
only what a command takes, and an accepted-but-unavailable option names its stage (`-r` B9.5, `--use`
B10P, `-l`/`-f` B10N). `--target` is rejected by `build`, `parse`, `analyze`, `metadata` and `api compare`,
and `run` and `test` accept `host` or this machine's own target name only; the message names
`waystone materialize --target`. Beta has no target variants yet, so none are accepted. Each failure has one
message: a source file where a build file is expected (with the build file to write), a missing build file,
a missing referenced build file, the wrong kind of file for `--project-reference` and `-r`, an unavailable
`-r` or `--use`, and the two-place standard-library message of B9.1. The reference checks are seven new
`BUILD_*` catalog codes reported by camp-build at the directive as `file(line,column): error: message`.
Tests: `camp_cli_command_surface_tests.camp`, `buildReferenceKindDiagnostics` and the updated option tests;
the camp-build, camp-service and camp-cli module tests pass. Tickets 672e and 9d63 are fixed. 7167 and ad69
stay open: they are semantic-analysis defects in `analyze` (a body diagnostic with no message, an `inline`
constant read reported unresolved), not configuration failures, and B9.8's editor queries own them. c937
gets a note. The output comparison against B9.1 differs in one record, `golden-02-1-29`, where `parse` of
a build file now says `build model loading failed` where it said `build-model load failed`. Dead since
the `--target` removal: the conditional-projection path in `parse` (tix filed).


## B9.3 — Module identities and loading contract

Design only. It starts from Waystone's existing loader contract
(`projects/wstn-waystone/docs/runtime/loader.md`), not a new one.

Work:

- Write the contract as a document under `journals/` and in the affected
  module READMEs:
  - **Names.** What a module `.wir` is and how it is named: one per project
    and one per `.wir` reference.
  - **Imports and exports.** How Camp declarations map to WIR module imports
    and exports, for functions and for globals. Waystone's emitter has
    function imports and exports only, so global imports and exports are
    Waystone work in B9.6.
  - **Types across modules.** Type identity across modules: a consumer
    redeclares a producer's types from the producer's interface, and their
    layouts agree because both are computed at startup from the same fields.
  - **Initialization.** Initialization order, and duplicate, missing and
    cyclic providers.
  - **Visibility.** The mapping of owner decision 7.
  - **Up-to-date checks.** The fingerprint that decides whether a referenced
    project's `.wir` is up to date. It covers its sources, build file,
    configuration formulas, references and compiler identity, and never a
    target.
  - **What a `.wir` may never contain:** a selected target, a pointer width,
    a layout, a chosen branch, a host path or a host address.
- Record which Waystone limits the contract needs raised. The loader is
  limited to 8 modules, 64 resolved edges, 64 facts and 256 startup values
  (Waystone open item row 2).

Tests:

- None beyond review; the fixtures are written in B9.5 and B9.6.

Completion criteria:

- [x] The contract covers every item above and agrees with owner decisions
  1, 5 and 7.
- [x] It names, for each item, the stage (B9.4, B9.5 or B9.6) and the module
  that implements it.
- [x] A commit with trailer `Beta-Stage: B9.3` is reachable from `HEAD`.

Outcome: `journals/MODULE_LOADING_CONTRACT.md` is the contract, with a short section in the
camp-build, camp-wir, camp-metadata, camp-cli and wstn-runtime READMEs, the loader document
and Waystone open item row 2. It covers names (one module per project and per `.wir`
reference, named in the image, never by a path), function and global imports and exports,
the link checks it adds to Waystone's name-only resolution (function shape and interface
fingerprint), types across modules (nominal identity, layouts computed at startup from the
same fields, layout-only members for hidden fields), initialization and graph errors, flags
across modules, the interface and build fingerprints, the list of what a `.wir` never
contains with the check that catches each item, and the loader limits to replace by
input-sized tables. A table gives every item its stage and module. Findings the stages
need: beta emits no module imports or exports and names every function `camp.body`; the
interpreter has no call through a recorded import edge, so B9.6 adds it; `metadata emit`
names a module by its input path and `PackageWirIdentity` still holds a
`targetFingerprint`, both for B9.4.

## B9.4 — Portable build output

The defect fix for owner decision 1. The largest and riskiest stage. Earlier
estimates assumed a per-layout-family design that is rejected; this stage is
costed from its own design note.

Work:

1. **Design note first.** Before any lowering change, commit a note that:
   - **Maps every target query to its replacement.** Every site in
     analysis, expansion, lowering, WIR emission and metadata that asks the
     target a question gets the Waystone mechanism that replaces it. At
     beta `577249e7` there were about 120 sites: `getDataLayout`,
     `getPointerByteSize`, `configurationValues`, `isFactEnabled`,
     `queryTypeSpec`, `queryCallSpec`, `queryConversion`, and the
     selected-target plumbing in `camp-service`.
   - **Uses Waystone's mechanisms:**
     - bound constants (`SIZEOF`, `ALIGNOF`, `OFFSETOF` and constant
       arithmetic);
     - real field types, so Waystone computes layouts;
     - conditions on types, fields, constants, globals, data,
       initializers, functions, blocks, edges, imports, exports and native
       symbols;
     - bound branches or conditional blocks for `configured(...)`;
     - constraints for late validation, such as a positive array length;
     - startup facts.
   - **Lists any site that seems to need a number at build time,** with the
     reason. Each one is a queue entry. The expected answer is a Waystone
     mechanism; only the owner can grant an exception.
   - **Separates diagnostics from output.** Checking an expression against
     every target in the catalog for a diagnostic is allowed, as dev
     semantics 14 requires for overflow. Choosing one target for the output
     is not.
2. **Waystone selection,** in `wstn-bind`, `wstn-materialize`, `wstn-runtime`
   and their documents:
   - select type, field, constant, global, data, initializer, block, edge,
     export and native-symbol alternatives at startup;
   - inactive fields take no space;
   - execute `BR.BOUND`, unless the design note chose conditional blocks
     and says why;
   - carry the dependency facts inside the WIR, closing Waystone open item
     row 1.
3. **Camp output:**
   - no build-path command selects or resolves a target;
   - analysis, expansion, lowering, WIR emission and metadata take no
     selected target and no target layout;
   - layouts, sizes, strides and offsets are emitted symbolically;
   - by-value struct and fixed-array fields have their real types, not byte
     arrays;
   - every `requires` and `configured(...)` alternative is kept under its
     condition;
   - project-flag formulas are recorded (owner decision 4).
4. **One run path.** `run` and `test` load portable `.wir` and materialize
   it for the host at startup, the same way whether the `.wir` came from this
   build or from disk.
5. **The standard library** builds to one portable `.wir`, and the install
   script installs it (owner decision 6).
6. **Goldens and documents:**
   - Rewrite every golden whose Purpose or Checklist line says the build
     decides a branch or a layout. They include
     `02-1-26-unselectedConfiguredBranchIsNotLowered` and
     `02-1-28-unavailableFunctionIsNotLowered`; search the Purpose lines and
     `CHECKLIST.md` for "decided by the build", "selected target", "for the
     target", "not lowered", "build target" and "host target". Expected
     output on the host normally stays the same.
   - Correct the camp-cli README and every other document that describes
     target selection at build time.
7. **Add PC-1 to PC-4.**

Tests:

- On macOS:
  - the module tests of every module touched;
  - each golden group as its change lands;
  - PC-1 to PC-4;
  - one full golden suite at the end of the stage;
  - `tools/compare-outputs.sh`, whose differences will cover nearly every
    input and are summarized by cause, not listed.
- Windows and WSL: builds.

Completion criteria:

- [x] The design note maps every target query to a Waystone mechanism, and
  every exception it lists has an owner ruling.
- [x] PC-1 passes: no analysis, expansion, lowering, WIR or metadata module
  refers to a selected target, a target layout or a fact value outside the
  reviewed allow-list.
- [x] PC-2 passes for 4-byte and 8-byte pointer targets, including a field
  under a false `requires` that takes no space.
- [x] PC-3 passes for the standard library's `.wir`.
- [x] PC-4 passes for the canonical Hello World and the library suite.
- [x] The WIR specification's producer checklist (section 52.1) holds:
  - no producer-host layout assumption;
  - fields, pointer facets, calls and target constants are preserved
    symbolically;
  - late constraints are emitted with source locations.
- [x] Waystone selects every condition kind Camp emits, inactive fields take
  no space, and Waystone open item row 1 is closed.
- [x] The library suite passes on macOS through the portable library `.wir`
  with the totals it had before this stage.
- [x] The full macOS golden suite passes, and every rewritten golden's
  Purpose line states the startup rule.
- [x] A commit with trailer `Beta-Stage: B9.4` is reachable from `HEAD`.

## B9.5 — Referencing compiled `.wir`

Work:

- **`-r x.wir` at build time.** Implement it as owner decision 5 defines it:
  the consumer binds against the file's declarations, read from its
  metadata and filtered by visibility (owner decision 7).
- **Project references become separate modules.** A `--project-reference`
  builds its own portable `.wir`, reused when its fingerprint (B9.3) is
  unchanged; the consumer binds against it the same way. Before B9,
  everything was one compilation.
- **The implicit `std` reference** (owner decision 6).
- **Diagnostics** that point into a referenced `.wir` name the declaration
  and its module, and its source location when the file records one.
- **Visibility goldens** for every row of owner decision 7, through both
  `--project-reference` and `-r`. The source path had no such golden before
  B9.
- Keep PC-1 to PC-4 passing.

Tests:

- On macOS:
  - consumers built against a source project and against its `.wir`, with
    their interfaces compared;
  - the visibility goldens;
  - stale, corrupt, missing and wrong-kind references;
  - a no-change rebuild that reuses every `.wir`, and a one-file edit that
    rebuilds only its project and its consumers;
  - PC-1 to PC-4.

Completion criteria:

- [x] A consumer built against a project's source and against its `.wir` sees
  the same declarations, documentation and conditions.
- [x] `internal` and file-local declarations of a referenced project or
  `.wir` cannot be named. An `internal` type in a `public` signature is
  opaque. Each case has a golden through both reference kinds.
- [x] A no-change rebuild reuses every referenced `.wir` with a visible
  reason, and one edit rebuilds only its project and its consumers.
- [x] A stale, corrupt, missing or wrong-kind reference fails with a message
  naming the file and the fix, and leaves no partial output.
- [x] PC-1 to PC-4 pass.
- [x] A commit with trailer `Beta-Stage: B9.5` is reachable from `HEAD`.

## B9.6 — Loading several `.wir` files

Work:

- **Load through Waystone's loader.** `run` and `test` load the program, each
  referenced project's `.wir`, each `-r` file and the standard library through
  `linkWirRuntimeModules`. Each module is materialized for the host and
  initialized once, in dependency order.
- **Imports and exports.** Camp emits WIR module imports and exports
  (B9.3). Waystone gains global imports and exports, and imports resolve only
  to `public` and `export` declarations.
- **Raise the loader's limits** to what the standard library and the B9.7
  programs need, measured, and record the numbers in Waystone's documents.
- **Mixed graphs.** Build, run and test work over any mix of source projects
  and `.wir` references, with the same results either way.
- **Errors leave nothing half-loaded.** A failure to load reports the
  provider and the consumer, and runs no initializer.
- Keep PC-1 to PC-4 passing.

Tests:

- On macOS:
  - chains and diamonds of modules;
  - duplicate, missing and cyclic providers;
  - an import of an `internal` declaration in a hand-made `.wir`, which is
    rejected;
  - initialization order;
  - the eight goldens with project references, run as separate modules;
  - 01-1-40's top-level variable row, which a `campc build` of the project reported as "A static variable of a referenced project cannot be used yet" until global imports existed (B9.5 S6, steering 28); done in slice D (`campc run` prints the golden's lines as separate modules; `cliRunsProjectReferencesAsSeparateModules`);
  - the library suite;
  - PC-1 to PC-4.

Completion criteria:

- [x] A committed diamond initializes every module once in the documented
  order, and each import resolves to the intended provider.
- [x] A program gives the same output and exit status whether its
  dependencies are source projects or `.wir` references.
- [x] An import of an `internal` declaration is rejected at load time.
- [x] Failed loading runs no initializer and names provider and consumer.
- [x] The loader's limits are measured and documented, and the library suite
  and the B9.7 programs fit them.
- [x] PC-1 to PC-4 pass.
- [x] A commit with trailer `Beta-Stage: B9.6` is reachable from `HEAD`.

Outcome: `run` and `test` load the root, each project reference, each `-r` file and the standard library as separate
modules through `linkWirRuntimeModules`; the standard library is built as its own referenced `.wir` and is one copy per
program (a static of it has one address from every module: `cliOneCopyOfTheStandardLibraryServesEveryModule`). Waystone
has global imports and exports, a call through a recorded import edge, module names and interface fingerprints given by
the embedder, and one meaning of a function value across modules. A consumer creates and deletes a class of another module
through the provider's generated `create` and `destroy`, with the caller's allocator when the class retains one
(`cliStandardLibraryClassIsConstructedThroughTheCallersAllocator`); a library roots the generated `create` and `destroy` of
each class and forwards its exported namespace functions; the projection writes `const this` for the receiver of a method of a
generic type. `test` runs tests that use the library under the test allocator
(`cliTestCommandRunsStandardLibraryClassesUnderTheTestAllocator`). Limits are measured against the library as a module
(497 exported link names, the longest 108 bytes, 64 modules, 1,048,576 edges) and none was raised.

## B9.7 — Shakedown

Work:

- **Realistic programs.** Write a small set under `tests/` or a new
  `projects/` sample folder, each built both from source projects and
  through `.wir` references:
  - a command-line tool that uses the standard library's I/O, collections
    and strings;
  - an application, a library and a test project used together.
- **The Ext libraries build and test with beta.** At beta `577249e7` each
  failed for its own reason (output record
  `tmp/BETA-023/outputs/r2-newboot-compare`):
  - `ext-ansiterm`: duplicate-declaration and native-symbol errors inside
    the standard library, next to ext's own externs; probably a beta bug
    across modules;
  - `ext-argparser`: a lifetime rejection at `src/ext_parse.camp` 877
    and 893;
  - `ext-json`: "Unsupported method body syntax" from a `struct iter`
    extension method.
- **Open run-time bugs.** Triage those a daily user would hit, and fix the
  ones in scope: 8b0e, e6bf, 8a31, 65f0, 9a4c, 0543, 9222.
- **Timing.** Time Hello World and a medium program, for build, run and
  test, against the bootstrap.
- **Cap.** The handoff caps the fixing. What is left goes to tickets.

Tests:

- On macOS:
  - each program, both ways, with results compared;
  - each Ext library's own tests;
  - a golden or test for each fix;
  - PC-1 to PC-4.

Completion criteria:

- [x] Every program builds, runs and tests with identical results from
  source and through `.wir` references.
- [x] `ext-ansiterm`, `ext-argparser` and `ext-json` build with beta and pass
  their own tests, or each remaining failure has a ticket the owner accepted
  as outside B9.
- [x] Each listed bug is fixed with a test, or has a recorded reason to wait.
- [x] Timings are recorded beside the bootstrap's.
- [x] PC-1 to PC-4 pass.
- [x] A commit with trailer `Beta-Stage: B9.7` is reachable from `HEAD`.

Outcome: a word-count command-line tool (standard-library I/O, collections and strings) and an application, a library and a
test project used together build, run and test with the same results from source projects, project references and `-r`
files. `ext-json` (7 of 7), `ext-argparser` (8 of 8) and `ext-ansiterm` (5 of 5) build with `campc build` and pass their own
tests with beta, with the Q-43 scoped-result checks reporting nothing in any of the three. Fixes found on the way, each a
tix ticket: the Ext failures of the plan (7472, eb22 and the `struct iter` extension methods), a constructor call that binds
a literal to a wider parameter (93ee), `Name()` of a class with no constructor (fb67), a delegate parameter of `out` or
`in` (6e77), constructor-call arguments (6b0f, ea36, 000a), a setter-only property (5e9e, 8fd1, 451b), a receiver function of the root `Std` namespace
without `using Std;` and the receiver of a newtype, enum or primitive member of another module (2958), a library of an
abstract class (9ca6) and a conditional of void calls (6e07). The open run-time bugs 8b0e, e6bf, 8a31, 65f0, 9a4c, 0543 and
9222 are triaged on their tickets. Timings (macOS, warm, Release beta against the bootstrap): Hello World `run` 0.7 s
against 6.7 s, `test` 1.0 s against 7.0 s, `build` 0.7 s against 2.8 s; ext-json `test` 5.6 to 6.1 s against 3.3 s and
`build` 1.5 s against 0.3 s (beta has no build cache yet). PC-1 to PC-4 pass. Not done: goldens or tests for the last three
fixes (the owner holds new golden IDs, Q-30; the question is Q-51), and a stale `camp-semantics` unit test
(`semanticsArrayMemberTypeModel`, ticket 9f34) fails.

## B9.T — Tests

Added by the owner through steering 40. The policy is `TESTING.md` at the
beta root; this entry points to it and does not restate it. Parts marked
*(B9.T)* there are this stage's work, and each mark is removed in the commit
that builds its part.

Work, one commit per part:

1. **Policy follow-through.**
   - Point the camp-testsuite README and
     `journals/standards/factorytest-golden-testing.md` to `TESTING.md` and
     remove what they restate.
   - Reduce any testing text in `AGENTS.md` that `TESTING.md` covers to the
     pointer.
   - Move the stale `tools/test.sh` under `tmp/BETA-024/aside/`.
2. **Cross-module goldens** (`TESTING.md` section 4).
   - The harness builds a helper project to its own `.wir` in memory and
     links the modules as `run` and `test` do. The WIR and metadata formats
     do not change.
   - Convert the existing project goldens whose purpose is crossing a
     module (01-1-39, 01-1-40 and the other project-reference goldens of B9.5
     and B9.6) before adding any; the 7472 collision cases and Q-51 (b) go
     into them where their purposes fit.
3. **`camp-scenarios` and `tools/run-tests.sh`** (`TESTING.md` sections 5
   and 7).
   - The test-only module, its runner and the scenario format; `run-tests.sh`
     with its `.ps1` twin; `tools/accept.sh`.
   - The inventory `journals/test-migration.md` (section 9).
   - camp-cli's references and standard-library tests move into `cli/`
     scenarios, consolidated as they move; `targets/` starts with the `nint`
     width rows and PC-2.
   - `camp-testsuite`'s `CHECKLIST.md` is split into one file per group plus
     a one-line-per-group summary; `camp-scenarios` has the same shape.
4. **The command library** (`TESTING.md` section 7, "Keeping rebuilds
   down"). The command-line logic moves out of the `campc` executable project
   into a library that `camp-scenarios` links. Both loop times are recorded.
5. **Query goldens** (`TESTING.md` section 6) in `camp-scenarios/editor/`,
   for what B9.8 slices 1 to 4 already answer.

Tests:

- Each part runs the harness unit tests it touches, the golden groups it
  converts and the scenarios it adds.
- At the stage commit, on macOS only: all of `camp-testsuite` once, and all
  of `camp-scenarios`.

Completion criteria:

- [x] `TESTING.md` has no *(B9.T)* mark left, and the camp-testsuite README,
  the factorytest standard and `AGENTS.md` point to it without restating it.
- [x] The existing project-reference goldens run through both reference
  kinds with one expected file each, and Q-30's `-r` cases pass; B9.5's
  criterion 2 is met.
- [x] `camp-scenarios`, `tools/run-tests.sh` (and its `.ps1` twin),
  `tools/accept.sh` and `journals/test-migration.md` exist; camp-cli's
  references and standard-library tests are scenarios.
- [x] The command-line logic is in a library that `camp-scenarios` links;
  the two loop times are recorded in the outcome, before and after.
- [x] Query goldens cover B9.8 slices 1 to 4.
- [x] All of `camp-testsuite` and `camp-scenarios` pass on macOS.
- [x] A commit with trailer `Beta-Stage: B9.T` is reachable from `HEAD`.

Outcome (2026-11-23):

- Parts 1 to 5 are done, one commit each. `TESTING.md` marks the host and
  language-server transcript kinds *(later)*; every other kind exists.
- Loop times, macOS, before and after the command library:
  - edit one camp-semantics file, then run one golden: 46.6 s before,
    about 44.2 s after;
  - edit one camp-semantics file, then run one command-line test: 52.7 s
    before (a camp-cli unit test), about 56.4 s after (a scenario, of which
    about 26 s was counted as the scenario run, but ticket c7d7 measured it: the scenario itself is
    0.3 s and the 26 s is the bootstrap rebuilding the camp-cli reference for the test binary on every
    invocation; the std scenarios `cli-04-02` and `cli-04-03` take 34 s and 22 s, from the Debug
    compiler's speed per step, not from repeated library builds (a shared `std.wir` saved nothing). The scenario loop is slower
    because a scenario builds and runs real projects where the unit test
    called the library in process; the stated reason is that a scenario
    observes what a user sees.
- Stage gate on macOS at the stage commit: all of `camp-testsuite`, 1028
  passed, 42 skipped, 0 failed (36 s); all of `camp-scenarios`, 20 passed,
  0 failed (about 100 s with its build). Verbose output is in
  `tmp/B9T-gate/`.
- Found on the way: a clean analysis kept no document paths, so editor
  queries by path failed on source without diagnostics (fixed in
  `compileBuildRequest`, golden editor-01-03); `campc test` with
  `--test-result-format text,json --test-output-dir` fails to build the
  testsuite's generated C (`unknown type name CampSemanticSignatureId`)
  where the plain command passes (queue Q-58).

## B9.8 — Editor queries

Work:

- **Queries.** Add the compiler-service queries the language server needs,
  each versioned, bounded and cancellable:
  - what is at a source position;
  - symbol information with documentation;
  - definition;
  - references;
  - document and workspace symbols;
  - signature help;
  - completion candidates;
  - test discovery.
- **Into referenced `.wir` files.** Documentation comes from the file's
  metadata. Definition goes to the recorded source when there is one,
  otherwise to camp-metadata's `extern` source projection.
- **Cheap re-analysis.** Re-analyzing a changed file must not re-analyze
  referenced `.wir` files or unchanged projects. `camp-workspace` has
  incremental-analysis code to build on.

Tests:

- On macOS: each query against clean and edited snapshots, incomplete
  source, configurations, `.wir` references and cancellation.

Completion criteria:

- [x] Every parity feature of owner decision 8 maps to a tested query (`journals/EDITOR_QUERIES_DESIGN.md`, section 9; the
  imported test results and trace logs are B9.9's).
- [x] Queries into a referenced `.wir` return its documentation and a
  definition location (editor-01-04).
- [x] A one-file edit re-analyzes only that file's dependents, measured. *(Per file, per project and per referenced module, measured by `serviceAnalyzeProjectReusesUnchangedTrees`; reuse per body is ticket 01de, after B9: steering 44, Q-60.)*
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B9.8` is reachable from `HEAD`.

## B9.R — Builds and install layout

Added by steering 43 (owner-approved, 2026-11-23). It comes before B9.9.

Work: the four parts of steering 43, section 2, in order and one commit each:

1. the implicit `std` is a compiled reference: `campc` loads the library
   **image** (`CAMP_HOME`, then `campc.ini`, then `<exe dir>/../lib/std/std.wir`),
   never builds the library for a `run`, `test` or `build`, and never writes
   `bin/references/std.wir`;
2. the Debug compiler finds its library with no `CAMP_HOME`, through a
   `campc.ini` that `build-debug.sh` writes beside it;
3. `build-debug`, `build-release` and `install` scripts (with `.ps1` twins)
   replace `build.sh` and `build.ps1`;
4. the policy ("`build-debug` is for everyday loops; `build-release` is a
   promotion") in the tools README and one bullet of `AGENTS.md`.

The layout is the one in steering 43, section 1: `beta/bin` and `beta/lib/std`
hold release artifacts only (`campc`, `campc.stamp`, `std.wir`); Debug output
stays under `projects/*/bin`; `tests/style-fixtures` moves to
`tools/style-fixtures`.

Later work, not a ticket: source locations for the standard library (stepping
into it while debugging) need its sources beside the image.

Tests: the focused ones each part names (`cli/04-standard-library`,
`cli/03-references`, `targets/01-natural-width`, the camp-cli unit tests that
touch the library, the `run-cli-parity.sh` smokes, the library suite), all of
`camp-scenarios` once at the stage commit, and a measurement of the scenario
loop and a warm `run` of Hello World before and after (ticket c7d7). Nothing
runs on Windows or WSL; the `.ps1` twins are checked at the B9.10 gate.

Completion criteria:

- [x] The four parts are done.
- [x] A fresh clone plus the bootstrap Release gives, through `install.sh`, a
  `bin/campc` and a `lib/std` holding only `std.wir`; Hello World and a
  `List<int>` program build, run and test with no environment variable.
- [x] The Debug `campc` does the same with no `CAMP_HOME`.
- [x] No `run`, `test` or `build` writes `bin/references/std.wir`.
- [x] Both loop measurements are recorded.
- [x] A commit with trailer `Beta-Stage: B9.R` is reachable from `HEAD`.

## B9.9 — Language server

Work:

- **Project.** Add the `camp-lsp` executable project, built by the install
  script.
- **Protocol.** JSON-RPC over stdio using `ext-json`, which the compiler
  already uses:
  - startup, capability negotiation and shutdown;
  - open, change and close of documents;
  - UTF-16 position conversion;
  - live diagnostics with debouncing;
  - cancellation of superseded requests.
- **Features.** Every parity feature of owner decision 8, including the run
  CodeLens and trace logs.
- **Editor setup.** Notes for VS Code and Sublime pointing at
  `beta/bin/camp-lsp`, modeled on the bootstrap's.

Tests:

- On macOS: recorded protocol transcripts for every feature, malformed
  messages, Unicode positions, stale versions, cancellation and shutdown.

Completion criteria:

- [x] Capabilities advertise only implemented features.
- [x] Every parity feature has positive, negative and stale-document
  transcripts.
- [x] CLI and language-server diagnostics agree for the same files.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B9.9` is reachable from `HEAD`.

Outcome (2026-11-23):

- The server is `camp-lsp` (library) and `camp-lsp-main` (the executable). Six slices, one commit each (`8edeb4cb`,
  `e359ed4d`, `3452294d`, `17d788d3`, `49b27a04`, `1b50f915`); the design is `journals/LSP_DESIGN.md`. `tools/build-release.sh`
  builds and smoke-tests it and installs `bin/camp-lsp`; `tools/install.sh` runs that script.
- The slice-6 commit `1b50f915` carries the `Beta-Stage: B9.9` trailer, but it was made before the criteria above were
  verified (PC-1 failed after `3264b987`). The close-out commit is the stage's record. It adds what the verification found
  missing: the stale and not-open transcripts of definition, references, document and workspace symbols, signature help,
  completion and the lens (editor-03-01, -03, -04), and the PC-1 fix (`3cb7edcb`, ticket 5189: `run FILE.wir` selects its
  native providers in camp-service).
- Criteria, as verified: the capabilities of `initialize` are exactly the ones `editor-03` exercises (sync, hover, definition,
  references, document and workspace symbols, signature help, completion, code lens, `camp.test.importResults`);
  diagnostics agreement is `lspDiagnosticsAgreeWithCampcBuild` and a three-state comparison of `campc build` with the server
  (clean parse: same messages and positions; one difference below); PC-2 is `wirPortableImageLaysOutPerTarget`, PC-3 and PC-4
  are in the camp-cli suite (72 passed).
- Not transcripts: the trace log is covered by `lspServerTracesWhenAsked` and `tools/smoke-lsp.sh`, which checks the file.
- One difference is recorded for the advisor (Q-68): when a file has a syntax error, `campc build` stops after the syntax
  errors and the server also publishes the declaration errors of the project.
- Known gaps, listed against the parity map in the B9.10 entry: coarse symbol kinds, no ad-hoc one-file project, references
  refreshed on every analysis, consumer projects not rescheduled after a library edit, no build-file diagnostics, trace logs
  without durations or debounce events.

## B9.10 — Gate

Work:

- **Parity.** Check the language server feature by feature against the
  bootstrap's, in a real editor on macOS. The owner does a hands-on pass.
  The pass also decides whether ticket 01de (re-analysis reuse per body:
  every body of the edited project is bound again on each edit) is needed
  sooner than after B9. It does the same for ticket 9bd3 (a generator of a
  referenced module cannot be used by its consumer).
- **Memory.** Measure a long editing session and show that memory stays
  bounded.
- **Waystone's medium-project measurement** (open item row 2), and record
  the capacities.
- **PC-5 and PC-6.** Build the standard library and the golden output set
  on Windows, WSL and macOS and compare the bytes. Run macOS-built `.wir`
  files once on Windows and once on WSL.
- **Close-out.** The full macOS golden suite, Windows and WSL builds, a
  README and debt review, and the B0 rows.

Tests:

- As above. No full suites on Windows or WSL.

Completion criteria:

- [x] Every parity feature of owner decision 8 works in a real editor
  against beta, and the owner's hands-on pass is recorded. *(The owner's hands-on pass in VS Code, 2026-11-24; see "Segment gate and hands-on result".)*
- [x] PC-1 to PC-6 pass. *(PC-1 to PC-5 pass. PC-6: three `--nostdlib` programs and, after ticket 1ffb (`349b3ab1`), Hello World linked with the standard library, built to a `.wir` and run from that file on macOS, Windows and WSL (output `hello`, exit 7 on all three).)*
- [x] The full macOS golden suite and the library suite pass. Windows and WSL
  build. *(Golden suite 1,029 passed, 0 failed, 42 skipped; scenarios 33 of 33; library suite 30 of 30; Windows and WSL
  build and pass `build-release` and the server smoke. The one-time gate also ran every module's tests: 3 groups failed, all
  known and not from B9: `camp-packages` 6 of 6 (steering 09), `camp-semantics` `semanticsArrayMemberTypeModel` (Q-39, ticket 9f34),
  both failing the same at `87204855`; and the gate's std-lib group, whose script ran the library with the bootstrap, fixed
  in `tools/run-tests.sh`.)*
- [x] Waystone open item row 2 has measured capacities and is closed or
  re-scoped. *(Re-scoped; the capacities are in the preparation notes.)*
- [x] A commit with trailer `Beta-Stage: B9.10` is reachable from `HEAD`.

### B9.10 README and debt review (segment gate)

READMEs read against the code: `camp-lsp`, `camp-lsp-main`, `camp-service`, `camp-cli`, `tools/README.md`. Changed: the
camp-lsp-main README (each platform call has its own guard), `tools/README.md` (the Windows `PATH` note for
`compare-outputs.sh`). Debt, none of it a gate blocker, recorded where each belongs:

- The known gaps of the language server (the table in the preparation notes). The memory growth is fixed and measured (section above).
- `lspWaitForInput` and its four siblings return a failure value on a platform with neither Windows nor `SYSABI_DARWIN ||
  SYSABI_GLIBC`; nothing builds for one today, and a musl or BSD port adds its own file.
- `compare-outputs.sh` does not normalize the platform's compiler folder name or a Windows drive root in the note about
  where `campc.ini` and `std.wir` are searched (three inputs differ in that line only).
- `camp-packages` (6 tests) and `semanticsArrayMemberTypeModel` fail under the bootstrap's unit-test run and have since before
  B9.7 (steering 09, Q-39 ticket 9f34); they are not a regression of B9.
- No refactoring accepted at this gate: no module grew a second responsibility in B9.9 or B9.10.

### B9.10 preparation (steering 47, 2026-11-23)

**Owner checklist for the hands-on pass.** Install with `tools/build-release.sh`; the server is `bin/camp-lsp`. Editor setup is
in `projects/camp-compiler/modules/camp-lsp/README.md`. **VS Code:** the owner's Camp extension (`dev/extras/vscode-camp`,
rebuilt with `npm run package` and installed with `code --install-extension vscode-camp-0.0.1.vsix --force`), with
`camp.server.path` set to `beta/bin/camp-lsp`; the extension then runs `bin/campc` from beside the server, and its Debug and Cover
commands do nothing for beta until B10D. **Sublime:** the `LSP` package with the `camp-lsp` client. **The project:** run
`tools/lsp-pass-project.sh DIR` (`.ps1` on Windows) with a folder outside the checkout that does not exist; it writes an app, a
library it references, a `TEST_MODULE` source with two runnable tests (one fails) and one the runner cannot call, a documented
function, a generator and a source no build file lists, builds it once with the installed `campc` and `std.wir`, and prints the
commands to open it and to run its tests. Do each step in VS Code first, then Sublime. Trace files are in the application data
folder under `Camp/lsp-traces/`.

| # | Step | It should show |
|---|---|---|
| 1 | Open a file; type an unknown name, then a missing `;` | a diagnostic within about half a second of the last keystroke; it clears when fixed; the messages equal `campc build`'s |
| 2 | Hover a function, a local, a std call, a documented function | declaration text; the doc summary when there is one |
| 3 | Go to definition on a local, a same-project function, a std function, a referenced module's function | the declaration; for a `.wir` reference or std a read-only `camp-metadata:` document with declarations only (needs the rebuilt VS Code extension; Sublime shows nothing for std and `.wir` targets) |
| 4 | Find references on a function, then on a local | all uses in the project (and none from other symbols of that name); the local only in its body |
| 5 | Document symbols (outline) and workspace symbol search | a tree of namespace, types and members; search finds a name from another file |
| 6 | Type `f(` in a call, then `,` | signature help with the active parameter moving |
| 7 | Type `.` after a value and `:` after a namespace | member and namespace completions; the list ends at 500 with `isIncomplete` |
| 8 | Open `app/tests.camp` of the pass project (`tools/lsp-pass-project.sh`) | a `Run Current Test` lens on each of the two runnable `@test`s; a warning on `wrongSignature`, which the runner cannot call |
| 9 | Run `campc test DIR/app/app.campbuild --test-result-format json`, then run `camp.test.importResults` with no argument (VS Code: palette `Camp: Import Test Results`; Sublime: a key bound to `lsp_execute`) | one error at the failed test's source line (`camp-test`); the errors are dropped when that file changes, or when the command is run with `null` as its argument |
| 10 | Edit fast in a large file (hold a key), and edit a referenced library file | no stale answers (a request after an edit waits for the new analysis or is answered -32801); **ticket 01de:** note whether an edit feels slow in the biggest project you use; **ticket 9bd3:** note whether a referenced module's generator is needed in a consumer in daily use |
| 11 | Quit the editor, restart the server, open a document no build file lists | the server restarts cleanly; an unlisted document has no diagnostics |

The pass decides tickets 01de and 9bd3 (see Work above). Step 3 for std shows the metadata projection, not source.

**Parity checks done without an editor.** `tmp/parity/` drives the same transcript through the bootstrap's server and beta's
(`drive.py`, `parity.py`), for navigation, a referenced module, signature help and completion, tests and results. Positions and
names agree; the differences are in the gap list below. `tools/smoke-lsp.sh` passes against the Debug and the Release server.
While doing this, run lenses and runner diagnostics were found missing for projects outside the checkout (the logical path was
compared with the physical one); fixed in `d44c7227`, and the analysis log is now a `log` trace event.

**Known gaps against the parity map (Q-67 item 5).** `EDITOR_QUERIES_DESIGN.md` section 9 row, the gap, and whether the
bootstrap's server has it:

| Row of section 9 | Gap in beta | Bootstrap's server |
|---|---|---|
| Hover text | Hover text for a local has a different layout (kind, type, name) | its own layout; both give the type |
| Document and workspace symbols | Coarse kinds (every function is Function 12, not Method 6) and no `detail`; no namespace parent in the tree | Method kind with `detail`, namespace parent |
| All query rows | An empty result is `null`, not `[]` | `[]` |
| Run CodeLens | No Debug and no Cover lenses (B10D) | has them |
| Run CodeLens | No `camp/tests` test explorer | has it |
| Imported test results | `workspace/executeCommand camp.test.importResults` takes the result file, or with no argument reads the project's default one | no equivalent command; its own result path |
| Completion | Triggers are `.` and `:` | `.` and a space |
| Diagnostics | No ad-hoc one-file project (a document no build file lists gets none); no build-file (`.campbuild`) diagnostics | ad-hoc project |
| References | Refreshed on every analysis, not cached | cached |
| Cheap re-analysis | A consumer project is not re-analyzed when a referenced library is edited (ticket 01de, 9bd3) | n/a (different model) |
| Trace logs | No durations or debounce events | has some |
| Run CodeLens, runner diagnostics | Test mode is chosen by `TEST_MODULE` text in a source, not by test discovery | richer discovery |
| Diagnostics | A syntax error in one file: `campc build` stops after the syntax errors, the server also publishes the semantic errors of the other files (ruled to stay, steering 48; the README states the rule). The bootstrap's server published nothing for the same two-file project (`beta/tmp/syn`), so no comparison is possible | n/a |

**Memory (steering 49 section 3).** `tmp/memory/memory5.py` opens a copy of the `ext-json` project (trace off) and repeats a round of
10 edits (insert and delete one character, so the text stays the same size) followed by a hover, a document-symbol and a
references request, 800 rounds (8,000 edits). The server runs under `tmp/memory/libmallocount.dylib` (an interposer that counts the live blocks and bytes of `malloc`, which is the library's default allocator
through `std_alloc.camp`; source `tmp/memory/mallocount.c`), and `vmmap -summary` gives the physical footprint. Both are read at
start, after the first analysis, every 1,000 edits and after `didClose`.

- **Before the fix (installed `d44c7227`)**: RSS 33 MB at round 0, 114 MB at 8,000 edits, not returned at close, as first
  measured. The live heap rose too: 2,364 blocks and 10,342,368 bytes after the first analysis, +400 blocks and +28,800 bytes
  per 1,000 edits (5,565 blocks at 8,000 edits, 3,442 blocks after close against 205 at start). So **retained data was
  growing**, slowly: 72 bytes per block, 29 bytes per edit.
- **Cause and fix (ticket a1c9, `84df83c1`)**: an interposer that records the allocation site of the blocks that survive 20
  rounds named two sites that survive one per analysis: `campCliBuildReferences` made two folder strings (72 and 57 bytes) with
  `string x = default finally delete;` and a later assignment. A `finally delete` deletes the value the declaration gave
  (golden 20-1-14), so the strings were never freed. A hover that re-analyzes leaked them too. `campCliReferenceDirectory` now
  returns the folder to a declaration that owns it. No other site grows with the edits.
- **After the fix (installed `84df83c1`)**: live heap **flat**: 2,363 blocks and 10,420,096 bytes at every sample from 1,000 to
  8,000 edits (the 10.4 MB is the analysis of one project, the standard library included); after close 240 blocks and 507,584
  bytes (205 and 374,960 at start). Physical footprint (`vmmap`): 18.1 MB at the first analysis, 9.8 MB at 1,000 edits,
  10.4 MB at 8,000 edits, 8.4 MB after close; peak 27.6 MB (the old and the new analysis live together). The footprint grows
  about 0.6 MB over 7,000 edits (fragmentation, under 100 bytes per edit). `ps` RSS still climbs (78.7 MB at 1,000 edits, 99.0 MB at
  8,000, unchanged at close, 2.6 MB per 1,000 edits): the pages `malloc` frees stay resident until the system needs them
  (`MALLOC_MEDIUM (empty)` regions that `vmmap` counts as reusable), so RSS is the allocator's high-water mark and not a measure of
  what the server holds; Activity Monitor and `top` show the larger figure. The allocator does return memory (the footprint falls to
  8.4 MB at close); the system takes the pages back under pressure. **Windows and WSL were not measured** (their allocators differ).
- **Per-edit growth and session length**: retained data 0 bytes per edit after the fix (29 before), footprint under 100 bytes per
  edit; one analysis (10 edits) takes 0.7 to 1.0 s at this project size and did not slow down over 8,000 edits. The leak before
  the fix was 144 bytes per analysis (two analyses per round with a hover), which a day of editing would not have noticed
  (about 0.5 MB per hour at one analysis a second): the large RSS was the allocator, not the leak.
- **Ticket 01de** (re-analysis reuse per body) would not change this: it lowers the work and the allocation churn of an edit
  (2.3 million allocations per 1,000 edits here) and probably the 27.6 MB peak, but the retained data is flat without it and the
  RSS that remains is the allocator's. Nothing is open for memory.

**Waystone medium-project capacities (open item row 2).** The largest images beta builds today are the standard library
(1,007 functions, 11,035 code words, 1.04 MB) and `ext_json` (135 KB). Beta cannot build its own compiler modules yet
(`camp-syntax` and the others stop on "These operands have no common type" for `=> { ... }` aggregates, a rule the beta compiler enforces and
the bootstrap does not; the build logs are the evidence, and the compiler modules are not a Waystone image yet). As the medium project, the compiler counts: 165,000 lines of Camp in the compiler modules,
6,075 native functions in `bin/campc` (the standard library, the runtime and the compiler together). Against the materializer's
capacity of 16,384 functions and 16,384 call edges, and the record cache of 8: the compiler is about 6x the standard library in
functions and 2.7x under the ceiling, so a medium project fits; a project with more than 16,384 functions or call edges reports
`CAPACITY_EXCEEDED` rather than failing silently. Row 2 is re-scoped to "a measured image over 16,384 functions".

**Cross-host checks (PC-5, PC-6, the `.ps1` twins), 2026-11-23.** Both hosts keep their bootstrap `d3bbd8a2`; the source was
`git archive` of beta at `d3f79af9` plus the fixes below, built from a clean extract (no `.git`).

- **Windows** (`X:` subst root, Visual Studio 2022): `tools\build-release.ps1` passes, with the Hello World, `List<int>`, ext
  and `tools\smoke-lsp.ps1` checks, so `camp_lsp_main_windows.camp` ran over real pipes and exited 0. `bin\campc.exe` and
  `bin\camp-lsp.exe` are installed.
- **WSL** (Ubuntu 24.04): `tools/build-release.sh` passes with the same checks (stamp `unknown`, no commit in an extract).
- **PC-5**: `tools/compare-outputs.sh record` on macOS, WSL and Windows (Git bash, Python 3.9): 1,042 inputs each (every active
  golden, the standard library with its tests, the three Ext packages, the probes), and every written file hashes the same on
  all three hosts. The only differences are three inputs (`ext-json`, `ext-argparser`, `ext-ansiterm`), and only in a diagnostic
  line that names where the compiler looks for `campc.ini` and `std.wir` (the platform's `bin` folder name and drive
  root). That line is in the diagnostic text a run prints (the `build` and `test --list` diagnostics of the record); no `.wir` and
  no generated file differs by a byte, so PC-5 holds. `compare-outputs.sh` normalizes the repository path, not that folder name.
- **PC-6**: three `--nostdlib` programs built on macOS (`tmp/b910/pc6`: a log and an exit code, a recursive call, a struct
  with `sizeof`) run with `campc run X.wir` on Windows and WSL with the macOS output and exit codes (11, 165, 245).
- **Defects the checks found and fixed**: `build-release.ps1` failed on a tree that is not a git checkout (stderr text raised
  under `Stop`); `camp-lsp-main` called its POSIX functions after an early return, and the Windows bootstrap does not prove the
  requirement there (`camp_lsp_main.camp` now guards each call); `compare-outputs.sh` started the probe generator with the
  System32 `bash` (WSL) on Windows. Commits are named in Q-69.
- **PC-6, standard library linked**: `campc run hi.wir` of Hello World (`campc build -o hi.wir h.campbuild` first) ended with
  "execution trapped with diagnostic 23". Cause: `run FILE.wir` ran the root image alone, and an image that links the library
  records a `WIR_MODULE` import of `std` that nothing linked; programs that use the library have imported it this way since the
  module linking of B9.5, and `run` of a project never met it because it compiles the library's image into the run. The bare
  number came from `fd65d4e1` (the CLI's log capture). Fixed in ticket 1ffb (`349b3ab1`): the command loads the references the
  image records (`-r` files; `std.wir` by the lookup a build uses), selects the native providers of every image it loads, and
  every trap prints its sentence (`run FILE.wir`, `run PROJECT`, the Waystone tool). `cli-04-02` builds Hello World to a `.wir`
  and runs it. Installed `bin/campc` stamp `349b3ab1d79d0060b9320b9f9de414fcf17b308c 3430816`; Windows (`unknown 3404800`) and
  WSL (`unknown 3652928`) build from an archive of that commit and print `hello`, exit 7.

## Segment gate and hands-on result

B10D may start only after every B9 criterion and its B0 box are checked. From
a fresh clone:

```sh
tools/install.sh /path/to/bootstrap/campc
cd tmp && ../bin/campc init app
../bin/campc build app/app.campbuild -o app/app.wir
../bin/campc run app/app.campbuild
../bin/campc test app/app.campbuild
```

- `app.campbuild` may name a library project with `--project-reference` and
  a compiled `.wir` with `-r`.
- The `.wir` files it produces run unchanged on Windows, macOS and Linux.
- The editor uses `bin/camp-lsp` with the same features as the bootstrap's
  server.

**Result.**

- The owner's hands-on pass in VS Code, 2026-11-24. Its findings were fixed
  during the pass under tickets 3108, b889, 3524, c5cd, d9ed, 1fb3, 7cce,
  d12e, 5937 and 8d95, and the LSP batch of 11-23.
- Tickets 01de and 9bd3 were not pulled forward by the pass. Both stay after
  B9.
- Close-out runs on macOS at `8d326e89` (steering 52): `tools/validate.sh`
  passed; module suites of camp-cli 72, camp-lsp 10, camp-metadata 44,
  camp-service 128, camp-symbols 8, camp-syntax 23, camp-wir 34, wstn-core 23
  and wstn-runtime 140 passed, and camp-semantics 62 of 63 (the known stale
  `semanticsArrayMemberTypeModel`, ticket 9f34); golden groups 02, 04, 14, 17
  and 24 passed; all 33 scenarios passed; the library suite passed 30 of 30
  through the installed `bin/campc`.
- The fresh-clone sequence ran once from a clone of `8d326e89`:
  `tools/install.sh` with the bootstrap `053d2edb` installed `bin/campc`
  (stamp `8d326e89319ae32d46fc5b6a5619d1721bd574b7 3473720`), `bin/camp-lsp`
  and `lib/std/std.wir`, and Hello World ran with no environment variables;
  `init`, `build`, `run` and `test` passed, one project with
  `--project-reference` and one with `-r` built, ran and tested, and the `.wir`
  of the app ran from its file. The transcript is
  `tmp/BETA-024/gate/fresh-clone.log`. `init` takes a bare name and `build`
  requires `-o`, so the sequence above is spelled that way.

## Where the old B9 and B10 work went

The previous plans are `superseded/B9-composable-wir-packages-and-lsp-readiness.md`
and `superseded/B10-package-publication-advanced-execution-native-artifacts-and-public-clients.md`.
B0 keeps the full table. In short:

| Old stage | New home |
|---|---|
| B9.1 | B9.3 |
| B9.1a | B9.4 (portable output for every build) |
| B9.2 | B9.5 |
| B9.3 | B10P.2 |
| B9.4, B9.5 | B9.6 |
| B9.6 | building and testing with beta: B9.7; packages, `#build`, one argument grammar: B10P.4 |
| B9.7 | B9.8 |
| B9.8 | B9.9 |
| B9.9 | parity features: B9.9; rename, formatting, semantic tokens: B10F.3 |
| B9.10 | parity-level robustness: B9.9 and B9.10; multi-root and packages: B10P.5; the rest: B10F.3 |
| B9.11 | B9.10 |
| B10.19 | user-facing command line: B9.2; the rest: B10F.4 |
