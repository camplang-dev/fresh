# B6. Camp Semantics and Incremental Compilation

Status: implementation segment 6 of 11  
Depends on: B5  
Canonical references: compiler Sections 8–11 and 14–17; Waystone Section 6

## Segment outcome

Complete Camp declaration/body analysis, make it demand-driven and incremental,
emit and consume complete Camp-owned metadata tables in WIR, and resolve direct
modules and WIR packages without losing API or documentation information.
Expose those completed semantic, metadata, conformance, cache, and trace
capabilities through the compiler API and CLI. Then, before Camp lowering begins,
complete the deferred Waystone cancellation, debugger, inspector,
compatible-replacement, observability, and runtime-readiness work against the
semantic WIRS foundation from B4. This gate crosses the program's approximate
halfway point.

## Sequencing decision

B6.10 deliberately follows Camp metadata/package completion and precedes the
Waystone runtime/debug sequence. It makes the already-completed semantic,
metadata, conformance, cache-stat, and dependency-trace capabilities usable
through one compiler-service and CLI surface before later execution work needs
to consume them. It does not depend on a debugger, lowering, or runtime
replacement API.

B6.11–B6.14 remain the language-neutral Waystone runtime/debug substrate.
B6.15 is therefore their focused documentation and runtime-readiness
gate. B6.16 separately closes the Camp semantic/incremental corpus and its
service-facing documentation, cleanup, and hardening obligations. Neither gate
substitutes for the other.

## Entry requirements

- B5 parses the current language into immutable snapshots with target catalog
  and symbolic conditions attached.
- B2 metadata tables and B3 condition records are stable inputs.

## B6.1 — Symbol, scope, and declaration index

Work:

- Index namespaces, types, members, overloads, aliases, generics, imports, and
  visibility into compact per-file/per-module shards with stable 32-bit IDs.
- Preserve source order only where semantic; provide deterministic lookup and
  ambiguity records.

Tests:

- Port declaration/name-resolution goldens and add duplicate, shadowing,
  visibility, alias-cycle, and large-index fixtures.

Completion criteria:

- [x] Every declaration category in the language guide has a symbol/index
  fixture with exact owner/name/kind/visibility/span.
- [x] Duplicate, inaccessible, ambiguous, missing, and cyclic names produce
  distinct stable diagnostic codes and related declarations.
- [x] The same module indexed from permuted filesystem enumeration yields the
  same public symbol IDs and index test snapshot.
- [x] Looking up one file's declarations does not require loading body state for
  every file in the module.
- [x] A commit with trailer `Beta-Stage: B6.1` is reachable from `HEAD`.

## B6.2 — Types, aliases, layouts, and conditional members

Work:

- Implement primitive, pointer/reference, array, function, struct/class/
  interface/enum, generic, alias, const/volatile, typespec, fixed-struct, and
  escaped-class semantics.
- Compute target-dependent layouts through Waystone queries and active
  `requires` members without assigning enum widths unless explicitly required
  for packing.

Tests:

- Cover recursive/invalid types, alias configurations, layouts across target
  models, copy restrictions, interface/class compatibility, and spec qualifiers.

Completion criteria:

- [x] Every type form has approved identity/display/layout fixtures and invalid
  combinations emit their exact diagnostics.
- [x] A normal struct copies by value; a fixed struct's prohibited copy fixture
  fails; an escaped class pointer needs no repeated escaped annotation.
- [x] Enum layout follows default target rules unless a packing-motivated source
  declaration explicitly requests a size.
- [x] One conditionally shaped native struct produces exact expected layouts for
  glibc, musl, Darwin, WASI, and Windows fixture contexts.
- [x] A commit with trailer `Beta-Stage: B6.2` is reachable from `HEAD`.

## B6.3 — Signatures, overloads, conversions, and properties

Work:

- Analyze callable signatures, generic substitution/inference and capabilities,
  overload groups, delegates, attributes, tests, async/iterator contracts,
  property accessor syntax, operators, defaults/source capture, compiler-owned
  ABI expansion, native typespec/callspec conversions, and public re-exports.
- Reserve `getXxx`/`setXxx` compatibility names for true properties and enforce
  natural Camp export names.

Tests:

- Port overload/generic/conversion/property goldens and target-query fixtures.

Completion criteria:

- [x] Every documented overload ranking and generic inference case has an exact
  selected-signature or ambiguity golden.
- [x] Property syntax accepts only intended accessor-compatible members; the
  misleading `getXxx`/`setXxx` public fixtures fail API validation.
