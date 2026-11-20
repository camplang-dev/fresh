# B10. Package Publication, Advanced Execution, Native Artifacts, and Public Clients

Status: implementation segment 10 of 11.  
Depends on: B9  
Canonical references: compiler Sections 10–18 and 20; program Sections 9–13;
Waystone Sections 10–15

## Segment outcome

Add the next-priority portable package publication workflow, then complete the
advanced execution, native artifact, foreign-client, legacy, robustness, and v1
API work required by the full product but not by B9 day-to-day readiness.
Coverage/debug/DAP reuse B7 provenance and the existing Waystone runtime;
AOT/native publication remains extension-owned; front ends remain thin clients
of one Camp compiler service.

## Entry requirements

- B9 is checked as the day-to-day development milestone and supplies complete
  interpreted build/run/test, mixed source/WIR dependencies, sponsored packages,
  and the near-bootstrap-parity LSP.
- The compiler API may evolve through B10.18. B10.19 freezes the complete v1
  surface only after package, debug, coverage, AOT, and publication result shapes
  exist.

## Segment invariants

- Package publication and native artifact publication are different operations
  and must have unambiguous API/CLI vocabulary.
- Coverage and debug instrumentation use the ordinary B7 lowering/WIR/runtime
  path; there is no second compiler pipeline.
- Waystone extensions own native legalization, objects, tools, linking, and
  target-specific publication. Camp supplies portable WIR and orchestration.
- Generated C declarations are a projection of natural Camp exports, never a
  separately maintained API.

## B10.1 — Package publication scope and contract

Work:

- Decide and freeze the v1 package repository/registry model, naming/versioning,
  immutable identities, authentication, integrity/signing, yank/recovery policy,
  source/WIR/native contents, provenance, and CLI vocabulary.
- Distinguish this workflow from existing native `campc publish` semantics.

Tests:

- Model compatible/conflicting versions, corrupt content, credential absence,
  replay/yank/recovery, offline use, and independent Camp/Waystone versions.

Completion criteria:

- [ ] An approved decision names filesystem/HTTP or other supported repository
  forms and the exact v1 trust, identity, and mutation contracts.
- [ ] Package and native artifact publication operations cannot be confused by
  API types, command spelling, help, or manifests.
- [ ] Every external credential/secret remains outside tracked files and every
  read-only compiler operation remains side-effect free.
- [ ] A commit with trailer `Beta-Stage: B10.1` is reachable from `HEAD`.

## B10.2 — Portable package packing, publishing, acquisition, and recovery

Work:

- Implement deterministic package creation and manifesting, atomic publish,
  authenticated/integrity-checked acquisition, explicit restore/install,
  offline cache use, dry-run, yank/recovery behavior, and streamed large inputs.
- Publish portable WIR/source/docs first; later native variants extend the same
  identity model after B10.15.

Tests:

- Exercise local and supported remote repositories, retries, collisions,
  corruption, interruption, concurrent publication, offline restore, and clean
  downstream consumption.

Completion criteria:

- [ ] Identical logical inputs produce identical package identity and normalized
  contents independent of producer path/host.
- [ ] Failed, cancelled, conflicting, or corrupt operations publish no partial
  named package and leave existing immutable content unchanged.
- [ ] A clean consumer explicitly restores and builds/runs/tests a published WIR
  package without source or producer compiler.
- [ ] A commit with trailer `Beta-Stage: B10.2` is reachable from `HEAD`.

## B10.3 — Coverage and bounded execution tracing

Work:

- Instrument line/branch/function coverage and bounded traces through existing
  lowering/WIR source mappings; merge sessions and export compact/text forms.

Tests:

- Cover conditions, exceptions, expansions, hidden artifacts, async/iterators,
  replacement generations, cancellation, overflow, and enabled/disabled parity.

Completion criteria:

- [ ] Exact coverage counts match committed fixtures and exclude inactive code
  from the selected-configuration denominator.
