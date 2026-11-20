# B9. Composable WIR, Packages, and LSP Day-to-Day Readiness

Status: implementation segment 9 of 11.  
Depends on: B8 and B8N  
Canonical references: program Sections 5–9 and 12; compiler Sections 10–12,
16–18, and 20; Waystone Sections 8–10 and 12

## Segment outcome

Make verified portable WIR usable as an executable dependency selected through
direct project references or immutable package locks. Complete mixed source/WIR
`build`, `run`, and `test` flows, package the sponsored Ext projects, and deliver
a modern LSP with an approved near-bootstrap-parity feature set. The B9 gate is
the explicit day-to-day development milestone: AOT, coverage, debugging, DAP,
foreign wrappers, legacy qualification, and release work remain later without
preventing ordinary Camp development.

## Entry requirements

- B8 supplies complete interpreted language support, a C-free beta stdlib, and
  a beta `campc test` runner qualified on Windows, macOS, and Linux. The
  library builds to target-selected WIR; its package WIR is B9.1a.
- B8N supplies an interpreter that executes WIR as the host does: host-address
  pointers, native calls of any supported signature, callbacks, and native
  threads under one interpreter lock.
- B6.9 supplies the one package resolver, locks, API reconstruction, source/WIR
  semantic equivalence, and conformance model. B9 extends that path with retained
  executable WIR and materialization; it does not create another resolver.

## Segment invariants

- Portable package WIR, metadata-only WIR, host-materialized WIR, and runtime
  session state are distinct roles and reject substitution.
- Source and compiled dependencies contribute the same Camp-visible API,
  conditions, documentation, and diagnostics under the same lock/configuration.
- Build, run, test, and LSP consume one workspace/package graph. Read-only
  queries never restore packages or mutate locks/caches.
- `camp-lsp` is a protocol adapter over compiler service queries and contains no
  parser, binder, package resolver, index, or lowering implementation.

## B9.1 — Executable WIR composition roles and identities

Work:

- Freeze module/package/materialized roles, logical module identity, imports and
  exports, initialization order, dependency fingerprints, duplicate-provider
  policy, and runtime compatibility checks for multi-WIR applications.
- Extend artifact plans and diagnostics without conflating native-link inputs.

Tests:

- Verify valid chains/diamonds and reject wrong-role, duplicate, missing, cyclic,
  schema-incompatible, capability-incompatible, and target-leaking fixtures.

Completion criteria:

- [ ] Every accepted artifact has one explicit role and stable logical identity;
  role substitution fails before materialization.
- [ ] Import/export matching, initialization order, duplicate policy, and
  dependency fingerprints are deterministic and documented.
- [ ] Portable dependency records contain no selected host pointer layout,
  OS/SYSABI result, absolute path, or materialized identity.
- [ ] A commit with trailer `Beta-Stage: B9.1` is reachable from `HEAD`.

## B9.1a — Package WIR for the shared standard library

Moved from B8.8a by owner decision 2026-11-15 (Q-33). It carries B8.4
criteria 1 and 2 and the cross-host byte-identity claim that B8.9 carried.
Design step P1 and a measured prototype of target-free semantics were done in
B8 (Q-33):

- the WIR format already carries every needed alternative;
- the configuration and availability layers do not tolerate a missing target;
- the built-in targets have three data-layout families;
- the library has 137 `configured(...)` uses in 12 files.

Scope is the full form: guarded `if (configured(...))` bodies are retained
too.

Work:

- P2 semantics and lowering in package mode: three-valued fact and
  configuration answers, analysis and lowering per data-layout family with a
  merge under layout conditions, alias selection, `configured(...)` folding,
  `sizeof` and constants kept alternative-retaining, and field references
  inside a guarded arm lowered under their requirement.
- P3 guarded declarations and members in WIR: types, fields, constants,
  globals, externs, imports and native symbols, each `@symbol` alternative
  under its predicate, and conditional alias and constant alternatives.
