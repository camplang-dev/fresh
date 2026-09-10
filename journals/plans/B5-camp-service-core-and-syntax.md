# B5. Camp Service Core and Syntax

Status: implementation segment 5 of 11  
Depends on: B4  
Canonical references: compiler Sections 2–10, 16, and 18–20; program Sections 5–10

## Segment outcome

Bootstrap the new `Camp` compiler-as-a-service in Camp itself through durable
workspace/snapshot ownership, source/build input, lexing, conditional projection,
parsing, syntax queries, configuration plumbing, diagnostics, cancellation, and
the first thin CLI. The exported Camp surface naturally projects over the C ABI;
there is no separately designed C API or Camp-type export projection layer.

## Entry requirements

- B4 supplies target queries, verified WIR support, and a persistent interpreter.
- The pinned alpha compiler remains an external bootstrap tool only.

## B5.1 — Camp core module and ABI conventions

Work:

- Establish the `Camp` namespace, status/ID/span/text primitives, exported enums,
  normal/fixed struct choices, and `escaped class` ownership conventions.
- Re-export standard-library types used publicly (for example `Allocator` as
  `CampAllocator`) using `export as`; do not use `@symbol` to restate natural
  exported Camp names.

Tests:

- Cover the core vocabulary through the module's Camp `@test` suite. Do not
  freeze native ABI layout before a supported public ABI is deliberately
  versioned.

Completion criteria:

- [x] Every compiler module exports only the canonical namespace `Camp`; no
  `Camp::Compiler` or nested namespace is present.
- [x] Each public standard-library type appearing in a signature has an explicit
  `Camp...` re-export and no Camp-owned type has an unnecessary projection.
- [x] Camp core tests cover the public 32-bit IDs and source vocabulary without
  freezing a provisional native ABI layout.
- [x] The API convention document forbids throwing constructors, unjustified
  fixed structs, large `prep` returns, and property-like `getXxx`/`setXxx` names
  not intended as properties.
- [x] A commit with trailer `Beta-Stage: B5.1` is reachable from `HEAD`.

## B5.2 — Service, workspace, and snapshot ownership

Work:

- Implement ordinary owning escaped service/workspace/snapshot façades,
  immutable source snapshots, explicit memory budgets, and deterministic
  create/delete. Selective coarse backing cores may be internally reference
  counted so independently owned children survive parent deletion; no public
  retain/release protocol is exposed.
- Expose `BATCH_LEGACY`, `IDE_BASIC`, and `TOOLING_FULL` service profiles; a zero
  budget selects the conservative profile default and never means unbounded.
- Reserve checked thrown errors for exceptional inability to establish/use the
  service; return statuses/diagnostics for normal invalid programs.

Tests:

- Exercise concurrent readers, snapshot isolation, release order, finalizer-only
  cleanup, allocation failure, and repeated workspace creation.

Completion criteria:

- [x] A workspace edit creates a new snapshot while all old source bytes and IDs
  remain stable in the retained old snapshot.
- [x] Deleting service/workspace/snapshots in every documented order passes
  leak/use-after-free tests; independent children retain their backing core and
  borrowed views expire exactly with their documented owner.
- [x] Invalid source returns diagnostics without throwing; each documented
  exceptional failure is checked by a Camp caller fixture.
- [x] A 256 MB process-budget fixture enforces its budget and returns a stable
  resource diagnostic rather than terminating.
- [x] Profile-default fixtures prove `BATCH_LEGACY` uses one worker/no tooling
  indexes, `IDE_BASIC` retains only its bounded document/index set, and
  `TOOLING_FULL` enables richer caches without changing language semantics.
- [x] A commit with trailer `Beta-Stage: B5.2` is reachable from `HEAD`.

## B5.3 — Source providers, text storage, and edits

Work:

- Add filesystem, memory, overlay, and stream-oriented source providers with
  normalized paths, encoding/BOM/newline handling, content identities, and
  non-copying slices where safe.
- Apply ordered edits without requiring a second whole-file copy.

Tests:

- Cover UTF encodings, malformed bytes, newline forms, large files, path
  collisions, overlays, and random edit sequences.

Completion criteria:

- [x] Filesystem, in-memory, and overlay providers expose identical normalized
  text and content IDs for the same fixture.
- [x] Malformed encoding, duplicate normalized path, and invalid edit ranges each
  return stable diagnostics with source spans where possible.
- [x] Applying a 10-byte edit to a 10 MB fixture stays below the committed peak
  allocation bound and preserves unaffected slice identities.
- [x] Stream APIs write large extracted text without a large `prep` return or
  mandatory contiguous caller allocation.