- [ ] Instrumented and ordinary executions produce identical program results,
  traps, cleanup, and externally visible behavior.
- [ ] Merge identity and overflow behavior are deterministic and bounded while
  preserving authored/expanded/implementation origin categories.
- [ ] A commit with trailer `Beta-Stage: B10.3` is reachable from `HEAD`.

## B10.4 — Camp source debugger and typed inspector

Work:

- Project Waystone break/step/pause/snapshot facilities through Camp mappings to
  logical/physical frames, semantic types, scopes, values, conditions, authored
  and expanded declarations, and hidden implementation causes.

Tests:

- Debug overloads, generics, interfaces, closures, async/iterators, exceptions,
  conditions, native traps, cyclic values, moved breakpoints, and stale IDs.

Completion criteria:

- [ ] Camp breakpoints resolve to exact executable statements and pause with
  correct logical/physical frames, typed locals, scopes, and source origins.
- [ ] Inspection is bounded, cycle-safe, generation/stop-scoped, and never
  exposes hidden implementation artifacts as Camp declarations.
- [ ] Every operation after resume or incompatible generation change returns the
  specified stale identity diagnostic.
- [ ] A commit with trailer `Beta-Stage: B10.4` is reachable from `HEAD`.

## B10.5 — Read-only evaluation and compatible edit-run

Work:

- Bind and execute bounded side-effect-free expressions in a stopped context;
  reject calls/writes/unsupported operations. Recompile invalidated bodies and
  replace compatible generations; require restart for incompatible changes.

Tests:

- Evaluate typed expressions and reject effects; edit private bodies and reject
  signature/layout/expansion/capture/import/availability incompatibilities.

Completion criteria:

- [ ] Pure expressions return exact typed values within resource limits while
  every side-effecting/unsupported form fails before execution.
- [ ] Compatible body edits update subsequent calls without recreating the
  runtime and invalidate only their semantic/lowering closure.
- [ ] Incompatible edits report restart-required before mutating the active
  generation.
- [ ] A commit with trailer `Beta-Stage: B10.5` is reachable from `HEAD`.

## B10.6 — DAP adapter and rich inspector client

Work:

- Map Camp debug sessions to supported DAP launch, breakpoints, threads, stack,
  scopes, variables, stepping, pause/continue, exception, evaluation,
  disassembly, restart, and compatible-reload operations.

Tests:

- Run protocol transcripts for supported operations, paging/truncation, traps,
  async contexts, stale references, cancellation, and three-host execution.

Completion criteria:

- [ ] A standard client launches, breaks, inspects, steps, reloads a compatible
  edit, and terminates with exact expected events.
- [ ] Unsupported attach/effectful evaluation features are not advertised and
  return explicit errors if requested.
- [ ] The adapter imports only public Camp debug services and adds no Waystone-
  private or language-analysis implementation.
- [ ] A commit with trailer `Beta-Stage: B10.6` is reachable from `HEAD`.

## B10.7 — Extension-owned AOT contracts

Work:

- Freeze logical AOT request, target-selected plan, legalization result,
  relocatable object, archive/shared/executable plans, tool descriptions,
  diagnostics, progress, cancellation, artifact sinks, and extension ownership.
- Activate the AOT contracts behind B7.7's `--import`, `--link`, and
  `--framework` placeholders. A plain shared-library import applies to dynamic
  AOT without requiring a separately supplied import library; `--link` remains
  unnamed raw linker input and interpreter `@import` metadata is ignored.
- Freeze and name the build-operation predicate that can exclude an import from
  AOT. Preserve the B7 placeholder's explicitly unnamed/TBD status until this
  request model is frozen.

Tests:

- Use mock and built-in extensions for valid, unsupported, malformed,
  conflicting, cancelled, streaming, and deterministic planning cases.

Completion criteria:

- [ ] Core WIR/Camp APIs contain no concrete object-format, assembler, linker,
  SDK, sysroot, or platform-command policy.
