# 3. Self-Hosted Camp Compiler Architecture Plan

Status: canonical Camp compiler architecture and outstanding-work plan  
Program context: `1-self-hosting-program-plan.md`  
Required Waystone contracts: `2-waystone-product-plan.md`

## 1. Purpose and authority

This document completely describes the planned self-hosted Camp compiler: its
project/module organization, compiler-as-a-service architecture, public Camp
API, metadata schemas, incremental model, legacy-resource behavior, Waystone
integration, interpreted run/debug/test/coverage experience, tooling, packages,
native ABI use, managed wrappers, and bootstrap completion.

It owns only Camp work. The Waystone plan owns all changes to WIR storage,
verification, generic metadata tables, predicates, materialization, runtime
mechanics, targets, AOT, objects, and Waystone releases. This plan treats those
as versioned dependencies and states how Camp uses them; it does not duplicate
their implementation tasks.

Together with its two companion documents this plan supersedes the previous
self-hosting/monorepo plan, metadata assessment, and
`self-hosting-program-wip.md`. Current `dev/docs` language, semantics, compiler,
standard-library, and LLM coding guidance remains the
behavioral authority unless this plan explicitly defines a replacement
artifact or ownership boundary. Frozen proposal documents are historical, not
current contracts.

## 2. End-state architecture

The compiler is an embeddable, incremental, long-lived service written in Camp.
Commands and protocols are compositions of service queries:

```text
Camp API clients
  campc | legacy IDE plugin | LSP | DAP | test/coverage | embedders
        |
        v
CompilerService
  workspace + immutable snapshots + budgeted incremental store
        |
        +--> full-fidelity syntax and source diagnostics
        +--> symbols, semantic models, flow/lifetime analysis
        +--> Camp API metadata and documentation
        +--> portable Camp lowering and WIR fragments
        +--> package WIR emission
        +--> host materialization -> interpreted run/test/debug/coverage
        `--> publication request -> Waystone target/AOT artifact plan
```

There is one parser, project loader, semantic engine, lowering pipeline,
metadata model, and source-debug model. CLI, IDE, LSP, DAP, tests, and foreign
hosts do not maintain private variants.

## 3. Scope, constraints, and non-goals

### 3.1 Required capabilities

- Parse malformed and valid Camp with full source fidelity and recovery.
- Provide immutable versioned solution/project/document snapshots.
- Bind and analyze all current Camp source and expanded ABI semantics.
- Produce stable structured diagnostics independently of emission.
- Incrementally reuse syntax, declarations, semantics, lowering, WIR, metadata,
  and materialized functions when exact fingerprints permit.
- Load source and target-agnostic compiled WIR packages as equivalent dependency
  surfaces.
- Emit complete Camp metadata tables and documentation embedded in WIR.
- Run, test, cover, pause, inspect, evaluate, and debug through interpreted
  host-materialized WIR.
- Publish native artifacts only through Waystone target services.
- Expose one direct Camp API that is natural in Camp and mechanically natural
  across Camp's C ABI.
- Build and provide basic IDE services under legacy memory constraints.
- Compile itself and support a documented trusted-release bootstrap chain.

### 3.2 Explicit non-goals

- A second C-specific API, universal handle layer, or hand-maintained FFI façade.
- A compiler-owned target catalog, ABI classifier, object writer, linker policy,
  or native code generator.
- WIRS text or a Waystone subprocess in normal in-process compilation.
- A managed/sandboxed interpretation model, virtual filesystem, syscall
  interception, or suspension inside arbitrary native calls in v1.
- Full LSP indexing on NT/9x/XP-era hardware.
- Retaining all syntax trees, bound bodies, CFGs, metadata rows, portable WIR,
  and materialized WIR simultaneously.
- Treating API headers or JSON as canonical compiled dependency inputs.
- Reorganizing alpha or any repository outside beta to match beta conventions.

## 4. Compiler project and module graph

### 4.1 Project placement

The compiler is the multi-module `beta/projects/camp-compiler` product. All
compiler declarations use the single namespace:

```camp
namespace Camp;
```

There is no `Camp::Compiler`, `Camp::Syntax`, or module-derived namespace.
Modules are `.campbuild` dependency boundaries; declarations carry sufficiently
specific names to remain clear in the flat `Camp` family.

The project contains `docs/`, `modules/`, project-wide `tests/`, optional
ignored `tmp/`, `tools/`, and ignored deliverable `bin/`. Shipped front ends are
modules, not scripts. Product build, migration, generation, profiling, release,
and validation orchestration lives under `tools/`.

`camp-compiler/README.md` explains this layout, the module dependency graph,
direct stdlib/Ext/Waystone/toolchain dependencies, normal build/test/bootstrap
entry points, generated roots, and independent Camp release path. A compiler
module adds a README when generated inputs, retained caches, protocol assets, or
dependency constraints are not clear from the project README and `.campbuild`.
The single-module `std-lib` and sponsored Ext projects follow the shared project
README contract.

### 4.2 Recommended module responsibilities

| Module | Responsibility | Principal dependencies |
|---|---|---|
| `camp-core` | Compact IDs, spans, versions, statuses, diagnostics, cancellation, budgets, common tables | beta stdlib only |
| `camp-syntax` | Source text, lexer, parser, full-fidelity green records, red cursors, syntax diagnostics | core |
| `camp-build` | `.campbuild`, pragmas, project definitions/options; no target implementation | core, syntax |
| `camp-packages` | Catalog, locks, restore inputs, source/WIR package loading, integrity/compatibility | core, build, metadata boundary |
| `camp-symbols` | Immutable authored-plus-Camp-addressable declaration graph, namespaces, types, members, source/ABI identity, origin and collision domains | core, syntax |
| `camp-semantics` | Binding, overloads, conversions, generics, interfaces, flow, lifetimes, diagnostics | symbols, syntax, build |
| `camp-expansion` | Feature-oriented visible declaration and ABI expansion, shared naming/collision contracts, reconstruction recipes, source-origin chains | semantics, symbols |
| `camp-lowering` | Lower already-resolved Camp semantics, including async/iterator implementations and implementation-only helpers, to portable typed control flow | expansion, semantics |
| `camp-metadata` | `camp.api` and `camp.wir-map` schemas, readers, writers, queries, JSON/doc projections | symbols, semantics; generic Waystone table views at boundary |
| `camp-wir` | Direct portable WIR emission/reading, provenance, fragment bridge | lowering, metadata, selected Waystone modules |
| `camp-workspace` | Immutable snapshots, overlays, query graph, retention, persistent cache | syntax, build, packages, semantics |
| `camp-execution` | Run/test/coverage composition over materialized WIR | service/compiler products, selected Waystone modules |
| `camp-debug` | Source breakpoints, logical frames/scopes/values, expression evaluation, hot-reload compatibility | semantics, lowering, execution, selected Waystone modules |
| `camp-publish` | Camp artifact plans and delegation to a resolved Waystone publication target | compilation/WIR/metadata, selected Waystone modules |
| `camp-service` | Exported coherent Compiler API over lower modules | applicable compiler modules |
| `camp-cli` | `campc` command adapter | service, Ext arg/ANSI/JSON as needed |
| `camp-lsp` | JSON-RPC/LSP adapter | service |
| `camp-dap` | DAP adapter | service/debug |
| `camp-test` | Shipped test host/runner adapter | service/execution |

This graph is refined before scaffolding, remains acyclic, and avoids tiny
modules without dependency value. `camp-core`, `camp-syntax`, `camp-build`,
`camp-symbols`, and most of `camp-semantics` do not depend on Waystone. Concrete
Waystone dependencies begin at generic metadata physical views, portable WIR,
execution/debug mechanics, and publishing. A small language-neutral target fact
interface may be passed inward without importing target implementations.

### 4.3 Files, tests, and dependencies

Sources use `camp_<lower_snake_case_feature>.camp`; tests normally use
`camp_<feature>_tests.camp`. Module tests live under that module. Tests spanning
compiler modules live at `camp-compiler/tests/`. There is no synthetic
integration-test module.

During development every beta dependency is a direct `.campbuild` reference,
including beta stdlib, Ext packages, Waystone modules, and sibling compiler
modules. No compiler module references alpha source. The alpha compiler is only
an external bootstrap executable. Package references replace direct internal
references only after self-hosting, API stabilization, and authority cutover.

## 5. Architectural principles

1. **Snapshots are truth.** Every query result names or retains an immutable
   snapshot/version; mutable “current” state is never silently consulted.
2. **Diagnostics are results.** Bad source still yields trees/models and
   diagnostics. Routine invalid, missing, stale, cancelled, incompatible,
   corrupt, busy, or resource-limited outcomes use statuses/results.
3. **Source, semantic, ABI, portable WIR, materialized WIR, and runtime IDs are
   distinct.** Mappings are explicit and provenance-preserving.
4. **Portable truth precedes target selection.** Target changes do not reparse
   or redefine Camp source semantics.
5. **Waystone is the sole target authority.** Camp owns logical requests and
   source interpretation, never concrete target policy.
6. **Core calls are synchronous and deterministic.** Hosts schedule work.
   Cancellation/progress are explicit; parallelism is optional and budgeted.
7. **Compiler I/O and interpreted-program I/O are different.** Compiler source,
   package, and artifact access may be abstracted; stdlib private native
   declarations and user `extern` calls execute directly through selected
   imports.
8. **Peak memory is a correctness requirement.** Every expensive stage has a
   partition key, compact summary, release point, and spill/recompute policy.
9. **IDs are compact and local.** All public/internal entity IDs are 32-bit or
   narrower and meaningful only with an owning object. Persistent hashes are
   separate.
10. **One declaration, one ABI.** If an exported Camp API declaration has an
    awkward generated native shape, redesign that Camp declaration rather than
    add a foreign-only twin.

## 6. Object model, ownership, and memory

### 6.1 Long-lived roots

`CompilerService` is a configuration root plus budgeted shared caches. It owns
compiler/language/schema versions, selected stdlib and package catalogs, a
pinned Waystone target-catalog view, compiler I/O/progress hooks, allocation and
cache budgets, bounded interning, persistent-cache configuration, and telemetry.
It is not a process singleton.

`Workspace` coordinates mutation for a snapshot lineage: project discovery,
open-document overlays, edits, and atomic publication. Workspace mutation is
serialized. Published snapshots are immutable and may be queried concurrently
only when the profile/budget reserves the required working sets.

The current closed-project service path also accepts a logical root build file
or build-option tokens with all build, response, and source documents supplied
in memory. The build layer classifies the same directives used by the CLI and
expands selected response files before graph loading; active relative paths
are based on the declaring file. The service compiles the resulting workspace
graph without host-file fallback. A small exported native shared API exposes
this path, diagnostics, sessions, and log delivery to external Camp consumers;
the CLI's own service dependency remains static.
Response-file failures retain their source span, owned logical document paths,
and an ordered informational diagnostic for each include edge leading to the
failure; callers can resolve those one-based document IDs after releasing the
request inputs.

### 6.2 Snapshot graph

```text
SolutionSnapshot
  ProjectSnapshot[]
    ProjectId + VersionStamp + ProjectOptions
    DocumentSnapshot[]
      DocumentId + VersionStamp + SourceText + logical path
    ProjectReference[]
    PackageReference[]
    StandardLibraryReference
