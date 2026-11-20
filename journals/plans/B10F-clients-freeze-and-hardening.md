# B10F. Clients, Freeze, and Hardening

Status: sub-segment 4 of 4 of B10 (owner decision, 2026-11-19)  
Depends on: B10N  
Canonical references: compiler Sections 14 (the exported Compiler API), 15,
16 and 18; program Sections 11–13 and gates P2 (resources) and P4.6–P4.7

## Sub-segment outcome

The compiler is ready for self-hosting:

- **Clients.** A managed C# wrapper, the legacy IDE service with its
  resource profiles, and language-server features beyond the bootstrap's.
- **Freeze.** The v1 compiler API and ABI, and the final command line, are
  frozen.
- **Hardening.** Concurrency, cancellation and hostile input.
- **Closing.** The advanced-product matrix closes B10.

## Owner decisions

The B9 and B10 owner decisions apply. In particular:

- **Testing.** Tests run on macOS, and Windows and WSL get builds. The
  ABI-specific wrapper tests of B10F.1 run on each platform, as named there.

## B10F.1 — GC-friendly C# wrapper (old B10.17)

Work:

- Generate or implement a thin SafeHandle-style wrapper with:
  - parent retention;
  - spans and streams;
  - async cancellation;
  - exceptional native failures and diagnostic program failures;
  - optional disposal;
  - correct native memory pressure.

Tests:

- On macOS, exercise:
  - the compiler, language server, run and debug;
  - reclamation by the GC alone and by deterministic disposal;
  - early collection of a parent;
  - callbacks, cancellation, layouts, and finalizer stress.
- The ABI, layout and callback tests run on the supported Windows, macOS and
  Linux runtimes.

Completion criteria:

- [ ] Ordinary samples need no user-written disposal, and every native handle
  reaches zero after forced collection and finalization.
- [ ] Disposal, invalid source, native failure, ownership, callbacks and
  memory pressure behave as the documented wrapper contract says.
- [ ] The ABI, layout and callback tests pass on the supported Windows, macOS
  and Linux runtimes.
- [ ] A commit with trailer `Beta-Stage: B10F.1` is reachable from `HEAD`.

## B10F.2 — Basic legacy IDE and legacy resource profiles (old B10.18)

Work:

- Complete the compact, protocol-neutral legacy IDE service.
- Tune straight compilation for:
  - flat 32-bit models;
  - slow storage and CPU;
  - optional mapping;
  - bounded tables;
  - streaming outputs;
  - pressure fallback.

Tests:

- On macOS, under constrained profiles: run the legacy driver, and small and medium corpora, under the approved
  64, 128 and 256 MB and era-equivalent profiles. Record time, peak memory,
  I/O and results.

Completion criteria:

- [ ] The legacy service supports its approved surface within the
  `IDE_BASIC` budget, without full language-server indexes:
  - edits and diagnostics;
  - outline, definition and references;
  - hover and signatures;
  - limited completion.
- [ ] `BATCH_LEGACY` corpora meet the approved numeric time and memory
  profiles, with a working buffered path that needs no mapping and IDs of 32
  bits or fewer.
- [ ] Unsupported historical environments and features are stated
  truthfully, not inferred from success on modern hosts.
- [ ] A commit with trailer `Beta-Stage: B10F.2` is reachable from `HEAD`.

## B10F.3 — Language server beyond parity and its robustness (from old B9.9 and B9.10)

Work:

- **Beyond parity.** Add rename, semantic tokens and formatting to
  `camp-lsp`, using compiler queries only.
- **Robustness.** Harden request concurrency, stale results, cancellation
  storms, large outputs, index shedding, and recovery after malformed input,
  beyond B9's parity level.

Tests:

- On macOS:
  - positive, negative, incomplete-source and stale-document transcripts for
    each new feature;
  - deterministic race transcripts;
  - many-project corpora;
  - bounded output and paging;
  - known-good requests after each recoverable failure.

Completion criteria:

- [ ] Rename and other edit-producing operations validate snapshot versions,
  and never publish partial workspace edits.
