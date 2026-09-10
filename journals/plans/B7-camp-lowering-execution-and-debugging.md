# B7. Complete Camp Lowering, Interpreted Execution, and Portable WIR

Status: implementation segment 7 of 11  
Depends on: B6  
Canonical references: compiler Sections 8, 10–14, and 16–18; Waystone Sections 6 and 10–12  
Design clarification: `camp-visible-expansion-and-lowering-report.md`

## Segment outcome

Complete Camp's authored-plus-expanded semantic declaration graph and lower
every semantically valid executable Camp construct to verified target-agnostic
WIR that runs through the built-in Waystone interpreter. Complete `campc build`
and `campc run`, including a real stdlib-backed Hello World. Preserve complete
source/semantic/expansion/lowering provenance for later coverage and debugging,
but do not place testing, coverage, debugging, DAP, or AOT on this segment's
critical path. The compiler remains a thin orchestrator over Waystone execution
and makes no sandbox promise.

## Entry requirements

- B6 supplies complete authored semantic snapshots, incremental query
  infrastructure, Camp metadata emission, packages, and runtime/debug readiness.
- B4 supplies verified persistent runtime/debug facilities.
- B7.1 corrects the visible-expansion classification gap discovered after B6;
  B6's completed ledger remains historical and is not reopened.

## Segment invariants

- A compiler-created declaration that Camp can name or call is a real semantic
  declaration. It coexists with the authored declaration, enters lookup and
  collision checking before body binding, and retains a stable `SymbolId` and
  origin chain.
- Declaration origin, Camp addressability, ABI addressability, visibility,
  availability, serialization, and collision domains are independent facts.
  No pass infers one merely from another or from the word `generated`.
- B7 lowering consumes the completed semantic graph. It may add
  implementation-only frames, contexts, adapters, temporaries, and WIR entities,
  but it never invents a Camp-addressable identity or resolves a source
  collision for the first time.
- `camp.api` is a projection of the semantic graph. An API/package consumer must
  reconstruct the same addressable expanded declarations and identities as a
  source consumer through explicit rows or a schema-versioned deterministic
  expansion recipe.
- `camp.wir-map` maps authored and expanded semantic IDs to WIR. An
  implementation-only artifact maps to its cause without becoming a fake Camp
  declaration.
- All maintained tests are Camp `@test` tests. A process-boundary CLI smoke may
  run outside `@test` only with a recorded justification explaining why command
  parsing, process exit status, or OS stream behavior cannot be exercised through
  the ordinary Camp test surface.

## Reorganization map

Completed B7.1–B7.4 remain unchanged. The former unfinished B7.5 is split into
seven independently executable lowering stages. Former test execution moves to
B8; coverage and Camp debugging move to B10.

| Revised stage | Relationship to the former plan |
|---|---|
| B7.1 | New visible-expansion correction required before lowering |
| B7.2 | Former B7.1 plus the minimum executable scalar WIR slice |
| B7.3 | New basic `campc build`/`run` vertical slice, deliberately between former B7.1 and B7.2 |
| B7.4 | Completion of former B7.2 core lowering |
| B7.5–B7.11 | Split object/lifecycle, dispatch, generic, error, closure, iterator, and async lowering |
| B7.12 | Former conditional target-agnostic WIR stage |
| B7.13 | Ordinary extern/FFI portion of the former extern/atomic stage; atomics move to B8 |
| B7.14 | Former complete compile/materialize/run stage plus the real Hello World slice |
| B7.15 | Complete-language execution and portable-WIR gate |

## B7.1 — Visible declaration expansion and semantic-graph conformance

Work:

- Replace the source/generated binary assumption with explicit immutable
  contracts for declaration origin, Camp/ABI addressability, semantic view,
  visibility, normalized availability, serialization/reconstruction, collision
  domains, and source provenance. Keep all IDs 32-bit or smaller.
