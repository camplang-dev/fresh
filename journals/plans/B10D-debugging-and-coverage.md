# B10D. Debugging and Coverage

Status: sub-segment 1 of 4 of B10 (owner decision, 2026-11-19)  
Depends on: B9  
Canonical references: compiler Sections 12 (execution, tests, and coverage) and
13 (debugger and inspector); Waystone Section 10; Waystone
`docs/runtime/debugging.md` and `docs/runtime/replacement-and-events.md`

## Sub-segment outcome

Beta gets what the bootstrap's editor support has beyond B9's parity:

- `campc cover`;
- a Camp source debugger over Waystone's debugging and replacement
  facilities;
- read-only evaluation and compatible edit-run;
- a DAP adapter;
- the language server's debug and cover CodeLens and coverage decorations.

## Owner decisions

The B9 and B10 owner decisions apply. In particular:

- **Portable programs.** Coverage and debugging work on the portable program
  as it was materialized at startup. Mappings go from the materialized
  module back through portable WIR to source.
- **Testing.** Tests run on macOS. Windows and WSL get builds, plus one DAP
  smoke each at the gate.

## B10D.1 — Coverage and `campc cover` (old B10.3)

Work:

- Instrument line, branch and function coverage, and bounded traces, through
  the existing lowering and WIR source mappings. Merge sessions, and export
  compact and text forms.