```

An edit returns a new solution. Unchanged compact roots and immutable backing
cores may be shared. A snapshot retains source/project roots and dependency
summaries, not every optional syntax/semantic/lowered/WIR product. Products are
evictable and recomputable. `BATCH_LEGACY` retains one implicit current snapshot
unless the caller explicitly owns another.

### 6.3 Public product shapes

Opaque heap-only owners are exported `escaped class` types, including service,
workspace, snapshots that require independent ownership, source text, syntax
tree, semantic model, compilation, package artifact, materialized module,
metadata document, execution/debug/test sessions, pause/value inspection, and
large paged results.

Small immutable descriptors are normal structs/newtypes: IDs, spans, locations,
options, status-bearing small results, diagnostic summaries, completion items,
breakpoints, stack-frame summaries, value summaries, test cases, coverage spans,
and event records. They are not `fixed struct` merely because they contain an
owned/borrowed pointer. `fixed struct` is reserved for genuinely address-
sensitive non-copyable value storage. There is no “fixed enum”; enums omit an
explicit carrier unless packing/format requirements genuinely require one.

An owning class result is created within the caller's allocator policy and is
deleted normally. Borrowed arrays/pointers are `scoped` and live with their
owner. An independently owned child façade retains the backing generation it
needs, so deleting a parent façade does not invalidate that child. Stop-bound
debug views are an exception: their contract explicitly expires on resume.

### 6.4 Reference-counting decision

The public API does not expose `retain`/`release` and does not make every object
reference counted. Selective coarse backing cores may use reference counts
internally: source buffers, syntax arenas, immutable snapshot cores, package
images, WIR generations, and function versions. Nodes/table entries do not have
individual counts. Counts are non-atomic in confined domains and atomic only
when a core crosses threads. Backreferences use owner-scoped IDs; caches own
policy/weak references. A public clone, where useful, creates another small
ordinary owning façade.

This gives Camp callers ordinary create/delete semantics, C callers generated
create/destroy functions, and managed wrappers GC/finalizer ownership without
infecting the API with a lifetime protocol.

### 6.5 IDs and spans

- `DocumentId`, `ProjectId`, `SyntaxId`, `SymbolId`, `CompilationId`, portable
  and materialized `WirEntityId`, `CodeVersionId`, `ExecutionId`, `StopId`,
  `FrameId`, `ScopeId`, and `ValueRef` are 32-bit owner-scoped indices or
  generations.
- Tables never reuse a live slot. Before generation ambiguity/overflow they
  retire and rebuild the owner.
- Cross-snapshot symbol correspondence uses logical declaration keys, not a
  globally permanent wide resident ID.
- Compiler spans are half-open UTF-8 byte ranges with 32-bit start/length.
  Line/column and LSP UTF-16 are derived views.
- Content hashes, package identities, declaration keys, logical paths, and cache
  fingerprints may be wider on disk but are stored once in indexes, not copied
  into every node/reference.

### 6.6 Resource profiles and budgets

`BATCH_LEGACY`, `IDE_BASIC`, and `TOOLING_FULL` have the meanings in the program
plan. A zero budget selects a conservative profile default, never unbounded
memory. `BATCH_LEGACY` defaults to one worker, no history/background work, one
active body/partition, and no LSP/debug indexes. `IDE_BASIC` retains a small
bounded open/recent document set and compact declaration/name indexes.

Each parser partition, body binder, flow analysis, lowering, metadata emission,
WIR emission, materialization request, and publication request allocates from a
phase/partition arena with a high-water estimate and wholesale release point.
Required state has priority over optional red views, completion indexes, traces,
history, display caches, and cache staging. Under pressure the scheduler evicts,
reduces concurrency, chooses a smaller partition, spills serializable summaries,
or recomputes. If none fits it returns a stage/budget resource diagnostic rather
than exhausting unpredictably.

## 7. Source text and syntax

### 7.1 Source text

`SourceText` is immutable UTF-8 with content hash/version, efficient slices, a
compact 32-bit line-start table built once, and optional UTF-16 indexes only for
open documents/clients that request them. Batch mode may use contiguous or
streamed backing; edited documents may use chunk/piece storage. Paths are
interned per solution and diagnostics carry a path-table ID.

### 7.2 Full-fidelity tree

The parser retains tokens, leading/trailing trivia, comments, directives,
skipped text, and missing/recovery tokens. Malformed input still has one root and
tight expected-token diagnostics.

The representation is compact green/red:

- green nodes are immutable parentless position-independent records in
  per-tree/snapshot arenas, using 32-bit kind/width/child indices and separate
  payload tables rather than one heap object/pointer list per node;
- red nodes are lazy snapshot-bound cursors/views carrying green index,
  parent/path, absolute offset, tree, and document identity; not every green
  node gets a persistent red allocation; and
- ordinary trivia is primarily source ranges; structured trivia is materialized
  only where language/tool queries need it.

Incremental parsing re-lexes a conservative window, locates reusable enclosing
boundaries, and shares unaffected green subtrees. Full parse fallback must
produce equivalent syntax and diagnostics. Interning is bounded/local; there is
no immortal process-wide pool of all identifiers/subtrees.

Batch compilation may parse one document, extract compact declarations, analyze
requested bodies, retain diagnostics, and release document syntax when no
caller-owned result needs it.

### 7.3 Syntax surface

Syntax queries expose kind, ID, span/full span, missing/generated state,
children/tokens/trivia, diagnostics, source slices, and navigation. Syntax does
not expose semantic symbols. Compiler-generated expansion/lowering forms remain
outside the user's syntax tree and carry origin chains to source spans.

Completion criteria:

- [ ] **SYN.1** The parser accepts the full supported language/build-file corpus
  and produces deterministic full-fidelity trees and diagnostics.
- [ ] **SYN.2** Recovery fixtures continue after independent lexical,
  declaration, expression, generic, type, and statement errors with tight spans.
- [ ] **SYN.3** Random edit sequences make incremental and clean full parse
  equivalent for syntax shape, source text, and diagnostics.
- [ ] **SYN.4** Green-tree memory measurements demonstrate compact table/arena
  representation and lazy red allocation under both legacy profiles.
- [ ] **SYN.5** Very large/deep/hostile inputs respect size/depth/work/diagnostic
  limits without stack or arithmetic failure.
- [ ] **SYN.6** The syntax module has no Waystone dependency.

## 8. Declarations and semantic model

### 8.1 Semantic layers

The compiler keeps distinct, queryable views:

1. collect declarations, namespace/import participation, metadata, and
   normalized effective `requires` predicates without deleting alternatives;
2. bind declared source types, signatures, generics, aliases, callspecs,
   typespecs, and availability contexts;
3. create deterministic compiler-owned declaration-expansion skeletons that
   Camp can name or call, merge them with authored declarations, and reserve
   their source/member/callable/native identities;
4. validate declaration rules, visibility, availability implication,
   configured flow proofs, interface/override contracts, source API, expanded
   components, and collisions across authored and generated identities;
5. bind bodies, conversions, overloads, calls, lifetimes, initialization,
   destruction, `configured(...)`, exceptions/checked throws, iterators, async,
   delegates, properties, interfaces, generics/capabilities, tests, and
   compile-time forms;
6. complete ABI shapes and private body-dependent expansion layout without
   changing any addressable declaration identity;
7. lower only after semantic decisions are complete, adding only explicitly
   implementation-only frames, contexts, adapters, temporaries, and helpers
   while retaining predicates and source provenance; and
8. emit source metadata and portable WIR from the appropriate views.

`SemanticModel` is document-oriented for tooling. `Compilation` is project-
oriented and closes over references, std, packages, build options, language
profile, and symbolic configuration.

### 8.2 Symbol graph

The immutable `SymbolId` graph contains authored declarations and every
compiler-created declaration that Camp can name or call. It distinguishes
declaration origin (`AUTHORED`, declaration expansion, ABI expansion,
implementation lowering, runtime); Camp lookup participation from ABI-only or
implementation-only identity; source types from expanded ABI shapes;
declared/inherited/synthesized/extension members; namespace participation from
project/emission participation; source names from deliberately imposed foreign
names; source visibility from exported native surface; normalized availability
predicate/proof context; API reconstruction policy; and each applicable
collision domain. These are independent facts rather than implications of a
single generated/source category.

Queries explicitly select `SOURCE`, `EXPANDED_CAMP`, `EXPANDED_ABI`, or
`LOWERED` where ambiguous. Tooling defaults to the concise source presentation
but may expose the expanded Camp view. Camp-addressable expansion declarations
are real symbols with stable 32-bit-or-smaller IDs and origin chains. ABI-only
and implementation-only helpers never enter ordinary Camp lookup merely because
they have emitted symbols. Lowering never creates a Camp-addressable identity or
decides a source collision for the first time.

### 8.3 Availability semantics

Camp parses one source graph. Effective availability composes module, file,
enclosing, and declaration `requires`. Direct `configured(EXPR)` conditions
provide positive/negative flow proof according to current semantics. All
alternatives are parsed and type-checked under their predicate; unavailable
branches are not unchecked token islands.

Before WIR emission, Camp proves that a use under context `C` implies the
declaration requirement `D`, unless flow establishes a narrower configured
context. It diagnoses contradictions, unguarded uses, possible overlapping
alternatives, missing required alternatives, and invalid conditional interfaces
or exports with source locations. Flags are not assumed exclusive without a
declared relation.

Camp lowers its normalized Boolean predicate graph and source provenance to the
versioned language-neutral Waystone contract. It does not evaluate concrete
target facts from a private table. Project-owned selected facts are passed as
materialization inputs; target facts come from the resolved Waystone target.

Before parsing target-sensitive source, the service creates a Waystone catalog
builder containing built-ins, loads every explicitly configured extension,
freezes the catalog, and imports the complete aggregate fact, type-spec, and
call-spec strings verbatim. Unknown source spellings are diagnostics against
that frozen universe. A compilation never changes catalogs midway and does not
maintain Camp aliases, numeric copies, or version mappings for target atoms or
specs.

Both build switches accept Boolean formulas:

```text
-d NAME="FLAG_EXPRESSION"
-c NAME="FLAG_EXPRESSION"
```

`-d` declares a module-owned flag with a symbolic default. `-c` configures a
configurable flag with a symbolic expression under the existing configuration
precedence rules. Existing bare and Boolean-literal forms remain valid.
`.campbuild` and `#build` use the same argument grammar and semantics as the CLI.

Argument-file expansion deliberately precedes project configuration. `@file`
is shorthand for an unconditional argument file;
`@{TARGET_EXPRESSION}file` selects an argument file using only facts from the
already selected/frozen Waystone target. Quoted expression text is accepted
inside the braces. Such an expression cannot reference a flag declared or
configured by its own or another argument file. Missing inputs, unknown or
non-target facts, recursive inclusion, and cycles retain complete include
provenance and are diagnostics.

After the selected argument-file graph is flattened, the compiler collects all
`--declare` and `--configure` occurrences before resolving any other argument.
`--declare`/`-d` is the sole named option that cannot carry a conditional
suffix. Declaration defaults, configuration formulas, and conditional
`--configure` occurrences form one dependency graph; evaluation follows
dependency order, never positional order, and unknown names, conflicts, and
cycles are diagnostics. Every other named argument may carry
`{CONFIGURATION_EXPRESSION}` and is selected only after the final configuration
is known. An inactive argument causes no path/glob, package, metadata,
extension, native-library, linker, or artifact work.

Representative spellings are:

```text
@{OS_MACOSX}extra-macos.campbuild
--include{OS_MACOSX} src/maconly/*.camp
--import{"OS_WINDOWS && ARCH_X64"} cairo=cairo64.dll
```

Normalized formulas retain name, documentation, scope, and provenance in
`camp.api` and remain symbolic in portable WIR rather than taking producer-host
values.

The standard library may declare semantic convenience flags from imported
facts, for example:

```text
-d STD_FILE="OS_WINDOWS || SYSABI_DARWIN || SYSABI_MUSL || SYSABI_GLIBC || SYSABI_WASI"
-d STD_TIMER="OS_WINDOWS || SYSABI_DARWIN || SYSABI_MUSL || SYSABI_GLIBC || SYSABI_WASI"
-d WIN16="OS_WINDOWS && ARCH_X16"
-d WIN32="OS_WINDOWS && !ARCH_X16"
-d WIN64="OS_WINDOWS && (ARCH_X64 || ARCH_ARM64)"
```

In the synchronized standard library the shared build file declares
`STD_FILE`, `STD_TIMER`, and `STD_PLATFORM_HOOKS`. Beta's own build file, which
the shared one includes optionally, configures the first two by formula and
leaves the third false. The bootstrap compiler configures all three by
expression in its own optional build file.

These formulas assert what that stdlib version implements, not individual OS
facilities. They are narrowed when an ABI supplies only part of a public
facility. There is no derived `SYSINT_POSIX`; a new extension `SYSABI_*` does not
enable stdlib support until declarations, formulas, and tests are deliberately
added.

`WIN32` intentionally means non-X16 Windows and therefore overlaps `WIN64` on
x64/ARM64; these names are convenience platform terms, not mutually exclusive
pointer-width facts. If repeated source conditions justify it, stdlib may add
private declared groupings such as:

```text
-d STD_POSIX_ABI="SYSABI_DARWIN || SYSABI_MUSL || SYSABI_GLIBC"
-d STD_SYSTEM_ABI="STD_POSIX_ABI || SYSABI_WASI"
```

Such groupings remain stdlib conveniences. A future `SYSABI_BIONIC` or other
extension atom stays outside them and outside public availability formulas until
stdlib supplies and tests the implementation deliberately.

Camp `long`/`ulong` and corresponding WIR `i64`/`u64` storage remain legal when
`HAS_INT64` is false: declarations, fields, loads/stores, copies, and ABI
transport are not removed. Operations requiring the complete ordinary 64-bit
set carry/prove `HAS_INT64` availability or fail for the selected target; the
compiler does not pretend the opaque carrier type itself is absent.

Pointer size is not a flag. Ordinary code may branch on `sizeof(void*)`; the
selected interpreter/AOT path can treat it as an ordinary late constant. V1 does
not need declaration guards such as `POINTER_32`/`POINTER_64` or numeric
`requires`. If a real future target needs declaration availability by width, an
extension may add Boolean facts, or a later language revision may admit a narrow
target-constant expression such as `requires(sizeof(void*) == 32)`. Neither
future surface is part of this plan's v1 contract or optimization criteria.

### 8.4 Lazy and partitioned body analysis

Declarations/signatures are eager enough for compact name/type/API indexes.
Bodies are deterministic work items: one function, initializer group, generated
state machine, generic-demand group, or dependency SCC. A detailed bound body
records exact dependencies (symbols, layouts, overload/callable selection,
constants, capabilities, availability facts), emits diagnostics/lowering/debug
summaries, then releases its arena.

Detailed CFG/lifetime/flow facts for every body need not coexist. Cross-module
algorithms export compact summaries and use bounded SCC work queues. Any
analysis with module-scale memory must document partition key, exported summary,
revisit condition, spill representation, and release point. A whole-module
algorithm without a lower-memory partitioned form is rejected.

Completion criteria:

- [ ] **SEM.1** The semantic corpus covers current declarations, names,
  visibility, calls, types, conversions, ownership/lifetimes, allocation,
  generics/capabilities, interfaces, async/iterators, attributes, tests, and ABI
  expansion.
- [ ] **SEM.2** Differential tests against alpha cover accepted programs,
  rejected programs, diagnostic codes/ranges, source metadata, and observable
  behavior; every intentional difference is approved/documented.
- [ ] **SEM.3** Availability proof tests cover nested/module/file/declaration
  requirements, positive/negative configured flow, overlap/exhaustiveness,
  conditional slots/exports, and guarded target extensions.
- [ ] **SEM.4** A medium module is analyzed body/SCC at a time within the legacy
  working-set budget without dropping diagnostics.
- [ ] **SEM.5** Source, expanded ABI, and lowered queries never expose generated
  helpers as ordinary source declarations and retain origin chains.
- [ ] **SEM.6** Frontend semantic modules contain no concrete target catalog,
  layout, object, or linker implementation.
- [ ] **SEM.7** `-d NAME=EXPR` and `-c NAME=EXPR` support symbolic acyclic
  formulas, preserve literal compatibility/configuration precedence and
  metadata provenance, and cannot mutate imported Waystone facts.
- [ ] **SEM.8** Loading a test Waystone extension adds its fact/type-spec/
  call-spec vocabulary to Camp parsing and analysis without Camp target logic;
  a differently frozen catalog coexists without changing an existing
  compilation.
- [ ] **SEM.9** `long`/`ulong` storage, copying, and ABI transport remain valid
  for `HAS_INT64=false`, while unsupported ordinary 64-bit operations require
  availability proof or produce a selected-target diagnostic.

### 8.5 Logging intrinsic recognition and lowering

Camp recognizes a fixed family of `extern` declarations whose effective
native symbol (`SymbolDescriptor.getNativeName()` — never raw syntax text)
begins with `__intrinsic_log_`, using the same five-step contract as the
atomic intrinsic bridge (Section 17.4): ordinary binding/overload selection
first; require a body-less `extern`; compare the effective native symbol
against an exact identity; validate exact return type, parameter count,
names, types, and qualifiers, and reject `@import`/a nondefault call spec on
a match; diagnose a matching identity with a malformed declaration as a
semantic error, never a fallback external call; and leave a nonmatching
declaration or ordinary source name to completely ordinary Camp rules — no
source identifier is globally reserved and no special-cased collision
diagnostic exists. One shared intrinsic-contract table in the lowest
practical semantic layer is consulted by both declaration validation and
call lowering so they cannot drift apart.

The exact scalar (`__intrinsic_log_bool`, `__intrinsic_log_i8` through
`__intrinsic_log_nuint`, and their `__intrinsic_log_hex_*` counterparts),
text (`__intrinsic_log_string`), and byte (`__intrinsic_log_utf8_array`,
`__intrinsic_log_hex_array`, each with an array-parameter and an explicit
pointer-plus-`nuint`-length overload) identities are frozen by the logging
proposal and the companion Waystone plan (Section 10.6); this plan does not
duplicate that table and treats it as authoritative.

Portable lowering represents the operation explicitly rather than
overloading the generic `LoweringOpcode.INTRINSIC` with a hidden string
convention, and never creates a `LoweringOpcode.CALL_EXTERN` only to rewrite
it later:

- `LoweringOpcode.LOG` carries value/pointer plus an optional length as
  ordinary value operands;
- a compact `LoweringLogKind` mirrors the language-neutral WIR `WirLogKind`
  values; and
- an array-shaped declaration is validated in source form, then uses the
  compiler's ordinary ABI expansion to obtain the pointer and `nuint`
  length, evaluating each argument exactly once in ordinary Camp order.

`camp-wir` maps `LoweringOpcode.LOG` directly to the Waystone `LOG` ABC
instruction (`A` the assigned value/pointer register, `B` the immediate
`WirLogKind`, `C` the assigned length register or zero). It emits no
function declaration, import, provider, callsite, callback thunk, or
call-base scratch, and portable-WIR dependency collection treats the
operation as self-contained and effectful — the same no-import-artifact
guarantee the atomic intrinsic bridge already provides for
`ATOMIC.XCHG`/`ATOMIC.CMPXCHG`.

`camp-service` exposes the same capture mechanism without leaking Waystone
types; see Section 14.8.

Logging intrinsic completion criteria:

- [x] **LOGC.1** Recognition matches the effective native symbol after
  ordinary binding/overload resolution, accepts the preferred spelling and
  `@symbol` aliases, and validates every exact scalar and memory signature
  in the frozen identity table.
- [x] **LOGC.2** Every malformed case (wrong return type, parameter
  count/name/type/qualifier, `@import`, nondefault call spec, non-extern or
  bodied declaration) on a matching identity is a semantic diagnostic, never
  a fallback external call.