- Refactor `camp-expansion` by feature: shared naming/collision keys, expanded
  values and parameters, iterators/generators, lifecycle/retained allocator,
  interfaces/virtual dispatch, generic capability transport, and export/API
  projections. Keep helpers file-private unless used across files.
- Create Camp-addressable expansion skeletons before body binding and merge them
  into `camp-symbols`. Complete private body-dependent layout later without
  changing the skeleton identity.
- Centralize every predetermined source/member/component/native name used by
  binding, collision checking, metadata, API reconstruction, lowering maps, and
  later emission. Diagnose collisions; never choose an alternate generated name.
- Classify expanded components and ABI helpers separately from implementation-
  only lambda, async, postpone, temporary carrier, receiver-adapter, cleanup,
  test-harness, and coverage machinery.
- Remove the placeholder `$iterNext`, `$asyncResume`, and `$prepSize` semantic
  declarations. Iterator members follow the generated state contract; async
  resume helpers remain implementation-only; prep lowering calls the same prep
  declaration twice and creates no synthetic prep-size callable.
- Extend `camp.api`, semantic metadata, packages, and `camp.wir-map` schemas or
  versioned reconstruction records so source and compiled dependencies expose
  equivalent expanded semantic graphs.

Tests:

- Add exact positive lookup/direct-call, negative lookup, collision, visibility,
  namespace, containing-type, configuration, generic, metadata, API/package
  reconstruction, and origin tests across every expansion family identified in
  `camp-visible-expansion-and-lowering-report.md`.
- Include `struct iter`/`class iter` generated types and `next` calls, a
  `getItemsIter_next` out-of-scope extension collision, `get<Interface>()`,
  generated `create()`/`destroy()`, readable retained `this.allocator`, overload
  selector callable names, expanded components, fixed-array non-expansion,
  namespace/`@symbol` non-aliasing, and negative lambda/async/shadow-helper lookup.
- Compare clean and incremental graphs and source-versus-`camp.api`/package
  consumers by actual declaration records, lookup results, diagnostics, and
  identities rather than hashes alone.

Completion criteria:

- [x] The semantic declaration contract represents origin, addressability,
  visibility, availability, serialization, collision domains, and provenance
  independently with 32-bit-or-smaller stable IDs.
- [x] Every documented Camp-addressable expansion is present before body binding
  and explicit calls resolve the same `SymbolId` used by property, interface,
  lifecycle, iterator, or other language sugar.
- [x] Predetermined generated names collide exactly with authored declarations,
  type members, extensions, expanded components, effective native symbols, and
  active configured variants; no conflict is silently renamed.
- [x] ABI-only and implementation-only artifacts fail ordinary Camp lookup while
  retaining the ABI identities or origin mappings required by their category.
- [x] Source and compiled-API/package consumers produce equivalent expanded
  declarations, lookup, diagnostics, and visibility under the same schema and
  configuration.
- [x] Binding, metadata, API reconstruction, lowering maps, and emission consume
  one naming service; `$iterNext`, `$asyncResume`, and `$prepSize` are absent from
  the semantic declaration model.
- [x] Clean and incremental expansion results are structurally equivalent, and
  an equivalent recomputed expansion result preserves downstream reuse.
- [x] A commit with trailer `Beta-Stage: B7.1` is reachable from `HEAD`.

## B7.2 — Lowering IR, provenance, and first executable WIR slice

Work:

- Define a compact, shardable Camp lowering IR with explicit values/blocks,
  cleanup/exception regions, semantic IDs, origin chains, and deterministic
  test-only serialization.
- Lower one requested body at a time and retain mappings required by diagnostics,
  metadata, execution, and debugging.
- Implement an end-to-end scalar subset sufficient for a small program:
  `void`/`bool`/integer constants and values, parameters and locals, loads/stores,
  arithmetic/comparison, direct calls, blocks, `if`, `while`, and returns.
