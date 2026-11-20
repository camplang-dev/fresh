# 1. Camp Self-Hosting Program Plan

Status: canonical program plan  
Companion plans: `2-waystone-product-plan.md` and `3-camp-compiler-architecture-plan.md`

## 1. Purpose and authority

This document is the cross-product plan for making Camp self-hosting. Together
with its two companion plans it is the complete planning source of truth:

- this document owns program outcomes, sequencing, cross-product boundaries,
  shared repository structure, migration policy, common tooling, risks, and
  final program gates;
- `2-waystone-product-plan.md` owns every change to Waystone, WIR, the
  interpreter, targets, AOT, packaging, and the independent Waystone product;
  and
- `3-camp-compiler-architecture-plan.md` owns every change to the Camp compiler,
  compiler service, Camp metadata schemas, Camp tools, and self-hosting
  bootstrap.

These documents supersede the former self-hosting/monorepo plan, metadata
assessment, and `self-hosting-program-wip.md`. They also incorporate the
strategic intent of the prior long-term roadmap. Historical plans, supplements,
and proposals remain useful evidence, but they do not override this set. Current
Camp language, compiler, and standard-library
documentation remains authoritative for existing behavior; current Waystone
specification and product documentation remains authoritative for implemented
behavior until a planned change in this set is completed and documented.

The set is intentionally partitioned. A task is stated in exactly one product
plan. Cross-product dependencies are expressed as contracts and gates rather
than duplicated task lists.

## 2. Program outcome

The completed system has two independently useful products developed in one
coordinated beta monorepo:

1. **Camp** is a self-hosted, incremental compiler-as-a-service written in
   Camp. `campc`, basic legacy IDE support, LSP, DAP, testing, coverage,
   packages, execution, and publishing are clients of that service.
2. **Waystone** is an independent WIR platform: container format, verifier,
   assembler/disassembler, target materializer, interpreter, debugger
   substrate, AOT/target system, C99 producer, packaging toolchain, and released
   embeddable product.

The normal development loop is:

```text
Camp source and portable package WIR
    -> Camp syntax and semantics
    -> portable target-agnostic WIR
    -> Waystone host materialization
    -> compact debuggable WIR
    -> interpretation for run, test, coverage, and debug
```

The native publication loop is separate:

```text
portable target-agnostic WIR
    -> Waystone publication-target materialization
    -> Waystone AOT and packaging
    -> native executable, library, object, or target-defined artifact set
```

WIR is not a managed-runtime application distribution format or a security
sandbox. Portable WIR is the primary compiled package distribution format, so a
consumer need not receive source or run the producer language compiler. For
applications and native libraries WIR is normally in-memory or temporary, with
native AOT artifacts used for redistribution. Interpretation exists for
rapid development, debugging, and inspection, executing WIR on host memory. Camp and
Waystone execute systems code with the authority of the containing process.

## 3. Non-negotiable architectural decisions

1. Camp is a library/service first. No front end owns a private compiler
   pipeline.
2. Waystone is directly integrated into the compiler process. Ordinary Camp
   compilation and execution do not shell out to Waystone or translate through
   WIRS text.
3. Waystone exclusively owns targets, target discovery, target facts,
   materialization, native ABI classification, AOT, object production, link
   planning, and native packaging.
4. Camp exclusively owns Camp syntax and semantics, source API meaning,
   availability proof, language lowering, logical exports, Camp metadata
   schemas, and source-level tooling.
5. One portable WIR artifact retains all target/configuration alternatives.
   Camp's `requires`/`configured(...)` model is represented by language-neutral
   Waystone startup predicates and conditional entities, not by separate
   artifacts per target.
6. Portable package WIR and host-materialized WIR are distinct and cannot be
   substituted. Package WIR is durable and target agnostic; materialized WIR is
   target-fingerprinted, compact, lightly optimized, debuggable, and temporary.
7. Metadata embedded in WIR compact tables is the canonical compiled dependency
   description. API headers and ordinary JSON are not compiler inputs or
   parallel sources of truth.
8. Waystone defines the language-neutral physical table facility. Camp defines
   `camp.api`, `camp.wir-map`, and every Camp semantic rule over those tables.
9. The public compiler API is authored once as exported Camp declarations.
   Camp's normal ABI lowering is the native interface. There is no separately
   designed C API.
10. The compiler API exposes ordinary Camp ownership, not universal public
    reference counting. Coarse immutable cores may be reference counted
    internally.
11. Straight compilation remains viable on flat 32-bit legacy systems. The
    design assumes neither 64-bit pointers nor gigabytes of RAM. All entity IDs
    are at most 32 bits and expensive analysis is partitionable.
12. A complete LSP on legacy hardware is a non-goal. Bounded native IDE
    services appropriate to NT/9x/XP-era editors are a goal.
13. Interpreted standard-library and external calls execute directly. V1 has no
    compiler `RuntimeHost`, syscall sandbox, virtual device layer, or promise to
    suspend inside an uncooperative native call.
14. Waystone and Camp have independent versions, release gates, archives,
    installers, publication scripts, and release cadences.