- [x] **LOGC.3** A nonmatching declaration or ordinary source name follows
  completely ordinary Camp collision/lookup rules; no source identifier is
  globally reserved by this feature.
- [x] **LOGC.4** Explicit `LoweringOpcode.LOG` records carry correct
  side-effect flags and are provable by a lowering-layer snapshot/
  validation test; array declarations evaluate each argument exactly once
  in source order.
- [x] **LOGC.5** Emitted WIR contains the `LOG` ABC instruction and provably
  no import, provider, callsite, or helper-function artifact.
- [x] **LOGC.6** A regression test proves ordinary non-intrinsic `extern`
  declarations, including one that shares a name prefix without matching
  the exact signature, still lower as ordinary external calls.

## 9. Incremental compilation

### 9.1 Query graph

Every derived product is a pure query over versioned inputs:

```text
source -> tokens -> syntax -> declaration index
                         `-> document semantic queries

project options + declaration indexes + references
    -> symbol graph -> bound bodies -> portable lowered bodies
    -> Camp metadata rows -> portable WIR fragments

portable fragments + host target/profile/facts
    -> materialized module -> runtime/debug session

portable fragments + publication target/profile/facts
    -> native artifact plan
```

The incremental store key includes query kind, compiler/schema version,
normalized inputs, and dependency fingerprints. Values are immutable; residency
is policy. Large products use bounded LRU, validated persistent records, or
recomputation. Loading a cache entry may not exceed the current partition budget.

### 9.2 Fingerprints

Distinct fingerprints cover source bytes/text options; syntax/declaration
shape; documentation; source API; expanded/exported ABI intent; exact symbol
dependency buckets; individual bodies; project options and symbolic predicates;
stdlib API/implementation as applicable; package lock and package API/content;
lowered function semantics; portable WIR fragments/module tables; Camp metadata
schema/content; materialized target/plugin/profile/facts; and compiler/WIR/
runtime ABI versions. Timestamps can trigger hashing but are never semantic keys.

### 9.3 Invalidation

| Change | Invalidates | Remains reusable when fingerprints agree |
|---|---|---|
| trivia | positions/ancestors; docs if comment changed | declarations, semantics, WIR |
| function body | body bind/lower/WIR/debug for dependants | unrelated bodies/declaration graph |
| private signature | declaration bucket and exact dependants | unrelated projects/bodies |
| public API | project API and referencing queries | independent projects |
| exported ABI | expansion/export/WIR/native artifacts | source-only consumers unaffected by source signature |
| import/namespace/global declaration | affected lookup buckets and bodies | lookup-independent documents |
| source membership/build options | project graph and relevant queries | unrelated packages/projects |
| `requires`/configured | predicate and consumers | unrelated alternatives/syntax |
| package lock/API | referencing projects | unreferenced packages and source syntax |
| host target/facts | host materialized/runtime/debug | portable syntax/semantics/metadata/WIR |
| publication target | publication materialization/artifacts | host module and all portable products |

Conservative invalidation may schedule every body sequentially; it never means
retaining all rebound bodies. Full clean build remains the semantic oracle.

### 9.4 Observability

Optional streamed traces report query name/key, reuse/recompute, invalidation
reason, dependencies, elapsed time, peak/live bytes, spill bytes, and cache
source. Tracing is not semantic API and cannot become an unbounded retained
graph.

Completion criteria:

- [ ] **INC.1** Random edit/build sequences produce the same diagnostics,
  metadata, tests, and WIR behavior as clean rebuilds.
- [ ] **INC.2** Focused invalidation tests prove every row in Section 9.3 and
  demonstrate reuse of at least one unaffected downstream function/project.
- [ ] **INC.3** Cache corruption/version mismatch is detected, discarded, and
  recomputed without overriding source truth.
- [ ] **INC.4** Target/fact changes leave portable artifact bytes/hash reusable
  and invalidate only target-materialized results.
- [ ] **INC.5** Query traces explain every reuse/recompute in representative
  edits and remain within a bounded streaming memory allowance.
- [ ] **INC.6** Constrained builds demonstrate bounded cache loading and no
  simultaneous retention of complete portable/materialized application images.

## 10. Camp metadata architecture

### 10.1 Canonical role

Compact tables embedded in WIR replace generated Camp API headers and JSON as
the primary compiled dependency metadata. A downstream compiler normally reads
and validates table views directly. JSON, documentation models, conformance
reports, and wrapper-generator inputs are requested projections.

Using a compiled package instead of its source must not change anything a legal
downstream Camp compilation can resolve, type-check, document, or lower. This
requires a complete normalized semantic representation, not original whitespace,
comment delimiters, `using` layout, local statements, or function bodies.

Camp owns semantic validation. It consumes Waystone's immutable borrowed table
views and materializes source-semantic objects only on demand. Physical
validation is performed below Camp; Camp additionally validates declaration
closure, containment, type relationships, availability, projections,
documentation links, and source-to-WIR association roles.

### 10.2 Metadata sets

#### `camp.api`

`camp.api` is independent of executable WIR entity IDs and is complete enough
for source/API dependency consumption. Its schema includes at least:

| Table family | Required information |
|---|---|
| module/package | logical identity/version, metadata schema version, dependencies, source-interface completeness, required language/runtime capabilities |
| files/namespaces | normalized logical non-machine paths, namespace participation, file defaults |
| declarations | stable logical key, owner, kind, name, visibility, extern/test/static/abstract/virtual/sealed/escaped/shadow flags, availability, source location, authored/expansion origin, Camp/ABI addressability, collision roles |
| source types | primitive/named/pointer/array/optional/callable/generic/dependent-const/target-spec forms and source spelling where semantically needed |
| relationships | bases, interfaces, inheritance visibility, implemented slots, extensions, aliases, source references |
| fields/constants/enums | fields and static members, mutability/storage, enum values, inline constants, source/evaluated values where representable |
| callables | functions/methods/properties/constructors/destructors, callable kind, callspec, receiver, return, async/iterator, overload/ascription/slot roles |
| parameters | order, name, modifier (`in`, `out`, `within`, `thrown`), type, overload flag, default/source-capture expression, capability role/target |
| generics | parameters, constraints, capabilities, relationships and erasure/source contracts |
| exports/projections | source declaration participation, projected name/member/base/interface surface, logical ABI intent without concrete target layout |
| expansion contracts | explicit Camp-addressable generated declaration rows or schema-versioned deterministic reconstruction recipes, owner/origin links, predetermined source/member/component/native identities, semantic visibility and availability |
| availability | normalized predicate DAG; declarations/relationships guarded by it; `-d` default and `-c` configured formulas; flag documentation, scope, and provenance; imported target-fact references and abstract requirements without selected values |
| attributes | typed positional/named arguments, symbol references, ordinary metadata hints, deprecation/category/overload data |
| documentation | normalized summary/remarks/returns/parameters/type parameters/exceptions/examples/categories/overloads, child targets, symbol links/placeholders |
| external refs/stubs | stable module/entity keys and enough identity/type closure to resolve referenced declarations outside the selected local view |
| tests | test identity/name/location/summary/skip state/runner validity/body presence where test metadata is requested |

The schema stores one semantic superset rather than separate export/public/all
documents. Visibility, participation, projection, test, availability, origin,
and addressability fields derive views. A concise source presentation may omit a
Camp-addressable generated declaration only when a schema-versioned recipe
reconstructs exactly the same identity, lookup, visibility, availability, and
collision behavior for downstream compilation. Private locals, ABI-only or
implementation-only thunks/state types/helpers, native C statements, and
function bodies are excluded. Generated iterator state types/methods, interface
accessors, lifecycle surface, overload callable identities, retained readable
fields, and other language-defined addressable expansions are not excluded
merely because the compiler created them.

Export projections are represented because they are source/API semantics, but
the compiler's own public API does not use projections for Camp-owned types.
Aliases include resolved target kind/key where known. Type information is
structured; source text is retained only for constructs whose contract depends
on spelling (for example source-capture defaults and target/callspec forms).

#### `camp.wir-map`

`camp.wir-map` associates authored and Camp-addressable expansion semantic
identities with generic WIR references and Camp-defined roles such as
implementation function, lifecycle operation, interface table/slot, logical
export, global storage, ABI component, test entry, coverage region, sequence
point, evaluator root, or generated state-machine piece. One declaration may map
to several WIR entities and predicates. ABI-only and implementation-only
artifacts map to the semantic declaration/operation that caused them without
receiving a fabricated Camp lookup identity.

Camp generic callables are erased rather than monomorphized. Each generic
declaration and implementation role maps to one WIR implementation under its
declared contract: a representation generic uses the constraint's underlying
carrier, while `any`, `copyable`, and interface-constrained generics use erased
storage plus explicitly transported capabilities. Concrete type arguments remain
structured source/API/debug facts for checking, diagnostics, LSP, and debugger
presentation; they do not mint callable WIR identities, select executable bodies,
or become interpreter-visible generic types. `sizeof`, `typenameof`, and
`vtableof` reach execution only as ordinary declared capability operands.
Constructed generic type and static-storage identities remain distinct where the
language requires them, but they do not imply callable-body specialization.

Keeping this separate permits API/documentation tools to read `camp.api` alone,
keeps source metadata independent of WIR identity, and allows native/interface
companions to replace mappings without rewriting declarations.

### 10.3 Documentation policy

Complete package and library-interface WIR includes normalized doc comments and
documentation metadata. Doc comments already lower to metadata attributes;
symbol links, `%s`/literal-percent behavior, category defaults/inheritance,
overload summaries, parameter/type-parameter documentation, examples, and
deprecation text remain structured. Exact `///` versus block-comment syntax is
not compiled dependency data.

Runtime-only executables may intentionally strip high-level metadata/docs only
when marked incomplete and unusable as a Camp dependency. Documentation starts
inside `camp.api`; a separately strippable `camp.docs` set is introduced only if
measurements justify independent loading/stripping.

### 10.4 Package and AOT metadata

A portable compiled Camp package contains target-agnostic executable WIR,
complete `camp.api`, applicable `camp.wir-map`, and selected debug metadata. It
retains every configured alternative and no concrete target layout.

For a target-specific native static/library artifact, Camp supplies/preserves
its two schema sets while consuming the Waystone-generated native-interface set
and manifest described in the Waystone plan. Camp validates target/ABI,
selected availability/API, archive/hash, and originating portable identity when
such an artifact participates in a build.

### 10.5 Query and textual projections

Compiler metadata queries provide lightweight declaration/type/member/doc views
and bounded indexes over mapped/buffered tables. A friendly Camp-oriented JSON
projection may nest declarations, name schema-specific enums, and expand useful
relationships. It is not canonical storage. Generic lossless JSON/WIRS comes
from Waystone's physical facility.

Camp JSON supports pretty, compact, deterministic canonical, and streaming
modes. Wrapper generators, documentation tools, API conformance checkers, and
WIR processors can select schema/table/view/detail policies. Large output writes
to a stream/artifact sink; it is not returned by `prep`.

A Camp source projection prints a module's exported or public `camp.api`
declarations as Camp source: declarations only, in source order, with `extern`
callables and classes, folded constant values and no compiler-generated
declarations. It sits beside Camp JSON as a requested projection, written
through a text sink, and is never a dependency input or canonical storage. The
`campc metadata camp` command and the `api` golden mode use it; the golden mode
also re-analyzes the projected text, projects it again and compares it with
`api compare`. The plan is `journals/CAMP_SOURCE_PROJECTION_PLAN.md`.

Completion criteria:

- [ ] **META-C.1** `camp.api` and `camp.wir-map` have versioned schema documents,
  stable numeric table/column IDs, compatibility rules, and representative WIRS
  and query examples.
- [ ] **META-C.2** For every supported declaration/type/attribute/doc/
  availability category, compiling a downstream project from source and from
  package WIR produces equivalent symbols, diagnostics, lowering, and behavior.
- [ ] **META-C.3** Complete package metadata includes structured documentation
  and passes documentation-generator link/category/overload/example fixtures.
- [ ] **META-C.4** Metadata readers use borrowed table views and bounded indexes;
  declaration lookup does not allocate an object per row or parse JSON/header
  source.
- [ ] **META-C.5** One superset derives export, public/internal, all, test, doc,
  and source/expanded views without duplicated canonical documents.
- [ ] **META-C.6** ABI-only helpers and local implementation details are absent
  from source metadata, while every Camp-addressable expansion is represented or
  deterministically reconstructible and required projected/API closure is
  complete.
- [ ] **META-C.7** A stripped runtime artifact is marked incomplete and rejected
  as a Camp dependency; a complete artifact is accepted without source.
- [ ] **META-C.8** A native archive/interface-WIR mismatch in target, API
  selection, origin hash, or archive hash is rejected with structured details.
- [ ] **META-C.9** Camp-oriented JSON is deterministic/streamable and agrees with
  the table semantics; no normal build emits JSON unless requested.
- [ ] **META-C.10** API conformance tooling reports source/package schema changes
  by stable logical declaration keys rather than parsing readable ID strings.

## 11. Portable lowering and Waystone integration

### 11.1 Ownership boundary

Camp's semantic and declaration-expansion layers own every Camp identity and
legality decision: authored and Camp-addressable generated declarations,
overload selectors, predetermined names and collision domains, conversions,
lifetimes, interface/generic contracts, expanded value shapes, visibility,
availability, metadata roles, and source provenance. A Camp-addressable
expansion is present before bodies bind and exists in parallel with its authored
origin.

Camp lowering consumes those resolved identities and owns their implementation:
allocation/destruction/finally, interface/vtable operations, generic capability
transport, delegate contexts, optional/array storage, prepared invocation,
checked throws, async/iterator state machines, tests, coverage, and explicitly
implementation-only frames, contexts, adapters, temporaries, and helpers. It
does not mint a Camp-addressable declaration, choose a public generated name, or
reopen a source collision. Prep omission invokes the same resolved prep
declaration twice; it does not synthesize a prep-size callable.

It hands Waystone typed explicit control flow, symbolic storage/types, logical
imports/exports, normalized predicates, constraints/late facts, debug origins,
and portable fragments. From that boundary Camp consumes the versioned contracts
in the Waystone plan for verification, target resolution, selection,
materialization, runtime, debugger mechanics, and publication.

### 11.2 Three non-interchangeable products

1. **Portable fragments/`PackageWirArtifact`:** target-independent, optionally
   serialized, primary compiled package distribution.
2. **Materialized `WirModule`:** verified target-fingerprinted host execution
   module with inactive/unreachable alternatives omitted and light
   debug-preserving optimization; ephemeral and not a package input.
3. **Runtime session:** mutable interpreter objects/frames/globals/import state
   over one materialized module generation.

Publication sends portable inputs and a logical target request to Waystone. It
does not publish from a host `WirModule`. Ordinary run/debug may feed fragments
directly to materialization without first serializing a complete portable image.

### 11.3 Fragment granularity and provenance

Camp emits immutable per-function fragments plus module-level type, global,
logical import/export, string, predicate, late-constant, metadata, debug, test,
and coverage fragments. These can be mapped, streamed, cached, or spilled.

Every executable location retains:

```text
materialized WIR entity/PC
  -> portable WIR entity/origin PC
  -> CodeVersionId
  -> lowered Camp operation
  -> SymbolId / lexical scope / variable
  -> source-origin chain
  -> DocumentId + VersionStamp + TextSpan
```

Origins classify user, expansion, lowering, and runtime-helper code and choose a
preferred user span. Materialization selection and renumbering are represented
in mappings. Breakpoints in excluded alternatives report unavailable for the
selected target. Optimized-away values carry a reason rather than an invented
value.