- Emit and verify in-memory portable WIR fragments/modules for that subset,
  materialize them for the host, and execute them through existing Waystone APIs.
  Do not add CLI commands in this stage.

Tests:

- Cover lowering-IR validation, control flow, temporaries, invalid semantic input,
  deterministic serialization, demand-driven body lowering, WIR verification,
  materialization, execution results, and source/semantic/WIR provenance.
- Execute the canonical `twice(21)` program through direct Camp APIs and prove it
  returns 42 without C generation, a subprocess, WIRS conversion, or a mandatory
  serialize/reread round trip.

Completion criteria:

- [x] The lowering IR has approved fixtures for its complete schema, rejects
  malformed CFG/value/cleanup records with stable codes, and can represent every
  bound category without requiring language-visible names to be added later.
- [x] The scalar subset maps to documented verified WIR sequences and executes
  exact interpreter results, including the canonical result 42.
- [x] Every executable instruction in the subset maps through WIR and lowering
  records to an authored or expanded `SymbolId` and source origin.
- [x] Repeated lowering produces byte-identical canonical snapshots independent
  of worker count.
- [x] Requesting one body does not lower unrelated bodies, as proved by the
  committed demand trace.
- [x] Emitted record/local IDs remain within 32 bits and failed verification or
  overflow publishes no partial fragment/module.
- [x] A commit with trailer `Beta-Stage: B7.2` is reachable from `HEAD`.

## B7.3 — Basic `campc build` and `campc run`

Work:

- Expose the B7.2 vertical slice through the existing service and `camp-cli` as
  stable `campc build` and `campc run` commands. Do not introduce a separate
  installed `build-wir` command.
- `campc build -o OUTPUT.wir PROJECT.campbuild` opens the existing project graph,
  compiles and diagnoses it, and atomically writes a verified target-agnostic
  package WIR artifact. It does not restore packages implicitly.
- `campc run PROJECT.campbuild` compiles in memory, selects/materializes the host
  target, runs a supported entry point in a persistent Waystone session, streams
  program output, and returns a stable process exit status. The initial supported
  entry point is `int main()`; later stages extend arguments and language coverage
  without changing the command contract.
- Reuse the existing argument/build-directive/`.campbuild` syntax parser and the
  same service APIs available to non-CLI Camp callers. Accept repeatable
  `--waystone-extension`, symbolic `-d`/`-c`, cancellation, and ordinary compiler
  resource/profile options already defined by the CLI architecture.
- Document the intentionally small language subset available at this milestone
  and report a stable unsupported-lowering diagnostic rather than crashing or
  emitting partial output.

Tests:

- Test command planning, option parsing, diagnostics, output ownership, atomic
  artifact writes, host selection, execution events, and exit-code mapping in
  Camp `@test` tests over the CLI adapter/service boundary.
- Add only the minimum process-boundary smoke needed to prove the installed
  executable receives OS arguments and returns OS exit/stdout/stderr correctly;
  record that boundary as the special justification for a non-`@test` check.

Completion criteria:

- [x] `campc build` writes a verified portable WIR artifact for the B7.2 subset;
  failure leaves no new or partially replaced output.
- [x] `campc run` executes the same project in memory and returns 42 for the
  canonical program with documented stdout/stderr and compiler/program exit-code
  behavior.
- [x] Direct API, CLI build artifact, and CLI run resolve the same project,
  semantic identities, diagnostics, portable WIR, host target, and result.
- [x] Both commands use `BATCH_LEGACY`, perform no implicit restore, accept the
  defined catalog/configuration options, and invoke no alpha compiler, C compiler,
  external Waystone process, WIRS conversion, or mandatory serialization loop.
- [x] Unsupported language operations fail with stable source diagnostics before
  artifact publication or execution-session mutation.
- [x] CLI behavior is covered primarily by Camp `@test`; every retained external
  process check has a concise boundary justification.
- [x] A commit with trailer `Beta-Stage: B7.3` is reachable from `HEAD`.