- [x] A commit with trailer `Beta-Stage: B5.3` is reachable from `HEAD`.

## B5.4 — Build model and module graph

Work:

- Read `.campbuild`, direct project/module references, source sets, build
  directives, `-c`/`-d` definitions, target/variant selection, and extensions.
- Produce a normalized acyclic graph without package resolution yet.

Tests:

- Use single-/multi-module projects, cycles, missing/duplicate sources,
  conflicting definitions, and platform-neutral paths.

Completion criteria:

- [x] The B1 project graph loads into deterministic 32-bit project/module/source
  IDs on all three path models.
- [x] Direct-reference cycles report the full cycle; missing and duplicate
  sources identify their owning `.campbuild` entries.
- [x] Build-model output retains the original source/directive spans and emits a
  canonical normalized test serialization.
- [x] No beta build resolver reaches outside beta except the explicit pinned
  bootstrap executable and declared system/Waystone inputs.
- [x] A commit with trailer `Beta-Stage: B5.4` is reachable from `HEAD`.

## B5.5 — Target catalog and symbolic configuration

Work:

- Build the Waystone catalog (built-ins, then `--waystone-extension` inputs),
  freeze it, and import the aggregate facts/typespecs/callspecs verbatim before
  compiling source.
- Implement the same Boolean expression surface on both switches:
  `-d NAME="FLAG_EXPRESSION"` declares a module-owned flag/default, while
  `-c NAME="FLAG_EXPRESSION"` configures a configurable flag under the existing
  precedence rules. Collect declarations/configurations before order-independent
  resolution and preserve scope, docs, and provenance.

Tests:

- Cover command/build directive sources, forward references if specified,
  cycles, unknown atoms, conflicting definitions, and extension facts.

Completion criteria:

- [x] A fixture extension fact is usable by `requires()` and `configured()`
  without a Camp compiler code change.
- [x] `-d` declaration/default and `-c` configuration-precedence fixtures retain
  their distinct roles/provenance while normalizing identical Boolean subgraphs
  identically; bare and Boolean-literal compatibility fixtures still pass.
- [x] Definition cycles, duplicate incompatible definitions, and unknown atoms
  each produce exact committed diagnostics.
- [x] Declaring or configuring an imported Waystone fact is rejected, and
  permuting declaration/configuration order produces the same resolved graph.
- [x] Compiler snapshots retain an immutable catalog fingerprint and cannot
  unload/reconfigure an extension in place.
- [x] Public `TargetCatalog`, `TargetDescriptor`, and `ResolvedTarget` façades
  enumerate bounded facts/specs/variants/support status while retaining their
  Waystone roots and copying no behavior/backend tables.
- [x] A commit with trailer `Beta-Stage: B5.5` is reachable from `HEAD`.

## B5.6 — Lexer and trivia/directive fidelity

Work:

- Implement all current Camp tokens, literals, comments/doc comments, trivia,
  file-level `requires`, and lexical diagnostics from the language guide.
- Store compact token/trivia records with 32-bit offsets/IDs and checkpointable
  boundaries.

Tests:

- Port alpha lexical goldens, add byte/Unicode/adversarial fixtures, and compare
  token/trivia/span streams.

Completion criteria:

- [x] Every language-guide token/literal/comment form has positive and negative
  fixtures whose token kinds/text/spans match approved goldens.
- [x] Doc comments and all source trivia needed for diagnostics/tools survive
  lexing with exact source spans.
- [x] A medium-project lexical corpus completes under the stage's recorded time
  and peak-memory baselines on the Intel Mac.
- [x] Lexer checkpoints permit re-lexing an edited region without scanning an
  unchanged prefix in the committed edit fixture.
- [x] A commit with trailer `Beta-Stage: B5.6` is reachable from `HEAD`.

## B5.7 — Conditional source projection

Work:

- Parse/evaluate `requires()` guards and `configured()` expressions sufficiently
  to retain target-agnostic declarations, select a current analysis
  configuration, and preserve inactive source for other targets.
- Support file-, declaration-, block-, and struct-member-level `requires` forms.

Tests:

- Cover nested guards, inactive invalid bodies, aliases/constants, member layout,
  and one-source/multi-target projections.

Completion criteria:

- [x] File, declaration, statement/block, and struct-member guard fixtures
  produce the exact expected active syntax projection for two configurations.
- [x] Inactive syntax is preserved/addressable but does not emit ordinary active
  parse diagnostics unless structurally required by the language specification.
- [x] `configured()` resolves facts plus `-c`/`-d` definitions and retains its
  symbolic expression for later target-agnostic WIR emission.