### 11.4 Target façade

At service creation, Camp asks Waystone to create a builder already containing
built-ins, loads each configured extension path, and freezes it before any
target-sensitive parse. `campc` exposes repeatable
`--waystone-extension PATH`; embedders provide the same paths in service
options. Camp never scans for extensions, unloads them, or adds an extension to
an existing service/catalog.

The exported Camp `TargetCatalog`, `TargetDescriptor`, and `ResolvedTarget` are
read-only façades over the Waystone frozen catalog and selected target context.
They support bounded enumeration, host/logical selection, variants, facts,
type/call specs, identity/version/fingerprint, capability/artifact-kind status,
and diagnostics. They never copy layouts, behavior tables, extension callbacks,
or backend state into a Camp target database. Owned resolutions pin their
Waystone catalog/context; borrowed catalog rows remain owner-scoped.

Compiler frontend code consumes the aggregate atom/spec strings and conditional
behavior needed for source analysis. Materialization, interpretation, and
publication create the Waystone target context and query concrete widths,
layouts, conversions, qualifiers, FFI behavior, compilation, and linking from
it. A catalog/binding-only target such as initial Windows X16 remains useful to
compile and validate guarded source even when an execution/publication operation
returns unavailable.

The current compiler INI target system may be imported one-way into target
packages during transition but cannot remain an authority or fallback.

Completion criteria:

- [ ] **WIR-C.1** Representative primitives, aggregates, classes, interfaces,
  delegates, generics, allocation/lifetimes, checked errors, async/iterators,
  tests, attributes, and configured alternatives lower to verified portable WIR.
- [ ] **WIR-C.2** Serialized package WIR is byte-identical across producer hosts
  for identical logical inputs under the reproducibility contract and contains
  no selected host facts.
- [ ] **WIR-C.3** Ordinary run/debug uses direct package calls and no Waystone
  subprocess, WIRS text, or serialize/reread round trip.
- [ ] **WIR-C.4** Package artifact, materialized module, and runtime session APIs
  reject cross-role misuse and stale/incompatible identities.
- [ ] **WIR-C.5** Source-to-portable-to-materialized mappings cover every
  sequence point, variable location, generated operation, removed alternative,
  and code version in debug fixtures.
- [ ] **WIR-C.6** The compiler contains no concrete target ABI, layout, object,
  native import filename, linker, or packaging policy.
- [ ] **WIR-C.7** Service creation loads repeated explicit extension paths into
  a built-in Waystone builder and freezes exactly once before parsing; failures
  are structured service diagnostics and never leave a partly mutable catalog.
- [ ] **WIR-C.8** Camp façades enumerate the complete aggregate facts/specs and
  selected target/variant status without copying Waystone behavior/backend
  tables or assuming execution support.
- [ ] **WIR-C.9** Every WIR entity maps to an authored/expanded semantic identity
  or to an explicitly ABI-only/implementation-only origin; lowering creates no
  Camp-addressable identity, and direct/sugared calls to a visible expansion use
  the same pre-lowering `SymbolId`.

## 12. Execution, tests, and coverage

### 12.1 Execution flow

1. Resolve/pin the Waystone host target.
2. Request a host `WirModule` under run/debug profile and project fact values.
3. Create an `ExecutionSession` with entry/arguments, check policy, coverage,
   cancellation, and cooperative budgets.
4. Instantiate persistent runtime state and resolve logical imports normally.
5. Start an entry, test, or evaluator function.
6. Resume until completed, paused, trapped, yielded, or cancelled.

`campc run` uses this path. `campc test` discovers tests from Camp metadata and
creates fresh sessions according to test policy. Coverage attaches counters to
stable portable/materialized regions and maps them to source. Run, test,
coverage, and debug share the same lowering/provenance/runtime path.

### 12.2 No v1 RuntimeHost

The standard library calls its selected private native imports directly, and
user `extern` calls bind the same way. The interpreter does not turn file, console,
environment, allocation, time, process, or arbitrary native functions into
compiler-owned events. Such a call is atomic to the interpreter. Pause/cancel
is observed after it returns unless the native function independently
cooperates.

`CompilerIo` controls compiler source/build/package/artifact access only. It
cannot intercept calls made by interpreted code. Untrusted code requires an
external process/OS sandbox. Deterministic simulation, record/replay, and import
substitution are separate post-v1 architectures.

This boundary admits one narrow, specified exception. `LOG` (Waystone plan
Section 10.6) is a single core WIR observation operation with a bounded
display-line sink, recognized from a fixed Camp intrinsic identity family
(Section 8.5) and exposed to `camp-service` as `ExecutionLogSink` (Section
14.8). It does not authorize a general runtime-host, standard-I/O
interception, or syscall-observation architecture: ordinary file, console,
environment, time, and other native `extern` calls remain outside compiler
observation exactly as described above.

### 12.3 Async and iterators

Camp async/iterator lowering produces explicit state machines, resumptions, and
owned contexts. The runtime executes those WIR functions normally. Camp debug
metadata relates physical resumer frames and continuations into logical async
call chains. Native operations keep their ordinary API behavior; interpretation
does not manufacture asynchronous wait events around them.

Completion criteria:

- [ ] **EXEC.1** `run` completes/traps/yields/cancels through cooperative events
  and requires no C compiler or external Waystone process.
- [ ] **EXEC.2** Test discovery, execution, skip/failure/memory reporting, and
  coverage use metadata/WIR identities and match the supported current runner
  behavior.
- [ ] **EXEC.3** Console, file, environment, allocation, and representative
  `extern` calls execute through selected private/native imports with
  AOT-equivalent observable behavior.
- [ ] **EXEC.4** A controlled blocking native call proves pause remains pending
  until return and documentation/API never claim forced suspension.
- [ ] **EXEC.5** Async and iterator fixtures expose correct logical call chains,
  lifetimes, resumptions, and coverage/source regions.

## 13. Debugger and inspector

### 13.1 State and stop lease

```text
Created -> Running -> Paused -> Running
                  `-> Completed / Trapped / Terminated
```

Only the execution owner mutates runtime frames. An external pause request sets
a safe signal; it does not inspect live state. Every stop has a monotonically
increasing 32-bit `StopId`. Camp frame/scope/value references include or are
scoped by that stop and return `STALE` after resume.

`PauseSnapshot` is an immutable stop lease joining Waystone physical facts with
Camp symbols, scopes, expansions, lifetimes, async links, source origins, and
display rules. Resuming waits for/rejects active inspection according to policy
and never races raw reads.

### 13.2 Breakpoints and stepping

A source breakpoint includes logical document/path, line/column, condition, hit
policy, and log message. Binding against an exact compilation returns verified,
moved, pending, or rejected; resolved spans; all code/version locations; and an
explanation. Pending breakpoints rebind on compilation load.

Step into/over/out is defined over logical visible Camp sequence points and
logical frame depth; hidden generated ranges are skipped normally. Instruction
step is an expert WIR facility. Async mappings preserve logical depth. Temporary
step stops are side-table state.

### 13.3 Rich inspection

A pause exposes logical/physical frames; functions/symbols/source/PC/version;
lexical scopes and lifetime ranges; parameters, locals, captured values, `this`,
statics, globals; Camp type/declaration/value kind/ownership/mutability; formatted
and raw representations; address-space/object identity; and checked bounds,
initializedness, lifetime, and provenance.

Camp reconstructs arrays, delegates, optionals, interfaces, thrown values,
iterators, and async frames from expansion metadata. Unavailable values state
`OUT_OF_SCOPE`, `OPTIMIZED_AWAY`, `UNINITIALIZED`, `ENDED_LIFETIME`,
`UNSUPPORTED_ADDRESS_SPACE`, `PERMISSION_DENIED`, or `STALE`. Children are paged
and raw memory is policy-controlled.

### 13.4 Expression evaluation

Evaluation uses the same lexer/parser/binder/conversions/type system. It binds
against a selected frame, lowers an ephemeral WIR function, and executes in the
paused module context under a separate budget. Default mode is read-only:
assignments, mutating/native calls, and lifetime-changing operations are rejected
before execution. Side-effecting evaluation, if added, is explicit later and is
not a security boundary.

### 13.5 Hot reload

A new compilation is compared under the pinned target and selected facts. A
function is replaceable when selected availability, materialized call signature,
referenced type/layout contracts, captures, and runtime requirements remain
compatible. Its fragment is rematerialized and verified before the stable slot
changes. Active frames retain their old code/mappings; new calls use the new
version. Global/type layout, initialization, export ABI, or incompatible
function changes return a structured `RESTART_REQUIRED` report.

Completion criteria:

- [ ] **DBG.1** Breakpoints bind/move/pend/reject correctly across edits,
  configured exclusions, and code versions.
- [ ] **DBG.2** Into/over/out and expert instruction stepping match documented
  logical sequence points across calls, generated code, async, and exceptions.
- [ ] **DBG.3** Pause inspection reports logical/physical frames, scopes,
  reconstructed Camp values, paged children, raw bytes, and checked facts with
  no fabricated values.
- [ ] **DBG.4** Every stop-scoped operation rejects stale IDs after resume and
  no stress test races inspection with execution mutation.
- [ ] **DBG.5** Read-only evaluation accepts pure expressions and rejects every
  disallowed side-effect category before WIR execution.
- [ ] **DBG.6** Compatible function hot replacement preserves old active frames;
  incompatible type/global/export changes report restart with reasons.
- [ ] **DBG.7** Trap and stack diagnostics prefer Camp source while retaining
  portable/materialized WIR context for expert inspection.

## 14. The one exported Compiler API

### 14.1 Export rules

The canonical namespace is `Camp`. Camp-owned declarations are directly
`export` at their natural names. They do not use export projections and do not
use `@symbol` or another override merely to restate the natural native name.

Only standard-library types exposed by an exported signature are re-exported
under a Camp-owned name. For example:

```camp
namespace Camp;

export Std::Allocator as CampAllocator;
```

Other package types are wrapped by direct Camp-owned declarations rather than
projected. The generated ABI consequently names `CampAllocator` and natural
Camp-owned types such as `CampCompilerService`.

Every exported compiler API type and callable has a basic doc comment written
for callers, not compiler implementers. It explains purpose and, where relevant,
ownership/lifetime, borrowed-view validity, status/error behavior, availability,
side effects, resource limits, threading/concurrency, and pause/snapshot scope.
Necessary compiler or WIR terms are explained in accessible language. These
comments flow into `camp.api`, generated API documentation, and generated native
header comments.

Non-public APIs do not require blanket doc comments and may use more technical
language when documenting a real internal contract. Non-trivial parsing,
semantic, incremental, lowering, metadata, debug, ABI, and resource-management
code uses sparse implementation comments for invariants, ownership, edge cases,
and rationale. Comments do not restate straightforward code.

### 14.2 Language-shape rules

| Need | Camp form |
|---|---|
| heap-only owner | directly exported `escaped class` with constructor/factory and destructor |
| stable transparent value | ordinary exported struct |
| owner-scoped ID | exported newtype over 32-bit carrier |
| text/collections | counted arrays; ownership stated separately |
| owned result | escaped-class pointer allocated `within allocator` |
| borrow | `scoped` pointer/array tied to owner |
| ordinary read-only aggregate input | `const T*` or `const T[]` |
| generic transport | `in T` where generic semantics justify it |
| expected outcome | status-bearing result/diagnostics/event |
| exceptional checked failure | rare `thrown`, handled by every caller |
| caller result storage | `out T` |
| callback | delegate/once/interface according to source semantics |
| potentially large output | allocator-owned class, caller buffer plus required length, iterator, stream, or sink |
| small predictable prepared output | `prep` only when default stack storage is genuinely appropriate |

Constructors do not throw. Missing projects/packages, invalid source, target
incompatibility, cancellation, stale stops, traps, and resource limits are
routine results. Checked thrown errors are sparse exceptional seams, not an
alternate status mechanism.

`getXxx`/`setXxx` names are reserved for true property-access syntax: cheap,
field-like observations or assignments. Queries, lookup, enumeration,
serialization, copying, transforms, and commands use ordinary names. Enums have
no explicit carrier absent a packing/format need. Returned descriptor structs
remain copyable; `fixed struct` is not an ownership annotation.

### 14.3 Core declarations

Representative stable shapes (with omitted option/detail declarations required
to obey the same rules) are:

```camp
namespace Camp;

export newtype DocumentId: uint;
export newtype ProjectId: uint;
export newtype SyntaxId: uint;
export newtype SymbolId: uint;
export newtype VersionStamp: uint;
export newtype StopId: uint;
export newtype FrameId: uint;
export newtype ScopeId: uint;
export newtype ValueRef: uint;

export struct TextSpan { uint start; uint length; }
export struct SourceLocation { DocumentId document; TextSpan span; }

export enum OperationStatus {
    OK, CANCELLED, INVALID_ARGUMENT, NOT_FOUND, STALE, BUSY,
    BUFFER_TOO_SMALL, INCOMPATIBLE, INCOMPLETE, RESOURCE_LIMIT, FAILED
}

export struct Diagnostic {
    const char[] code;
    DiagnosticSeverity severity;
    const char[] message;
    SourceLocation location;
    const SourceLocation[] related;
}

export enum ServiceProfile { BATCH_LEGACY, IDE_BASIC, TOOLING_FULL }

export struct CompilerServiceOptions {
    ServiceProfile profile;
    nuint memoryBudget;
    nuint memoryCacheBudget;
    uint maxWorkers;
    uint retainedSnapshotLimit;
    string persistentCacheDirectory;
    const string[] waystoneExtensions;
    CompilerIo* io;
}
```

All arrays in `Diagnostic` are borrowed from their result owner; the exact
stable diagnostic ABI may use an opaque `DiagnosticSet` if measurements/evolution
review favors it. That choice is resolved before API freeze.

### 14.4 Compiler I/O

```camp
export interface CompilerIo {
    static CompilerIo* getProcess();       // true Process property
    SourceReadResult readSource(string path, within allocator);
    PathResult canonicalizePath(string path, within allocator);
    void reportProgress(const ProgressEvent* progress);
}
```

Large source/path results are allocator-owned, not `prep` or thrown. A null
service option selects `CompilerIo.Process`. A C host uses the generated vtable;
a managed host pins a managed implementation. This interface never mediates
interpreted program system calls.

### 14.5 Service, workspace, text, and snapshots

```camp
export escaped class CompilerService {
    CompilerService(const CompilerServiceOptions* options, within this.allocator);
    ~CompilerService();
    OperationStatus getStatus();
    scoped const Diagnostic[] diagnostics();
    Workspace* createWorkspace(within allocator);
    SourceText* createSourceText(const char[] utf8, within allocator);
    ParseResult parse(SourceText* text,
        const ParseOptions* options = null,
        CancellationToken* cancel = null,
        within allocator);
    scoped TargetCatalog* targets();
    scoped PackageCatalog* packages();
    string compilerVersion();
    MemoryUsage memoryUsage();
}

export escaped class Workspace {
    ~Workspace();
    WorkspaceResult createSolution(const SolutionDefinition* definition,
        within allocator);
    WorkspaceResult open(string buildFile,
        const WorkspaceOpenOptions* options = null,
        within allocator);
    WorkspaceResult applyChanges(const SolutionChange[] changes,
        within allocator);
    WorkspaceResult snapshot(within allocator);
}

export escaped class SourceText {
    ~SourceText();
    VersionStamp getVersion();              // property
    uint getLength();                       // property
    OperationStatus copyText(char[] destination, out uint required,
        TextSpan? span = default);
    SourceTextResult withChanges(const TextChange[] changes, within allocator);
}