## B7.4 — Complete core value, control, and memory lowering

Work:

- Complete primitives, opaque 64-bit values, aggregates, pointers, locals,
  loads/stores, arithmetic, conversions, direct/indirect calls, returns,
  branches, selection, storage duration, and core access operations.
- Obtain target-sensitive representation and conversions from context queries.
- Extend `campc build` and `campc run` automatically as operations become
  supported; preserve the B7.3 command/API/diagnostic contract.

Tests:

- Differentially execute core fixtures and verify emitted WIR on every target
  model that can be bound.

Completion criteria:

- [x] Each core semantic operation maps to a documented WIR sequence and passes
  verifier plus interpreter result goldens.
- [x] Opaque `int64`/`uint64` copy/pass/return works without `HAS_INT64`; reachable
  unsupported arithmetic is diagnosed before execution.
- [x] No lowering rule hard-codes a third-party typespec/callspec conversion.
- [x] Property, index, range, and callable syntax lower through their already-
  resolved declaration IDs and create no synthetic accessor declarations.
- [x] Emitted record and local IDs remain within 32 bits; overflow fixtures fail
  before partial WIR publication.
- [x] A commit with trailer `Beta-Stage: B7.4` is reachable from `HEAD`.

## B7.5 — Aggregate/object storage and lifecycle lowering

Work:

- Lower structs, classes, escaped classes, arrays, optionals, fields, target-
  selected layouts, storage duration, construction/destruction, prepared
  returns, fixed-copy restrictions, and applicable runtime attributes.
- Implement the B7.1 authored-plus-expanded declarations using their existing
  semantic IDs. Add only implementation-only storage/layout/temporary records.
- Lower omitted prep arguments as two calls through the same resolved prep
  declaration and captured invocation state; create no synthetic overload or
  prep-size callable.

Tests:

- Execute nested value/reference object, array/optional, constructor/destructor,
  prep, escaped ownership, and fixed-copy fixtures with allocation accounting.
- Prove direct and sugared lifecycle calls reach the same implementation and
  semantic origin.

Completion criteria:

- [x] Object/aggregate layouts match B6 target-layout fixtures and field,
  array, optional, construction, and destruction operations execute exactly.
- [x] Prepared-return omission evaluates invocation state once and performs two
  calls through the same prep declaration with no prep-size symbol.
- [x] Direct and sugared construction/destruction use the B7.1 `SymbolId`;
  lowering creates no Camp-addressable WIR-only declaration.
- [x] Escaped-class lifetime and fixed-struct non-copy semantics introduce no
  untracked implicit copy in lowering test snapshots.
- [x] Success and construction-failure paths release every owned allocation
  exactly once and retain complete `camp.wir-map` provenance.
- [x] A commit with trailer `Beta-Stage: B7.5` is reachable from `HEAD`.

## B7.6 — Dispatch, callable values, and runtime types

Work:

- Lower interfaces, implementation/virtual dispatch, interface conversion,
  delegates and callable contexts, runtime casts/type operations, and B7.1
  addressable expansion implementations through their existing semantic IDs.
- Add only explicitly hidden thunks/adapters required by ABI or implementation.

Tests:

- Execute reference/value interface, virtual, delegate, indirect-call, runtime
  type, and direct-versus-sugared expansion fixtures with origin checks.

Completion criteria:

- [x] Interface/virtual dispatch and conversion return exact results for value
  and reference receivers and use target-provided layouts/callspecs.
- [x] Delegates preserve context lifetime, checked-error shape, and exact direct/
  indirect invocation behavior.
- [x] Direct generated calls and their language sugar resolve the same B7.1
  `SymbolId`; hidden adapters remain absent from Camp lookup.
- [x] Runtime type operations and every hidden thunk retain deterministic source,
  semantic, expansion, and implementation provenance.
- [x] A commit with trailer `Beta-Stage: B7.6` is reachable from `HEAD`.