15. Target discovery is a staged Waystone lifecycle: a mutable builder begins
    with built-ins, explicitly requested extensions register into it, freezing
    produces an immutable catalog, and selection produces a target context.
    Accepted extension libraries are not unloaded during the process lifetime.
16. Version 1 target/configuration facts are a deliberately small Boolean atom
    vocabulary supplied by Waystone. Camp imports the loaded vocabulary verbatim
    and may declare derived Boolean formulas; it does not copy or version a
    private target table.
17. The beta standard library contains no C inputs in its completed form.
    Portable UTF code and native-system bindings are written in Camp; true
    machine primitives lower to Waystone operations. The Waystone C99 producer
    is neither a bootstrap nor ordinary stdlib-build dependency.

### 3.1 Summary of key changes from the present system

| Area | Present/baseline direction | Planned canonical outcome |
|---|---|---|
| Compiler implementation | C#/.NET alpha compiler and command-oriented tools | Self-hosted Camp service with all front ends as clients |
| Development execution | Native/C-oriented build paths | In-memory host-materialized WIR interpretation by default |
| Compiled packages | Source and generated API/JSON-centered dependency information | One target-agnostic WIR with complete compact metadata tables |
| Configuration | Camp `requires`/`configured(...)` is resolved by the current target-oriented compiler path | Alternatives survive in portable WIR and are selected at Waystone materialization startup |
| Targets | Current compiler target configuration and prototype Waystone targets overlap historically | Waystone is the sole target/materialization/AOT/publication authority |
| Metadata | API headers and verbose JSON are primary interchange/compiler artifacts | WIR tables are canonical; JSON/WIRS/header forms are explicit projections or native deliverables |
| Debugging | Native backend/debug-adapter paths and emerging WIR runtime support | Cooperative interpreted WIR pause with Camp source frames, values, provenance, evaluation, and hot reload |
| Runtime assumptions | Potential host-abstraction ideas | Direct selected stdlib-native and user-extern calls; no v1 managed host or sandbox claim |
| Resource model | Modern .NET host assumptions dominate the prototype | 32-bit IDs, partitioned passes, bounded caches, and required legacy batch/basic-IDE profiles |
| Source organization | Separate current repositories with their existing conventions | Coordinated beta project/module tree, while external trees remain untouched and product releases remain independent |
| Waystone product | Advanced prototype with substantial completed segments but incomplete packaging/release productization | Independent specified, installable, embeddable WIR product with C99, targets, no-C-compiler packaging, and release infrastructure |
| Target extensions | Compiler and target descriptions do not yet form one extensible authority | Built-ins and explicitly loaded extensions enter one builder, immutable catalog, and selected-context model with deterministic conflicts and process-resident extension code |
| Standard-library native layer | Beta inherits C UTF, atomic, I/O, and time implementation files from alpha | UTF and native ABI declarations/logic are Camp; atomic APIs lower to WIR; normal beta builds require no C compiler or C99-to-WIR step |

## 4. Product boundary

| Concern | Camp responsibility | Waystone responsibility |
|---|---|---|
| Language | Parse and validate Camp; bind types, lifetimes, overloads, generics, async, iterators, tests, attributes, and availability | Remain source-language neutral |
| Configuration | Define `-d` declarations and `-c` configurations, including symbolic Boolean formulas; prove `requires`/`configured(...)` use; define stdlib availability flags | Define Boolean target-fact atoms, aggregate catalog, selected values, portable predicate mechanics, overlap/exhaustiveness checks, and selected-graph reachability |
| IR | Lower Camp semantics and attach predicates/provenance | Define, write, read, verify, materialize, execute, transform, and AOT-compile WIR |
| Metadata | Define/validate Camp schemas and semantic queries | Define table storage, primitive encodings, references, indexes, WIRS form, structural verification, preservation, and generic export |
| Packages | Resolve Camp packages, locks, source API, and diagnostics | Preserve portable executable form; verify/materialize package graphs; expose language-neutral package identity/capabilities |
| Targets | State a logical request and map target results to Camp diagnostics | Own catalog, plugins, host detection, capabilities, layout, ABI, native imports, toolchains, artifacts, and publication |
| Execution | Compose compile/run/test/coverage; reconstruct Camp values and source frames | Own runtime state, WIR frames, objects, native-call bridges, cooperative resume, checked execution, and physical inspection |
| Debugging | Source breakpoints, logical frames/scopes, Camp display, evaluation binding, DAP | WIR safe points, stop state, physical frames/values, stable function slots, origin locations, and runtime traps |
| Releases | Camp compiler, stdlib, Ext, and Camp-facing tools | Waystone tools, libraries, headers, runtime artifacts, C99, installers, and release workflow |
| Standard-library native support | Own private header-faithful Windows, Darwin, glibc, musl, and WASI declarations and all public I/O/time/UTF behavior | Supply the selected system-ABI facts, type/call specs, generic FFI, atomic operations, interpretation, AOT, and linking; own no Camp PAL |

Boundary disputes are resolved by asking whether the concept has Camp language
meaning. If yes, Camp owns it. If it can be used by a C99 or another language
producer without understanding Camp, Waystone should own its language-neutral
mechanics.