- Add `campc cover` with the bootstrap's options where they apply
  (`dev/docs/compiler/01-campc-command-line.md`, "cover" and "Coverage
  Options"), and record each intended difference.

Tests:

- On macOS: cover conditions, exceptions, expansions, hidden artifacts, async and
  iterators, replacement generations, cancellation, overflow, and parity
  between enabled and disabled runs.

Completion criteria:

- [x] Exact coverage counts match committed fixtures and exclude code that is
  inactive on the host from the denominator.
- [x] Instrumented and ordinary runs give identical program results, traps,
  cleanup and visible behavior.
- [x] Merge identity and overflow behavior are deterministic and bounded, and
  keep the authored, expanded and implementation origin categories.
- [x] `campc cover` accepts the bootstrap's applicable options and documents
  each difference.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B10D.1` is reachable from `HEAD`.

Outcome: delivered on macOS in the stage commit (Beta-Stage: B10D.1). Waystone counts hits and jumps per
instruction behind a per-module switch (`docs/runtime/coverage.md`); camp-wir turns them into rows through the
instruction maps; camp-service accumulates line, function and branch records with the authored, expanded and
implementation origin (`CompilationCoverage`, saturating, bounded, merged by region identity); `campc cover` writes
`camp.coverage-results` JSON, LCOV and the `coverage summary:` line, and the camp-cli README lists the differences
from the bootstrap (subject `self` only, no coverage-map CSV, extra branch and origin fields). Code that the
selected facts make inactive is left out of the denominator. PC-1 to PC-4, `tools/validate.sh` and the output
comparison (1053 inputs, 0 differ) passed; Windows and WSL were not touched. Left to tickets: bounded traces
(`f1e1`), async and replacement-generation coverage, subjects other than `self`, `SWITCH` arms (`c0a5`, `d0c8`).

## B10D.2 — Camp source debugger and typed inspector (old B10.4)

Work:

- Project Waystone's break, step, pause and snapshot facilities through Camp
  mappings to:
  - logical and physical frames;
  - semantic types, scopes and values;
  - conditions;
  - authored and expanded declarations, and hidden implementation causes.

Tests:

- On macOS: debug overloads, generics, interfaces, closures, async and iterators,
  exceptions, conditions, native traps, cyclic values, moved breakpoints and
  stale IDs.

Completion criteria:

- [x] Camp breakpoints resolve to exact executable statements. They pause
  with correct logical and physical frames,
  typed locals, scopes and source origins.
- [x] Inspection is bounded, cycle-safe and scoped to its generation and
  stop, and never shows hidden implementation artifacts as Camp
  declarations.
- [x] Every operation after a resume or an incompatible generation change
  returns the specified stale-identity diagnostic.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B10D.2` is reachable from `HEAD`.

Outcome: delivered on macOS in the stage commit (Beta-Stage: B10D.2), with the increments before it. Waystone reports which instructions the
selected facts compile in (`isInstructionActive`), so camp-service marks a breakpoint in code the executing target leaves out
`INACTIVE` (accepted, unverified, with a reason that names the target) and lists a file's inactive lines
(`copyInactiveLines`); stack frames carry no `requires` facts (steering 01, Q-05). A trap leaves a post-mortem stop (Waystone
`recordRuntimePostMortemStop`): frames and values stay readable until the next command ends the run, then `STALE_STOP` (Q-04).
Debugging across referenced `.wir` modules moved to B10D.7 (Q-03). Tests: camp-service, camp-wir and the wstn-runtime debug
tests pass; PC-1 to PC-4 pass.

## B10D.3 — Read-only evaluation and compatible edit-run (old B10.5)

Work:

- Bind and execute bounded, side-effect-free expressions in a stopped
  context, and reject calls, writes and unsupported operations.
- Recompile invalidated bodies and replace compatible generations. Require a
  restart for incompatible changes.

Tests:

- On macOS: evaluate typed expressions and reject effects.
- On macOS: edit private bodies, and reject signature, layout, expansion, capture,
  import and availability incompatibilities.

Completion criteria:

- [x] Pure expressions return exact typed values within resource limits, and
  every side-effecting or unsupported form fails before execution.
- [x] Compatible body edits update later calls without recreating the
  runtime, and invalidate only their semantic and lowering closure.
- [x] Incompatible edits report that a restart is required before changing
  the active generation.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B10D.3` is reachable from `HEAD`.

Outcome: delivered on macOS in the stage commit (Beta-Stage: B10D.3), after the parts committed earlier (evaluation, edit-run).
No new code in the stage commit.

## B10D.4 — DAP adapter (old B10.6)

Work:

- Map Camp debug sessions to the supported DAP operations:
  - launch, breakpoints, threads, stack, scopes and variables;
  - stepping, pause and continue;
  - exceptions and evaluation;
  - disassembly, restart and compatible reload.

Tests:

- Protocol transcripts on macOS for the supported operations, paging and
  truncation, traps, async contexts, stale references and cancellation.
- One launch smoke on Windows and one on WSL at the gate.

Completion criteria:

- [x] A standard client launches, breaks, inspects, steps, reloads a
  compatible edit and terminates with the exact expected events.
- [x] Unsupported attach and effectful-evaluation features are not
  advertised, and return explicit errors if requested.
- [x] The adapter uses only public Camp debug services and adds no private
  Waystone or language-analysis code.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B10D.4` is reachable from `HEAD`.

Outcome: delivered on macOS in the stage commit (Beta-Stage: B10D.4). `camp-dap` is the protocol state machine and `camp-dap-main`
the executable. A trap is an `exception` stop with `exceptionInfo`; a breakpoint in inactive code is reported unverified with
the service's reason; `camp/inactiveLines` lists a file's inactive lines for clients that fade them. The program's standard
output and standard error reach the client as `output` events (`stdout`, `stderr`): `camp-dap-main` points them at temporary
files and the server reads them back when a command ends, so the text arrives at stops and at the end of the run, not live
(the program runs inside the adapter). The Windows capture code is built but untested until the gate (B10D.6). The adapter
refuses a project with references until B10D.7.

## B10D.5 — Debug and cover in the editor

Work:

- Add the debug and cover CodeLens on `@test` functions and coverage
  decorations to `camp-lsp`, matching the bootstrap's server
  (`dev/src/camp-lsp/README.md`).

Tests:

- Language-server transcripts on macOS for each lens and for decorations
  after a coverage run.

Completion criteria:

- [x] The debug lens starts the DAP adapter with the same exact test filter
  as the run lens.
- [x] The cover lens runs `campc cover` for that test, and the editor shows
  the resulting coverage.
- [x] With B9's parity list, the language server now covers every feature the
  bootstrap's server lists.
- [x] A commit with trailer `Beta-Stage: B10D.5` is reachable from `HEAD`.

Outcome: delivered on macOS in the stage commit (Beta-Stage: B10D.5), after the lens part committed earlier. The editor client
edits Q-07 approved are in `dev` (`1e14e3eb`, not pushed): `vscode-camp` runs cover and the debug adapter with any compiler
flavor. camp-lsp's parity list is covered. Fading inactive code needs no further client change yet: `camp/inactiveLines` is a
custom request the client does not call, and unverified breakpoints need none.

## B10D.7 — Debugging across `.wir` modules

Owner ruling, steering 01 of BETA-027 (2026-11-28): debugging works across
`.wir` modules. The stage comes after B10D.5 and before the gate, B10D.6,
which depends on it.

Work:

- A call into a referenced Camp project, loaded as a `.wir` module, is a
  frame of the one debug session. Breakpoints, stops, stepping, frames and
  inspection work in that module, using the module index that the debugger
  already carries.
- Every Camp `.wir` writes its `DEBUG_LOCATION` rows, so a module read from
  disk has its source mapping.
- Update Waystone's `docs/runtime/loader.md` ("Debugging and replacement
  stay single-module") and `docs/runtime/debugging.md` where they are
  affected.
- Native modules stay opaque, even one compiled from Camp. Calls into one
  step over, and its source breakpoints are unverified with a reason.
- Remove the DAP adapter's refusal of a project with references.

Tests:

- On macOS: breakpoints, stops, stepping, frames, variables and stale
  identities across modules loaded from `.wir` references, and the
  opacity of a native module.

Completion criteria:

- [x] Camp breakpoints resolve to exact executable statements in referenced
  `.wir` modules. They pause with correct logical and physical frames, typed
  locals, scopes and source origins, and a step crosses a module call.
- [x] A native module stays opaque: calls step over it, and its source
  breakpoints are unverified with a reason.
- [x] The adapter accepts a project with references.
- [x] The commit records that every module's bytes changed because of
  `DEBUG_LOCATION` and a new output-comparison baseline, and every other
  difference is intended.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B10D.7` is reachable from `HEAD`.

Outcome: Waystone loads every module of a linked program under one session and
reports `module` on frames, breakpoints and stops (`docs/runtime/loader.md`,
`debugging.md`). The service keeps one `CompilationDebugMap` per module and
selects the map per frame; the CLI debug build rebuilds referenced projects with
debugging and keeps their compilations, so a run in the same process has full
locals and scopes in every module. Every module `.wir` that carries code writes
`entity`, `origin` and `debug_location` rows (one `SEQUENCE_POINT` per change of
source span; `docs/metadata/camp-metadata-v1.md`). Modules read from disk have
only that line mapping: no consumer builds a debug map from the rows alone yet,
variables and scopes need the build, and replacement (`camp/reload`) stays
single-module.

## B10D.6 — Gate

Depends on B10D.7.

Work:

- Close the sub-segment: run the macOS suites of the touched modules and
  their golden groups, the Windows and WSL builds and DAP smokes, and a
  README and debt review.

Completion criteria:

- [x] Every B10D criterion is met. PC-1 to PC-4 pass.
- [x] Windows and WSL build, and the DAP smoke passes on each.
- [x] A commit with trailer `Beta-Stage: B10D.6` is reachable from `HEAD`.

Outcome: the macOS suites of every touched module pass (camp-metadata, camp-service, camp-wir, camp-cli, camp-dap,
camp-lowering, camp-lsp, wstn-runtime), with the `cli` scenario group; the `editor` group has one red scenario
(`editor-01-02`) that tix 4694 on master caused and that is outside this sub-segment (queue Q-08). The Release build, the
`camp-lsp` smoke and the `camp-dap` smoke pass on Windows (Release, `subst M:`) and on WSL, with the bootstrap `9f6b4d36` on
both. The module READMEs and the Waystone runtime docs were reviewed against B10D.7, and no TODO or placeholder remains in
the touched sources. B10D leaves these open items, all ticketed or queued: the VS Code client change (Q-07, local dev
commit `1e14e3eb`, unpushed), live program output (it arrives at stops), debug maps built from `DEBUG_LOCATION` rows alone for
a module read from disk, and `camp/reload` across modules.