## B7.7 — Generics and capabilities

Work:

- Lower generic functions/types, capability transport, reference/value
  instantiations, erased layout facts, interface constraints, specialization/
  sharing identity, and generic expanded declarations.

Tests:

- Execute nested generic/interface/delegate/object combinations, constraints,
  rejected capabilities, cross-module identity, and deterministic repetition.

Completion criteria:

- [ ] Reference and value instantiations execute exact results with every
  required capability and no inferred undeclared capability.
- [ ] Specialization/sharing follows one documented deterministic identity rule
  across source and compiled metadata consumers.
- [ ] Generic interface calls, layouts, lifecycle, and checked-error channels
  agree with non-generic equivalents.
- [ ] Resource limits reject expansion explosions before partial WIR publication.
- [ ] A commit with trailer `Beta-Stage: B7.7` is reachable from `HEAD`.

## B7.8 — Checked errors and exceptional cleanup

Work:

- Lower checked throw/catch/finally, postpone, returns/breaks/continues through
  cleanup regions, construction failure, and nested exceptional control using
  one cleanup/unwind representation reused by later state machines.

Tests:

- Execute every normal and exceptional edge in nested object, loop, call,
  construction, catch/rethrow, finally, and postpone fixtures.

Completion criteria:

- [ ] Every expected cleanup executes exactly once on success and all exceptional
  and control-transfer paths.
- [ ] Checked error values/signatures and catch selection preserve B6 semantics
  through WIR verification and execution.
- [ ] Return/break/continue and construction failure cannot bypass, duplicate, or
  reorder required cleanup.
- [ ] Cleanup/unwind records are deterministic, bounded, and suitable for reuse
  by closure, iterator, and async lowering.
- [ ] A commit with trailer `Beta-Stage: B7.8` is reachable from `HEAD`.

## B7.9 — Lambdas and closures

Work:

- Lower noncapturing and capturing lambdas, delegate/once targets, capture modes,
  owned hidden contexts, nested closures, receiver capture, checked errors, and
  context destruction using B7.6 callable representations and B7.8 cleanup.

Tests:

- Execute capture-by-value/reference/lifetime, nested/escaping/once, receiver,
  error, destruction, and forbidden stack/suspension escape cases.

Completion criteria:

- [ ] Every supported capture mode executes exact values and retains/releases
  context storage at the specified lifetime.
- [ ] Noncapturing/capturing and delegate/once forms use the correct callable
  representation with no unsafe implicit conversion.
- [ ] Lambda context/adapter declarations remain hidden from Camp lookup and map
  to their semantic cause in `camp.wir-map`.
- [ ] Error/unwind and destruction paths release captured ownership exactly once.
- [ ] A commit with trailer `Beta-Stage: B7.9` is reachable from `HEAD`.

## B7.10 — Synchronous iterators and generators

Work:

- Lower `struct iter`/`class iter`, generator suspension/state, visible generated
  iterator classes/methods, `foreach`, direct iterator calls, owned contexts,
  completion, and cleanup.

Tests:

- Execute direct and sugared iteration, nested loops, early exit, errors,
  destruction, value/reference yields, generics, and exhaustion/repeat behavior.

Completion criteria:

- [ ] Direct generated iterator calls and `foreach` use the same B7.1 symbols
  and return the same ordered values.
- [ ] Suspension, resumption, completion, early exit, and exceptional paths
  preserve state and execute cleanup exactly once.
- [ ] Visible iterator declarations remain addressable while hidden state fields/
  frames remain implementation-only with complete origin mappings.
- [ ] Iterator contexts obey scoped/escaped/generic ownership and allocation
  limits without retaining dead activations.
- [ ] A commit with trailer `Beta-Stage: B7.10` is reachable from `HEAD`.

## B7.11 — Async methods and async generators

Work:

- Lower async methods/generators to explicit owned state machines and resumers,
  including await/yield suspension, success/failure, cancellation, nested async
  calls, async iteration, cleanup, and logical call-chain provenance.

Tests:

- Execute immediate/deferred completion, multiple suspension points, errors,
  cancellation, nested calls, async iteration, captured ownership, and teardown.

Completion criteria:

- [ ] Async methods and generators produce exact results across every committed
  suspension/resumption/completion/failure/cancellation fixture.
- [ ] Owned contexts and captured values survive only required suspensions and
  execute cleanup exactly once on every terminal path.
- [ ] Async resumers/frames remain hidden implementation artifacts while logical
  call chains and source regions remain complete for later debugger/coverage use.
- [ ] No scoped/stack-backed value illegally crosses a suspension or yield.
- [ ] A commit with trailer `Beta-Stage: B7.11` is reachable from `HEAD`.

## B7.12 — Conditional and target-agnostic WIR emission

Work:

- Emit source-complete conditions, startup-evaluated constants, active/inactive
  code/imports/metadata, target-query-dependent operations, and package versus
  host-run profiles.
- Keep redistributable WIR target agnostic; make host WIR lightly optimized,
  debuggable, and temporary/in-memory.

Tests:

- Compile one conditional source once, bind/run it on multiple targets, compare
  retained package metadata and pruned host modules.

Completion criteria:

- [ ] One compilation emits a package WIR containing every conditional branch/
  declaration/import required by the committed target matrix.
- [ ] Host materialization prunes inactive code and imports while preserving
  exact debug mappings for active code.
- [ ] Package WIR never embeds one selected pointer layout or OS/SYSABI choice as
  universal metadata.
- [ ] Recompiling is unnecessary when binding the same package WIR to any
  supported configuration fixture.
- [ ] Addressable expanded declarations and collision results have the same
  availability predicates in source, `camp.api`, package WIR, and host views.
- [ ] A commit with trailer `Beta-Stage: B7.12` is reachable from `HEAD`.

## B7.13 — Ordinary externs and generic FFI lowering

Work:

- Lower ordinary extern declarations through Waystone callspecs, target-selected
  types/specs/conversions, imports, callbacks, return/error shapes, and
  configuration requirements. Atomic intrinsic recognition moves to B8 with its
  real stdlib callers.

Tests:

- Cover active/inactive externs, callbacks, selected ABI conversions, wrong
  signatures/specs/capabilities, native failures, and host-authority behavior.

Completion criteria:

- [ ] Ordinary `@symbol` externs remain external calls, use extension-provided
  conversions/callspecs, and do not gain source aliases from native spellings.
- [ ] Active extern/callback fixtures marshal arguments, results, checked errors,
  and lifetimes exactly under their selected ABI.
- [ ] Inactive guarded imports remain in portable WIR without requiring host
  resolution; wrong active shapes fail before publication/session mutation.
- [ ] Native calls are documented/tested as host-authority operations with no
  compiler sandbox or forced-suspension claim.
- [ ] A commit with trailer `Beta-Stage: B7.13` is reachable from `HEAD`.

## B7.14 — Complete compile, materialize, build, and run API/CLI

Work:

- Complete cancellable compile results, verified WIR artifacts,
  materialization, persistent runtime sessions, arguments/results/traps/events,
  and streamed output through natural Camp exports.
- Use allocators/buffers/streams for large artifacts and ordinary owning escaped
  facades over selectively shared internal immutable cores.
- Extend the already-shipped `campc build`/`run` path to the complete B7
  lowering surface, program arguments, retained artifacts, traps, cancellation,
  and output streaming without introducing a second implementation path.
- Land the smallest surviving slice of the final stdlib required for UTF-8
  literals and real console output; do not add a compiler-owned console shim.

Tests:

- Exercise compile/build/run repeatedly, invalid source/target, trap, cancel,
  arguments, output streams, retained artifacts, and a real Hello World.