The version 1 shared target-fact contract is intentionally narrow. Waystone's
built-in extension supplies `OS_WINDOWS`, `OS_LINUX`, `OS_MACOSX`,
`SYSABI_DARWIN`, `SYSABI_MUSL`, `SYSABI_GLIBC`, `SYSABI_WASI`, `ARCH_X16`,
`ARCH_X86`, `ARCH_X64`, `ARCH_ARM64`, `HAS_INT64`, and `HAS_ATOMIC`; Windows
targets additionally recognize variant-controlled `UNICODE`. These are
unnamespaced Boolean string atoms. Pointer width, memory model, floating-point,
fine-grained OS services, and speculative architectures are not built-in facts.
Waystone target queries provide concrete widths/layouts/spec behavior, while
Camp standard library formulas define user-facing availability such as
`STD_FILE` and `STD_TIMER`. The exact semantics, extension rules, targets, and
tests live in the Waystone plan; Camp formula and stdlib use lives in the
compiler plan.

## 5. Supported operating profiles

The program accepts three service profiles. They select scheduling and
retention, never language semantics.

| Profile | Environment | Required result |
|---|---|---|
| `BATCH_LEGACY` | Flat 32-bit NT/9x-era class systems and comparable constrained hosts | Medium-project compilation with full useful diagnostics, portable/native output, sequential partitions, and no LSP/debug indexing requirement |
| `IDE_BASIC` | Typical XP-era system with about 256 MB total RAM | Compilation plus active-document diagnostics, outline, definition lookup, signature help where available, and bounded completion for a native era-appropriate plugin |
| `TOOLING_FULL` | Less constrained systems | Multiple snapshots, richer indexes, parallel queries, full LSP/DAP, hot reload, and deeper inspection where enabled |

Peak resident memory and wall time are both release metrics. Correctness may not
depend on optional caches, background workers, memory mapping, or retaining all
documents/bodies/WIR forms simultaneously. Both Camp and Waystone must expose
streaming or bounded-buffer paths where memory mapping is unavailable.

## 6. Canonical beta repository structure

### 6.1 Scope

The following conventions apply only inside the new `beta/` monorepo. Nothing
outside `beta/` is reorganized merely to conform. The existing .NET compiler
line remains the trusted alpha/bootstrap implementation during development.
The names alpha and beta describe compiler generations only; they never enter
namespaces, package identities, exported symbols, or WIR identities.

The hierarchy is:

```text
repository -> project -> module -> source file
```

Namespace is independent of all four levels. Projects own products and
releases; `.campbuild` files own actual module dependencies.

### 6.2 Complete shape

```text
beta/
  README.md
  docs/
  extras/                         # future; not required initially
  projects/
    camp-compiler/
      README.md
      bin/                        # generated, ignored
      docs/
      modules/
        camp-core/
        camp-syntax/
        camp-build/
        camp-packages/
        camp-symbols/
        camp-semantics/
        camp-expansion/
        camp-lowering/
        camp-wir/
        camp-workspace/
        camp-metadata/
        camp-execution/
        camp-debug/
        camp-publish/
        camp-service/
        camp-cli/
        camp-lsp/
        camp-dap/
        camp-test/
      tests/
      tmp/                        # optional product scratch, ignored
      tools/
    wstn-waystone/
      README.md
      bin/                        # generated, ignored
      docs/
      modules/
        wstn-core/
        wstn-read/
        wstn-write/
        wstn-verify/
        wstn-emit/
        wstn-bind/
        wstn-runtime/
        wstn-debug/
        wstn-metadata/
        wstn-wirs/
        wstn-target/
        wstn-aot/
        wstn-object/
        wstn-pack/
        wstn-c99/
        wstn-cli/
        wstn-target-flat64/       # current/concrete target package as retained
        wstn-target-avr/          # existing/optional extension; not a v1 built-in support claim
      tests/
      tmp/                        # optional product scratch, ignored
      tools/
    std-lib/
      README.md
      src/
      tests/
      std-lib.campbuild
    ext-ansiterm/
      README.md
      src/
      tests/
      ext-ansiterm.campbuild
    ext-argparser/
      README.md
      src/
      tests/
      ext-argparser.campbuild
    ext-json/
      README.md
      src/
      tests/
      ext-json.campbuild
  tmp/                            # repository scratch, ignored
  tools/
```

The module list is an architectural decomposition, not a requirement to create
empty modules early. A module is introduced when it provides a real dependency,
reuse, compilation, or shipped-product boundary.

### 6.3 Project, module, and source conventions

- Project directories follow `<namespace>-<product>`.
- `camp-compiler` and `wstn-waystone` are multi-module projects. The Waystone
  runtime module remains `wstn-runtime`; the umbrella is not named
  `wstn-runtime`.
- `std-lib`, `ext-ansiterm`, `ext-argparser`, and `ext-json` are single-module
  projects. Their principal `.campbuild` is at the project root beside `src/`
  and `tests/`; they do not gain a `modules/` wrapper.
- Each child of a multi-module `modules/` directory owns a same-named
  `.campbuild`, `src/`, and `tests/` as applicable.
