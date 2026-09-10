# B3. Waystone Targets and Configuration

Status: implementation segment 3 of 11  
Depends on: B2  
Canonical references: Waystone Sections 5–8 and 13; compiler Sections 7 and 16

## Segment outcome

Make one target-agnostic WIR artifact represent all source declarations selected
by `requires()` and `configured()`, while keeping target behavior in Waystone.
Deliver a deterministic extension catalog, immutable generation contexts, the
built-in target matrix, target queries, and target-bound WIR materialization.

## Entry requirements

- B2's reader, verifier, metadata tables, and preservation operations are gated.
- The fact/spec spelling and target matrix in the canonical plans are frozen for
  this segment; additions require an explicit plan change.

## B3.1 — Define Boolean predicates in WIR

Work:

- Specify atoms, `true`, `false`, `!`, `&&`, `||`, grouping, canonical encoding,
  evaluation, and invalid/unknown-atom behavior.
- Implement a compact expression pool shared by executable and Camp-metadata
  records; do not introduce pointer-size facts or numeric predicates.

Tests:

- Run precedence, canonicalization, short-circuit, malformed graph, depth-limit,
  and unknown-atom fixtures.

Completion criteria:

- [x] The WIR specification gives one unambiguous grammar and truth table for
  every v1 predicate operator.
- [x] Equivalent expressions canonicalize to byte-identical expression records
  in the committed fixture set.
- [x] The evaluator returns distinct stable results for true, false, unknown
  atom, malformed expression, and resource-limit exhaustion.
- [x] A 10,000-node adversarial expression is rejected at the configured bound
  without recursion overflow or an allocation above the test limit.
- [x] A commit with trailer `Beta-Stage: B3.1` is reachable from `HEAD`.

## B3.2 — Attach conditions to WIR entities

Work:

- Add conditions to functions, data, imports, exports, metadata declarations,
  fields, and other records needed to preserve Camp's conditional surface.
- Measure direct condition fields versus association tables on representative
  images and freeze the compact encoding in the B1 decision record without
  creating different semantics per entity kind.
- Define integrity rules for references between differently conditioned records.

Tests:

- Round-trip nested conditional declarations and reject dangling active
  references while tolerating unreachable inactive ones.

Completion criteria:

- [x] Every condition-bearing entity named in the specification has a fixture
  that survives WIR/WIRS/WIR byte-for-byte preservation.
- [x] The verifier accepts an inactive unresolved import and rejects the same
  import when its predicate is true.
- [x] Camp metadata records retain their original predicates independently of
  executable-record reachability.
- [x] The cross-condition reference validator passes all legal fixtures and
  emits the documented record IDs for every illegal fixture.
- [x] A commit with trailer `Beta-Stage: B3.2` is reachable from `HEAD`.

## B3.3 — Catalog builder and immutable context

Work:

- Implement a mutable target-catalog builder initially populated only by the
  built-in extension, then freeze an immutable snapshot used to create
  generation/materialization contexts.
- Use 32-bit IDs and explicit caller/lifetime ownership; contexts never observe
  later builder changes and no extension unload operation exists.

Tests:

- Exercise multiple freezes, concurrent reads, builder destruction, ID bounds,
  and rejected mutation of frozen views.

Completion criteria:

- [x] Two snapshots made before and after a builder mutation expose their
  respective immutable contents under a repeatable test.
- [x] A context remains valid after its builder is destroyed and performs no
  lazy access to builder-owned memory.
- [x] All public catalog/entity identifiers are 32-bit, with overflow rejected
  before insertion.
- [x] Thread-safety documentation and a concurrent read test cover every public
  operation on a frozen catalog/context.
- [x] A commit with trailer `Beta-Stage: B3.3` is reachable from `HEAD`.

## B3.4 — Extension ABI and loader

Work:

- Define the host-native shared-library ABI for extension identity, supported
  targets, facts, specs, variants, queries, runtime conversions/invocation, and
  future compiler/linker callbacks.
- Load extensions into a builder, keep their code resident for every dependent
  snapshot/context, and reject incompatible ABI versions without executing
  target callbacks.

Tests:

- Test valid, duplicate, truncated, wrong-version, callback-failure, and
  malicious-count extensions on each available host loader.

Completion criteria:

- [x] A minimal external fixture extension loads on macOS, Windows, and Linux
  and contributes one target, fact, typespec, and callspec.
- [x] Wrong ABI version, missing mandatory callback, count overflow, and
  duplicate identity each fail with a distinct stable diagnostic.
- [x] Process-lifetime tests prove an extension is not unloaded while any
  snapshot, context, runtime value, or compiled result can call it.
- [x] ABI declarations use fixed-width transport types and contain no
  host-language object layout.
- [x] A commit with trailer `Beta-Stage: B3.4` is reachable from `HEAD`.

## B3.5 — Deterministic aggregation and conflict policy

Work:

- Aggregate all facts, typespecs, callspecs, variants, and targets known to the
  built-in and loaded extensions before Camp compilation begins.
- Define atom interning, duplicate-compatible merging, conflict rejection,
  deterministic ordering, diagnostics, and bounded-memory behavior.

Tests:

- Load identical extension sets in different orders and inject every conflict
  category.

Completion criteria:

- [x] Permuting a fixture extension set produces byte-identical frozen catalog
  test snapshots and stable 32-bit IDs.
- [x] Identical shared declarations merge once; incompatible fact/spec/target/
  variant declarations are rejected with both provider identities named.
- [x] Catalog construction obeys the configured count/string/memory limits in
  adversarial fixtures.
- [x] The public query enumerates the complete aggregate and exposes no notion
  of reserved fact names, prefixes, or compiler-side fact versions.
- [x] A commit with trailer `Beta-Stage: B3.5` is reachable from `HEAD`.

## B3.6 — Built-in facts, variants, and targets

Work:

- Register exactly the shared facts `OS_WINDOWS`, `OS_LINUX`, `OS_MACOSX`,
  `SYSABI_DARWIN`, `SYSABI_MUSL`, `SYSABI_GLIBC`, `SYSABI_WASI`, `ARCH_X16`,
  `ARCH_X86`, `ARCH_X64`, `ARCH_ARM64`, `HAS_INT64`, and `HAS_ATOMIC`.
- Add configurable `UNICODE` to Windows targets and implement the canonical
  Windows, Linux, macOS, and WASI matrix. Windows X16 includes its documented
  memory-model variants and may initially be binding-only.

Tests:

- Snapshot every target/fact/variant combination and validate contradictions.

Completion criteria:

- [x] The catalog test snapshot contains exactly the above built-in fact
  spellings and no `ARCH_MSIL`, floating-point, pointer-width, or filesystem
  facts.
- [x] Windows X16/x86/x64, Linux x86/x64 with glibc and musl, macOS x64/arm64,
  and WASI targets have explicit support-state records.
- [x] Windows X16 exposes tiny, small, medium, compact, large, and huge memory
  models plus ANSI/Unicode selection; unavailable execution/AOT is reported as
  a support state rather than hiding the target.
- [x] Invalid OS/SYSABI/architecture/variant combinations fail all committed
  matrix fixtures with stable diagnostics.
- [x] Built-in registrations pass through the same catalog registration data and
  validation path as the external fixture extension; only shared-library loading
  is bypassed.
- [x] A commit with trailer `Beta-Stage: B3.6` is reachable from `HEAD`.

## B3.7 — Typespec, callspec, and conversion queries

Work:

- Implement extension-owned typespec/callspec recognition with prerequisite
  facts, pointer const/volatile requirements, value/pointer conversion rules,
  and runtime conversion/invocation hooks.
- Make `_near`, `_far`, and `_huge` require only `OS_WINDOWS` and behave as
  no-ops on Windows x86/x64 while retaining X16 behavior.

Tests:

- Cover prerequisite truth tables, qualifier violations, allowed/forbidden
  conversions, calling conventions, and Windows cross-architecture semantics.

Completion criteria:

- [x] The query API distinguishes unknown spec, known-but-inapplicable spec,
  applicable spec, and malformed use without compiler hard-coding.
- [x] `_near`, `_far`, and `_huge` are accepted on every Windows target,
  rejected elsewhere, no-op on x86/x64, and target-specific on X16.
- [x] Constness/volatility and value/pointer conversion fixtures match the
  extension's declared rule table exactly.
- [x] Callspec fixtures return sufficient lowering and runtime-FFI information
  without exposing a Camp type-system concept to Waystone.