- P4 `configured(...)` retained in bodies as BLOCK and EDGE conditions.
- P5 specifier-alias facts (tix 4d05) as guarded facts in `camp.api` and WIR.
- P6 selection at materialization: `campc run` and native builds select the
  target from the package, the CLI stops passing a target into analysis, and
  the role check replaces the provisional retry of commit 849d1ee1 (Q-23).
- P7 goldens, module tests and the cross-host byte-identity check.

Tests:

- Build the library as package WIR and inspect it; goldens or module tests for
  each source-visible behavior; repeated builds compared byte for byte; the
  library built on Windows, Linux, and macOS compared byte for byte.

Completion criteria:

- [ ] The synchronized library builds to verified portable WIR with no source
  change and no diagnostic. (B8.4 criterion 1.)
- [ ] Portable WIR retains every guarded ABI alternative, and identical inputs
  produce byte-identical output across repeated builds. (B8.4 criterion 2.)
- [ ] Portable library WIR built on each host is byte-identical, and each host
  materializes and runs only its selected alternatives.
- [ ] The role check replaces the provisional retry of commit 849d1ee1 (Q-23).
- [ ] A commit with trailer `Beta-Stage: B9.1a` is reachable from `HEAD`.

## B9.2 — Direct project references to compiled WIR

Work:

- Activate the B7.7 `--reference`/`-r` placeholder for direct `.campbuild` and
  `.wir` inputs, selecting the form by file kind and preserving one dependency
  graph/API contract rather than separate user-facing reference options.
- Allow `.campbuild` static project references to consume a verified portable
  `.wir` output instead of rebuilding dependency source when selected by the
  build graph and artifact policy.
- Feed its `camp.api` model into semantics while retaining executable bodies and
  conditions for later closure/materialization.

Tests:

- Compare source and compiled forms through check/build/run/test, incremental
  edits, conditions, generics, expanded declarations, diagnostics, and docs.

Completion criteria:

- [ ] Source and WIR forms expose structurally equivalent public semantic models
  and execute identical results under the same configuration.
- [ ] `--reference` accepts `.campbuild` and `.wir` inputs with identical
  conditional-argument, provenance, cache-key, and diagnostic behavior.
- [ ] A source edit invalidates only the required producer/consumer artifacts;
  unchanged compiled references are reused with an observable reason.
- [ ] Corrupt, stale, incompatible, missing, and wrong-role project artifacts
  produce precise project diagnostics and no partial consumer artifact.
- [ ] A commit with trailer `Beta-Stage: B9.2` is reachable from `HEAD`.

## B9.3 — Package-reference WIR selection and restore integration

Work:

- Extend the B6 package service so a lock-addressed package selects verified
  portable WIR, optional source, and manifest components without implicit
  restore during compilation or editor queries.
- Activate the B7.7 `--use` placeholder over that same lock-addressed package
  service, including final-configuration conditional selection.
- Demand-load public indexes before bodies/docs/inactive alternatives.

Tests:

- Cover version/lock/integrity/schema/runtime-capability mismatches, explicit
  restore, offline reuse, source/WIR equivalence, and bounded many-package reads.

Completion criteria:

- [ ] A locked package builds from compiled WIR without source, generated API
  header, producer compiler, or metadata JSON.
- [ ] Missing content reports an explicit restore action; build/run/test/LSP do
  not modify package roots or lock files.
- [ ] Declaration-first loading meets the named memory bound and avoids loading
  unreachable bodies, docs, and inactive alternatives.
- [ ] A commit with trailer `Beta-Stage: B9.3` is reachable from `HEAD`.

## B9.4 — Multi-WIR interpreter materialization and dependency closure

Work:

- Assemble the reachable application image from source-produced and referenced
  WIR modules; select conditions, resolve imports, initialize each module once,
  and preserve module/source provenance through the runtime.
- Keep portable and materialized whole-application images from needing to
  coexist in memory.