- A project root has no synthetic aggregate `.campbuild` unless it is a real
  Camp module. Product aggregation belongs in tools.
- Monorepo membership does not impose one version. `camp-compiler`, `std-lib`,
  every Ext project, and `wstn-waystone` retain independent compatibility and
  publication versions even when one commit coordinates their changes.
- Every dependency is a direct explicit `.campbuild` reference during beta
  development. Package-only internal references are deferred until APIs are
  stable, self-hosting is complete, and beta is authoritative.
- The module graph is acyclic. Directory containment and namespace sharing do
  not create access.
- Source filenames use `<lowercase_namespace>_<lower_snake_case_feature>.camp`.
  Tests normally end `_tests.camp`. A file may represent a class, category,
  feature, or closely related group at the author's discretion.

### 6.4 Namespaces and exported names

The canonical source declarations are:

```text
namespace Camp;  // every compiler module
namespace Wstn;  // every Waystone module
namespace Std;   // the standard library
namespace Ext;   // compiler-sponsored Ext packages
```

- All compiler modules use the single namespace `Camp`.
- All Waystone modules use the single namespace `Wstn`.
- Standard-library declarations use `Std`.
- Compiler-sponsored Ext packages conventionally share the single namespace
  `Ext`.
- Namespaces are family prefixes, not directory hierarchies. Nested namespaces
  such as `Camp::Compiler`, `Camp::Syntax`, or `Ext::AnsiTerm` are not used in
  beta.
- Public declarations carry enough domain identity to remain clear in the flat
  family namespace. In particular, AnsiTerm ABI-visible declarations normally
  use `Ansi` (`AnsiColor`, `AnsiPosition`, `AnsiEvent`), producing names such as
  `ExtAnsiColor`. Unprefixed names such as `Color` or `Event` are reserved for
  abstractions genuinely generic across the Ext family.

Flattening a namespace changes ABI-visible symbols and is treated as an API/ABI
migration, not a cosmetic file move.

### 6.5 Generated and temporary state

`bin/`, `pub/`, `cache/`, and `tmp/` are gitignored wherever they occur and are
created by tools when needed. They are never committed as empty placeholders.

- `bin/`: product deliverables, including executables, libraries, headers, and
  required runtime components;
- `pub/`: package/release staging and publication output;
- `cache/`: restored dependencies, incremental caches, and reusable generated
  intermediates; and
- `tmp/`: disposable scratch, spills, diagnostic dumps, and experiments.

Project-level `bin/` is the deliverable root. Modules do not normally own
`bin/`. A generated directory can be deleted and reconstructed without losing
source truth.

### 6.6 Scope placement

Documentation, tools, and tests live at the narrowest level they govern:

| Location | Scope |
|---|---|
| `beta/docs`, `beta/tools` | Both products or whole repository |
| `<project>/docs`, `<project>/tools`, `<project>/tests` | One product or behavior crossing its modules |
| `<module>/docs`, `<module>/tools`, `<module>/tests` | One module |
| single-module project root | That project/module |

There is no synthetic integration-test module and no cross-product test
category. A test either verifies Camp and lives under `camp-compiler`, or
verifies Waystone and lives under `wstn-waystone`. Shipped executables such as
`campc`, `camp-lsp`, `camp-dap`, `camp-test`, and `waystone` are Camp modules;
scripts that build, validate, package, or release them live under `tools/`.

### 6.7 Common root tooling contract

Root tools orchestrate but do not absorb product logic. The canonical command
roles are:

| Tool role | Required behavior |
|---|---|
| bootstrap | Locate/validate a trusted alpha compiler, create generated roots, and build the minimum beta graph without creating source dependencies on alpha |
| build | Build selected/all beta projects in explicit module order and place deliverables in each project's `bin/` |
| test | Dispatch the owning product's tests; support module, project, and all-product selection; never relocate tests into a root test suite |
| validate | Run structure, naming, dependency-cycle, generated-state, metadata/WIR compatibility, documentation, privacy, and reproducibility checks |
| clean | Remove only known generated `bin/`, `pub/`, `cache/`, and `tmp/` roots after resolving exact targets; never remove source or external checkouts |
| bootstrap-compare | Build selected beta artifacts through declared bootstrap stages and compare the semantic/reproducible outputs specified by the compiler plan |

Unix shell and Windows PowerShell entry points should expose equivalent command
roles and exit codes where both hosts are supported. Thin platform launchers may
invoke a shared Camp tool after bootstrap. Root build/test/validate tools may
pin and dispatch a Waystone build, but root release tooling may only request a
specific product's own release workflow. There is no `release-all` operation
that implicitly publishes both products.

Each tool supports a dry-run or plan view for actions that create/delete/stage
many files, identifies the project and module being processed, stops on an
unacknowledged failure, and emits machine-readable results where CI needs them.

### 6.8 README contract

`beta/README.md` explains the repository purpose, top-level directory layout,
the distinction between the Camp and Waystone products, and how to find their
build/test/release entry points. Every project root has a README that explains:

- the project's purpose and delivered products;
- its source, module, test, documentation, tool, generated, and temporary
  directories;