- [x] A commit with trailer `Beta-Stage: B3.7` is reachable from `HEAD`.

## B3.8 — Target binding and conditional reachability

Work:

- Select a target fact assignment and variants in an immutable context, evaluate
  conditions and prune unreachable records first, then bind concrete layouts,
  conversions, imports, entry points, and signatures only for the selected graph.
- Freeze reachability roots for entries, exports, initialization, callbacks,
  address-taken entities, and metadata/debug/evaluator retention before pruning.
- Preserve source-complete metadata when producing package redistributables;
  clearly distinguish this from host-run materialization.

Tests:

- Use one multi-target fixture containing mutually exclusive declarations,
  imports, entry points, and layouts.

Completion criteria:

- [x] One source WIR fixture binds successfully to at least Windows x64, Linux
  x64 glibc, Linux x64 musl, macOS x64, and WASI configurations.
- [x] Each bound executable contains only reachable code/imports while the
  redistributable fixture retains every conditional metadata declaration.
- [x] An invalid active declaration fails binding; the identical inactive
  declaration does not affect the selected target.
- [x] Rebinding the same input/catalog/configuration produces byte-identical
  reachability and import manifests.
- [x] A commit with trailer `Beta-Stage: B3.8` is reachable from `HEAD`.

## B3.9 — Materialization profiles, fragments, and cache keys

Work:

- Define portable package preservation as a distinct artifact role, plus
  versioned debug-interpretation, release-interpretation, and AOT-publication
  materialization profiles (and an analysis view only if a measured caller needs
  it).
- Produce lightly optimized, debuggable host modules; support module fragments
  so expensive whole-module materialization is not mandatory.
- Key caches by verified WIR identity, catalog snapshot, target/configuration,
  profile, and relevant extension identities.

Tests:

- Compare profiles, partial materializations, provenance, cache hit/miss, and
  stale-extension fixtures.

Completion criteria:

- [x] Each profile has a documented and machine-queryable preservation/
  optimization/debug policy.
- [x] A fixture module can materialize one requested function and dependencies
  without materializing every unrelated body.
- [x] Debug-interpretation output omits inactive code, retains source/debug mapping, and
  passes the interpreter verifier.
- [x] Every serialized materialized image carries a target/catalog fingerprint
  and nonportable role; package/dependency readers reject it as portable input.
- [x] Every single cache-key input changes a committed key fixture; identical
  inputs produce an exact hit with provenance returned.
- [x] A commit with trailer `Beta-Stage: B3.9` is reachable from `HEAD`.

## B3.10 — Target/configuration gate and refactoring review

Work:

- Add inspection/materialization commands, three-platform tests, manuals, and
  extension-author examples.
- Audit catalog lifetime, ABI stability, condition storage, memory use, and
  technical debt; implement every gate-blocking refactor.

Tests:

- Run the full B1–B3 suite on macOS, Windows, and WSL/Linux, plus cross-target
  catalog/materialization fixtures on each host.

Completion criteria:

- [x] The B1–B3 suite passes on all three hosts with archived machine-readable
  reports identifying target and catalog fingerprints.
- [x] `waystone targets`, `waystone target inspect`, and `waystone materialize` produce the
  documented stable outputs for committed examples.
- [x] Public APIs added in B3 have caller-oriented doc comments and the project
  README accurately explains target/extension dependencies.
- [x] The B3 debt register has an owner/disposition for every finding and no
  unresolved gate-blocking item.
- [x] A commit with trailer `Beta-Stage: B3.10` is reachable from `HEAD`.

## Segment gate and hands-on result

B4 may start only after all B3 criteria and its B0 box are checked. A developer
can then run commands equivalent to:

```sh
projects/wstn-waystone/bin/waystone targets
projects/wstn-waystone/bin/waystone target inspect windows-x16 --variant memory=large --variant unicode=true
projects/wstn-waystone/bin/waystone materialize tmp/conditional.wir --target linux-x64-musl --profile debug -o tmp/conditional.host.wir
projects/wstn-waystone/bin/waystone inspect tmp/conditional.host.wir --imports --conditions
```

The same original `conditional.wir` must materialize for the other supported
configurations without recompiling its source, and an external fixture extension
must appear when supplied through the documented loader option.