Completion criteria:

- [ ] A Camp client and CLI compile and run the same memory source with identical
  result/diagnostic/trap records.
- [ ] Large WIR and output are streamed or allocator-owned; no public `prep`
  method returns them through stack storage.
- [ ] Cancelling compile or run returns a documented status and leaves the prior
  snapshot/session usable.
- [ ] Cooperative execution returns completed, trapped, yielded, paused, and
  cancelled events in their exact committed fixtures.
- [ ] Direct native file/console calls execute with host authority and API/docs
  contain no sandbox or managed-runtime characterization.
- [ ] Ordinary run passes in-memory fragments directly to materialization
  and runtime APIs with no Waystone subprocess, WIRS conversion, or mandatory
  serialize/reread round trip; role-mismatch fixtures reject package/module/
  session substitutions.
- [ ] `campc build`/`run` remain thin clients of those same APIs and preserve the
  command, artifact, diagnostics, and exit-code contract introduced in B7.3.
- [ ] A real beta program using `Console.writeLine("HELLO WORLD")` prints exactly
  that line plus the platform newline and returns zero through the interpreter.
- [ ] A commit with trailer `Beta-Stage: B7.14` is reachable from `HEAD`.

## B7.15 — Complete-language execution and portable-WIR gate

Work:

- Derive a complete executable-construct matrix from the canonical semantics and
  prove every valid construct has an implemented lowering/interpreter path.
- Audit build/run CLI/API parity, deterministic portable WIR, expanded-
  declaration identity, provenance, resources, public docs, performance, and
  debt. Implement every gate-blocking refactor before stdlib completion depends
  on this execution pipeline.

Tests:

- Run the complete generic lowering/execution matrix on the implementation host,
  deterministic target-agnostic package checks, source/API expanded-graph
  equivalence, persistent-session/low-memory tests, and only the targeted three-
  host interpreter/console/FFI smokes whose behavior is host-specific.

Completion criteria:

- [ ] The semantics-derived matrix contains no valid executable construct that
  returns an unsupported-lowering result; unavailable target capabilities use
  their specified diagnostics instead.
- [ ] CLI and direct API outputs agree for complete-language build/run fixtures,
  including arguments, results, traps, cancellation, output, and Hello World.
- [ ] Identical logical package inputs emit byte-identical portable WIR on the
  three producer hosts and contain no selected host facts or materialized role.
- [ ] Source and compiled-package consumers expose equivalent authored and
  Camp-addressable expanded declarations, collisions, diagnostics, metadata,
  lowering identities, and WIR mappings on all three hosts.
- [ ] Targeted macOS, Windows, and Linux interpreter/console/FFI smokes pass;
  generic unaffected upstream suites are not redundantly rerun.
- [ ] Public APIs have caller-oriented docs, module READMEs are current, and
  examples compile in CI.
- [ ] The B7 debt register has no gate blocker and records expansion, interpreter,
  mapping, incremental, CLI startup/build/run, and memory baselines.
- [ ] A commit with trailer `Beta-Stage: B7.15` is reachable from `HEAD`.

## Segment gate and hands-on result

B8 may start only after all B7 criteria and its B0 box are checked. Basic
`campc build` and `campc run` remain available from B7.3; B7.15 completes their
language/runtime coverage without replacing those command paths. This program:

```camp
export int main()
{
	Console.writeLine("HELLO WORLD");
	return 0;
}
```

must build and run with:

```sh
projects/camp-compiler/bin/campc build -o tmp/demo.wir tmp/demo.campbuild
projects/camp-compiler/bin/campc run tmp/demo.campbuild
```

The run prints exactly `HELLO WORLD` plus the platform newline and returns zero
through the built-in interpreter. The `.wir` is verified and target agnostic.
Runtime mappings preserve authored, Camp-addressable expansion, and hidden
implementation origin distinctions for later coverage/debugging without making
those products B7 prerequisites.