- its direct project/package/toolchain dependencies and why they exist;
- for a multi-module project, the module graph and principal dependency flow;
- the normal build and test commands; and
- where product-specific architecture and release documentation lives.

A module README is added when its internal directory layout, generated inputs,
or dependency constraints are not obvious from the project README and
`.campbuild`. READMEs describe the checked-in tree and do not document generated
`bin/`, `pub/`, `cache/`, or `tmp/` contents as source authority. Structural
validation checks that named paths/build files exist and that documented direct
dependencies agree with the current graph.

## 7. Shared engineering policy

### 7.1 Testing platforms

The required three platform families are Windows, Linux, and macOS.
Platform-specific code paths—including standard-library native bindings and
Waystone target/ABI code—require evidence across all three families before the
owning milestone or release gate closes. Each native branch runs on its
applicable platform; shared selection, target-catalog, portable-artifact, and
cross-target behavior is exercised across the complete three-family matrix.
Additional claimed targets such as WASI retain their own tests and are not
substitutes for one of the three families.

Native runners are preferred. Maintained CI runners, VMs, or emulation are valid
where local hardware is unavailable. A deliberately catalog/binding-only target,
such as initial Windows X16, must pass its full declared structural/binding
surface and may omit only operations already recorded as unavailable. Platform
evidence records OS/architecture, toolchain/SDK/libc, target/variant, test level,
and validating revision.

Code with no platform-specific behavior may be tested primarily on the current
implementation platform. The other two families are still used periodically as
insurance: before major gates/releases, after portability-sensitive refactors,
and for selected scheduled/full-suite CI. This does not require every generic
unit test to run on three platforms for every change.

### 7.2 Comments and caller documentation

Every public exported API type and callable has a basic doc comment describing
its caller-visible purpose. Comments additionally state ownership/lifetime,
status/error behavior, availability, resource or concurrency constraints, and
non-obvious side effects when applicable. Public comments use straightforward,
consumer-accessible language and explain necessary technical terms instead of
assuming knowledge of compiler or WIR internals.

Non-public APIs do not require blanket doc comments. Technical doc comments are
used sparingly where they clarify an internal contract. Non-trivial
implementation code contains sparse, helpful comments explaining intent,
invariants, edge cases, ownership, target assumptions, or why an unusual choice
exists. Comments do not narrate obvious statements or compensate for poor names
and structure.

Public doc comments participate in the owning product's documentation and
metadata tests. Review/validation checks public coverage and samples internal
comments for usefulness and accuracy rather than enforcing a comment-count
quota.

### 7.3 Refactoring and technical-debt accounting

Good internal architecture is an explicit deliverable. At the end of each major
product gate, and before an API/format/release freeze, the owning team performs a
technical-debt and refactoring review covering module boundaries/dependencies,
duplication, abstractions, ownership/lifetimes, resource use, diagnostics,
testability, portability, naming, comments, and documentation.

The review produces a short ledger. Refactorings that materially improve the
current architecture, reduce near-term implementation risk, or are cheaper
before the next freeze are implemented and tested as part of that gate. A debt
item may be deferred only with an owner, rationale, consequence, and explicit
revisit trigger/gate. “Review completed” is not sufficient closure when an
accepted in-scope refactoring remains undone.

Refactoring preserves or deliberately updates behavior through the normal
compatibility/differential suites. It is performed in bounded, reviewable steps
and may not become an excuse for unrelated product expansion.

Shared engineering completion criteria:

- [ ] **ENG.1** Repository and project READMEs accurately describe current
  layout, dependencies, and build/test entry points and pass structural checks.
- [ ] **ENG.2** Public API documentation coverage is complete in both products,
  uses caller-accessible language, and preserves comments in generated
  documentation/metadata where promised.
- [ ] **ENG.3** Review samples demonstrate sparse useful internal comments on
  non-trivial code without requiring blanket private-API documentation.
- [ ] **ENG.4** Three-platform evidence exists for every platform-specific
  stdlib/Waystone target milestone, with additional target obligations and
  declared unavailable operations accounted for explicitly.
- [ ] **ENG.5** Every major product gate has a debt/refactoring ledger; accepted
  gate-scoped refactorings are implemented/tested and every deferral has the
  required owner, rationale, consequence, and revisit trigger.

## 8. Migration and authority

1. The existing alpha compiler remains the trusted bootstrap compiler and
   behavior oracle while beta develops.
2. Waystone and Ext sources are imported with Git history, authorship, ancestry,
   and useful blame preserved where reasonably possible across path rewrites.
   Exact reconstruction is best effort and does not block migration; original
   repositories and tags may remain the record of pre-migration releases.
3. The authoritative standard library and compiler-sponsored package sources
   initially remain in alpha. The standard library's C-free rewrite is done
   there, in source that both compilers can compile. Beta's copy of that shared
   source is kept byte-identical by a synchronization tool whose source
   location is a parameter. Sponsored package copies move over incrementally
   as compiler support arrives.
4. Beta is nevertheless closed: it references beta stdlib, beta Ext, beta
   Waystone, and beta compiler modules only. Alpha source is never referenced to
   fill a gap. Alpha `campc` is an external toolchain input.