export escaped class SolutionSnapshot {
    ~SolutionSnapshot();
    VersionStamp getVersion();
    scoped ProjectSnapshot* project(ProjectId id);
    scoped DocumentSnapshot* document(DocumentId id);
    scoped ProjectSnapshot*[] projects();
}
```

Workspace edits are atomic and expected-version mismatches return `STALE`.
Project/package/source diagnostics may live on a meaningful snapshot; only
failure to produce one makes the result unusable.

### 14.6 Syntax and semantics

```camp
export escaped class DocumentSnapshot {
    DocumentId getId();
    VersionStamp getVersion();
    scoped SourceText* getText();
    ParseResult parse(CancellationToken* cancel = null, within allocator);
    SemanticResult analyze(CancellationToken* cancel = null, within allocator);
}

export escaped class SyntaxTree {
    ~SyntaxTree();
    scoped SyntaxNode* getRoot();
    scoped const Diagnostic[] getDiagnostics();
    SyntaxToken findToken(uint utf8Offset, bool includeTrivia = false);
}

export escaped class SyntaxNode {
    SyntaxKind getKind();
    SyntaxId getId();
    TextSpan getSpan();
    TextSpan getFullSpan();
    bool getMissing();
    scoped SyntaxNode* getParent();
    scoped const SyntaxElement[] getChildren();
    OperationStatus copyText(char[] destination, out uint required);
}

export escaped class SemanticModel {
    ~SemanticModel();
    scoped Symbol* declaredSymbol(SyntaxNode* declaration);
    SymbolInfo symbolInfo(SyntaxNode* expression,
        CancellationToken* cancel = null);
    TypeInfo typeInfo(SyntaxNode* expression,
        CancellationToken* cancel = null);
    scoped Symbol* lookup(uint utf8Offset, const char[] name,
        const LookupOptions* options = null);
    scoped const Diagnostic[] diagnostics(TextSpan? span = default,
        CancellationToken* cancel = null);
    IdeOutlineResult* outline(const IdeQueryLimits* limits,
        CancellationToken* cancel = null, within allocator);
    DefinitionResult definitionAt(uint utf8Offset,
        CancellationToken* cancel = null);
    IdeCompletionResult* completeAt(uint utf8Offset, const char[] prefix,
        const IdeQueryLimits* limits,
        CancellationToken* cancel = null, within allocator);
    SignatureResult signatureAt(uint utf8Offset,
        CancellationToken* cancel = null);
}
```

Outline/completion are owning paged/capped result classes with complete,
incomplete, or cancelled state. Definition/signature may be small records. The
`IDE_BASIC` methods do not instantiate full-LSP references/token/workspace
indexes.

### 14.7 Compilation, WIR, metadata, and publication

```camp
export escaped class ProjectSnapshot {
    Compilation* compile(const CompilationOptions* options = null,
        CancellationToken* cancel = null, within allocator);
}

export escaped class Compilation {
    ~Compilation();
    OperationStatus getStatus();
    scoped const Diagnostic[] diagnostics(CancellationToken* cancel = null);
    scoped Symbol* symbol(SymbolId id, CompilationView view = SOURCE);
    scoped SemanticModel* semanticModel(DocumentId document);
    PackageWirEmitResult emitPackageWir(
        const PackageWirEmitOptions* options = null,
        CancellationToken* cancel = null, within allocator);
    WirMaterializeResult materializeWir(
        const WirMaterializeOptions* options = null,
        CancellationToken* cancel = null, within allocator);
    MetadataDocument* emitMetadata(const MetadataOptions* options = null,
        within allocator);
    scoped const TestCase[] tests();
    PublishResult* publish(const PublishOptions* options,
        CancellationToken* cancel = null, within allocator);
}

export escaped class PackageWirArtifact {
    ~PackageWirArtifact();
    bool getVerified();
    scoped const Diagnostic[] diagnostics();
    OperationStatus copySerialized(byte[] destination, out nuint required);
    OperationStatus writeSerialized(ArtifactSink* sink);
}

export escaped class WirModule {
    ~WirModule();
    bool getVerified();
    scoped const Diagnostic[] diagnostics();
    scoped ResolvedTarget* getTarget();
    ExecutionCreateResult createExecution(
        const ExecutionOptions* options = null, within allocator);
    DebugCreateResult createDebugSession(
        const DebugOptions* options = null, within allocator);
    TestRun* createTestRun(const TestRunOptions* options = null,
        within allocator);
}
```

Compilation exists with source errors. Package emission succeeds only with
verified target-agnostic output. Materialization succeeds only with a verified
target-specific host module. `WirModule` has no package serialization API.
Expert materialized exports use an explicitly temporary target-fingerprinted
artifact kind. Large serialization streams or uses caller buffers.

### 14.8 Execution and debug

```camp
export enum ExecutionEventKind {
    COMPLETED, PAUSED, TRAPPED, YIELDED, CANCELLED
}

export escaped class ExecutionSession {
    ~ExecutionSession();
    OperationStatus start(string entry, string[] args = default);
    ExecutionEvent resume(uint instructionBudget = 0,
        CancellationToken* cancel = null);
    void requestPause();
    scoped CoverageSnapshot* getCoverage();
}

export escaped class DebugSession {
    ~DebugSession();
    scoped const BreakpointBinding[] bindBreakpoints(
        const SourceBreakpoint[] values);
    ExecutionEvent start(string entry, string[] args = default);
    ExecutionEvent continue(uint instructionBudget = 0);
    ExecutionEvent step(StepKind kind);
    void requestPause();
    PauseResult pauseSnapshot(StopId stop);
    HotReloadResult applyHotReload(Compilation* newer);
}

export escaped class PauseSnapshot {
    StopId getId();
    scoped const StackFrame[] frames(StackView view = LOGICAL);
    scoped const Scope[] scopes(FrameId frame);
    scoped const Variable[] variables(ScopeId scope,
        nuint start = 0, nuint count = ^0);
    ValueInspection* inspect(ValueRef value,
        const InspectOptions* options = null, within allocator);
    EvaluationResult* evaluate(FrameId frame, const char[] expression,
        const EvaluationOptions* options = null, within allocator);
}

export escaped class ValueInspection {
    ~ValueInspection();
    InspectionAvailability getAvailability();
    ValueSummary getSummary();
    scoped const ValueSummary[] children(nuint start = 0,
        nuint count = ^0);
    OperationStatus copyRawBytes(byte[] destination, out nuint required);
    SourceLocation? getDeclaration();
    RuntimeProvenance getProvenance();
}
```

`PauseResult` is a copyable status descriptor containing a borrowed pause
pointer. Session resume invalidates it. Test and coverage classes similarly
offer cooperative resume, borrowed result arrays, document/region paging, hit
counts, and allocator-owned merge.

`ExecutionSession` additionally accepts an options structure carrying a
Camp-facing line sink and its normalized input limit, mirroring the Waystone
host sink contract (Waystone plan Section 10.6) without exposing Waystone
types:

```camp
export newtype ExecutionLogSink: delegate bool(const char[] value);

export struct ExecutionOptions {
    ExecutionLogSink logSink;
    ulong logInputLimit;
}
```

The session retains only the delegate value under Camp's normal delegate
lifetime rules; callback character views remain borrowed only for the
callback's duration, exactly like `WirLogSink`. `logInputLimit` uses the
same zero-default/round-to-24/~1 MiB-maximum normalization as
`WirRuntimeOptions.logInputLimit`. `CampWirExecutionSession` threads the
sink through direct `run`/`runWithArguments`, `start` followed by any number
of `resume` calls, budgeted stepping, every native-import/target-context
combination, and sessions whose target context is otherwise null — after
logging, host selection considers the log sink independently, so a session
with a sink configured never silently takes a hostless branch.
`ExecutionResult` stays a bounded terminal status/exit-code/diagnostic
value; a capture host wanting CLI-equivalent output appends each callback
value plus LF itself. Missing/rejecting log sinks, null logging inputs,
truncation, and logging scratch allocation failure never become service
execution diagnostics; ordinary verification, source evaluation, and target
memory faults keep their existing diagnostic behavior.

### 14.9 API freeze criteria

- [ ] **API.1** Every public type used by an exported signature is directly
  exported in `Camp`, except explicitly re-exported standard-library types.
- [ ] **API.2** No Camp-owned export projection, redundant native-name override,
  foreign-only entry point, universal handle, or public retain/release appears.
- [ ] **API.3** Ownership matrix labels every pointer/array/result as owned,
  borrowed, stop-scoped, callback-borrowed, or caller-buffer and passes lifetime
  tests.
- [ ] **API.4** Constructors do not throw; every routine failure is status/
  diagnostics/event; each rare checked throw has approved exceptional rationale
  and handling tests in every language view.
- [ ] **API.5** Property accessor names, `prep`, `in`, fixed structs, enum
  carriers, escaped classes, arrays, buffers, streams, and allocators pass the
  language-shape review rules.
- [ ] **API.6** Generated Camp API metadata and C header are golden-tested from
  the same declarations and agree on names, layout, ownership, and capabilities.
- [ ] **API.7** ABI compatibility tests run on both 32- and 64-bit target models;
  all IDs/spans retain their specified 32-bit contract.
- [ ] **API.8** Every exported Camp compiler declaration has basic
  consumer-accessible documentation with applicable lifetime/status/resource
  semantics, and generated metadata/docs/headers preserve it consistently.

## 15. Generated native view and foreign consumers

### 15.1 No separate C API

The supported C surface is the header generated by Camp's ordinary lowering.
Opaque escaped classes become incomplete C types and create/destroy/method
functions; structs have visible layout; arrays become pointer/length; delegates
become function/context pairs; interfaces become vtables/context; `within`
passes allocator interfaces; `out` passes result storage; and any checked
`thrown` uses the ordinary error slot.

Representative mechanical shape:

```c
typedef struct CampAllocator CampAllocator;
typedef struct CampCompilerService CampCompilerService;
typedef struct CampWorkspace CampWorkspace;
typedef struct CampCompilation CampCompilation;
typedef struct CampWirModule CampWirModule;

typedef uint32_t CampOperationStatus;

typedef struct CampTextSpan {
    uint32_t start;
    uint32_t length;
} CampTextSpan;

CampCompilerService *CampCompilerService_create(
    const CampCompilerServiceOptions *options,
    CampAllocator **allocator);
void CampCompilerService_destroy(CampCompilerService *self);

CampWorkspace *CampCompilerService_createWorkspace(
    CampCompilerService *self,
    CampAllocator **allocator);

CampWorkspaceResult CampWorkspace_open(
    CampWorkspace *self,
    const char *buildFile,
    const CampWorkspaceOpenOptions *options,
    CampAllocator **allocator);

CampWirMaterializeResult CampCompilation_materializeWir(
    CampCompilation *self,
    const CampWirMaterializeOptions *options,
    CampCancellationToken *cancel,
    CampAllocator **allocator);
```

A C client constructs options, creates service/workspace, opens a project,
compiles, enumerates borrowed diagnostics, materializes or emits a package, and
destroys owned façades in any valid order. Independently owned children retain
their backing cores. Borrowed arrays are never destroyed. Null allocator selects
the documented default path. No C-specific status family or string/list handle
exists.

A representative caller therefore uses the generated surface directly:

```c
#include <stdio.h>
#include "camp_compiler_api.h"

int main(void)
{
    CampCompilerServiceOptions service_options = {0};
    service_options.profile = CampServiceProfile_BATCH_LEGACY;
    service_options.io = CampCompilerIo_getProcess();

    CampCompilerService *service = CampCompilerService_create(
        &service_options, NULL);
    if (service == NULL)
        return 2;
    if (CampCompilerService_getStatus(service) != CampOperationStatus_OK) {
        CampCompilerService_destroy(service);
        return 2;
    }

    CampWorkspace *workspace = CampCompilerService_createWorkspace(
        service, NULL);
    if (workspace == NULL) {
        CampCompilerService_destroy(service);
        return 2;
    }

    CampWorkspaceOpenOptions open_options = {0};
    CampWorkspaceResult opened = CampWorkspace_open(
        workspace, "app.campbuild", &open_options, NULL);
    if (opened.status != CampOperationStatus_OK || opened.solution == NULL) {
        CampWorkspace_destroy(workspace);
        CampCompilerService_destroy(service);
        return 1;
    }

    uintptr_t project_count = 0;
    CampProjectSnapshot **projects = CampSolutionSnapshot_projects(
        opened.solution, &project_count);
    CampCompilation *compilation = project_count == 0 ? NULL :
        CampProjectSnapshot_compile(projects[0], NULL, NULL, NULL);

    int result = 1;
    if (compilation != NULL) {
        uintptr_t diagnostic_count = 0;
        const CampDiagnostic *diagnostics = CampCompilation_diagnostics(
            compilation, NULL, &diagnostic_count);
        bool errors = false;
        for (uintptr_t i = 0; i < diagnostic_count; ++i) {
            fwrite(diagnostics[i].message, 1,
                diagnostics[i].message_length, stderr);
            fputc('\n', stderr);
            errors |= diagnostics[i].severity == CampDiagnosticSeverity_ERROR;
        }

        if (!errors && CampCompilation_getStatus(compilation) ==
                CampOperationStatus_OK) {
            CampWirMaterializeResult made =
                CampCompilation_materializeWir(compilation, NULL, NULL, NULL);
            if (made.status == CampOperationStatus_OK && made.module != NULL) {
                CampExecutionCreateResult created =
                    CampWirModule_createExecution(made.module, NULL, NULL);
                if (created.status == CampOperationStatus_OK &&
                    CampExecutionSession_start(created.session, "main", NULL, 0)
                        == CampOperationStatus_OK) {
                    for (;;) {
                        CampExecutionEvent event = CampExecutionSession_resume(
                            created.session, 1000000, NULL);
                        if (event.kind == CampExecutionEventKind_YIELDED)
                            continue;
                        if (event.kind == CampExecutionEventKind_COMPLETED)
                            result = event.exitCode;
                        break;
                    }
                }
                if (created.session != NULL)
                    CampExecutionSession_destroy(created.session);
                CampWirModule_destroy(made.module);
            }
        }
        CampCompilation_destroy(compilation);
    }

    CampSolutionSnapshot_destroy(opened.solution);
    CampWorkspace_destroy(workspace);
    CampCompilerService_destroy(service);
    return result;
}
```

The exact generated spellings are golden-tested rather than hand-authored. The
example's ownership is significant: `projects` and `diagnostics` are borrowed;
the solution, compilation, WIR module, execution session, workspace, and service
are owning façades.

### 15.2 Managed wrapper

A C# wrapper is generated/maintained from the same header and Camp metadata:

- each owned native escaped-class façade has a private typed `SafeHandle` whose
  critical finalizer calls its generated destructor;
- public wrapper objects are ordinary GC-managed classes and routine use does
  not require `Dispose`/`using`;
- an optional deterministic release API may exist for severe native memory
  pressure, but examples and correctness do not depend on it;
- independently owned native children need no managed parent; borrowed wrappers
  strongly retain their owner;
- structs/results use native layout; arrays become owner-scoped spans or copies;
  expected `OperationStatus` remains explicit;
- raw borrowed calls use safe-handle marshalling plus `GC.KeepAlive` where
  required; and
- large native cores use approximate `GC.AddMemoryPressure`/
  `RemoveMemoryPressure` from service observations so the GC reacts without
  manual disposal.

Representative wrapper core:

```csharp
internal sealed class ServiceHandle
    : SafeHandleZeroOrMinusOneIsInvalid
{
    private ServiceHandle() : base(true) { }
    protected override bool ReleaseHandle()
    {
        Native.CampCompilerService_destroy(handle);
        return true;
    }
}