Tests:

- Execute chains, diamonds, legal/illegal cycles, inactive imports, duplicate
  exports, initialization/finalization, failure rollback, and bounded streaming.

Completion criteria:

- [ ] The committed diamond initializes every module exactly once in specified
  order and resolves each import to the intended provider.
- [ ] Inactive code/imports are absent from the host image while portable input
  remains reusable for another supported configuration.
- [ ] Failed closure/materialization publishes no partial image and preserves
  complete provider/consumer provenance in diagnostics.
- [ ] Peak-memory evidence proves portable and materialized full images need not
  coexist.
- [ ] A commit with trailer `Beta-Stage: B9.4` is reachable from `HEAD`.

## B9.5 — CLI build, run, and test over mixed dependency graphs

Work:

- Complete compiler API and thin CLI behavior for mixed source/WIR project and
  package graphs, including incremental reuse, filters, arguments, artifacts,
  cancellation, and structured diagnostics.

Tests:

- Compare direct API and CLI outputs across source-only, WIR-only, and mixed
  graphs; include repeated no-change and single-dependency-edit runs.

Completion criteria:

- [ ] `campc build`, `campc run`, and `campc test` accept the same resolved graph
  and return identical results for source and compiled dependency forms.
- [ ] No-change builds visibly reuse verified dependency products; one edit
  rebuilds only its affected closure.
- [ ] CLI and direct API agree on diagnostics, artifacts, dependency traces,
  cancellation, stdout/stderr, and exit status.
- [ ] A commit with trailer `Beta-Stage: B9.5` is reachable from `HEAD`.

## B9.6 — Sponsored Ext projects as packages

Work:

- Complete approved beta `ext-ansiterm`, `ext-argparser`, `ext-json`, and other
  compiler-sponsored Ext surfaces with idiomatic Camp, caller docs, owned tests,
  portable package WIR, manifests, and provenance.
- Reuse the arg-parser grammar for CLI, `.campbuild`, and `#build` syntax where
  their canonical shared syntax permits it.

Tests:

- Run each package suite and source-vs-WIR downstream consumer scenarios on its
  supported configurations.

Completion criteria:

- [ ] Every approved Ext API has an implementation, caller documentation,
  provenance, and maintained owning-module `@test` coverage.
- [ ] Source and package-WIR consumers expose equivalent semantics/docs and
  execute identical representative results.
- [ ] The three build-argument surfaces use one grammar/semantic parser for
  shared syntax rather than divergent parsers.
- [ ] A commit with trailer `Beta-Stage: B9.6` is reachable from `HEAD`.

## B9.7 — Bootstrap LSP parity inventory and compiler-query gaps

Work:

- Inspect the bootstrap LSP implementation, tests, and advertised capabilities;
  produce a checked matrix of required parity, intentional correction,
  non-applicability, and explicitly approved deferral.
- Add missing versioned/bounded compiler-service queries before adapter work.

Tests:

- Exercise each new query directly against clean/incremental snapshots,
  configurations, packages, incomplete source, cancellation, and bounds.

Completion criteria:

- [ ] The approved matrix names every bootstrap-advertised and materially
  working capability and gives each exactly one disposition.
- [ ] Every required capability maps to a tested compiler-service operation with
  ownership, version, cancellation, paging/bounds, and stale-result semantics.
- [ ] No LSP-only language analysis or package mutation is authorized.
- [ ] A commit with trailer `Beta-Stage: B9.7` is reachable from `HEAD`.

## B9.8 — LSP transport, lifecycle, synchronization, and diagnostics

Work:

- Implement JSON-RPC/stdio lifecycle, capability negotiation, workspace and
  document open/change/close, UTF position conversion, versioned diagnostics,
  cancellation, progress, and orderly shutdown over compiler snapshots.

Tests:

- Run protocol transcripts for initialization, malformed messages, Unicode,
  incremental/full changes, stale versions, cancellation, and shutdown.