5. Provenance records the alpha version from which each synchronized or
   ported file derives. Changes flow one way, from alpha to beta, until the
   authority flip; a change beta needs is made in alpha first.
6. Authority flips only after the final bootstrap and compatibility gates pass.
   Beta then becomes authoritative and alpha becomes the documented legacy
   bootstrap/recovery line.
7. Waystone remains independently versioned and released before, during, and
   after migration.

## 9. Program workstreams and gates

### Gate P0 — canonical design and migration readiness

Inputs are this three-document plan, a source-history migration procedure, a
bootstrap compiler identity, and a documented Waystone baseline.

Completion criteria:

- [ ] **P0.1** All open design questions in both product plans have an owner,
  decision record, and compatibility-test obligation before affected public
  APIs or formats are frozen.
- [ ] **P0.2** The beta tree and ignore rules validate against Section 6 without
  changing repositories outside beta.
- [ ] **P0.3** Migration rehearsal demonstrates useful Waystone and Ext ancestry
  after path rewriting, or records the exact irrecoverable history and approval
  to proceed.
- [ ] **P0.4** A trusted alpha compiler version/revision and recovery procedure
  are recorded without making alpha source a beta dependency.
- [ ] **P0.5** Waystone's implemented baseline, outstanding Segment 5/6 work,
  and version are recorded before its beta import.
- [ ] **P0.6** Repository/project README templates, public comment expectations,
  three-platform evidence format, and the debt/refactoring ledger format are
  established before module scaffolding diverges.

### Gate P1 — Waystone product foundation

Waystone becomes installable and stable enough to serve as the beta compiler's
engine. The tasks and detailed evidence are exclusively in the Waystone plan.

Completion criteria:

- [ ] **P1.1** The Waystone plan's independent-product foundation gate is
  complete, including supported binary releases, static embedding artifacts,
  documented APIs, and full release rehearsal.
- [ ] **P1.2** The Waystone plan's WIR metadata-table and portable-predicate
  format gates are frozen with conformance fixtures.
- [ ] **P1.3** Camp can pin one compatible Waystone release/revision using an
  explicit `.campbuild` graph, with no reverse Waystone dependency on Camp
  compiler modules.
- [ ] **P1.4** Waystone's built-in target/fact matrix, extension loader,
  builder/frozen-catalog/context lifecycle, type/call-spec query surface, and
  constrained-memory catalog tests satisfy the Waystone plan, including
  catalog/binding support for Windows X16 and remote evidence for nonlocal
  targets.

### Gate P2 — compiler service frontend

Camp syntax, snapshots, project/package loading, semantic analysis, diagnostics,
and incremental invalidation work independently from target execution.

Completion criteria:

- [ ] **P2.1** The Camp plan's syntax and semantic gates pass on the declared
  standard-library/package subset and differential corpus.
- [ ] **P2.2** `BATCH_LEGACY` and `IDE_BASIC` meet their measured memory and
  responsiveness envelopes on named reference environments or faithful
  constrained test configurations.
- [ ] **P2.3** Frontend modules do not depend on Waystone except through the
  narrow target/configuration fact contract stated in the product plans.
- [ ] **P2.4** Camp accepts symbolic expressions on both `-d` and `-c`, retains
  them in portable WIR/metadata, and derives standard-library availability
  without mutating or duplicating Waystone facts.

### Gate P3 — portable WIR and interpreted development

The two products meet at their frozen contracts. Every executable Camp construct
builds to portable WIR and runs through the interpreter; the complete C-free
stdlib and Camp test runner make this path useful before coverage/debug/AOT.

Completion criteria:

- [ ] **P3.1** Every valid executable Camp construct in the approved semantic
  matrix lowers to verified target-agnostic WIR and runs without a C compiler;
  the canonical stdlib-backed Hello World prints exactly and returns zero.
- [ ] **P3.2** One package artifact containing several target/configuration
  alternatives materializes and executes correctly on at least two materially
  different target configurations without rebuilding its source.
- [ ] **P3.3** Package metadata tables are sufficient to compile a downstream
  Camp consumer with no source, API header, or metadata JSON input.
- [ ] **P3.4** `campc build`, `campc run`, and `campc test` use one compiler/
  Waystone lowering and runtime path and return equivalent source-versus-WIR
  dependency results.
- [ ] **P3.5** Peak memory evidence proves portable and materialized whole
  application images need not coexist in RAM.
- [ ] **P3.6** The complete approved beta stdlib is implemented without normal C
  inputs: UTF is Camp code, atomic calls lower to verified Waystone operations,
  and Windows/Darwin/glibc/musl/selected-WASI I/O and time declarations execute
  through ordinary Waystone FFI at their supported levels.
- [ ] **P3.7** The maintained stdlib suite runs through beta `campc test` on
  Windows, macOS, and Linux with no unexplained source/oracle difference.

### Gate P4 — day-to-day tooling, publication, and public clients

P4 has two ordered milestones. P4.1–P4.2 establish day-to-day development and
close in B9 (rewritten 2026-11-19), together with B9's one-script install and
command-line work. P4.3–P4.7 then add package/native publication, advanced
execution, foreign clients, and final hardening in the B10 sub-segments
(B10D, B10P, B10N, B10F) without retroactively blocking ordinary B9 use.