public sealed class CompilerService
{
    private readonly ServiceHandle _handle;

    public static CompilerService? Create(
        CompilerOptions? options = null)
    {
        ServiceHandle handle = Native.CampCompilerService_create(
            NativeServiceOptions.From(options), IntPtr.Zero);
        return handle.IsInvalid ? null : new(handle);
    }

    public WorkspaceOpenResult Open(string buildFile) { /* status + owner */ }
}
```

The wrapper does not invent exceptions for routine diagnostics/statuses or a
managed WIR runtime. Managed async schedules synchronous compiler calls or
drives cooperative resume.

Completion criteria:

- [ ] **FFI.1** A pure C fixture opens, compiles, reports diagnostics, emits
  package WIR, materializes, runs, pauses, and inspects using only the generated
  header.
- [ ] **FFI.2** Generated vtable/delegate/array/allocator/out/error shapes pass
  ABI layout and callback tests on declared 32-/64-bit targets.
- [ ] **FFI.3** Managed stress proves finalizers release every owned façade,
  borrowed wrappers keep owners alive, independent children survive parent
  collection, and routine code needs no manual disposal.
- [ ] **FFI.4** Native-memory pressure is reported/removed without double count,
  and optional deterministic release remains an optimization rather than a
  correctness requirement.
- [ ] **FFI.5** Camp, C, and C# fixtures observe identical statuses,
  diagnostics, ownership results, and execution behavior.

## 16. Front ends

### 16.1 `campc`

Commands are thin compositions:

- `parse`: parse requested inputs and emit documented public syntax-query and
  diagnostic results without exposing compiler-private representations;
- `build`: open snapshot, compile/diagnose, and emit requested target-agnostic
  package/artifact plan;
- `publish`: portable inputs plus logical target request to Waystone-owned
  publication, then explicit artifact sink writes;
- `run`: host materialization and execution session;
- `test`: metadata test catalog and interpreted test sessions;
- `cover`: execution with coverage policy and source-mapped result;
- `restore`/`package`: package-service mutation and explicit writes; and
- `init`: template/file behavior outside semantic compilation.

Basic `build` and `run` ship as soon as the first executable Camp-to-WIR scalar
slice is complete in B7.3. At that milestone, `build` writes a verified
target-agnostic package WIR atomically and `run` materializes and interprets an
`int main()` project in memory. Unsupported language operations receive stable
source diagnostics. B7.7 adds conditional argument and artifact contracts,
B7.8 adds interpreted native imports, and B7.9 turns the accumulated core into
a practical working compiler with real Hello World. B7.10–B7.14 then widen the
same commands and service APIs for the advanced language families rather than
replacing the implementation. There is no separate installed `build-wir`
command.

The shared build-argument surface reserves these dependency/input forms:

| Option | Contract |
|---|---|
| `--import`, `-i` | Native shared-library input for interpretation and, eventually, dynamic AOT. Accepts optional `name=value`; otherwise the logical name is the physical basename through its first dot. |
| `--link`, `-l` | Unnamed raw native linker input used only by AOT. It does not accept `name=value` and ignores `@import` metadata. |
| `--framework`, `-f` | macOS framework input used by interpretation and AOT. |
| `--reference`, `-r` | Direct reference to a compiled portable `.wir`, used as it is and never rebuilt; given at build time to bind against its declarations and at run/test time to load it. Accepts `.wir` only (owner decision 2026-11-19). |
| `--project-reference` | Source project reference (`.campbuild` only); the project builds to its own portable `.wir`, reused when up to date and rebuilt when its inputs change. |
| `--use` | Package dependency. |
| `--include` | Long-only named form of an otherwise positional source/path input, principally for conditional inclusion. |

B7.7 freezes the parser/model/help records and conditional evaluation while
marking backend behavior incomplete. B7.8 activates interpreted `--import`;
B9 activates `-r` compiled `.wir` references and project-reference reuse; B10P
activates package use; B10N activates AOT imports, raw links, and framework
publication. An option accepted before its
owning stage returns a stable incomplete-feature diagnostic rather than being
ignored. The build-operation predicate that will express interpreter-only
imports remains unnamed until the AOT request model is frozen.

`campc run PROJECT` installs a sink backed by the CLI's error destination: it
writes each callback value exactly, with no prefix, then one ASCII LF,
preserving Camp `char` code units rather than decoding or normalizing them
(log data need not be valid UTF-8). `campc run FILE.wir` is a thin
Camp-facing artifact execution path — verify, select/materialize for the
requested or host target, execute through `camp-wir` — using the same sink
and limits; it does not compile source and does not reimplement the Waystone
runtime. `--log-limit BYTES` selects the per-log input limit using the
rounding/default/maximum rules in the Waystone plan (Section 10.6); the
`camp-service` session option (Section 14.8) remains the authoritative
programmatic control. Compiler diagnostics remain on stderr as diagnostics
only; successful log bytes receive no `campc:` decoration.

For interpretation, ordinary externs search the active explicit shared-library
providers and bind only when exactly one exports the requested native symbol.
Optional `@import("logical-name")` metadata selects one named provider when
necessary. It is interpreter-binding metadata only: the native linker ignores
it, and static-library collisions retain ordinary linker semantics. AOT for a
plain `--import` eventually generates a target-owned dynamic import artifact or
loader bridge so a separate user-supplied import library is not required.

Beta defines no general `--dump` mode or `dump` command and has no compatibility
contract with the alpha compiler's internal dumps. Compiler-private syntax,
semantic, and lowering representations are not CLI formats. Tests query the
structured API directly and may use narrow deterministic serializers kept in
test modules or developer tools; those serializers are explicitly unstable,
are not installed as product commands, and need not resemble alpha output.

Read-only queries never restore packages or create outputs. Batch build/publish
defaults to `BATCH_LEGACY`; it does not initialize LSP/red/debug indexes.
Every command that creates a service accepts repeatable
`--waystone-extension PATH` before source parsing; paths are passed unchanged to
the service's Waystone catalog builder. There is no implicit extension scan or
short option in v1.

A Camp CLI uses the same exported types directly, ordinary result checking,
`finally delete` for prompt release, and a cooperative resume loop. It receives
no privileged compiler façade.

The core of a Camp `run` command looks like this:

```camp
using Camp;

int runProject(string buildFile, string[] args)
{
    CompilerServiceOptions serviceOptions = {
        .profile = BATCH_LEGACY,
        .io = CompilerIo.Process,
    };

    auto service = new CompilerService(&serviceOptions);
    if (service == null)
        return 2;
    finally delete service;
    if (service.Status != OK) {
        for (in diagnostic in service.diagnostics())
            Console.Error.writeLine(diagnostic.message);
        return 2;
    }

    auto workspace = service.createWorkspace();
    if (workspace == null)
        return 2;
    finally delete workspace;

    WorkspaceResult opened = workspace.open(buildFile);
    if (opened.status != OK || opened.solution == null)
        return 1;
    SolutionSnapshot* solution = opened.solution finally delete;

    scoped ProjectSnapshot*[] projects = solution.projects();
    if (projects.length == 0)
        return 1;

    auto compilation = projects[0].compile() finally delete;
    for (in diagnostic in compilation.diagnostics()) {
        Console.Error.writeLine(diagnostic.message);
        if (diagnostic.severity == ERROR)
            return 1;
    }

    WirMaterializeResult made = compilation.materializeWir();
    if (made.status != OK || made.module == null)
        return 1;
    WirModule* module = made.module finally delete;

    ExecutionCreateResult created = module.createExecution();
    if (created.status != OK || created.session == null)
        return 1;
    ExecutionSession* execution = created.session finally delete;
    if (execution.start("main", args) != OK)
        return 1;

    while (true) {
        ExecutionEvent event = execution.resume(1_000_000);
        if (event.kind == YIELDED)
            continue;
        if (event.kind == COMPLETED)
            return event.exitCode;
        if (event.kind == TRAPPED)
            Console.Error.writeLine(event.trap.message);
        return 1;
    }
}
```

Routine errors are checked values; this flow needs no `try`/`catch` and no
tool-only compiler entry point.

### 16.2 Basic legacy IDE

The protocol-neutral `IDE_BASIC` surface supports active/recent document
open/replace/close, project diagnostics with versions/ranges, outline,
definition lookup through compact indexes, count/time/work-bounded prefix
completion, and selected-call signature information. Every collection is paged
or capped and can return `INCOMPLETE`/`CANCELLED`.

It does not require workspace references/rename, semantic tokens, CodeLens,
live whole-workspace test discovery, rich ranking, or speculative analysis of
all bodies. A native IDE plugin can call the generated ABI directly without
JSON-RPC/LSP.

### 16.3 LSP

`camp-lsp` owns URI/version/JSON-RPC/protocol policy and maps changes to
workspace snapshots. `TOOLING_FULL` may provide diagnostics, hover, definition,
completion, signature, symbols, semantic tokens, references, and test CodeLens.
Responses carry actual snapshot/document versions; obsolete responses are
discarded, never relabeled. A read-only LSP loader does not restore/build. Full
LSP is absent from legacy profiles without affecting compilation/basic IDE.

### 16.4 DAP

`camp-dap` maps protocol IDs to debug session, stop, frame, scope, and value
identities. It delegates breakpoint verification, stack/scopes/variables,
evaluate, step/continue/pause, exception info, disassembly, restart/hot reload
to compiler debug services. DAP threads may be interpreter/async execution
contexts rather than OS threads. Unsupported/unavailable values are explicit.

Completion criteria:

- [ ] **FRONT.1** No shipped front end contains parser, package-resolution,
  binding, lowering, target, runtime-inspection, or source-debug logic duplicated
  from the service.
- [ ] **FRONT.2** Command behavior/exit codes/output artifacts remain compatible
  where intended; every approved change is documented/migrated.
- [ ] **FRONT.3** `IDE_BASIC` passes the measured XP-era memory/responsiveness
  corpus without creating full-LSP indexes.
- [ ] **FRONT.4** LSP edit/query responses name the exact version and clean-build
  diagnostics agree with CLI for that snapshot.
- [ ] **FRONT.5** DAP operations are protocol mappings over service IDs and pass
  the same debug conformance scenarios as direct Camp API calls.

## 17. Standard library and packages

### 17.1 Standard library

`std` remains the compiler-sponsored implicit package with a well-known
identity, built with `--nostdlib`. Its Camp bodies compile through the ordinary
pipeline. Only identity, implicit-reference rules, the two documented atomic
intrinsic families, and target availability requirements are special.

The final beta stdlib build contains no C source inputs. The five current alpha
C sources migrate according to responsibility:

| Alpha source | Responsibility | Beta destination |
|---|---|---|
| `std_utf8.c` | portable UTF-8 algorithms/wrappers | rewrite in Camp |
| `std_utf16.c` | portable UTF-16 algorithms/wrappers | rewrite in Camp |
| `std_atomic_pal.c` | compiler-specific atomic primitives | Camp extern declarations recognized and lowered to Waystone atomic operations |
| `std_io_pal.c` | files, streams, directories, console, environment, native records/constants, error mapping | Camp common logic plus private conditional declarations of supported native ABIs |
| `std_time_pal.c` | clocks, civil/local time, offsets, native time records/fallbacks | Camp common logic plus private conditional declarations of supported native ABIs |

The governing rule is: portable algorithms and supported foreign ABI bindings
are Camp; true machine/IR primitives are WIR operations. There is no Waystone-
owned Camp I/O/time PAL, stdlib runtime provider library, mandatory shared
library of the old C, or ordinary dependency on the Waystone C99 producer. Old
C may temporarily serve as bootstrap implementation, behavioral oracle, or
migration reference only.

The rewrite is made once, in alpha's authoritative copy, as source that both
compilers compile. Beta's copy of that shared source is kept byte-identical by
synchronization, and beta builds reference beta only. Alpha may keep C helpers
that only it uses, such as its atomic helpers and support for targets beta does
not have; they are outside the shared source and beta never needs them. The exported compiler API re-exports only standard-library types it
uses, especially `Std::Allocator as CampAllocator`; it does not export a
concrete heap allocator merely to manufacture a default.

### 17.2 Private multi-ABI source model

The stdlib carries the source declarations for every native ABI it supports.
File-wide requirements state the closed configuration universe once:

```camp
requires (
	SYSABI_DARWIN ||
	SYSABI_MUSL ||
	SYSABI_GLIBC ||
	SYSABI_WASI);
```

A POSIX-shaped declaration group names the Darwin/musl/glibc union; WASI names
`SYSABI_WASI`. There is no generic POSIX fact. Block/member/declaration
requirements only strengthen the file condition where necessary. Portable
stdlib WIR retains every guarded alternative; host interpretation or AOT
selection resolves it once, and inactive imports/layouts are never bound.

Version 1 carries forward native environments already supported by the
prototype. It does not initially promise fixed minimum OS/libc/SDK versions,
header digests, or pinned sysroots. Layout checks against real headers and the
shared `@test` suite record the concrete test environment and harden
declarations over time. A discovered material difference
receives the smallest real target variant/fact before support is claimed.

Private foreign declarations preserve original header spellings and visual C
conventions: `time_t`, `off_t`, `timespec`, `stat`, `clock_gettime`, `O_CREAT`,
and `EINTR`, not Camp-style replacements such as `PosixTimeT`. Raw declarations
live in `namespace global`, are private by default, and become `internal` only
when another stdlib source must name them. They never enter the public Std API.
Use `@symbol` only for a real linked-name difference, conditional native symbol,
or otherwise inexpressible foreign name—not to restate `clock_gettime`. Its
argument is a string literal, or a configured conditional over string literals
such as `@symbol(configured(SYSABI_DARWIN && ARCH_X64) ? "stat$INODE64" : "stat")`.
A name may contain `$`. Beta must support the conditional form: portable WIR
retains each alternative, and selection binds only the chosen name.

Conditional aliases handle carrier differences while retaining recognizable
native types. This is illustrative, not a claimed final platform layout:

```camp
namespace global
{
	alias time_t =
		configured(SYSABI_GLIBC && ARCH_X86): int,
		configured(SYSABI_MUSL && ARCH_X86): long,
		long;

	alias timespec_nsec =
		configured(ARCH_X86): int,
		long;

	alias clockid_t = int;

	struct timespec
	{
		time_t tv_sec;
		timespec_nsec tv_nsec;
	}

	extern int clock_gettime(clockid_t clock_id, timespec* tp);
}
```

Aliases likewise fit `off_t`, `ssize_t`, and native device/inode/link/block
typedefs. A target typespec is used only when the distinction is a target
representation domain rather than a choice among Camp carriers.

Header macro names remain inline constants selected with ordinary configured
expressions. The file guard proves the final fallback:

```camp
namespace global
{
	inline int O_CREAT =
		configured(SYSABI_DARWIN) ? DARWIN_O_CREAT :
		configured(SYSABI_MUSL)   ? MUSL_O_CREAT :
		configured(SYSABI_GLIBC)  ? GLIBC_O_CREAT :
		WASI_O_CREAT;
}
```

Shared values do not receive artificial branches. Localized structural
differences use member-level `requires` blocks so one private record can be
allocated/passed without guarding every enclosing method:

```camp
namespace global
{
	struct stat
	{
		dev_t st_dev;
		ino_t st_ino;
		mode_t st_mode;
		nlink_t st_nlink;

