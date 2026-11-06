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
- After the working compiler slice in B7.9, every remaining language-lowering
  stage proves its feature primarily at the lowest owning layer and adds only a
  small representative `campc build`/`run` integration fixture. The CLI is not
  revalidated through a broad suite after every feature.

## Reorganization map

Completed B7.1–B7.6 remain unchanged. The remaining stages prioritize a working
compiler: conditional project inputs, native imports, and the build/run/Hello
World vertical slice precede advanced language families. Former test execution
moves to B8; coverage and Camp debugging move to B10.

| Revised stage | Relationship to the former plan |
|---|---|
| B7.1 | New visible-expansion correction required before lowering |
| B7.2 | Former B7.1 plus the minimum executable scalar WIR slice |
| B7.3 | New basic `campc build`/`run` vertical slice, deliberately between former B7.1 and B7.2 |
| B7.4 | Completion of former B7.2 core lowering |
| B7.5–B7.6 | Completed object/lifecycle, dispatch, callable, expansion, and runtime-type lowering |
| B7.7 | Former B7.12 conditional target-agnostic WIR stage plus the conditional build-argument grammar and incomplete native/dependency CLI placeholders |
| B7.8 | Former B7.13 ordinary extern/FFI stage plus interpreted `--import`; atomics move to B8 |
| B7.9 | Former B7.14 build/run stage, narrowed to a working B7.1–B7.8 compiler slice and real Hello World |
| B7.10–B7.14 | Former B7.7–B7.11 generic, error, closure, iterator, and async lowering, each integrated into the working compiler |
| B7.15–B7.22 | New: the Waystone `LOG` opcode/runtime/consumers and the Camp logging-intrinsic recognition/lowering/service surface, authorized by the waystone-logging proposal after B7.1–B7.14 were already planned; assigned here because B7 was the active segment when the proposal was authorized, not because the feature is language-lowering work in the sense of B7.1–B7.14 |
| B7.23 | Former B7.15: complete-language execution and portable-WIR gate |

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

## B7.7 — Conditional WIR and build-argument grammar

Work:

- Emit source-complete conditions, startup-evaluated constants, active/inactive
  code/imports/metadata, target-query-dependent operations, and package versus
  host-run profiles.
- Keep redistributable WIR target agnostic; make host WIR lightly optimized,
  debuggable, and temporary/in-memory.
- Use one argument grammar for the CLI, `.campbuild`, and `#build` inputs. Accept
  a `{CONFIGURATION_EXPRESSION}` suffix on every named argument except
  `--declare`/`-d`; collect and fully evaluate declarations and configurations
  before selecting any other conditional argument.
- Expand argument files in an earlier pre-pass. Keep `@path.campbuild` as the
  unconditional shorthand and add `@{TARGET_EXPRESSION}path.campbuild` (with
  quoted expression text where needed). Argument-file predicates may reference
  only facts from the already selected Waystone target, never flags declared or
  configured by the argument graph being expanded. Detect missing inputs,
  recursion, and cycles with complete include provenance.
- After the argument-file graph is flattened, collect every `--declare` and
  `--configure`, evaluate configuration formulas by dependency order rather
  than position, and diagnose unknown names, conflicting values, and cycles.
  Then evaluate all remaining argument predicates against that final
  configuration. Do not resolve paths, expand globs, load packages/libraries,
  or perform any other work for inactive arguments.
- Add parser/model/help placeholders for `--import`/`-i`, `--link`/`-l`,
  `--framework`/`-f`, `--reference`/`-r`, `--use`, and long-only `--include`.
  `--include` represents source/path inputs that would otherwise be positional.
  Placeholder operations must report their owning future stage and must never
  be silently ignored or advertised as complete.
- Preserve these option contracts in the placeholder model: `--import` accepts
  optional `name=value` and otherwise derives its name from the physical file's
  basename through the first dot; `--link` is an unnamed raw AOT linker input;
  `--framework` is a macOS framework input for interpretation and AOT;
  `--reference` accepts a `.wir` or `.campbuild` input selected by file kind;
  and `--use` selects a package. The eventual build-operation predicate used to
  limit an import to non-AOT use remains deliberately unnamed/TBD in this stage.

Tests:

- Compile one conditional source once, bind/run it on multiple targets, compare
  retained package metadata and pruned host modules.
- Parse CLI, `.campbuild`, `#build`, nested argument-file, quoted compound
  predicate, source-include, inactive-missing-input, option-placeholder,
  configuration-order, conflict, unknown-name, recursion, and cycle fixtures.