Completion criteria:

- [ ] **P4.1** Direct references to portable WIR (`-r` to a compiled `.wir` and
  `--project-reference` to a project whose `.wir` is reused) work through
  `build`, `run`, and `test`, including multi-module loading, initialization,
  conditions, visibility, and source-equivalent semantics/docs. Package
  references and locks close with P4.3 in B10P.
- [ ] **P4.2** The modern LSP reaches its approved bootstrap-parity matrix as a
  thin client of the same service/graph used by CLI development workflows; this
  closes the named day-to-day development milestone.
- [ ] **P4.3** Portable package consumption through locks, packing,
  publication and restoration has an approved immutable trust/recovery contract
  and passes clean downstream consumption.
- [ ] **P4.4** `campc` native publication delegates target work to Waystone and
  produces executable, static-library, and shared-library artifacts without a
  normal C compiler path.
- [ ] **P4.5** AOT libraries include matching metadata/interface WIR and target/
  link fingerprints, and every mismatched component is rejected.
- [ ] **P4.6** Direct Camp exports pass Camp-call, generated-header C-call, and
  managed-wrapper compatibility tests; DAP and legacy IDE clients remain thin.
- [ ] **P4.7** Coverage/debug/edit-run, concurrency/cancellation/hostile-input,
  legacy resources, API/ABI freeze, and relevant platform matrices are closed
  before bootstrap qualification.

### Gate P5 — bootstrap and authority cutover

Completion criteria:

- [ ] **P5.1** Alpha builds the first complete beta compiler from the closed beta
  source graph.
- [ ] **P5.2** That beta compiler compiles its own service and shipped tools,
  then the resulting compiler repeats the build under documented bootstrap
  stages.
- [ ] **P5.3** Bootstrap comparisons satisfy declared equivalence for
  diagnostics, Camp metadata, WIR semantics, test outcomes, exports, and
  reproducible artifacts; every permitted nondeterministic field is enumerated.
- [ ] **P5.4** Normal build, run, test, coverage, debug, package, and publish
  workflows no longer execute the C# compiler or require .NET.
- [ ] **P5.5** A previous trusted Camp release can reconstruct the current
  compiler through the documented recovery path.
- [ ] **P5.6** Human approval records the authority flip for compiler, stdlib,
  and compiler-sponsored package sources; any retained alpha role is explicitly
  limited to reference/bootstrap recovery.

## 10. Principal risks and controls

| Risk | Impact | Control and required evidence |
|---|---|---|
| Waystone format churn blocks compiler | Rework and incompatible packages | Freeze versioned predicate, conditional-entity, metadata-table, debug-map, and target contracts before compiler API freeze; maintain producer/consumer fixtures |
| Portable artifact accidentally captures host | Split packages or silent wrong code | Artifact scanner rejects target fingerprints, concrete layouts, native handles, selected target branches, and absolute paths; cross-target materialization test is mandatory |
| Metadata is incomplete | Downstream compile differs from source compile | Differential source-vs-WIR dependency suite covers every visible declaration/type/attribute/doc/availability category |
| Metadata tables grow into a database | Format and implementation complexity | No query language, transactions, joins, mutable rows, computed columns, automatic graph materialization, or mandatory compression |
| Compiler exceeds legacy memory | Required platforms become unusable | Per-stage budgets, partition keys, compact summaries, release points, one-worker profile, spill/recompute paths, peak-memory CI |
| Incremental reuse returns stale answers | Incorrect builds and IDE results | Versioned immutable snapshots, exact dependency fingerprints, full-build equivalence tests, randomized edit/rebuild sequences |
| Debug optimization breaks source truth | Misleading stepping/inspection | Frozen origin maps and variable locations; debug profile limits; explicit optimized-away reasons; optimized/unoptimized equivalence fixtures |
| Native calls are mistaken for sandboxed calls | Unsafe expectations or hung pause | Explicit documentation, pending-pause event/state, external process-isolation guidance, no v1 runtime-host claim |
| Public ownership is unclear | Leaks/use-after-free across ABI | Direct Camp ownership review, borrowed/owned annotations, destructor tests, C/C# lifetime stress, no universal public retain/release |
| Managed finalization delays large native releases | Native pressure despite GC | Typed safe handles, independent child cores, memory-pressure reporting, optional deterministic release without routine requirement |
| Target logic leaks into Camp | Duplicated truth and divergent output | Dependency review rejects compiler target tables/layout code; all concrete target tests live in Waystone |
| Extension aggregation is nondeterministic or too large | Different semantics by load order or unusable legacy memory | Canonical IDs/order, explicit overlap witnesses, interned strings/predicate DAGs, sparse assignments, backend-on-selection, and constrained synthetic-catalog tests |
| System-ABI fact silently overclaims portability | Wrong constants/layouts/imports on an untested libc/SDK | Facts select only implemented declaration families; stdlib flags enumerate supported facts explicitly; environment/toolchain is recorded and newly discovered ABI differences receive a tested variant/fact |
| Replacing stdlib C changes native behavior | File/time/UTF/atomic regressions or bootstrap dependency | Inventory alpha C and headers, preserve header spellings privately, check private layouts against real headers, run the same `@test` suite under both compilers, prove interpreter/AOT parity, and remove C only after the corresponding evidence passes |
| C99 work dominates critical path | Self-hosting delay | Keep C99 completion as a Waystone product track with explicit gates; it hardens WIR but does not gate initial direct Camp lowering beyond the documented foundation |
| Monorepo conflates releases | Accidental coupled publication | Separate release commands, versions, notes, archives, installers, credentials/gates, and no implicit root `release-all` |
| History migration loses provenance | Maintenance and attribution loss | Rehearse history-preserving import; archive original repositories/tags; record approved exceptions |
| Bootstrap becomes irreproducible | Inability to trust/recover compiler | Pinned stage inputs, normalized paths/order/timestamps, semantic comparison, signed/checksummed trusted release recovery |
| Platform-specific regressions escape implementation-host testing | Broken stdlib/target behavior on another primary family | Required Windows/Linux/macOS milestone matrix for platform code, target-specific evidence beyond it, and scheduled other-platform insurance for generic code |
| Public APIs are technically accurate but inaccessible | Callers misuse ownership, status, or target behavior | Basic public doc comments in consumer language, generated-doc/metadata checks, and API review with non-expert caller perspective |
| Technical debt accumulates behind milestone pressure | Brittle modules, duplicated policy, expensive late rewrites | Debt/refactoring ledger at every major gate; implement accepted near-term refactors before closure; classify every deferral with revisit trigger |