- [x] Waystone typespec/callspec applicability and conversions are queried from
  the frozen target context, with no duplicated compiler rule table.
- [x] ABI inspection shows natural Camp-owned names and only the explicit
  `export as` standard-library re-exports.
- [x] Source and expanded-ABI queries retain origin chains, and compiler-generated
  helpers never appear as ordinary source declarations.
- [x] A commit with trailer `Beta-Stage: B6.3` is reachable from `HEAD`.

## B6.4 — Expressions, statements, flow, and constants

Work:

- Bind the complete expression/statement language, conversions, lvalues,
  initialization/allocation/lifetimes, control/data flow, definite assignment,
  reachability, async/iterator bodies, `sizeof`, inline constants, and configured
  expressions.
- Compose module/file/enclosing/declaration availability, type-check every
  alternative under its predicate, prove use-context implication, track positive
  and negative `configured()` flow, and diagnose contradiction, overlap,
  non-exhaustiveness, conditional-slot/export, and unguarded-extension use.
- Separate local/body analysis so callers can request one body without analyzing
  the entire module.

Tests:

- Port body/constant/flow goldens, add malformed CFG and one-body-demand tests,
  and compare approved alpha behavior.

Completion criteria:

- [x] Every current language-guide expression and statement has positive and
  negative semantic fixtures.
- [x] Definite-assignment, unreachable-code, invalid-lvalue, conversion, and
  constant-evaluation diagnostics identify exact source spans.
- [x] The alias/inline-constant native-header pattern computes the expected
  values for each committed SYSABI/architecture context.
- [x] Availability fixtures cover nested effective requirements, positive and
  negative flow, overlap/exhaustiveness, conditional interfaces/exports, and
  guarded extension vocabulary with exact approved diagnostics.
- [x] Requesting one body binds only that body plus declared dependencies in the
  demand-analysis trace.
- [x] A commit with trailer `Beta-Stage: B6.4` is reachable from `HEAD`.

## B6.5 — Checked throws and API correctness analysis

Work:

- Implement checked thrown-error propagation/handling, exceptional constructor
  rules, export validation, `prep` result-size guidance, pointer parameter
  conventions, and public ABI-safety diagnostics.
- Treat normal invalid compiler input as statuses/diagnostics in compiler APIs.

Tests:

- Cover handled/unhandled throws, override/interface propagation, constructors,
  generic effects, prep/large return, `in` versus const-pointer, and ABI leaks.

Completion criteria:

- [x] Every unhandled checked error names its throw source and nearest required
  handler/signature; all handled fixtures compile.
- [x] Exported constructors that throw and public ABI signatures leaking an
  unre-exported stdlib type fail with stable diagnostics.
- [x] The API lint fixture flags large `prep` returns and unjustified public
  property-style names while accepting allocator/buffer/stream alternatives.
- [x] Compiler public API invalid-program paths are verified not to throw in the
  committed consumer tests.
- [x] A commit with trailer `Beta-Stage: B6.5` is reachable from `HEAD`.

## B6.6 — Incremental dependency graph and invalidation

Work:

- Record file/declaration/signature/body/configuration/target/package dependencies
  and invalidate the smallest sound shards across snapshots.
- Use generations/content identities and bounded caches; expose recomputation
  traces for tests and tooling.

Tests:

- Edit trivia, local bodies, public signatures, generic definitions, build
  configuration, target catalogs, and package metadata.

Completion criteria:

- [x] A trivia-only edit reuses all declaration and body semantic shards in the
  committed trace fixture.
- [x] A private-body edit rebinds that body and its dependent summaries but does
  not rebind unrelated modules.
- [x] A public-signature, configuration, target-catalog, and package-API change
  each invalidates the exact approved dependent set.
- [x] Random incremental edit sequences produce results identical to clean
  analysis after every edit.
- [x] Corrupt/version-incompatible persistent cache entries are detected and
  discarded, and changing target selection reuses unchanged portable artifact
  fingerprints while invalidating materialized results.
- [x] A commit with trailer `Beta-Stage: B6.6` is reachable from `HEAD`.

## B6.7 — Memory-tiered analysis and concurrency

Work:

- Add compilation-only, basic-IDE, and full-service cache policies; evict and
  reconstruct shards; schedule independent analysis parts with bounded worker
  count and deterministic results.
- Ensure expensive whole-module analysis is not a prerequisite for diagnostics.

Tests:

- Run medium projects at 128/256 MB budgets, forced eviction/reload, one/many
  workers, cancellation, and concurrent snapshot queries.

Completion criteria:

- [x] A medium-project straight analysis completes in the 256 MB budget with a
  recorded lower-memory compilation-only result and no LSP caches enabled.
- [x] Forced eviction followed by re-query reproduces byte-identical semantic
  and diagnostic results.
- [x] One-worker and multi-worker outputs are identical; thread sanitizer or the
  platform equivalent reports no race in the concurrent suite.
- [x] Analysis of one source partition can finish and return diagnostics without
  constructing every module body/CFG.
- [x] A commit with trailer `Beta-Stage: B6.7` is reachable from `HEAD`.

## B6.8 — Camp metadata schema and emission

Work:

- Define versioned Camp-owned `camp.api` and `camp.wir-map` WIR metadata tables
  for complete API/type/member/generic/attribute/test/condition/layout/debug/
  source-origin/doc-comment information, relationships, indexes, stable logical
  declaration keys, view derivation, and preservation policy.
- Emit complete redistributable and metadata-only interface WIR; keep Waystone
  ignorant of Camp schema meaning.

Tests:

- Compare source models with decoded metadata, round-trip conditions/docs,
  measure size/mapped access, and reject schema violations.

Completion criteria:

- [x] The schema maps every exported semantic property and doc comment to a
  named table/column/reference with a compatibility rule.
- [x] `camp.api` and `camp.wir-map` have separate stable numeric schemas; source,
  expanded ABI, public/internal/all/test/doc views derive from one semantic
  superset without exposing generated helpers as source declarations.
- [x] Source analysis and decoded package metadata yield identical public model
  test snapshots for the complete language fixture.
- [x] Conditional declarations for all target contexts remain in the package
  WIR and select identically after consumer target binding.
- [x] The metadata reader answers the committed indexed lookup directly from a
  mapped WIR without recreating the full model or parsing JSON/header text.
- [x] A commit with trailer `Beta-Stage: B6.8` is reachable from `HEAD`.

## B6.9 — Metadata/package consumption and conformance

Work:

- Resolve direct `.campbuild` modules and direct WIR package inputs, verify locks,
  integrity, Camp schema/language/runtime capabilities, lazily import public
  symbols, and implement source-vs-WIR API conformance plus both Camp-oriented
  streaming JSON and Waystone generic selection/follow export.
- Keep beta internal dependencies as direct `.campbuild` references through
  cutover; restore/package mutation occurs only through an explicit action.
- Preserve language neutrality in low-level table handling.

Tests:

- Build the same consumer against source and WIR, corrupt/mismatch metadata,
  compare APIs, export shallow/deep JSON, and test metadata-only AOT companions.

Completion criteria:

- [x] Consumer semantic/diagnostic results are identical against source and its
  package WIR for the approved fixture matrix.
- [x] Unknown compatible columns/tables are preserved/ignored as specified;
  unsupported schema versions and broken references fail before symbol import.
- [x] A runtime-stripped/incomplete WIR artifact is rejected as a Camp dependency
  even when it is executable.
- [x] API conformance reports exact added/removed/changed symbols, signatures,
  conditions, and docs according to its configured policy.
- [x] Lock/hash/schema/language/runtime mismatch fixtures fail before declaration
  use, and an ordinary build performs no restore or package mutation.
- [x] Metadata JSON export can select tables and expand/follow bounded references
  without a Camp-specific JSON serializer.
- [x] Camp-oriented JSON is deterministic and streamed only on request; normal
  build and dependency consumption emit/parse neither JSON nor API headers.
- [x] A commit with trailer `Beta-Stage: B6.9` is reachable from `HEAD`.

## B6.10 — Compiler semantic, metadata, and incremental observability surfaces

Work:

- Expose coherent snapshot-bound semantic analysis, metadata emission/query,
  source/WIR API conformance, cache-stat, and dependency-trace operations through
  the exported compiler service.
- Add thin `campc analyze`, `campc metadata emit`, `campc metadata json`, and
  `campc api compare` compositions over those service operations.
- Keep cache statistics as stable bounded summaries rather than cache-layout
  contracts. Keep dependency tracing optional and streamed; it is observability,
  not semantic API, and must not retain an unbounded query graph.
- Do not expose runtime, debugger, materialization, or unfinished lowering
  concepts through these surfaces. This stage does not freeze the complete
  Compiler API.

Tests:

- Exercise direct Camp API and CLI adapters over the same real-source semantic,
  metadata, conformance, cache, and edit-trace fixtures. Verify deterministic
  text/JSON projections, output/exit behavior, bounds, and absence of unrequested
  restore, package mutation, metadata emission, or trace output.