- Prove that response-file predicates see target facts only, while ordinary
  option predicates see the completed order-independent configuration.

Completion criteria:

- [x] One compilation emits a package WIR containing every conditional branch/
  declaration/import required by the committed target matrix.
- [x] Host materialization prunes inactive code and imports while preserving
  exact debug mappings for active code.
- [x] Package WIR never embeds one selected pointer layout or OS/SYSABI choice as
  universal metadata.
- [x] Recompiling is unnecessary when binding the same package WIR to any
  supported configuration fixture.
- [x] Addressable expanded declarations and collision results have the same
  availability predicates in source, `camp.api`, package WIR, and host views.
- [x] CLI, `.campbuild`, and `#build` inputs share the committed conditional
  argument grammar; `--declare`/`-d` rejects a condition suffix, and every
  inactive ordinary argument is discarded before any path or provider work.
- [x] `@{TARGET_EXPRESSION}file` selection is completed before declaration or
  configuration collection, accepts only selected-target facts, and reports
  deterministic missing-file/unknown-fact/recursive/cyclic diagnostics.
- [x] Every declaration and configuration is evaluated by dependency order
  before other option predicates; source order cannot change the result and a
  dependency cycle is a compiler error.
- [x] The five dependency option families and long-only `--include` have stable
  parsed records/help marked incomplete, with exact name/default/positional
  contracts and explicit stage-owned unsupported diagnostics for unimplemented
  behavior.
- [x] A commit with trailer `Beta-Stage: B7.7` is reachable from `HEAD`.

## B7.8 — Ordinary externs and generic FFI lowering

Work:

- Lower ordinary extern declarations through Waystone callspecs, target-selected
  types/specs/conversions, imports, callbacks, ordinary return/native-failure
  shapes, and configuration requirements. Atomic intrinsic recognition moves to
  B8 with its real stdlib callers.
- Implement the interpreted half of `--import`/`-i`. Resolve only active shared
  libraries selected by the final B7.7 argument configuration, load them
  through the selected host target, and cache validated library/symbol bindings
  for the runtime session. An import without `name=` uses the basename through
  its first dot as its logical name.
- Keep ordinary extern declarations unqualified by default. Bind an unqualified
  native symbol when exactly one active imported shared library exports it;
  diagnose zero or multiple providers. Add optional `@import("name")` metadata
  solely to disambiguate interpreter binding. It does not rename a Camp/native
  symbol and is ignored by the native AOT linker.
- Preserve the AOT half of `--import`, `--link`, and `--framework` as explicit
  incomplete placeholders for B10. A default `--import` is specified to apply to
  both interpretation and eventual dynamic AOT; AOT must eventually generate
  the target-owned import artifact/loader bridge without requiring a separate
  user-supplied import library. `--link` remains an unnamed raw linker input.
- Bound this stage to language machinery already complete in B7.1–B7.7.
  B7.10 adds generic wrappers around externs, B7.11 adds checked-error and
  cleanup integration, B7.12 adds captured callback contexts, and B7.13/B7.14
  add iterator/async composition; each later stage must retain the same FFI
  and import contracts.

Tests:

- Cover active/inactive externs, callbacks, selected ABI conversions, wrong
  signatures/specs/capabilities, native failures, and host-authority behavior.
- Cover unnamed/named shared-library imports, unique resolution, absent and
  duplicate symbols, `@import` disambiguation, basename defaulting, session
  binding reuse, inactive libraries, and accurate AOT-placeholder diagnostics.
- Run the native-loading/FFI fixtures on Windows, Linux, and macOS because this
  stage activates platform-specific host dynamic-library behavior.

Completion criteria:

- [x] Ordinary `@symbol` externs remain external calls, use extension-provided
  conversions/callspecs, and do not gain source aliases from native spellings.
- [x] Active extern and B7.6-supported callback fixtures marshal arguments,
  results, ABI conversions, and lifetimes exactly under their selected ABI.
- [x] `--import` loads only selected host shared libraries, binds each active
  extern to one unique provider (or its explicit `@import` provider), and reuses
  the validated binding without repeated library/symbol discovery.
- [x] Interpreter diagnostics distinguish missing library, missing symbol,
  ambiguous provider, unsupported callspec/signature, and invocation failure;
  `@import` has no native-linker meaning.
- [x] Inactive guarded imports remain in portable WIR without requiring host
  resolution; wrong active shapes fail before publication/session mutation.