- [ ] Extensions declare complete requirements/tools/outputs before writes and
  unsupported combinations fail without partial publication.
- [ ] Plans/results are deterministic, bounded, cancellable, and preserve WIR
  and source provenance in diagnostics.
- [ ] A commit with trailer `Beta-Stage: B10.7` is reachable from `HEAD`.

## B10.8 — Shared native lowering and legalization

Work:

- Lower verified materialized WIR to a compact target-neutral native function
  representation, then apply extension-selected ABI/instruction legalization,
  calls, frames, unwind/cleanup, constants, relocations, and debug records.
- Keep per-function memory bounded and discardable.

Tests:

- Differentially execute every supported operation family in interpreter and
  native forms, including errors, lifetimes, callbacks, async/iterator state,
  and allocation failure.

Completion criteria:

- [ ] Every reachable verified WIR operation is lowered or receives a precise
  pre-publication unsupported-target diagnostic.
- [ ] Interpreter/native results, traps, cleanup, imports, and ABI-visible values
  agree for the complete legalization corpus.
- [ ] Function-at-a-time peak memory and deterministic output meet declared
  bounds independent of whole-program materialized-image retention.
- [ ] A commit with trailer `Beta-Stage: B10.8` is reachable from `HEAD`.

## B10.9 — COFF objects and Windows linking

Work:

- Implement extension-owned x86/x64 COFF sections, symbols, relocations,
  imports/exports, COMDAT/dead-strip behavior, unwind/debug data as selected,
  response files, MSVC/LLVM-compatible tool planning, and subsystem handling.
- Complete Windows AOT behavior for `--import` and `--link`. A selected DLL
  import generates the required COFF import artifact or typed loader bridge and
  deployment record without requiring the user to provide an import `.lib`;
  each `--link` value is passed as an unnamed raw linker input.

Tests:

- Inspect, link, and run console/GUI executable, static/shared library, long
  command, callback, FFI, duplicate/missing-symbol, and unwind fixtures.

Completion criteria:

- [ ] Produced objects pass independent inspection and selected linker/toolchain
  validation on Windows x86/x64.
- [ ] Executable/static/shared artifacts run/call correctly with exact import,
  export, relocation, initialization, and supported unwind behavior.
- [ ] A DLL-only `--import` fixture builds and runs without a user-supplied
  import library, while an explicit raw `.lib` fixture links through `--link`.
- [ ] Failures/cancellation are diagnostic, deterministic, and atomic.
- [ ] A commit with trailer `Beta-Stage: B10.9` is reachable from `HEAD`.

## B10.10 — ELF32/ELF64 objects and Linux linking

Work:

- Implement extension-owned x86/x64 ELF sections, symbols, relocations, PIC,
  visibility, dynamic/static linking, glibc/musl selection, dead stripping,
  unwind/debug data as selected, and deterministic tool plans.
- Complete Linux AOT behavior for selected shared-library `--import` values and
  raw `--link` inputs, including runtime lookup/deployment metadata and exact
  loader search policy.

Tests:

- Inspect, link, and run executable/static/shared artifacts across declared
  x86/x64 glibc/musl lanes, including FFI, callbacks, failures, and long plans.

Completion criteria:

- [ ] Objects pass independent ELF inspection and declared linker/toolchain
  validation for every enabled Linux architecture/SYSABI lane.
- [ ] Executable/static/shared results match interpreter behavior and exact
  symbol/relocation/visibility/initialization expectations.
- [ ] Shared-library imports and raw archive/shared-link inputs obey their
  distinct CLI contracts without interpreting `@import` as linker metadata.
- [ ] Unsupported combinations fail before publication with actionable target
  and tool provenance.
- [ ] A commit with trailer `Beta-Stage: B10.10` is reachable from `HEAD`.

## B10.11 — Mach-O x64/arm64 objects and macOS linking

Work:

- Implement extension-owned x64/arm64 Mach-O sections, symbols, relocations,
  visibility, dead stripping, unwind/debug data as selected, SDK/tool discovery,
  and deterministic executable/static/shared link plans.
- Complete macOS dynamic-library `--import`, raw `--link`, and `--framework`
  behavior. Framework providers participate in interpreted symbol resolution
  and native framework link/deployment planning.

Tests:

- Inspect, link, and run artifacts on both declared macOS models with FFI,
  callbacks, initialization, failures, and architecture mismatches.

Completion criteria:

- [ ] Objects pass independent Mach-O inspection and declared Apple toolchain
  validation on x64 and arm64.
- [ ] Executable/static/shared results match interpreter and exact symbol,
  relocation, initialization, and supported unwind behavior.
- [ ] Selected dylib and framework fixtures bind under interpretation and AOT;
  framework lookup, link identity, and deployment behavior are deterministic.
- [ ] SDK/tool/architecture failures occur before publication with complete
  provenance.
- [ ] A commit with trailer `Beta-Stage: B10.11` is reachable from `HEAD`.

## B10.12 — musl and WASI target levels

Moved from B8.10 (owner decision 2026-11-17).

Entry: the bootstrap provides a musl target and the shared library carries
musl bindings.

Work:

- musl: bind the musl alternative, materialize the library for the musl target,
  build the beta compiler for musl with the bootstrap's musl target, and run
  the library suite through beta on a musl lane.
- WASI: bind the WASI alternative and materialize the library for the WASI
  target. Executing WASI artifacts belongs to B10.13.

Tests:

- Target-selection and materialization checks for both targets from a primary
  host, and the complete library suite on the musl lane.

Completion criteria:

- [ ] The musl alternative binds, verifies, and materializes, and the complete
  library suite passes through beta on the musl lane with the bootstrap's
  totals for that lane.
- [ ] The WASI alternative binds, verifies, and materializes with only its own
  imports, and its execution qualification is recorded in B0 against B10.13.
- [ ] Neither target is described as supported beyond the level proven here.
- [ ] A commit with trailer `Beta-Stage: B10.12` is reachable from `HEAD`.

## B10.13 — WASI artifact support

Work:

- Implement the selected WASI object/module/package path, imports/exports,
  memory/table conventions, capability constraints, tool integration, and
  manifest records without overstating unsupported host facilities.

Tests:

- Validate and execute claimed WASI artifacts under the selected runtime and
  reject unsupported extern/stdlib/capability combinations.

Completion criteria:

- [ ] Every advertised WASI artifact validates and executes exact portable
  fixtures under the pinned environment.
- [ ] Unsupported capabilities are represented/diagnosed truthfully before
  publication.
- [ ] WASI manifests and portable metadata retain correct target and dependency
  identities.
- [ ] A commit with trailer `Beta-Stage: B10.13` is reachable from `HEAD`.

## B10.14 — Native multi-input closure, libraries, and companions

Work:

- Compose WIR/native objects, static/shared/system libraries, exports,
  initialization, dead stripping, and extension-owned link options. Emit a
  target-agnostic metadata-only companion WIR and identity-bound manifest for
  native libraries.

Tests:

- Build diamond/mixed graphs; verify init order, long plans, duplicate/missing/
  incompatible inputs, companion equivalence, and corrupt/mismatched identities.

Completion criteria:

- [ ] Mixed graphs resolve and initialize deterministically, prune inactive
  inputs, and report exact provider/consumer provenance on failure.
- [ ] Every native library has a verified metadata-only companion and manifest
  exposing the complete source-equivalent Camp API/docs/conditions.
- [ ] Corrupt or mismatched native/metadata/manifest/target components fail
  before consumer link.
- [ ] A commit with trailer `Beta-Stage: B10.14` is reachable from `HEAD`.

## B10.15 — Camp native build/publication and no-C packaging

Work:

- Add Camp API/CLI executable/static/shared artifact requests, extension/target
  selection, dependency closure, plans/manifests, atomic sinks, reproducibility,
  and normal static Waystone runtime integration without a C compiler.
- Complete captured native callback contexts over B7.8 FFI/import lowering and
  B7.12 lambda contexts, including exact ownership and teardown after native
  return. B8N supplies the interpreter's call stubs, trampolines, and native
  thread entry; this stage adds captured contexts and their ownership.

Tests:

- Compare API/CLI plans and artifacts, cancellation/failure atomicity,
  reproducible clean builds, installed execution, and explicit bootstrap modes.
- Import a Camp-built shared library from interpreted code: extern calls with
  `thrown` slots, and Camp callbacks invoked by native code whose cleanup runs
  once and whose errors reach the caller's slot.

Completion criteria:

- [ ] API and CLI produce identical plans/artifacts/manifests for every enabled
  kind and target.
- [ ] Normal supported publication uses object or approved assembly paths and
  never invokes a C compiler; explicit generated-C bootstrap remains labeled.
- [ ] Clean builds are reproducible under documented normalization and failed or
  cancelled builds publish no named output.
- [ ] Extern calls with `thrown` slots and native-invoked callbacks over a
  Camp-built shared library deliver errors and run cleanup exactly once, in the
  interpreter and in the native form.
- [ ] A commit with trailer `Beta-Stage: B10.15` is reachable from `HEAD`.

## B10.16 — Generated C declarations and static Waystone embedding

Work:

- Generate C declarations/docs from natural Camp WIR metadata for handles,
  values, enums, callbacks, allocators/streams, and calling layouts. Freeze and
  package the small static Waystone runtime ABI used by foreign embedders.

Tests:

- Compile C consumers, inspect layouts/symbols, exercise compiler operations,
  callbacks/ownership/errors, and run a standalone runtime embedder on all hosts.

Completion criteria:

- [ ] Generated declarations are reproducible and have no hand-maintained
  duplicate API surface.
- [ ] C consumers and the static runtime embedder pass ownership/layout/callback/
  build/run/debug scenarios on Windows, macOS, and Linux.
- [ ] API changes produce exact corresponding generated declaration and
  compatibility-check changes.
- [ ] A commit with trailer `Beta-Stage: B10.16` is reachable from `HEAD`.

## B10.17 — GC-friendly C# wrapper

Work:

- Generate/implement a thin SafeHandle-style wrapper with parent retention,
  spans/streams, async cancellation, exceptional native failures, diagnostic
  program failures, optional disposal, and correct native memory pressure.

Tests:

- Exercise compiler/LSP/run/debug, GC-only and deterministic reclamation, early
  parent collection, callbacks, cancellation, layouts, and finalizer stress.

Completion criteria:

- [ ] Ordinary samples require no user-written disposal and all native handles
  reach zero after forced collection/finalization.
- [ ] Disposal, invalid source, native failure, ownership, callback, and memory-
  pressure behaviors match the documented wrapper contract.
- [ ] ABI/layout/callback tests pass on supported Windows, macOS, and Linux
  runtimes.
- [ ] A commit with trailer `Beta-Stage: B10.17` is reachable from `HEAD`.

## B10.18 — Basic legacy IDE and legacy resource profiles

Work:

- Complete the compact protocol-neutral legacy IDE service and tune straight
  compilation for flat 32-bit models, slow storage/CPU, optional mapping,
  bounded tables, streaming outputs, and pressure fallback.

Tests:

- Run the legacy driver plus small/medium corpora under the approved 64/128/256
  MB and era-equivalent profiles, recording time, peak memory, I/O, and results.

Completion criteria:

- [ ] The legacy service supports its approved edit/diagnostic/outline/
  definition/reference/hover/signature/limited-completion surface within the
  `IDE_BASIC` budget without full-LSP indexes.
- [ ] `BATCH_LEGACY` corpora meet approved numeric time/memory profiles with a
  working no-mapping buffered path and 32-bit-or-smaller IDs.