- Keep maintained behavioral coverage in Camp `@test` tests. Run affected
  compiler modules on the implementation host; this generic stage does not
  require the B6 platform gate or a clean build.

Completion criteria:

- [x] Direct service analysis and `campc analyze` report identical snapshot-bound
  semantic summaries and structured diagnostics for the committed project
  fixture.
- [x] Metadata emit/query operations and their CLI compositions produce the same
  valid `camp.api`/`camp.wir-map` artifact and deterministic bounded JSON views,
  with large output written through caller buffers or sinks.
- [x] API conformance reports identical structured added/removed/changed results
  through direct API and CLI paths, and documented CLI exit codes distinguish
  conformance, differences, invalid input, and command misuse.
- [x] Cache-stat snapshots report the exact committed reuse, recomputation,
  residency, peak-memory, and eviction totals without exposing cache slots or
  other replaceable storage details.
- [x] Opt-in dependency traces report query identity, reuse/recompute disposition,
  invalidation reason, result identity, and completed dependencies for the
  committed edit fixtures while remaining within the documented streaming bound.
- [x] Every new exported declaration has caller-oriented ownership, lifetime,
  status, resource, and side-effect documentation; the CLI remains a thin client
  with no duplicate semantic, metadata, conformance, cache, or trace logic.
- [x] A commit with trailer `Beta-Stage: B6.10` is reachable from `HEAD`.

## B6.11 — Waystone cancellation and bounded execution resources

Work:

- Add cooperative cancellation, instruction/allocation/frame limits, deadline
  checks where available, and stable stop reasons at interpreter safe points.
- Keep the mechanism suitable for compiler requests without claiming hostile
  code isolation.

Tests:

- Cancel tight loops, deep calls, allocating programs, blocked-at-safe-point
  scenarios, and already-completed executions.

Completion criteria:

- [x] Tight-loop cancellation returns the documented cancelled status within the
  instruction-check bound on all three hosts.
- [x] Instruction, allocation, and frame limits each stop their fixture with a
  distinct result and a retained inspectable state.
- [x] Cancellation after completion does not mutate the completed result; two
  concurrent cancellation requests are idempotent.
- [x] No resource-limit result is described as a security boundary in public
  documentation.
- [x] A commit with trailer `Beta-Stage: B6.11` is reachable from `HEAD`.

## B6.12 — Waystone breakpoints, stepping, and pause protocol

Work:

- Implement source/instruction/function breakpoints, pause requests, continue,
  step-in/over/out, and deterministic pause-safe interpreter states.
- Resolve breakpoints through debug mappings and report pending/unbound entries.
- Define a stop lease: stop-scoped IDs/views expire on resume, and pause requested
  during an uncooperative native call remains pending until the call returns.

Tests:

- Cover recursion, multiple threads, conditional/unreachable lines, function
  entry, step transitions, pause races, and module reload.

Completion criteria:

- [x] A source breakpoint fixture pauses at the exact mapped file/line and
  instruction ID before executing that instruction.
- [x] Step-in, step-over, and step-out each stop at the exact committed expected
  frame/source locations in a nested-call fixture.
- [x] Pause/continue races complete without deadlock across 1,000 stress
  iterations, and every stop has one documented reason.
- [x] A controlled blocking native-call fixture reports pending pause, does not
  claim suspension inside the call, and pauses at the first safe point afterward.
- [x] Unreachable/inactive breakpoints remain explicitly unbound rather than
  binding to a different source location.
- [x] A commit with trailer `Beta-Stage: B6.12` is reachable from `HEAD`.

## B6.13 — Waystone inspector snapshots and evaluation

Work:

- Expose stop-scoped paused-state views containing frames, arguments, locals,
  values, source spans, instructions, threads, traps, raw bytes, bounds,
  initializedness, lifetime, pointer provenance, and checked-runtime facts.
- Add bounded expression/value inspection needed by the Camp API; document which
  operations may call user code and keep v1 inspection side-effect-free.

Tests:

- Inspect nested aggregates, pointers, unavailable/optimized values, traps,
  snapshot-after-resume, and large/cyclic values.

Completion criteria:

- [x] The committed paused fixture exposes the exact expected thread/frame/local
  tree and source/instruction coordinates.
- [x] Every stop-scoped frame/scope/value/raw-memory ID rejects access after
  resume with `STALE_STOP`; a deliberately copied detached summary remains an
  ordinary value and contains no live pointer/view.
- [x] Depth, element, byte, and cycle limits truncate with explicit markers and
  never silently omit a child.