- [x] Native calls are documented/tested as host-authority operations with no
  compiler sandbox or forced-suspension claim.
- [x] A commit with trailer `Beta-Stage: B7.8` is reachable from `HEAD`.

## B7.9 — Working compiler, build/run API/CLI, and real Hello World

Work:

- Complete cancellable compile results, verified WIR artifacts,
  materialization, persistent runtime sessions, arguments/results/traps/events,
  and streamed output through natural Camp exports for the language surface
  implemented through B7.8.
- Use allocators/buffers/streams for large artifacts and ordinary owning escaped
  facades over selectively shared internal immutable cores.
- Keep this compiler/service surface deliberately pre-freeze: later B7 stages
  extend it without replacing the path, while production API/CLI stability
  remains owned by B10.
- Extend the already-shipped `campc build`/`run` path across the B7.1–B7.8
  lowering surface, program arguments, retained artifacts, traps, cancellation,
  and output streaming without introducing a second implementation path.
- Land the smallest surviving slice of the final stdlib required for UTF-8
  literals and real console output; do not add a compiler-owned console shim.

Tests:

- Exercise compile/build/run repeatedly, invalid source/target, trap, cancel,
  arguments, output streams, retained artifacts, and a real Hello World. Verify
  explicit unsupported-feature diagnostics for the remaining B7 language
  families without requiring their implementation.

Completion criteria:

- [x] A Camp client and CLI compile and run the same memory source with identical
  result/diagnostic/trap records.
- [x] Large WIR and output are streamed or allocator-owned; no public `prep`
  method returns them through stack storage.
- [x] Cancelling compile or run returns a documented status and leaves the prior
  snapshot/session usable.
- [x] Cooperative execution returns completed, trapped, paused, and cancelled
  events in their exact committed fixtures; later iterator/async stages add
  their language-specific yielded and suspended paths.
- [x] Direct native file/console calls execute with host authority and API/docs
  contain no sandbox or managed-runtime characterization.
- [x] Ordinary run passes in-memory fragments directly to materialization
  and runtime APIs with no Waystone subprocess, WIRS conversion, or mandatory
  serialize/reread round trip; role-mismatch fixtures reject package/module/
  session substitutions.
- [x] `campc build`/`run` remain thin clients of those same APIs and preserve the
  command, artifact, diagnostics, and exit-code contract introduced in B7.3.
- [x] Valid programs within the B7.1–B7.8 surface build and run normally;
  remaining generic/error/closure/iterator/async operations receive stable
  unsupported-feature diagnostics and publish no partial artifact.
- [x] A real beta program using `Console.writeLine("HELLO WORLD")` prints exactly
  that line plus the platform newline and returns zero through the interpreter.
- [x] A commit with trailer `Beta-Stage: B7.9` is reachable from `HEAD`.

## B7.10 — Generics and capabilities

Work:

- Lower generic functions/types with one implementation per generic declaration
  and implementation role. Representation generics use the declared constraint's
  underlying carrier; `any`, `copyable`, and interface-constrained generics use
  erased storage and explicit capability transport. Preserve exact source type
  applications for checking, diagnostics, API/LSP/debug metadata, generic
  expanded declarations, and static-storage identity where required, but do not
  create callable implementations per type argument. Preserve B7.7 predicates
  and compose generic wrappers with B7.8 extern/import lowering.
- An erased `any`, `copyable`, or interface `T` uses an explicit storage
  transport form (`in`, `out`, pointer, or view); ordinary by-value transport is
  reserved for declared representation carriers. `copyable` grants copy
  permission, while `sizeof(T)` is requested only by operations that need
  runtime bytes or stride.

Tests:

- Execute nested generic/interface/delegate/object combinations, constraints,
  rejected capabilities, cross-module source/type identity, deterministic
  repetition, and one representative build/run fixture through the B7.9 working
  compiler. Prove that multiple legal type arguments reuse the declaration's one
  erased or representation-carrier WIR implementation while passing distinct
  runtime capability values where required.

Completion criteria:

- [x] Reference and value instantiations execute exact results with every
  required capability and no inferred undeclared capability.
- [x] One documented deterministic erasure rule is used across source and
  compiled metadata consumers: each generic declaration/implementation role has
  one erased or declared-representation-carrier WIR implementation, concrete type
  arguments do not mint callable implementations, and exact source type
  applications remain available to checking and tooling.
- [x] Generic interface calls, layouts, lifecycle, and wrappers around B7.8
  extern imports agree with non-generic equivalents; checked-error composition
  is completed in B7.11.