## 11. Completion-accounting protocol

Every checkbox in these three plans has a stable identifier. Before a gate or
the program is declared complete, every criterion must have exactly one closure
record:

- `COMPLETE` with links/paths to tests, artifacts, measurements, documentation,
  and the validating revision;
- `NO_LONGER_RELEVANT` with the approved decision that invalidated its premise;
- `SUBSUMED` with the exact replacement criterion ID and evidence that the
  replacement is at least as strong; or
- `APPROVED_OMISSION` with owner, rationale, impact, risk acceptance, and date.

“Deferred,” “not tested here,” or an unchecked box is not closure. A criterion
cannot be marked complete solely because code exists: its stated verification
must pass. Conditional platform tests require both deterministic offline
structure tests and named CI/native evidence; unavailable local hardware is not
an omission.

The root validation report enumerates every criterion from all three documents,
its state, evidence, and any approval. It fails if an ID is missing, duplicated,
closed by a nonexistent replacement, or left open at a claimed-complete gate.

## 12. Final program success criteria

- [ ] **PF.1** The compiler is written in Camp, compiles itself, and ships
  without a normal runtime/build dependency on .NET or the C# compiler.
- [ ] **PF.2** Waystone ships as an independently installable and independently
  releasable product on its declared first-class platforms.
- [ ] **PF.3** Camp build/run/test/coverage/debug works out of the box in
  interpreted mode without a C compiler.
- [ ] **PF.4** Native executable and shared-library publication is performed by
  Waystone-owned targets; Camp contains no target-specific generation policy.
- [ ] **PF.5** A single target-agnostic WIR package containing complete Camp API
  metadata and documentation is consumable across multiple targets without
  source or producer compiler.
- [ ] **PF.6** Host materialization omits inactive/unreachable target code,
  lightly optimizes, remains debuggable, and is never accepted as a portable
  package artifact.
- [ ] **PF.7** Batch medium-project compilation and basic IDE services pass the
  recorded legacy memory/time envelopes with full useful diagnostics.
- [ ] **PF.8** Camp, generated-header C, and GC-managed C# clients exercise the
  same exported service contract and ownership tests.
- [ ] **PF.9** Source breakpoints, pause, logical stepping, scopes, values,
  provenance, traps, coverage, and read-only evaluation are verified through
  interpreted WIR.
- [ ] **PF.10** Camp and Waystone occupy the documented beta structure, retain
  explicit acyclic `.campbuild` edges, and preserve imported history as approved.
- [ ] **PF.11** Camp and Waystone release rehearsals can run independently from
  the same repository revision and produce separate artifact sets.
- [ ] **PF.12** Waystone's fixed version 1 fact vocabulary and extensible target
  catalog are the only concrete target authority; Camp consumes facts/specs
  verbatim and derives its own flags without a copied target table.
- [ ] **PF.13** A normal closed-beta stdlib/compiler build contains no C source
  inputs and requires neither a host C compiler nor the Waystone C99 frontend;
  selected UTF, atomic, file, and time behavior passes the owning product tests.
- [ ] **PF.14** Shared `ENG.*` criteria pass: READMEs, public/internal comment
  policy, three-platform platform-code evidence, periodic generic portability
  coverage, and gate-by-gate implemented refactoring decisions are current.
- [ ] **PF.15** The closure report contains no unresolved criterion from any of
  the three canonical plans.

When these criteria pass, the desired result is not merely a replacement
`campc`. It is a portable compiler platform whose command-line, editor,
debugger, package, and embedding experiences all observe the same Camp source
and semantic truth, with Waystone serving both as an independent product and as
Camp's execution/target foundation.