		requires (SYSABI_GLIBC || SYSABI_MUSL)
		{
			blksize_t st_blksize;
			blkcnt_t st_blocks;
		}

		requires (SYSABI_DARWIN)
		{
			uint st_flags;
			uint st_gen;
		}
	}
}
```

This example is organizational only. Actual field order, padding, widths, and
alignment come from verified supported headers. Access to a conditional member
must prove its requirement; merely passing `stat*` need prove only the enclosing
type/file requirement. One record represents one native type, and no alias
selects among record types. When layouts diverge broadly, each layout is its own
member-level `requires` block inside that record. Field names never repeat
within a record, so fields in a layout block carry a prefix naming the layout,
and every access to them is guarded.

### 17.3 UTF migration

UTF-8 and UTF-16 are deterministic portable scalar/buffer algorithms and are
rewritten in Camp. The implementation covers the subset stdlib needs with
documented compatible behavior rather than mechanically preserving every
third-party helper. Applicable copyright notices and attribution remain even
when code is adapted or rewritten.

### 17.4 Atomic intrinsic bridge

`std_atomic_pal.c` is removed. Std declares three exchange and three
compare-exchange overloads under `requires(HAS_ATOMIC)` using only two reserved
Waystone identities:

```camp
namespace Std;

requires (HAS_ATOMIC);

@symbol("__intrinsic_atomic_exchange")
public extern nint atomicExchange(overload nint* dest, nint value);

@symbol("__intrinsic_atomic_exchange")
public extern nuint atomicExchange(overload nuint* dest, nuint value);

@symbol("__intrinsic_atomic_exchange")
public extern void* atomicExchange(overload void** dest, void* value);

@symbol("__intrinsic_atomic_compare_exchange")
public extern nint atomicCompareExchange(
	overload nint* dest, nint expected, nint value);

@symbol("__intrinsic_atomic_compare_exchange")
public extern nuint atomicCompareExchange(
	overload nuint* dest, nuint expected, nuint value);

@symbol("__intrinsic_atomic_compare_exchange")
public extern void* atomicCompareExchange(
	overload void** dest, void* expected, void* value);
```

The imposed names are Waystone intrinsic identities, not Camp symbols or
redundant export names. Normal Camp overload resolution runs first. The compiler
then recognizes the imposed identity, validates parameter count, pointer
mutability, return/operand relationship, and supported value category, infers
width/type from the bound signature, and emits `ATOMIC.XCHG` or
`ATOMIC.CMPXCHG`. It emits no WIR import, external symbol, or call. A recognized
name with an invalid signature is a diagnostic, never a fallback extern call.
Waystone owns the opcode semantics, verifier/interpreter, and target lowering
specified by the companion product plan.

### 17.5 File, console, environment, path, and time support

`std_io_pal.c` and `std_time_pal.c` are rewritten in Camp. Common I/O code owns
buffering, partial loops, copy/recursive operations, allocation, paths/strings,
public errors, and context. Private bindings own only native declarations,
records/constants, and error translation. The POSIX-shaped surface includes as
used:

- `open`, `close`, `read`, `write`, `lseek`, `fsync`;
- `getcwd`, `chdir`, `getenv`, `setenv`, `unsetenv`;
- `mkdir`, `rmdir`, `unlink`, `rename`;
- `stat`, `lstat`, `fstat`, `opendir`, `readdir`, `closedir`;
- Linux `/proc/self/exe` `readlink`, Darwin `_NSGetExecutablePath`; and
- actual errno accessors, constants, and error mapping.

glibc, musl, and Darwin share declarations only where their source and ABI forms
actually agree. Conditional aliases/constants/symbols/member blocks express real
differences. WASI uses its exact direct import names, records, handles, constants,
and ABI under `SYSABI_WASI`. Windows uses header-faithful Win32 names/records and
the selected `UNICODE` variant. Native records remain private and public methods
translate them to Camp semantic types.

Time code keeps date arithmetic, parsing, validation, fallbacks, errors, and
public `DateTime`/timer behavior in Camp. Its private surface includes applicable
forms of `time_t`, `clockid_t`, `timespec`, `timeval`, `tm`, `clock_gettime`,
`time`, `localtime_r`/`localtime`, `gmtime`, `mktime`, `difftime`, `strftime`,
Darwin alternatives, Windows `GetSystemTimeAsFileTime`, `GetLocalTime`,
`GetTimeZoneInformation`, and supported WASI clock imports.

Host libraries continue to own timezone databases, DST rules, and civil-time
conversion. Interpreted extern calls use Waystone generic FFI and execute with
ordinary process authority; AOT emits/links the selected ABI. This is not a
sandbox or Waystone time/filesystem service. A WASI wall clock alone does not
justify a stdlib local-time availability claim.

### 17.6 Portable WIR representation

The compiler emits the complete multi-target stdlib source model into portable
WIR and Camp metadata: file/block/declaration/member requirements, conditional
type/layout alternatives, inline constants, native symbols, extern declarations,
field identities/order/effective requirements, source declarations, provenance,
and documentation. `camp.api` retains original aliases and high-level types;
Waystone executable records carry their guarded low-level meaning.

No target is selected in package WIR. At materialization, inactive members have
no layout and later common member offsets may vary. Active aliases/constants/
symbols/layouts/spec behavior are selected once; only active reachable imports
are resolved. Interpreted field access does not reevaluate configuration. A
materialized export is explicitly temporary and target-fingerprinted.

### 17.7 Alternatives rejected and ownership

Compiling the old C as a shared library is rejected as the final design because
it creates a per-ABI runtime dependency, complicates static publication, and
cannot preserve all target alternatives in one package WIR. C99-to-WIR is
rejected as a required stdlib/bootstrap path because preprocessing selects a
target and system headers/intrinsics would make a large insufficiently tested
dependency. Either may remain an explicitly temporary migration/oracle tool.

| Concern | Owner |
|---|---|
| Public stdlib API, semantic types, UTF/I/O/path/environment/time logic | Camp stdlib |
| Private C/WASI/Windows aliases, constants, records, externs, error mapping | Camp stdlib |
| `requires`/`configured` proof and guarded WIR lowering | Camp compiler |
| Atomic public declarations and reserved-identity recognition | Camp stdlib/compiler |
| Built-in `SYSABI_*` and selected target values | Waystone built-in extension |
| Predicate evaluation, inactive selection, target layout/spec/conversion/generic FFI | Waystone core/target extension |
| Atomic operation semantics, verification, interpretation, native lowering | Waystone core/target extensions |
| Native target compilation, system-library/sysroot selection, linking | Waystone target extension |

### 17.8 Source organization and migration sequence

The beta stdlib separates common semantic code, Windows bindings, and
Darwin/musl/glibc/WASI bindings at the narrowest useful file grouping; shares
private native aliases/constants/records where auditable; and keeps UTF and
atomic declarations separate. Exact filenames follow the final single-module
`std-lib/src` organization. Raw foreign declarations remain `namespace global`;
public wrappers remain `Std`.

Steps 1–8 are carried out in alpha's copy of the library and reach beta by
synchronization. Beta implements the compiler side of step 6 and owns steps 9
and 10.

Migration order is:

1. keep alpha C working as an explicit bootstrap/behavior oracle;
2. define the four `SYSABI_*` family meanings and carry forward prototype target
   environments without premature cross-version promises;
3. declare `STD_FILE`/`STD_TIMER` over only completed implementations;
4. inventory every used C function, macro, typedef, field, redirect, error map,
   and platform branch against original headers;
5. port UTF with attribution;
6. implement/freeze the two intrinsic identities and Waystone atomic operations,
   migrate declarations, remove `std_atomic_pal.c`;
7. transcribe and check Windows, glibc, musl, Darwin, and WASI private bindings;
8. port I/O/time algorithms and native error translation without exposing native
   types publicly;
9. run active-signature/layout, behavioral, and interpreter/AOT comparisons on
   every applicable local/remote target status; and
10. remove all beta `.c` inputs and prove ordinary build/use requires no C
    compiler or Waystone C99 frontend.

Old C remains only in documented migration/test/reference locations until
normal repository policy removes it.

Standard-library completion criteria:

- [ ] **STDC.1** Every current C function, macro, typedef, native record/field,
  symbol redirect, error mapping, and conditional branch is inventoried against
  original supported headers.
- [ ] **STDC.2** Required UTF-8/UTF-16 behavior is implemented/tested in Camp
  with applicable attribution.
- [ ] **STDC.3** Six atomic overloads use only
  `__intrinsic_atomic_exchange`/`__intrinsic_atomic_compare_exchange` with exact
  shapes and `HAS_ATOMIC` availability.
- [ ] **STDC.4** Recognition occurs after binding, infers operand kind from the
  signature, rejects invalid shapes, and emits only `ATOMIC.XCHG`/
  `ATOMIC.CMPXCHG` with no import/call.
- [ ] **STDC.5** Private binding source covers Windows, glibc, musl, Darwin, and
  selected WASI using original header names and no redundant symbols.
- [ ] **STDC.6** Windows, Linux, and macOS native runs/CI verify their applicable
  private bindings: record sizes, field offsets, and constants are checked
  against the real headers, and the shared `@test` suite passes under both
  compilers, with host, SDK/libc, and compiler recorded; additional claimed
  targets retain equivalent evidence at their declared test level.
- [ ] **STDC.7** Fixtures prove file requirements, conditional aliases,
  constants/symbols, member requirements, and unguarded-member diagnostics.
- [ ] **STDC.8** Portable stdlib WIR retains every guarded ABI alternative while
  materialized WIR contains only selected types, members, layouts, symbols, and
  reachable imports.
- [ ] **STDC.9** The interpreter invokes only selected externs through generic
  Waystone FFI; inactive target imports need not exist.
- [ ] **STDC.10** AOT/interpreter suites agree for claimed file, directory,
  environment, console, executable-path, UTC/local time, timezone offset, and
  error behavior wherever both operations are supported.
- [ ] **STDC.11** No private native alias, record, handle, constant, or extern
  appears in exported stdlib API/ABI metadata.
- [ ] **STDC.12** Adding an unrelated POSIX-family extension does not enable
  `STD_FILE`/`STD_TIMER` without an explicit supported `SYSABI_*` formula and
  binding implementation.
- [ ] **STDC.13** Normal beta stdlib/compiler build and use has no C inputs and
  requires neither an installed C compiler nor the Waystone C99 frontend.
- [ ] **STDC.14** The owning Waystone `HAS_INT64`/atomic conformance criteria and
  Camp intrinsic criteria are both complete before stdlib claims those APIs on a
  target.
- [ ] **STDC.15** Every public stdlib API has a basic caller-accessible doc
  comment, and non-trivial native-binding/translation code contains sparse
  comments explaining ABI assumptions and edge cases.

### 17.9 Packages

Packages are immutable lock-addressed inputs resolved by `.campbuild`, package
catalog, and lock. Source distribution remains supported; verified portable WIR
with complete metadata is the primary compiled distribution and does not require
source or producer-language compiler.

The package service separates discovery/version resolution, acquisition and
integrity, restored immutable content, source API/metadata, target-agnostic WIR,
optional source, and native publication artifacts. Editor queries never mutate
restore state. Missing packages produce diagnostics plus explicit restore action.

Compatibility checks WIR features, predicate vocabulary, `camp.api` schema,
logical source/ABI intent, runtime import contract, required abstract
capabilities, and exact dependencies before contributing symbols. Concrete
availability/layout/import compatibility is delegated during materialization.

Readers load manifest, availability summary, and compact public declaration/
type indexes first. Bodies, docs, debug data, and inactive alternatives are
demand-loaded/streamed. Materialization reachability can exclude bodies before
loading them.

Completion criteria:

- [ ] **PKG.1** Required stdlib and Ext subsets compile from the closed beta
  graph and record alpha-port provenance without alpha source references.
- [ ] **PKG.2** Source and WIR forms of a package produce equivalent dependency
  semantics and complete documentation/tooling views.
- [ ] **PKG.3** One WIR package works across at least two target configurations
  without source recompilation or target-specific variants.
- [ ] **PKG.4** Package lock/integrity/schema/WIR/runtime capability mismatches
  produce structured project diagnostics before unsafe use.
- [ ] **PKG.5** Declaration-first demand loading stays within legacy memory on a
  many-package fixture and does not load inactive bodies/docs unnecessarily.
- [ ] **PKG.6** Restore/package mutation occurs only on explicit actions; build/
  LSP semantic queries do not alter caches or lock files unexpectedly.

## 18. Artifacts, diagnostics, cancellation, and robustness

### 18.1 Artifact model

A build has separate compilation/package, execution, and publication results.
`ArtifactPlan` describes kinds/paths/sizes/dependencies before writes;
`ArtifactSink` performs explicit atomic writes or retains in memory. Every large
kind has streaming output.

Kinds include portable package WIR, optional source package, Camp metadata/JSON
projections, logical API/ABI reports, test manifest/results, coverage map/results,
native target C headers, object/static/shared/executable artifacts, native
metadata/interface WIR and manifest, and explicitly temporary materialized WIR
exports. Absolute paths and concrete target data do not enter portable artifacts.

### 18.2 Diagnostics and failures

Diagnostics contain stable code, severity, message arguments/rendering, primary
and related spans, category/layer, snapshot version, and optional target/runtime/
WIR facts. Cascades attach to/suppress behind primary diagnostics.

Waystone diagnostics are adapted without losing portable/materialized identity,
entity/PC, constraint/fact/target/extension context. Camp source is primary when
provenance exists; WIR details remain available.

Routine failures use result status. Cache/package bytes are untrusted, bounded,
versioned, hashed, and verified. Bad cache entries are discarded. Internal
invariants are defects, not recoverable public exceptions.

### 18.3 Cancellation and concurrency

Cancellation is checked between query nodes, parse regions, bodies, WIR
fragments, metadata partitions, and execution budgets. It does not poison an
immutable cache entry completed by another caller. Workspace mutations publish
atomically or not at all.

Immutable snapshots/products allow concurrent reads. Workspace writes serialize.
The store deduplicates identical queries. Parallel work requires memory
reservation; legacy defaults to one worker. One runtime session has one
execution owner; pause/cancel are thread-safe signals. Pause snapshots permit
read-only concurrent inspection while stopped.

Compiler I/O callback reentrancy is documented. Direct program native calls
obey their own APIs, not compiler reentrancy policy.

### 18.4 Resource and hostile-input limits

Options bound source/document/project/package sizes, parse depth, generic/
expansion work, diagnostics, resident/cache/spill bytes, metadata rows/output,
WIR verification/materialization, execution frames/objects/allocations/
instructions/time, output, and inspector raw/child access. Primary diagnostics
and related context survive documented cascade caps.

Completion criteria:

- [ ] **ROB.1** Artifact planning is side-effect free; explicit sink writes are
  atomic and large outputs stay within their streaming budget.
- [ ] **ROB.2** Diagnostics retain stable structured Camp and adapted Waystone
  context across CLI/API/C/C# renderers.
- [ ] **ROB.3** Cancellation tests cover every long partition and atomic
  workspace/publication behavior without corrupting caches/output.
- [ ] **ROB.4** Concurrency stress covers duplicate query suppression,
  workspace serialization, budget reservation, stop inspection, and runtime
  busy/stale results.
- [ ] **ROB.5** Hostile source/package/metadata/WIR/debug requests respect every
  declared limit and never use unverified external bytes as authority.

### 18.5 Compatibility and versioning

The product versions these contracts independently:

- Camp language and source semantics;
- exported Compiler API, whose Camp source declarations and generated native
  view form one compatibility unit;
- `camp.api`, `camp.wir-map`, test, coverage, and debug metadata schemas;
- persistent incremental-cache schema;
- package source API and logical expanded ABI;
- portable WIR/predicate features consumed from Waystone;
- materialization/debug profile and disposable materialized-cache schema;
- compatible Waystone target/plugin and runtime ABI range;
- stdlib identity, intrinsic/native-binding contracts, and package lock format;
  and
- CLI/LSP/DAP protocol/product versions.

One product version may report all of these but does not conflate their
compatibility. Source compatibility does not imply concrete native ABI
compatibility. Exported struct layout and enum representation are frozen within
the applicable generated-ABI major/target contract; additive evolution prefers
new declarations or opaque class behavior. Unknown required metadata/WIR/
target features fail explicitly. Materialized and incremental caches may be
discarded without changing package/source compatibility.

The 32-bit width of IDs/spans is an ABI promise, but their values are not
persistent keys. Capabilities and optional subsystems are queried explicitly,
not inferred solely from a version string.

Completion criteria:

- [ ] **COMPAT.1** A compatibility matrix defines supported reader/producer and
  source/native behavior for every independently versioned contract above.
- [ ] **COMPAT.2** Public API, metadata, package, debug-schema, stdlib intrinsic/
  native-binding, and generated-header baselines detect unreviewed breaking
  changes.
- [ ] **COMPAT.3** Unsupported required features fail before declarations,
  execution, or publication are treated as valid; compatible additive features
  remain readable under the documented rules.
- [ ] **COMPAT.4** Version/capability queries return the exact contracts used by
  a compilation, package, materialized module, and runtime session.

### 18.6 Engineering quality policy

Platform-specific Camp work follows the mandatory Windows, Linux, and macOS
matrix. This includes stdlib native bindings, platform/compiler I/O and path
behavior, console/process integration, generated ABI loading/calling, host
materialization integration, and platform-specific packaging/front-end code.
Each native branch runs on its applicable family, while shared selection and
portable-package behavior is exercised across all three. WASI or another
additional claimed target retains its own evidence; Windows X16 retains its
declared binding-only obligations until execution support is implemented.

Platform-independent lexer/parser/semantic/incremental/metadata/service logic
may be tested primarily on the implementation platform during normal work. The
other two primary families run scheduled/full or risk-selected suites before
major compiler gates/releases, after portability-sensitive refactoring, and
periodically in CI as insurance. A normal generic change does not require every
unit test on every platform.

The compiler, stdlib, and sponsored project READMEs are reviewed when module or
project dependencies, directory layout, generated inputs, or build/test/release
commands change. Public compiler/stdlib comment coverage and caller-language
quality are reviewed with API/metadata/header tests. Internal comments are
sampled for sparse explanatory value rather than measured by quantity.

C0 establishes the imported/compiler-port technical-debt ledger. C1–C5 each end
with a bounded architecture/refactoring review of the layer just completed:
syntax/workspace; semantic/incremental/metadata; WIR/execution/debug/stdlib;
public API/front ends/resource behavior; and bootstrap/cutover/release. Reviews
consider module edges, duplication, data representation, ownership, memory,
incremental invalidation, target leakage, diagnostics, testability, naming, and
documentation. Accepted gate-scoped improvements are implemented and tested
before closure; deferrals follow the shared owner/rationale/consequence/revisit
rules.

Engineering completion criteria:

- [ ] **ENG-C.1** Platform-specific Camp/stdlib milestones have recorded
  Windows/Linux/macOS evidence and every additional target has truthful evidence
  at its claimed level.
- [ ] **ENG-C.2** Generic compiler suites have documented implementation-host
  defaults plus scheduled/risk-based insurance runs on the other two primary
  families.
- [ ] **ENG-C.3** Compiler, stdlib, and sponsored project/module READMEs agree
  with actual layout, dependencies, and build/test/release commands.
- [ ] **ENG-C.4** Exported compiler, stdlib, and sponsored Ext APIs have
  accessible basic documentation, and sampled non-trivial internal code follows
  the sparse useful comment policy.
- [ ] **ENG-C.5** C0–C5 debt ledgers exist, accepted gate-scoped refactorings are
  implemented/tested, and every remaining item has required deferral accounting.

## 19. Bootstrap, migration, and cutover

### 19.1 Migration policy

The beta compiler, stdlib, and Ext copies form a closed development world.
Alpha remains authoritative initially and supplies deliberate one-way source
ports plus the bootstrap compiler executable. Beta sources may lag or be
temporarily commented but never reach back to alpha source during a build.

Waystone and Ext ancestry is preserved according to the program plan. All
renames, flat namespaces, source naming, direct `.campbuild` references, ignored
generated roots, and separate Waystone release ownership apply only in beta.

### 19.2 Bootstrap stages

The exact names are recorded in reproducibility manifests, but the logical
chain is:

```text
trusted alpha compiler
  -> build beta stdlib/Ext/Waystone and compiler stage 1
  -> stage 1 compiles the complete compiler/tool graph -> stage 2
  -> stage 2 recompiles the same graph -> stage 3 comparison