- [ ] Concurrent requests return deterministic, snapshot-versioned results,
  with no starvation beyond the documented bound.
- [ ] The server stays within the `TOOLING_FULL` budget, and remains usable
  after every recoverable malformed or cancelled request fixture.
- [ ] A commit with trailer `Beta-Stage: B10F.3` is reachable from `HEAD`.

## B10F.4 — v1 compiler API/ABI freeze and the final command line (rest of old B10.19)

B9.2 settled the user-facing command line. This stage finishes it and freezes
the API.

Work:

- Finalize the compiler service's:
  - objects, IDs and statuses;
  - lifetimes, allocators and streams;
  - threading and cancellation;
  - compatibility;
  - caller documentation.
- Complete the command line for every approved command, as a thin client:
  - text and JSON streams;
  - response files;
  - exit codes;
  - budgets, profiles and cancellation.
- Remove every incomplete marker for an option whose owning stage is
  complete. Verify the final help for:
  - conditional arguments and argument-file pre-pass rules;
  - imports, links and frameworks;
  - references and packages;
  - source includes.

Tests:

- On macOS:
  - API and ABI snapshots;
  - ownership and compatibility lint;
  - command-line and API parity;
  - response files and malformed inputs;
  - documentation examples;
  - generated consumer tests.

Completion criteria:

- [ ] The v1 inventory maps every operation to its ownership, thread
  safety, cancellation, failure, compatibility and documentation semantics.
- [ ] ABI snapshots contain no leaked private or un-re-exported types, no
  duplicate C layer and no ID wider than 32 bits, and the compatibility
  checker recognizes the exact breaking and additive fixtures.
- [ ] Every command maps to named public APIs, and passes stable output,
  exit-status, response-file and documentation goldens on macOS.
- [ ] A commit with trailer `Beta-Stage: B10F.4` is reachable from `HEAD`.

## B10F.5 — Concurrency, cancellation, hostile input and artifact atomicity (old B10.20)

Work:

- Harden:
  - multi-workspace and snapshot scheduling;
  - cache pressure;
  - callback reentrancy;
  - shutdown;
  - malformed source, build files, packages, WIR, metadata and extensions;
  - allocation failure;
  - cancellation races;
  - diagnostic limits;
  - recovery.

Tests:

- On macOS:
  - bounded fuzz, property, race, allocation, cancellation and
    create-destroy corpora;
  - a known-good request after every recoverable failure class.

Completion criteria:

- [ ] Malformed and fuzz corpora end within their limits, without a crash,
  hang, corruption or unsafe publication.
- [ ] Concurrent or cancelled work either produces a deterministic complete
  snapshot or keeps the previous one, with no starvation beyond the
  scheduler's bound.
- [ ] The same service succeeds on a known-good project after every
  recoverable failure fixture.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10F.5` is reachable from `HEAD`.

## B10F.6 — Advanced-product matrix and refactoring gate (old B10.21)

Work:

- Close, before bootstrap qualification:
  - package publication;
  - coverage, debugging and DAP;
  - native targets;
  - foreign clients;
  - legacy resources;
  - the API and command line;
  - concurrency;
  - documentation and performance;
  - debt and refactoring.
- Then check B0's "B10 segment gate complete".

Tests:

- Run only the required B10 matrices and the affected downstream ones. They
  run on macOS, and on the platforms and lanes each sub-segment's
  platform-specific stages named.

Completion criteria:

- [ ] Every enabled native target passes its B10N matrix, and the package,
  debug and DAP, C and C#, command-line, legacy and API compatibility
  matrices pass at their declared support levels.
- [ ] PC-1 to PC-4 pass.
- [ ] Public documentation, comments, READMEs and generated examples are
  current, and the measured baselines (startup, build, run, debug, native,
  resources) have no unexplained regression.
- [ ] The B10 debt register has no gate blocker, and every accepted
  gate-scoped refactor has tests.
- [ ] A commit with trailer `Beta-Stage: B10F.6` is reachable from `HEAD`.