- [x] V1 expression inspection performs no calls or writes and rejects every
  unsupported expression with a diagnostic.
- [x] A commit with trailer `Beta-Stage: B6.13` is reachable from `HEAD`.

## B6.14 — Waystone module replacement and observability

Work:

- Add compatible function/module replacement for later Camp edit-run cycles,
  generation IDs, active-frame policy, event tracing, and source-map provenance.
- Define incompatible-change and stale-handle behavior.

Tests:

- Replace idle and active functions, retain old snapshots, reject signature/
  layout changes, and bound event buffers.

Completion criteria:

- [x] Replacing an idle function changes the next call result without recreating
  the runtime or reloading unchanged modules.
- [x] Active old frames finish under the documented generation while new calls
  enter the new generation.
- [x] Signature/layout incompatibility is rejected before mutation and leaves
  the old generation runnable.
- [x] Events identify generation, module, function, thread, and stop/trap reason;
  overflow produces an explicit dropped-event count.
- [x] A commit with trailer `Beta-Stage: B6.14` is reachable from `HEAD`.

## B6.15 — Waystone runtime-readiness gate and refactoring review

Work:

- Complete embedder/debugger manuals, public comments, CLI `run`/`debug` smoke,
  memory profiling, and architecture/debt review.
- Harden only the present prototype support level; defer broader hostile-code and
  production-debugger refinement to evidence-backed later work.

Tests:

- Run the B1–B4 Waystone suite plus the B6.11–B6.14 runtime/debug additions on
  all three hosts, including WIRS, FFI, debug, and atomic lanes. Retain the
  configured persistent-runtime stress fixture for optional later profiling;
  its timed sanitizer qualification is not a B6.15 gate requirement.

Completion criteria:

- [x] The B1–B4 Waystone suite plus B6.11–B6.14 tests pass on macOS, Windows, and
  Linux with reports that name target, extension catalog, and interpreter
  versions.
- [x] Every runtime/debug public API has caller-oriented docs and README
  dependency/lifetime diagrams match ownership tests.
- [x] The runtime/debug debt register has no unresolved gate blocker; implemented
  refactorings have regression tests.
- [x] A commit with trailer `Beta-Stage: B6.15` is reachable from `HEAD`.

## B6.16 — Semantic/incremental gate and refactoring review

Work:

- Finish semantic/package API and CLI documentation and perform an architecture,
  memory, and debt review of the completed B6 implementation and product
  surfaces.
- Implement all gate-blocking refactors before lowering begins.

Tests:

- Run B1–B6 on all three hosts, alpha differential corpus on the implementation
  host, and low-memory/incremental/property suites.

Completion criteria:

- [x] B1–B6 passes on macOS, Windows, and Linux; every approved alpha differential
  is equal or has a reviewed expected-difference record.
- [x] Clean versus incremental analysis is identical across the random-edit
  corpus and all supported target configurations.
- [x] Public semantic/package APIs have consumer-readable docs and READMEs show
  the actual module/dependency graph.
- [x] The B6 debt register has no gate blocker and records measured memory/time
  baselines for compilation-only and basic-IDE policies.
- [x] A commit with trailer `Beta-Stage: B6.16` is reachable from `HEAD`.

## Segment gate and hands-on result

B7 may start only after all B6 criteria and its B0 box are checked. A developer
can then run:

```sh
projects/camp-compiler/bin/campc analyze projects/camp-compiler/modules/camp-cli/tests/alpha-differential/public-api.camp --cache-stats
projects/camp-compiler/bin/campc metadata emit projects/camp-compiler/modules/camp-cli/tests/alpha-differential/public-api.camp --output tmp/public-api.wir
projects/camp-compiler/bin/campc metadata json tmp/public-api.wir
projects/camp-compiler/bin/campc api compare projects/camp-compiler/modules/camp-cli/tests/alpha-differential/public-api.camp tmp/public-api.wir
projects/wstn-waystone/bin/waystone debug tmp/debug-sample.wir
```

NOTE: The alpha-differential directory was removed after stage completion.

The source and WIR public models compare equal, and opt-in cache and trace
surfaces expose bounded totals without changing the semantic result. The B6 CLI
accepts one source file for semantic operations; project-wide `.campbuild`
semantic coordination belongs to the later whole-program compiler pipeline.
Waystone's CLI reports the terminal result or first configured stop. Source
breakpoints, frames/locals, stepping, and continuation are available through
the callable debugger API and its maintained fixtures; B7 adds the Camp-facing
debugger projection.