Completion criteria:

- [ ] Negotiated capabilities advertise only implemented behavior.
- [ ] UTF position/edit conversion matches exact source spans for the committed
  Unicode corpus and obsolete responses are discarded rather than relabeled.
- [ ] Clean CLI and LSP diagnostics agree for the same snapshot/configuration.
- [ ] A commit with trailer `Beta-Stage: B9.8` is reachable from `HEAD`.

## B9.9 — LSP navigation and editing intelligence

Work:

- Implement the parity matrix's completion, hover, signature help, definition,
  references, document/workspace symbols, rename, semantic tokens, and approved
  formatting/code-action/test-CodeLens features using compiler queries only.

Tests:

- Add positive, negative, incomplete-source, overload/generic/expansion,
  configuration, package, version, paging, and cancellation transcripts for
  every advertised capability.

Completion criteria:

- [ ] Every required matrix capability has exact positive, negative,
  cancellation, and stale-document fixtures.
- [ ] Results preserve authored/expanded declaration semantics and source/WIR
  package equivalence without exposing implementation-only artifacts.
- [ ] Rename/edit-producing operations validate snapshot versions and never
  publish partial workspace edits.
- [ ] A commit with trailer `Beta-Stage: B9.9` is reachable from `HEAD`.

## B9.10 — LSP workspaces, packages, races, and resource bounds

Work:

- Harden multi-root workspaces, project/package/configuration changes, request
  concurrency, stale results, cancellation, large outputs, index shedding, and
  recovery after malformed input.

Tests:

- Run deterministic race transcripts, many-project/package corpora, bounded
  output/paging, cancellation storms, and known-good recovery requests.

Completion criteria:

- [ ] Concurrent requests return deterministic snapshot-versioned results with
  no starvation beyond the documented bound.
- [ ] Package/project/configuration changes invalidate the correct query closure
  without implicit restore or full unrelated reanalysis.
- [ ] The server stays within the `TOOLING_FULL` budget and remains usable after
  every recoverable malformed/cancelled request fixture.
- [ ] A commit with trailer `Beta-Stage: B9.10` is reachable from `HEAD`.

## B9.11 — LSP parity and day-to-day development gate

Work:

- Close the approved parity matrix, real-editor smokes, mixed-dependency daily
  workflows, documentation, startup/latency/resource measurements, and the B9
  architecture/debt review.

Tests:

- On Windows, macOS, and Linux, open/edit/check/navigate a representative
  workspace and build/run/test source and WIR dependency forms. Run only the
  affected B9 suites plus explicit gate insurance.

Completion criteria:

- [ ] The approved bootstrap-parity matrix has no unexplained missing or falsely
  advertised capability.
- [ ] Real editor/protocol smokes pass on all three hosts with version-correct
  diagnostics and navigation.
- [ ] A developer can edit, check, build, run, and test representative Camp
  projects using source and compiled-WIR project/package dependencies.
- [ ] Startup, edit latency, peak memory, docs/READMEs, public comments, and debt
  review meet their declared bounds with no gate blocker.
- [ ] A commit with trailer `Beta-Stage: B9.11` is reachable from `HEAD`.

## Segment gate and hands-on result

B10 may start only after every B9 criterion and its B0 box are checked. B9 is
the recorded day-to-day readiness milestone. A developer can use:

```sh
projects/camp-compiler/bin/campc check tmp/app/app.campbuild
projects/camp-compiler/bin/campc build -o tmp/app.wir tmp/app/app.campbuild
projects/camp-compiler/bin/campc run tmp/app/app.campbuild
projects/camp-compiler/bin/campc test tmp/app/app.campbuild
projects/camp-compiler/bin/campc lsp --stdio
```

The project may reference another compiled `.wir` directly and through a locked
package. The LSP sees the same graph and approved feature set. Native executable
publication, coverage, debugging, and release qualification are explicitly not
prerequisites for this milestone.