- [ ] Unsupported historical environments/features are stated truthfully rather
  than inferred from modern-host success.
- [ ] A commit with trailer `Beta-Stage: B10.18` is reachable from `HEAD`.

## B10.19 — Production CLI and v1 compiler API/ABI freeze

Work:

- Finalize compiler service objects, IDs, statuses, lifetimes, allocators,
  streams, threading/cancellation, compatibility, and caller docs. Complete the
  Camp CLI for all approved commands, text/JSON streams, response files, exit
  codes, budgets, profiles, and cancellation as a thin client.
- Remove every B7.7 incomplete marker for an option whose owning stage is
  complete, and verify final help for conditional arguments, argument-file
  pre-pass rules, imports, links, frameworks, references, packages, and source
  includes.

Tests:

- Run API/ABI snapshots, ownership/compatibility lint, CLI/API parity, response
  files, malformed inputs, documentation examples, and generated consumer tests.

Completion criteria:

- [ ] The v1 inventory maps every operation to ownership, thread safety,
  cancellation, failure, compatibility, and documentation semantics.
- [ ] ABI snapshots contain no leaked private/unre-exported types, duplicate C
  layer, or IDs wider than 32 bits; the compatibility checker recognizes exact
  breaking/additive fixtures.
- [ ] Every CLI command maps to named public APIs and passes stable output/exit/
  response-file/documentation goldens on all three hosts.
- [ ] A commit with trailer `Beta-Stage: B10.19` is reachable from `HEAD`.

## B10.20 — Concurrency, cancellation, hostile input, and artifact atomicity

Work:

- Harden multi-workspace/snapshot scheduling, cache pressure, callback
  reentrancy, shutdown, malformed source/build/package/WIR/metadata/extensions,
  allocation failure, cancellation races, diagnostic limits, and recovery.

Tests:

- Run bounded fuzz/property/race/allocation/cancellation/create-destroy corpora
  and a known-good request after every recoverable failure class.

Completion criteria:

- [ ] Malformed/fuzz corpora terminate within limits without crash, hang,
  corruption, or unsafe publication.
- [ ] Concurrent/cancelled work produces deterministic complete snapshots or
  preserves the prior snapshot, with no starvation beyond the scheduler bound.
- [ ] The same service succeeds on a known-good project after every recoverable
  failure fixture.
- [ ] A commit with trailer `Beta-Stage: B10.20` is reachable from `HEAD`.

## B10.21 — Advanced-product matrix and refactoring gate

Work:

- Close package publication, coverage/debug/DAP, AOT/native targets, foreign
  clients, legacy resources, API/CLI, concurrency, documentation, performance,
  and debt/refactoring qualification before bootstrap.

Tests:

- Run only the required B10 and affected downstream matrices on primary hosts
  and declared architecture/SYSABI lanes, including interpreter/native
  differential and consumer installation scenarios.

Completion criteria:

- [ ] Every enabled native target passes object inspection, link, execution,
  interpreter differential, companion consumption, and atomic publication.
- [ ] Package, debug/DAP, C/C#, CLI, legacy, and API compatibility matrices pass
  at their declared platform/resource support levels.
- [ ] Public docs/comments/READMEs and generated examples are current; measured
  startup/build/run/debug/native/resource baselines have no unexplained
  regression.
- [ ] The B10 debt register has no gate blocker and every accepted gate-scoped
  refactor has tests.
- [ ] A commit with trailer `Beta-Stage: B10.21` is reachable from `HEAD`.

## Segment gate and hands-on result

B11 may start only after every B10 criterion and its B0 box are checked. A
developer can publish/restore portable packages, collect coverage, debug through
direct APIs or DAP, create supported native artifacts without a C compiler, and
call the compiler through natural Camp exports, generated C declarations, and
the managed wrapper. These are full-product capabilities layered on the already
usable B9 toolchain rather than prerequisites for ordinary development.