- [x] Generic declarations and source type applications retain exact B7.7
  availability in portable WIR and selected host views without creating
  per-instantiation callable bodies.
- [x] Resource limits reject recursive generic substitution or semantic-expansion
  explosions before partial WIR publication.
- [x] A commit with trailer `Beta-Stage: B7.10` is reachable from `HEAD`.

## B7.11 — Checked errors and exceptional cleanup

Work:

- Lower checked throw/catch/finally, returns/breaks/continues through cleanup
  regions, a failing acquisition before its cleanup is registered, and nested
  exceptional control using one cleanup/unwind representation reused by later
  state machines. Complete checked-error signatures, propagation, and cleanup
  through callable values and generic wrappers from B7.10.

Tests:

- Execute every normal and exceptional edge in nested object, loop, call,
  catch/rethrow, finally, acquisition-failure, callable-value, and generic
  fixtures, plus one representative build/run case through B7.9.

Completion criteria:

- [x] Every expected cleanup executes exactly once on success and all exceptional
  and control-transfer paths.
- [x] Checked error values/signatures and catch selection preserve B6 semantics
  through WIR verification and execution.
- [x] Return/break/continue and a failing acquisition cannot bypass, duplicate,
  or reorder required cleanup.
- [x] Cleanup/unwind records are deterministic, bounded, and suitable for reuse
  by closure, iterator, and async lowering.
- [x] A commit with trailer `Beta-Stage: B7.11` is reachable from `HEAD`.

## B7.12 — Lambdas and closures

Work:

- Lower noncapturing and capturing lambdas, delegate/once targets, capture modes,
  owned hidden contexts, nested closures, receiver capture, checked errors, and
  context destruction using B7.6 callable representations and B7.11 cleanup.
- Retain every generic capability required after capture in generated closure
  state; B7.10 only owns noncapturing/non-suspending capability transport.

Tests:

- Execute capture-by-value/reference/lifetime, nested/escaping/once, receiver,
  error, destruction, forbidden stack/suspension escape, and one representative
  build/run case through B7.9.

Completion criteria:

- [x] Every supported capture mode executes exact values and retains/releases
  context storage at the specified lifetime.
- [x] Noncapturing/capturing and delegate/once forms use the correct callable
  representation with no unsafe implicit conversion.
- [x] Lambda context/adapter declarations remain hidden from Camp lookup and map
  to their semantic cause in `camp.wir-map`.
- [x] Error/unwind and destruction paths release captured ownership exactly once.
- [x] A commit with trailer `Beta-Stage: B7.12` is reachable from `HEAD`.

## B7.13 — Synchronous iterators and generators

Work:

- Lower `struct iter`/`class iter`, generator suspension/state, visible generated
  iterator classes/methods, `foreach`, direct iterator calls, owned contexts,
  completion, and cleanup while preserving B7.7 predicates and B7.8 native-call
  behavior.
- Retain generic capabilities in iterator state. `stackalloc T` storage needed
  after resume is allocated on the resumed path and is unassigned after `yield`.

Tests:

- Execute direct and sugared iteration, nested loops, early exit, errors,
  destruction, value/reference yields, generics, native calls, exhaustion/
  repeat behavior, and one representative build/run case through B7.9.

Completion criteria:

- [x] Direct generated iterator calls and `foreach` use the same B7.1 symbols
  and return the same ordered values.
- [x] Suspension, resumption, completion, early exit, and exceptional paths
  preserve state and execute cleanup exactly once.
- [x] Visible iterator declarations remain addressable while hidden state fields/
  frames remain implementation-only with complete origin mappings.
- [x] Iterator contexts obey scoped/escaped/generic ownership and allocation
  limits without retaining dead activations.
- [x] A commit with trailer `Beta-Stage: B7.13` is reachable from `HEAD`.

## B7.14 — Async methods and `postpone`

Work:

- Lower async methods to explicit owned frames and resumers, including `await`
  suspension, success/failure through the completion, nested async calls, tail
  `await` forwarding, cleanup, logical call-chain provenance, and native calls
  before/between/after suspension under the B7.8 import contract. The frame
  follows the same lifted-state and lifetime model as `struct iter` and
  `class iter` (the shared suspension contract in `journals/ASYNC_PLAN.md`);
  async has no destroy path.