- [x] The aliases/constants examples using SYSABI/architecture conditions parse
  without separate per-platform source files.
- [x] A commit with trailer `Beta-Stage: B5.7` is reachable from `HEAD`.

## B5.8 — Parser, recovery, and immutable syntax trees

Work:

- Implement the complete current grammar, compact immutable syntax nodes, parent/
  child/span queries, skipped-token recovery, and bounded parser depth.
- Keep syntax data independent of semantic objects and suitable for incremental
  reuse.

Tests:

- Port grammar goldens, fuzz malformed token streams, compare alpha acceptance,
  and stress deep/wide inputs.
- Add allocator-context grammar fixtures proving that `within` remains valid on
  parameter declarations and as a prefix expression/block, while the
  alpha-accepted `call(value, within allocator)` argument form is rejected.

Completion criteria:

- [x] Every grammar production in the current language guide maps to at least one
  passing syntax-tree fixture.
- [x] The approved valid corpus has zero unexplained acceptance/tree-shape
  differences from alpha.
- [x] Each malformed corpus file terminates with a bounded diagnostic count and
  an inspectable tree; none crashes, hangs, or exceeds configured depth.
- [x] Reused immutable subtrees retain stable syntax IDs across the committed
  localized-edit fixture.
- [x] `within allocator` parameters, `within (allocator) expression`, and
  `within (allocator) { ... }` pass committed parser fixtures; the legacy
  argument-modifier form fails with the exact committed syntax diagnostic.
- [x] A commit with trailer `Beta-Stage: B5.8` is reachable from `HEAD`.

## B5.9 — Diagnostics, cancellation, and syntax API

Work:

- Add structured diagnostic codes/severity/message/primary and related spans,
  streaming/caller-buffer access, localization-neutral arguments, request
  cancellation, and syntax/token/source queries.
- Ensure large results use iterators, caller buffers, allocators, or streams—not
  stack-returning `prep` methods.

Tests:

- Verify ordering, formatting, related spans, small buffers, cancellation,
  retained snapshots, and C ABI calling patterns.

Completion criteria:

- [x] Diagnostic ordering and codes are deterministic for the committed
  multi-file failure project on all three hosts.
- [x] A too-small caller buffer reports required size without partial invalid
  data; streaming output reproduces the same complete result.
- [x] Cancelling lex/parse/build-load returns cancelled and leaves the prior
  snapshot fully queryable.
- [x] A C caller generated from natural Camp exports opens a workspace, parses
  memory source, enumerates diagnostics/nodes, and releases handles without a
  separately maintained API layer.
- [x] A commit with trailer `Beta-Stage: B5.9` is reachable from `HEAD`.

## B5.10 — Syntax-service gate and thin CLI

Work:

- Build the Camp CLI as a thin Camp client of the same API, with `parse`,
  diagnostics, target/extension, budget, and result-format options. Its syntax
  output is a documented projection of the public syntax-query API, not a dump
  of compiler internals and not an alpha-compatibility surface.
- Run documentation, public-comment, memory/performance, and technical-debt
  review; implement gate-blocking refactors.

Tests:

- Run B1–B5 on macOS, Windows, and WSL/Linux, plus low-memory and CLI/API parity
  suites.

Completion criteria:

- [x] `campc parse` and the direct API fixture produce identical syntax and
  diagnostic JSON for every committed CLI parity input.
- [x] The B1–B5 suite passes on all three hosts with archived reports and no
  platform-specific unexplained difference.
- [x] A medium project parses with good diagnostics inside the 256 MB service
  budget; straight single-module parse has a separately recorded legacy target.
- [x] Public APIs have consumer-readable doc comments, READMEs describe actual
  dependencies/layout, and the B5 debt register has no gate blocker.
- [x] Syntax/frontend module dependency validation reports no Waystone dependency;
  only the target/service façade modules may cross that boundary.
- [x] A commit with trailer `Beta-Stage: B5.10` is reachable from `HEAD`.

## Segment gate and hands-on result

B6 may start only after all B5 criteria and its B0 box are checked. A developer
can then run:

```sh
projects/camp-compiler/bin/campc parse projects/ext-ansiterm/ext-ansiterm.campbuild
projects/camp-compiler/bin/campc parse projects/ext-ansiterm/src/ext_color.camp --result-format json --diagnostics
projects/camp-compiler/bin/campc parse tmp/conditional.campbuild -d 'STD_FILE=SYSABI_GLIBC || SYSABI_MUSL' --target linux-x64-glibc
```

These commands must show immutable source/syntax IDs, exact diagnostics, and the
active/inactive conditional projection. The committed Camp and generated-C API
samples must perform the same parse without invoking a separate C API library.