```

Comparison is semantic and reproducible: diagnostics, `camp.api`/
`camp.wir-map`, exports, portable WIR behavior/content under normalization,
tests, package manifests, and native artifact contracts. Allowed differences
(for example normalized build IDs) are enumerated, never ignored wholesale.

Official tools statically integrate the compatible Waystone runtime. Normal
build/run/test/coverage/debug/package/publish paths no longer invoke alpha/C# or
require .NET. A trusted previous release plus documented sources/dependencies
remains able to reconstruct the current compiler.

### 19.3 Authority flip

After service/API/compatibility/performance/bootstrap/release gates pass and
human approval is recorded, beta compiler, stdlib, and sponsored Ext copies
become authoritative; alpha becomes an explicitly scoped legacy/bootstrap
fallback. Package-only internal dependencies may be considered later and are not
required for self-hosting proof.

Completion criteria:

- [ ] **BOOT.1** Alpha builds stage 1 from only beta source references plus
  pinned external toolchain inputs.
- [ ] **BOOT.2** Stage 1 builds stage 2 and stage 2 builds stage 3, including all
  shipped compiler front ends and required beta dependencies.
- [ ] **BOOT.3** Stage comparison passes the documented semantic/reproducible
  equivalence rules; every difference has a classified approved cause.
- [ ] **BOOT.4** Self-hosted `campc` runs its own syntax/semantic/WIR/package/
  execution/debug/release-candidate suites with statically integrated Waystone.
- [ ] **BOOT.5** Normal user/developer workflows execute no C# compiler and have
  no .NET dependency; bootstrap recovery remains documented/tested.
- [ ] **BOOT.6** Authority-flip approval and any retained alpha responsibilities
  are recorded, and beta remains a closed source graph.

## 20. Sequencing and Camp gates

### Gate C0 — API/schema/resource decisions

- [ ] **CG0.1** All Section 21 decisions have records and compatibility-test
  obligations before affected public APIs/schemas freeze.
- [ ] **CG0.2** Module graph, bootstrap baseline, legacy reference corpora, and
  resource envelopes are approved.
- [ ] **CG0.3** Project/module README expectations, public comment policy,
  Windows/Linux/macOS evidence format, and initial technical-debt/refactoring
  ledger are established.

### Gate C1 — syntax/workspace foundation

- [ ] **CG1.1** All `SYN.*` criteria pass.
- [ ] **CG1.2** Snapshot/workspace mutation, ownership, cancellation, and basic
  compiler I/O pass direct Camp API tests.
- [ ] **CG1.3** The C1 syntax/workspace architecture review's accepted
  refactorings are implemented/tested and deferrals are accounted for.

### Gate C2 — semantic/incremental/metadata foundation

- [ ] **CG2.1** All `SEM.*`, `INC.*`, and `META-C.*` criteria pass on the
  declared stdlib/package subset.
- [ ] **CG2.2** Source and compiled-WIR dependency builds are semantically
  equivalent without API headers/JSON.
- [ ] **CG2.3** The C2 semantic/incremental/metadata architecture review is
  closed with accepted refactorings implemented and portability-sensitive
  changes exercised on the required insurance platforms.

### Gate C3 — complete interpreted execution, testing, and standard library

- [ ] **CG3.1** Every valid executable construct in the approved semantic matrix
  satisfies its `WIR-C.*` and non-debug/non-coverage `EXEC.*` obligations through
  verified target-agnostic WIR and the built-in interpreter.
- [ ] **CG3.2** Build/run/test and the complete approved `STDC.*` surface work
  without a C compiler; the stdlib suite passes on Windows, macOS, and Linux and
  portable artifacts materialize across the required configurations.
- [ ] **CG3.3** The C3 WIR/execution/test/stdlib refactoring review is closed;
  lowering preserves complete provenance required by later coverage/debug even
  though those products are not C3 prerequisites.

### Gate C4 — day-to-day tooling, advanced products, and public clients

CG4.1 is the first ordered checkpoint and closes day-to-day readiness before
the remaining C4 advanced-product work.

- [ ] **CG4.1** Compiled-WIR direct and project dependencies and the approved
  bootstrap-parity LSP use the same service/workspace graph as CLI build, run,
  and test; their B9 gate records day-to-day readiness. Package dependencies
  close in B10P under CG4.2.
- [ ] **CG4.2** Remaining `API.*`, `FFI.*`, `FRONT.*`, `PKG.*`, `DBG.*`,
  coverage-dependent `EXEC.*`, `ROB.*`, and `COMPAT.*` criteria pass, including
  portable package publication, AOT/native artifacts, DAP, and foreign clients.
- [ ] **CG4.3** `BATCH_LEGACY` and `IDE_BASIC` pass their named performance/
  memory acceptance corpus without requiring full-LSP indexes.
- [ ] **CG4.4** The C4 API/front-end/native/resource review is closed, accepted
  refactorings are implemented, and README/public-comment checks pass.

### Gate C5 — self-hosting and cutover

- [ ] **CG5.1** All `BOOT.*` criteria pass.
- [ ] **CG5.2** Camp release rehearsal succeeds independently of Waystone's
  release workflow while consuming an explicit compatible Waystone identity.
- [ ] **CG5.3** The C5 bootstrap/cutover review has implemented its accepted
  refactorings and records approved ownership/triggers for remaining debt.

## 21. Decisions to resolve before API/schema freeze

Each resolution produces a decision record, affected contract updates, and a
test. The defaults below are recommendations, not permission to leave them
implicit.

1. **Declaration keys:** a stable logical algorithm for correlating 32-bit
   `SymbolId` across snapshots, moves, partial declarations, overloads, and file
   renames without making resident IDs global hashes.
2. **Ownership matrix:** exact owned versus borrowed result for every class,
   array, symbol, snapshot, pause, metadata, diagnostic, and target façade.
3. **ABI-evolution shapes:** which results remain stable structs/arrays and which
   become opaque classes, particularly diagnostics/completion/value summaries.
4. **Workspace layer:** whether current-state mutation is in the lowest service
   or a higher workspace package over detached snapshots; snapshot truth remains
   unchanged either way.
5. **Metadata schema:** exact numeric table/column IDs, logical declaration key,
   type-expression normalization, compatibility/additive change rules, indexes,
   and documentation representation.
6. **Package compatibility:** exact Camp schema/language/portable-WIR/logical-ABI
   rules across patch/minor/major versions.
7. **Camp-to-WIR debug schema:** logical scope/value expansion, async chain,
   origin, location lists, and hot-reload compatibility records.
8. **Public API lifecycle:** constructors/factories/destructors and which direct
   exports/capabilities appear in generated header/metadata; projections remain
   standard-library-only.
9. **Safe points and pause UX:** acceptable WIR pause latency and explicit
   pending behavior during native calls.
10. **Multiple execution contexts:** whether one debug session hosts several
    contexts and how async/interpreter contexts map to DAP threads.
11. **Inspector policy:** raw memory/address display and whether any
    side-effecting evaluator mode is exposed after v1.
12. **Hot-reload contract:** exact signature/layout/capture/import/
    availability compatibility fingerprints.
13. **Legacy envelopes:** named medium projects, OS/emulation/hardware profiles,
    compiler memory ceiling, acceptable elapsed time, IDE coexistence budget,
    and fallback order.
14. **C# generation:** which wrapper pieces are generated from metadata versus
    handwritten, safe-handle ownership graph, memory-pressure estimation, and
    optional deterministic release naming.

## 22. Final compiler success criteria

- [ ] **CF.1** One self-hosted compiler service provides syntax, semantic,
  metadata, package, WIR, execution, debug, coverage, and publication APIs with
  no private alternate pipeline.
- [ ] **CF.2** `BATCH_LEGACY` compiles the representative medium corpus with
  useful diagnostics inside its verified flat-32-bit memory/time envelope.
- [ ] **CF.3** `IDE_BASIC` provides versioned diagnostics, outline, definition,
  signature, and bounded completion while coexisting in the verified XP-era
  256 MB environment.
- [ ] **CF.4** Full LSP/DAP features are optional and absent without affecting
  batch/basic IDE correctness.
- [ ] **CF.5** Complete target-agnostic package WIR replaces source/header/JSON
  dependency input and works across multiple target configurations.
- [ ] **CF.6** `campc run`, test, coverage, and debug use compact host-
  materialized interpreted WIR without a C compiler.
- [ ] **CF.7** Native publish delegates all target-specific behavior to
  Waystone and produces executable/shared-library artifacts plus required
  metadata/interface companions.
- [ ] **CF.8** Cooperative pause, logical stepping, source frames/scopes,
  reconstructed values, checked facts, read-only evaluation, and compatible hot
  reload pass end-to-end tests.
- [ ] **CF.9** Interpreted stdlib-native/user-extern calls have ordinary systems
  authority; native-call pause limitations and external sandbox requirements
  are accurate.
- [ ] **CF.10** The direct Camp API, generated C header, and GC-managed C#
  wrapper pass one ownership/status/behavior conformance suite with no separate C
  API or routine manual managed disposal.
- [ ] **CF.11** All Camp-owned exports use natural `Camp` names, standard-library
  API types are re-exported as needed, and language-shape review rules pass.
- [ ] **CF.12** The compiler, stdlib, and Ext beta graph contains only explicit
  beta `.campbuild` references and occupies the canonical project/module/source
  structure.
- [ ] **CF.13** The compiler builds itself through repeatable stages, normal
  workflows require neither .NET nor alpha, and trusted-release recovery works.
- [ ] **CF.14** The completed beta stdlib has no C inputs: UTF, atomic, I/O, and
  time migration criteria pass, and ordinary compiler/stdlib build and use
  requires neither a C compiler nor the Waystone C99 frontend.
- [ ] **CF.15** Platform-specific compiler/stdlib behavior passes the required
  Windows/Linux/macOS matrix; additional targets and periodic generic-code
  insurance runs have truthful recorded evidence.
- [ ] **CF.16** Project/module READMEs are current, exported compiler, stdlib,
  and sponsored Ext APIs have consumer-accessible basic documentation, and
  non-trivial implementation code follows the sparse useful comment policy.
- [ ] **CF.17** Each compiler gate accounts for technical debt and implements/
  tests accepted gate-scoped refactorings before closure.
- [ ] **CF.18** Every criterion in this document has closure evidence under the
  program plan's completion-accounting protocol.

When complete, Camp's compiler is a platform rather than a command. Camp code,
the mechanically generated native ABI, legacy IDEs, modern protocols, tests,
debuggers, package tools, and managed wrappers all observe the same immutable
source and semantic model, while Waystone remains the independent execution and
target engine beneath it.