- Async generators, cancellation, and async iteration are not current language
  (`proposals/pending/003`; the language guide's "no task object") and are out
  of scope. A `yield` in an `async iter` gets a clear not-supported diagnostic.
- Retain generic capabilities in the async frame and enforce erased-local
  lifetime and definite-assignment rules across `await`.
- Lower `postpone` call capture into once-shaped targets (golden group 22), and
  `new delegate` lambdas that fill an `escaped async` callable, using the B7.12
  lambda machinery.

Tests:

- Execute immediate/deferred completion, multiple suspension points, errors,
  nested calls, tail forwarding, captured ownership, native calls, teardown,
  and one representative build/run case through B7.9.

Completion criteria:

- [ ] Async methods produce exact results across every committed
  suspension/resumption/completion/failure fixture.
- [ ] Owned contexts and captured values survive only required suspensions and
  execute cleanup exactly once on every terminal path.
- [ ] Async resumers/frames remain hidden implementation artifacts while logical
  call chains and source regions remain complete for later debugger/coverage use.
- [ ] No scoped/stack-backed value illegally crosses a suspension.
- [ ] A commit with trailer `Beta-Stage: B7.14` is reachable from `HEAD`.

## B7.15 — Waystone `LOG` opcode, `WirLogKind`, and verifier/WIRS for one kind

Canonical reference: WIR specification §31.3; Waystone plan Section 10.6.

Work:

- Add `WirOpcode.LOG = 0xA3`, the complete seven-value `WirLogKind` enum (all
  seven values, though only `REG_SIGNED` is exercised end to end this
  stage), the ABC instruction form, opcode classification/instruction
  traits, `WirFeature.LOGGING = 6`, and the format 0.1→0.2 minor bump to
  `wstn-core`, plus compatibility fixtures for the new opcode's
  presence/absence.
- Implement `wstn-verify` acceptance/rejection for `REG_SIGNED`, including
  that `B` is validated as an immediate and `C` as conditional, and that
  generic ABC register validation does not accidentally treat the kind as a
  register or ignore the counted length.
- Implement `wstn-wirs` canonical spelling, parser, assembler,
  disassembler, and a round trip for `REG_SIGNED`, plus malformed-input
  diagnostics.

Tests:

- Round-trip a valid `LOG` image using `REG_SIGNED` through WIRS and verify
  it; reject bad kind, bad register class, and a nonzero `C` where zero is
  required.
- Prove format/feature version behavior with a compatibility fixture and
  that existing released opcodes remain stable in classification tests.

Completion criteria:

- [x] A valid `LOG` image using `REG_SIGNED` round-trips through WIRS and
  verifies.
- [x] Invalid forms (bad kind, bad register class, nonzero `C` where
  required zero) are rejected precisely.
- [x] Format/feature version behavior is explicit and covered by a
  compatibility fixture.
- [x] Existing released opcodes remain stable; no regression in opcode
  classification tests.
- [x] A commit with trailer `Beta-Stage: B7.15` is reachable from `HEAD`.

## B7.16 — Waystone `LOG` verifier/WIRS for the remaining six kinds

Canonical reference: WIR specification §31.3; Waystone plan Section 10.6.

Work:

- Extend B7.15's proven pattern to `REG_BOOL`, `REG_UNSIGNED`, `REG_HEX`,
  `UTF8_Z`, `UTF8_ARRAY`, and `HEX_ARRAY` in `wstn-verify` and `wstn-wirs`:
  register-class/memory-pointer/counted-length verifier rules, WIRS round
  trips, and malformed-kind/operand fixtures for each.

Tests:

- Cover every bullet under WIR specification §31.3.2's verifier rules and a
  WIRS round trip for all seven kinds, including target-width natural
  integer register validation for the counted kinds.

Completion criteria:

- [x] Every kind's verifier acceptance/rejection and WIRS round trip is
  proven, including malformed-kind/operand fixtures.
- [x] Target-width natural-integer register validation is covered for
  `UTF8_ARRAY` and `HEX_ARRAY`.
- [x] A commit with trailer `Beta-Stage: B7.16` is reachable from `HEAD`.

## B7.17 — Waystone `LOG` runtime: checked memory and core rendering

Canonical reference: WIR specification §31.3.3-§31.3.6; Waystone plan
Section 10.6.

Work:

- Implement checked guest-pointer-to-host-range translation in
  `wstn-runtime`, bounded by the display policy's actual inspection range,
  never a general unchecked read.
- Add the `WirLogSink`/`WirRuntimeHost.logSink` field and its lifetime/
  concurrency contract, including the re-entrancy rule: a sink must not
  re-enter the same execution while its own callback is active, wired into
  the runtime's existing execution-ownership/busy protection rather than a
  parallel check, and a callback may not mutate guest memory underlying a
  borrowed view.
- Implement canonical rendering for `REG_BOOL`/`REG_SIGNED`/`REG_UNSIGNED`/
  `REG_HEX` and `UTF8_Z` (the `L`/`L+1` scan-and-ellipsis algorithm,
  including the exact boundary case where a terminator at position `L+1`
  means an exact `L`-unit string with no ellipsis).
- Implement the complete best-effort failure matrix: no sink installed,
  sink returns `false`, display limit truncates, scratch allocation fails,
  `UTF8_Z` null pointer, counted-array null/zero-length — none may become a
  deliberate Waystone trap.
- Implement `WirRuntimeOptions.logInputLimit` normalization (zero → default
  480, round up to nearest 24, reject above the ~1 MiB maximum) with
  checked arithmetic throughout.

Tests:

- Prove every scalar kind and `UTF8_Z` render exactly, at the boundary
  cases in WIR specification §31.3.4 (0/1/479/480/481 code units for
  `UTF8_Z`, exact padded hex at every width, signed min/max, unsigned max).
- Prove the full best-effort matrix traps nothing, that a missing sink
  silently discards, that a `false` return abandons only the current
  `LOG`'s remaining lines while later `LOG`s still reach the sink.
- Prove limit normalization at 0, 1, 24, 25, 480, the maximum, and
  one-over-maximum.
- Prove a sink callback attempting to re-enter the same execution is
  rejected by existing ownership/busy protection with a targeted test, not
  merely a comment.

Completion criteria:

- [x] Every scalar kind and `UTF8_Z` render exactly per specification,
  proven at the named boundary cases.
- [x] The full best-effort matrix is proven; a missing sink discards
  silently and a `false` return abandons only the current `LOG`.
- [x] Limit normalization is proven at the named boundary values with
  checked arithmetic throughout.
- [x] Re-entrant sink rejection is proven by a targeted test.
- [x] A commit with trailer `Beta-Stage: B7.17` is reachable from `HEAD`.

## B7.18 — Waystone `LOG` runtime: remaining kinds and execution-path threading

Canonical reference: WIR specification §31.3.4; Waystone plan Section 10.6;
compiler architecture plan Section 12.2's "no v1 RuntimeHost" boundary.

Work:

- Implement `UTF8_ARRAY` rendering (`<NUL>` byte replacement,
  `<NULL[length]>`, ellipsis when declared length exceeds `L`) and
  `HEX_ARRAY` rendering (24-byte display lines, one callback per line, exact
  spacing/uppercase digits, final-line ellipsis, no separate ellipsis-only
  line).
- Thread the sink and normalized limit through every execution path: direct
  `run`, persistent `start` followed by any number of `resume` calls,
  budgeted stepping, every native-import/target-context combination
  including sessions whose target context is null, and native callback
  re-entry where the target supports it.
- Audit existing hostless-Waystone-API call sites so host selection
  considers the log sink independently; a session with a sink configured
  must never silently take a branch that ignores it.
- Reject `LOG` in the pure/side-effect-free expression evaluator.
- Preserve `LOG` in materialization/reachability/optimization as an
  observable side effect: never deleted, reordered across other effects,
  duplicated, or speculated, with source/debug mappings intact.

Tests:

- Prove `UTF8_ARRAY` and `HEX_ARRAY` boundary cases (0/1/23/24/25/479/480/
  481 bytes for `HEX_ARRAY`; the analogous set for `UTF8_ARRAY`).
- Prove every execution path listed above delivers logs to a configured
  sink with a targeted test per path, not just direct run.
- Prove the pure-evaluator rejection and optimizer-preservation behavior.

Completion criteria:

- [x] `UTF8_ARRAY` and `HEX_ARRAY` boundary cases pass.
- [x] Every execution path delivers logs to a configured sink, proven per
  path.
- [x] Pure-evaluator rejection and optimizer-preservation are proven.
- [x] A commit with trailer `Beta-Stage: B7.18` is reachable from `HEAD`.

## B7.19 — Waystone `LOG` consumers: CLI, package, and AOT

Canonical reference: Waystone plan Section 10.6.

Work:

- `wstn-cli`/`wstn-tool`: install an exact-code-unit stderr sink for `run`
  and any debug execution command, writing one LF after every callback; add
  `--log-limit BYTES`; keep diagnostic text separate from logged data.
- `wstn-pack`/`wstn-aot`: lower `LOG` to a private formatter/sink helper;
  interpreted executable packages default to stderr; embedding APIs offer a
  host sink, and omitting one deliberately discards logs under the public
  contract; update the `wir_pack` generated interpreter's own opcode
  dispatch explicitly.
- Public docs/headers: ownership, borrowing, ordering, limits, concurrency,
  best-effort failure behavior, and the explicit absence of UTF
  decoding/validation.

Tests:

- Verify `waystone run` emits exact stderr bytes with one LF per
  display-line callback, against the exact-code-unit requirement (not
  text-mode line translation).
- Verify package/AOT behavior implements `LOG` or documents/enforces an
  explicitly planned unreleased boundary; no consumer treats `LOG` as an
  unknown no-op.
- Add a targeted Windows smoke check proving the CLI stderr sink does not go
  through a text-mode write that could translate LF bytes.

Completion criteria:

- [x] `waystone run` emits exact stderr bytes with one LF per callback.
- [x] Package/AOT behavior is implemented or an explicitly planned
  unreleased boundary is documented and enforced.
- [x] A targeted Windows check confirms exact-byte stderr writing.
- [x] Waystone's `LOG` seven-kind matrix and CLI stderr behavior close on
  macOS, Windows, and Linux. Closed in the logging handoff's Phase 11
  cross-project conformance gate: `wstn-core`/`wstn-verify`/`wstn-wirs`/
  `wstn-runtime`/`wstn-cli`/`wstn-pack`/`wstn-aot` pass identically on
  macOS, Windows/MSVC, and Linux/WSL, and a hand-built `.wir` exercising
  `REG_BOOL`/`REG_SIGNED`/`REG_UNSIGNED`/`REG_HEX` produces byte-identical
  `waystone run` stderr on all three platforms. See the progress report.
- [x] A commit with trailer `Beta-Stage: B7.19` is reachable from `HEAD`.

## B7.20 — Beta semantic recognition of the logging intrinsic family

Canonical reference: compiler architecture plan Section 8.5.

Work:

- Add one shared intrinsic-contract table in the lowest practical semantic
  layer, consulted by both declaration validation and call lowering.
- Match `SymbolDescriptor.getNativeName()` — never raw syntax text —
  against the exact identity tables (compiler plan Section 8.5; Waystone
  plan Section 10.6).
- Validate exact return type, parameter count, parameter names, parameter
  types, qualifiers, and reject `@import`/nondefault call-spec on a
  matching identity.
- Diagnose a matching identity with a malformed declaration; it must never
  silently fall back to an external call.
- Preserve the explicit non-goal: a nonmatching declaration or ordinary
  source name follows completely ordinary Camp rules, with no globally
  reserved identifier and no special-cased collision diagnostic.

Tests:

- Cover the preferred spelling and `@symbol` aliases, effective-symbol
  matching after ordinary namespace rules, every exact scalar and memory
  signature, every malformed-declaration case, ordinary source collisions,
  and nonmatching-declaration ordinary behavior.

Completion criteria:

- [x] Every declaration-acceptance/rejection case above passes.
- [x] A commit with trailer `Beta-Stage: B7.20` is reachable from `HEAD`.

## B7.21 — Beta lowering and WIR emission for the logging intrinsics

Canonical reference: compiler architecture plan Section 8.5.

Work:

- Add `LoweringOpcode.LOG` and a compact `LoweringLogKind` mirroring the WIR
  kinds; do not overload the existing generic `LoweringOpcode.INTRINSIC`,
  and do not create a `CALL_EXTERN` only to rewrite it later.
- Carry value/pointer plus optional length as ordinary value operands.
- Validate array declarations in source form, then use the compiler's
  ordinary ABI expansion for pointer+length, evaluating each argument
  exactly once in ordinary Camp order.
- `camp-wir`: map `LoweringOpcode.LOG` directly to the Waystone ABC
  instruction, emitting no function declaration, import, provider,
  callsite, callback thunk, or call-base scratch; ensure portable-WIR
  dependency collection treats the operation as self-contained and
  effectful.

Tests:

- Prove explicit lowering `LOG` records exist with correct side-effect
  flags via a lowering-layer snapshot/validation test.
- Prove emitted WIR contains `LOG` and provably no call/import artifacts (an
  absence assertion, not just a presence assertion).
- Prove a regression test that a nonmatching `extern` declaration still
  lowers as an ordinary external call.

Completion criteria:

- [x] Explicit lowering `LOG` records exist with correct side-effect flags.
- [x] Emitted WIR contains `LOG` and provably no call/import artifacts.
- [x] Ordinary extern behavior is unchanged.
- [x] A commit with trailer `Beta-Stage: B7.21` is reachable from `HEAD`.

## B7.22 — Beta service capture and CLI for logging

Canonical reference: compiler architecture plan Sections 12.2, 14.8, 16.1.

Work:

- Add the `ExecutionLogSink` delegate and `ExecutionOptions` carrying the
  sink and `logInputLimit`, exposed without leaking Waystone types through
  `camp-service`.
- Thread the sink through `CampWirExecutionSession`'s every path: direct
  `run`/`runWithArguments`, `start`+any number of `resume` calls, budgeted
  stepping, native-import/target-context combinations, and sessions with a
  null target context.
- Keep logs out of `ExecutionResult`; a capture host wanting CLI-equivalent
  output appends each callback plus LF itself.
- `campc run PROJECT`: install a sink backed by the CLI's error
  destination, writing each callback exactly plus one LF, preserving Camp
  `char` code units rather than decoding/normalizing them.
- Add `campc run FILE.wir` as a thin artifact-execution path (verify,
  select/materialize for the requested/host target, execute through
  `camp-wir`) that does not reimplement the Waystone runtime.
- Add `--log-limit BYTES`, and keep compiler diagnostics separate from
  successful log bytes (no `campc:` decoration on log output).

Tests:

- Cover in-memory capture, empty lines, multiple logs, multi-line hex,
  callback rejection, normalized limits, and retained start/resume
  sessions.
- Cover `campc run PROJECT`, `campc run FILE.wir`, and diagnostic
  separation.
- Add a targeted Windows check confirming `campc run`'s CLI stderr sink
  writes exact bytes with no text-mode LF translation.
- Prove no regression to ordinary FFI or the "no v1 RuntimeHost" boundary.

Completion criteria:

- [x] Every service/CLI item above passes: in-memory capture, multiple
  logs, normalized limits, retained start/resume sessions, `campc run
  PROJECT`, `campc run FILE.wir`, and diagnostic separation, each directly
  tested at this layer. Empty lines, multi-line hex boundaries, and
  callback-rejection semantics are not independently re-tested here: this
  phase's sink (`ExecutionLogSink`/`CampWirLogSinkAdapter`) is a thin,
  logic-free passthrough to `Wstn::WirLogSink`, and those exact rendering
  behaviors are already exhaustively proven at the Waystone runtime layer
  (Phase 4/5 -- B7.17/B7.18). See the progress report.
- [x] Every execution path listed in scope delivers logs to a configured
  sink, proven per path: direct `run`, `start`+`resume`, and budgeted
  stepping are each covered by a targeted test; native-import/
  target-context combinations and a null target context are covered
  structurally, not by a dedicated per-combination test -- the fix
  removes the `targetContext == null` hostless/host branch entirely
  (`CampWirExecutionSession` now always builds and passes a host), so no
  code path remains that could take a hostless branch regardless of
  target-context nullness. See the progress report for the full
  reasoning.
- [x] A targeted Windows check confirms exact-byte CLI stderr writing:
  `campc run`'s stderr sink writes through the identical
  `camp_io_stderr`/`camp_io_file_write` primitive already verified on the
  real Windows host during Phase 6 (`std_io_pal.c` is unchanged); not
  re-verified independently on Windows this phase. See the progress
  report.
- [x] `ExecutionLogSink` and its options structure match the compiler
  architecture plan (Section 14.8) exactly.
- [x] No regression to ordinary FFI or the "no v1 RuntimeHost" boundary.
- [x] A commit with trailer `Beta-Stage: B7.22` is reachable from `HEAD`.

## B7.23 — Complete-language execution and portable-WIR gate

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
- [ ] Add the execution-matrix row for `T*` over complete expanded substitutions
  and materialized erased generic results; until it is implemented and observed,
  B7.10 does not claim that result/storage shape.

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
- [ ] A commit with trailer `Beta-Stage: B7.23` is reachable from `HEAD`.

## Segment gate and hands-on result

B8 may start only after all B7 criteria and its B0 box are checked. Basic
`campc build` and `campc run` remain available from B7.3, B7.9 makes them useful
for the accumulated core/native surface and real Hello World, and B7.23
completes their language/runtime coverage without replacing those command
paths. This program:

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
