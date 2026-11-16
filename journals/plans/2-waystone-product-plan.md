# 2. Waystone Product and Self-Hosting Support Plan

Status: canonical outstanding-work plan for Waystone  
Program context: `1-self-hosting-program-plan.md`  
Compiler consumer architecture: `3-camp-compiler-architecture-plan.md`

## 1. Purpose and scope

This document specifies all outstanding Waystone work needed to:

1. become the stable WIR, interpretation, target, AOT, and packaging substrate
   required by the self-hosting program; and
2. graduate Waystone into an independently installable, documented, versioned,
   testable, and releasable product in its own right.

This is a Waystone-only plan. It defines producer contracts where necessary but
does not assign source-language tasks. The Camp plan defines one producer and
consumer of these contracts. Other languages, including C99 and WIRS, must be
able to use the same Waystone facilities without understanding Camp.

This document supersedes outstanding Waystone tasks previously scattered
through the self-hosting roadmap, monorepo plan, metadata assessment,
`self-hosting-program-wip.md`, and active segment plans. Completed segment plans
remain historical evidence. Current WIR
specification and API documents describe the implemented baseline until a
change here is completed, documented, versioned, and covered by compatibility
fixtures.

## 2. Current baseline

The starting point is not a greenfield IR:

- Waystone Segments 1–4 are complete.
- Segment 5 Stages 17–29 are complete, including structured diagnostics,
  substantial C99 preprocessing/semantics, typed calls, aggregates, floating
  point, native services, generated-C executable/shared-library packaging, and
  zlib corpus execution/package validation.
- Segment 5 Stage 30 (libpng) and Stage 31 (recalibration, coverage,
  documentation, and sign-off) remain outstanding.
- Segment 6 is planned but outstanding: stable native runtime ABI, statically
  linkable interpreter artifacts, assembly and object package stubs,
  no-C-compiler packaging, six-platform release archives, installers, and
  independent release workflows.
- The current WIR container is immutable, position-independent, sectioned, and
  uses explicit offsets/IDs. Its reader exposes borrowed views over caller-owned
  bytes. Its executable tables model low-level WIR entities rather than a
  complete producer-language API.
- The existing late constant/constraint machinery provides a foundation for
  startup-evaluated facts but does not yet express the full target-agnostic
  conditional-entity model required by this plan.
- Unknown optional sections can be ignored, but the current extension mechanism
  does not provide a standard self-describing table schema, generic references,
  preservation rules, or lossless WIRS/JSON inspection.
- WIRS implements a deliberately narrow subset and is not yet a lossless textual
  representation of all standard WIR or metadata tables.
- The persistent `WirRuntimeModule` direction already owns bound metadata,
  object/global state, cached execution tables, debug stop state, inspection
  state, and profiling counters. It is the foundation to
  extend rather than replace with one-shot runtime helpers.
- Current AOT is a prototype. Target packages, direct native object production,
  and product-quality cross-platform publication remain incomplete.

Before work begins, beta migration records the exact Waystone revision and the
status of every previously checked/unchecked segment criterion. A previously
completed behavior may be refactored, but it may not silently lose its tests or
public compatibility.

## 3. End-state product

Waystone is an independent Camp project with these product surfaces:

- a versioned WIR specification and feature/compatibility policy;
- immutable WIR reader, writer, verifier, higher-level emitter, and streaming
  artifact facilities;
- WIRS assembler/disassembler capable of preserving standard WIR and generic
  metadata tables;
- a language-neutral metadata-table facility and generic inspection/export;
- portable startup predicates, conditional entities, target reachability, and
  target materialization;
- a persistent interpreter/runtime that executes WIR on host memory, with
  debug support, cooperative execution, inspection, stable function slots, and source-neutral
  provenance;
- a target catalog/plugin API covering layouts, address spaces, calls, native
  imports, native ABI, object format, toolchain, AOT, and packaging;
- native AOT and package output that does not require a C compiler in the normal
  path;
- a supported C99-to-WIR producer and corpus validation path;
- public Camp declarations with mechanically generated native headers, stable
  ABI entry points, and static/shared embedding artifacts; and
- binary releases, installers, documentation, examples, release notes, CI, and
  a release protocol independent of Camp's release.

Waystone remains an intermediary for native and systems languages. It is not a
managed runtime, security boundary, universal reflection system, optimizer IR,
or application/library redistribution VM.

## 4. Repository and module organization

Inside beta, the umbrella product is `projects/wstn-waystone`, not
`wstn-runtime`. All modules contribute to the flat `Wstn` namespace. Candidate
module boundaries are:

| Module | Responsibility |
|---|---|
| `wstn-core` | IDs, opcodes, feature/version vocabulary, diagnostics, low-level records |
| `wstn-read` | Immutable borrowed image/section/record/table views |
| `wstn-write` | Deterministic low-level and streaming/segmented image writing |
| `wstn-verify` | Structural and target-independent verification |
| `wstn-emit` | Higher-level producer/emitter and fragment assembly |
| `wstn-bind` | Predicate selection, reachability, layouts, late facts, plans, materialized module |
| `wstn-runtime` | Persistent interpreter state, calls, objects, frames, cooperative execution |
| `wstn-debug` | Runtime stop mechanics and language-neutral physical inspection if large enough to separate |
| `wstn-metadata` | Generic metadata tables, indexes, views, validation, serialization |
| `wstn-wirs` | Text assembler/disassembler and attachment/resource sink contracts |
| `wstn-target` | Target descriptors, catalog, resolver, plugin ABI/capabilities |
| `wstn-aot` | Target-independent AOT pipeline and target backend interface |
| `wstn-object` | Object-format abstractions and ELF/COFF/Mach-O writers when justified |
| `wstn-pack` | Artifact plans, runtime/stub selection, native packaging, manifests |
| `wstn-c99` | C99 frontend/producer and corpus harness |
| `wstn-cli` | Callable CLI surface and shipped Waystone command modules |
| `wstn-target-*` | Concrete target packages, initially flat/desktop targets and existing experimental targets |

The list describes ownership, not mandatory empty packages. Small facilities
may remain in a neighboring module until they have a stable dependency reason
to split. Source names use `wstn_<lower_snake_case_feature>.camp`; module build
files use `wstn-*.campbuild`.

Waystone product-wide documentation, tests, temporary data, tools, and
deliverables follow the common beta rules. Waystone owns its own `docs/`,
`tests/`, `tmp/`, `tools/`, `bin/`, release notes, release workflows, archives,
installers, and publication state. A root tool may dispatch these tools but may
not merge Waystone's release with another product.

`wstn-waystone/README.md` explains this directory layout, the module dependency
graph, dependencies on stdlib/toolchains/native platform tools, normal build and
test entry points, generated roots, and independent release path. A module adds
its own README when generated fixtures, backend/toolchain inputs, or dependency
constraints are not clear from the product README and `.campbuild`.

## 5. Global design requirements

### 5.1 IDs, address size, and resource use

- WIR entity IDs and resident runtime/debug IDs are 32-bit or narrower and are
  scoped to an owning image/module/session. Zero may be reserved where a null
  reference is required.
- Target pointer width and memory model are concrete target queries, not
  built-in Boolean facts. Core data structures and public APIs never assume
  either 64-bit pointers or a flat64 target.
- The outer container may retain 64-bit file offsets/sizes for large artifacts,
  but ordinary tables and in-memory indexes must not require one 64-bit pointer
  per entity. A 32-bit host must be able to reject/stream/window an artifact it
  cannot address rather than overflowing.
- Memory mapping is optional. Every borrowed-view API works over caller-owned
  immutable bytes; bounded buffered/streamed readers provide equivalent
  semantics on older systems.
- Verification, predicate evaluation, reachability, layout, binding, metadata
  validation, WIRS, and AOT must define partition/budget behavior. No stage may
  require all function bodies, all debug data, all metadata objects, and all
  materialized code to coexist in RAM.
- Hot execution tables remain compact. Fixed-width canonical WIR is interpreted
  directly by default; a larger fully predecoded host instruction image is not
  mandatory.

### 5.2 API and ABI style

All public APIs are ordinary exported Camp declarations in namespace `Wstn`.
Their generated native headers are mechanical ABI views, not separately
designed APIs. Public declaration names are reviewed in their natural Wstn ABI
form.

Every exported type and callable has a basic caller-oriented doc comment. It
uses straightforward product language and documents ownership, lifetime,
status/error behavior, availability, side effects, and resource/concurrency
constraints where relevant. The same comments feed generated API documentation
and header/metadata views. Internal APIs need comments only where useful and may
use precise compiler/IR terminology. Non-trivial verifier, materializer,
runtime, metadata, target, and AOT code contains sparse comments explaining
invariants, format/ABI constraints, edge cases, and non-obvious decisions rather
than narrating code.

Opaque owning state uses classes; transparent descriptors use structs; owner-
scoped IDs use newtypes or fixed-width fields. Expected validation, target,
runtime, package, and tool failures are status/result/diagnostic data. Checked
throws and throwing constructors are avoided. Large output uses borrowed views,
caller buffers, streams, or artifact sinks rather than stack-default prepared
returns.

The target catalog builder, frozen catalog, and selected context are
reference-counted escaped roots so independent users and managed wrappers can
retain them safely. Their subordinate descriptors remain borrowed; no general
retain/release protocol is imposed on all Waystone values. Extension-image
residency is process-wide and independent from these object counts.

Static interpreter/native-stub entry points are a deliberately small stable ABI
surface. They use boring scalar/pointer/length forms, explicit ownership, and
reviewed version/capability queries. Dynamic/shared runtime embedding remains
supported, but static linking is the normal package and compiler-integration
path.

### 5.3 Compatibility layers

Waystone versions independently:

- WIR container major/minor and declared features;
- opcode and standard-record vocabulary;
- startup predicate/conditional-entity contract;
- metadata-table physical format;
- WIRS textual grammar and canonicalization;
- target package API and extension vocabulary;
- materialization profile/cache representation;
- interpreter/runtime ABI;
- AOT target ABI and object/package manifests; and
- public library/CLI product version.

Unknown required features fail deterministically. Unknown optional/preservable
features follow documented preservation rules. Materialized caches are
discardable and do not establish portable compatibility.

## 6. WIR container and production improvements

### 6.1 Deterministic, scalable writing

The production writer must support exact deterministic emission without
requiring every section and a second complete image buffer in memory. It
supports:

- preflight sizing where cheap;
- segmented sections and producer-provided immutable ranges;
- seekable and streaming artifact sinks;
- deterministic section/table order, alignment, padding, IDs, and hashes;
- real content hashes and validation of hash domains;
- bounded scratch and spill to ignored temporary storage;
- writing metadata-only/interface images with no executable-code fiction; and
- construction directly from portable fragments or selected materialized
  fragments.

The simple exact-image writer remains a useful convenience for small fixtures.

### 6.2 Reader and verifier

Readers expose borrowed views without implicit object-graph reconstruction.
Every access checks arithmetic overflow and bounds. The verifier is layered:

1. container/header/directory and feature validation;
2. standard-section structural and cross-reference validation;
3. generic metadata-table physical validation;
4. portable predicate/conditional graph validation;
5. target-independent instruction/type/control-flow validation; and
6. target materialization/binding validation after selection.

Validation uses bounded work queues. A content-hash keyed validation cache may
record success for immutable trusted bytes, but untrusted inputs still receive
cheap bounds/hash checks before using a cached record.

Completion criteria:

- [x] **WIR.1** A writer fixture larger than the configured memory budget is
  emitted through a sink/spill path with peak memory below the recorded bound
  and no second complete image copy.
- [x] **WIR.2** Repeated emission from identical logical inputs is byte-for-byte
  deterministic, including a nonzero verified content hash.
- [x] **WIR.3** Reader/verifier fuzz and malformed-image tests cover overflow,
  truncation, misalignment, duplicate/overlapping regions, invalid features,
  and hostile counts on 32- and 64-bit builds.
- [x] **WIR.4** The same ordinary image-view API works over mapped bytes and a
  bounded loaded buffer; mapping is not observable in semantics.
- [x] **WIR.5** Metadata-only images are explicitly identified, verified, and
  rejected only by operations that require executable sections.

## 7. Standard metadata-table facility

### 7.1 Ownership boundary

Waystone owns physical storage and generic behavior. A producer owns schema
names, schema semantic versions, meanings, required relationships, and
language-specific validation. Waystone can report that a column is a nullable
reference to another table; it cannot report whether that relationship is a
legal source-language base class.

The standard facility is a first-class section, tentatively
`METADATA_TABLES`, not an opaque producer blob and not a replacement for
performance-critical standard executable sections.

### 7.2 Section organization

One outer section contains an internal catalog:

```text
metadata section header
metadata-set directory
table directory
column directory
index directory
UTF-8 string index and heap
byte heap
fixed-stride row regions
sorted-index row-ID regions
```

A metadata-set descriptor includes stable set ID, schema name, schema major and
minor, features/flags, table range, heap ranges, optional schema fingerprint,
and optional set content hash. Set flags distinguish producer-required from
Waystone-execution-required, preservable, debug-only/strippable,
documentation-bearing, complete dependency interface, and explicitly
incomplete/runtime-only views.

A table descriptor includes stable table ID/name, flags, 16- or 32-bit key
width, row count/stride/range, columns, and indexes. Row IDs are normally
implicit one-based ordinals. Serialized rows are immutable.

A column descriptor includes stable ID/name, physical type, flags, fixed row
offset, nullability, referenced table or standard WIR entity domain, optional
default, and preserved uninterpreted semantic annotation.

### 7.3 Primitive storage

Initial physical types use explicit widths:

```text
BOOL
I8 U8 I16 U16 I32 U32 I64 U64
F32 F64
STRING32
BYTES
REF16 REF32
WIR_REF32
```

`STRING16` is reserved for later unless measurements justify it. `STRING32`
indexes a direct UTF-8 string directory (`id -> offset,length`); strings are not
NUL-terminated. `BYTES` points to offset/length data for individual binary
values and is not a means to hide a complete schema.

Nullable columns use a fixed per-row null bitmap. Reference zero may also mean
null, but scalar nullability does not consume ordinary values as sentinels.
Default layout is fixed-stride row-major because compiler/tool consumers often
read several facts from one row. One-to-many data uses association tables and
ordinals. Columnar encodings, global compression, and arbitrary variable rows
are deferred.

### 7.4 References and indexes

`REF16`/`REF32` columns declare a target metadata set/table so Waystone can
validate existence, key width, null policy, and range. `WIR_REF32` declares a
standard WIR entity domain (type, function, global, import, export, or another
versioned domain), enabling validation and generic ID remapping without source
schema knowledge.

Optional persisted sorted indexes contain row IDs in declared key order and
specify table, stable index ID/name, key columns, uniqueness, comparison, and
null ordering. Waystone validates them and provides enumeration and binary
search. Generic hash-index layout is deferred; a producer can store a stable
hash as an ordinary column and sort by `(hash, full key)`.

The facility explicitly has no SQL/query language, joins, optimizer,
transactions, locks, mutable rows, triggers, computed columns, arbitrary schema
constraints, runtime schema migration, implicit recursive expansion, or global
Waystone semantic schema registry.

### 7.5 Preservation and structural verification

Waystone verifies directory/range arithmetic, row stride, null maps, primitive
encodings, UTF-8/string/byte ranges, table/WIR references, index ordering and
uniqueness, duplicate IDs/names where forbidden, required features, and declared
hashes. Producer-required sets may be ignored for execution but must be
preserved by an operation claiming semantic round-trip preservation.

Rewriters either preserve an unknown set exactly, generically remap declared
references, or fail with a preservation diagnostic. They never silently drop a
required/preserve set.

### 7.6 Generic textual export

Waystone provides generic JSON export because schema/table/column names and
physical references are known. Policy selects sets/tables/rows/columns,
reference-as-ID/object/expansion/omission, maximum depth/rows/bytes, repeated
reference/cycle behavior, schema/index inclusion, and pretty/compact/canonical
or streaming mode. References remain explicit by default.

Canonical JSON fixes ordering and exact scalar representation. Potentially
unsafe 64-bit integers use decimal strings or tagged values; non-finite floats
and exact NaN payloads use tagged/bit forms; bytes declare hex/base64; references
cannot be mistaken for numbers. Unexpanded canonical JSON is specified to be
lossless, but a generic JSON importer is not required in the first milestone.

JSON is on-demand output, never mandatory build output. Per-table CSV may be a
convenience; TOML is not the primary graph interchange format.

### 7.7 WIRS representation

WIRS gains language-neutral metadata set, schema, table, column, row, reference,
and index syntax. It preserves explicit set/table/column/row and WIR entity IDs
in lossless mode. Unknown producer schemas round-trip because WIRS understands
physical types and declared references, not their language meaning.

Single-file disassembly emits tables inline. Large-output mode may emit named
companion WIRS/JSON resources through a source-document-plus-attachments or
resource-sink API. Opaque `incbin`/base64 remains an escape hatch for true
resources, not normal metadata. Round-trip equivalence is semantic: schemas,
values, nulls, references, flags, and stable IDs are equivalent; offsets,
padding, permissible order, hashes, and deterministically rebuildable indexes
may change.

Completion criteria:

- [x] **META.1** The WIR specification defines the exact metadata section,
  catalogs, alignment, integer encoding, heaps, row layout, null bitmap,
  references, indexes, flags, and compatibility rules with byte-level examples.
- [x] **META.2** Reader/writer/view APIs enumerate and point-query at least two
  unrelated producer schemas without allocation proportional to total rows.
- [x] **META.3** Verifier fixtures reject every malformed range/reference/index
  category and accept short-key and wide-key boundary cases.
- [x] **META.4** A mapped/buffered consumer retrieves random strings and rows
  directly from image bytes without rebuilding a string index or declaration
  graph.
- [x] **META.5** A producer-required unknown schema survives
  WIR→WIRS→WIR with semantic equivalence and stable references.
- [x] **META.6** Canonical JSON is deterministic and lossless for all primitive,
  null, reference, cycle, large-integer, non-finite-float, and byte cases.
- [x] **META.7** Pretty/compact and bounded streaming JSON stop at declared
  output/depth/row budgets without corrupting the stream contract.
- [x] **META.8** Sorted-index lookup and validation tests cover single/composite,
  unique/nonunique, null ordering, strings, and prehashed collision resolution.
- [x] **META.9** Documentation and examples state the anti-database boundary and
  demonstrate a non-Camp producer schema.
- [x] **META.10** Metadata-only WIR and executable WIR carrying multiple named
  metadata sets are both assembled, verified, disassembled, and inspected by
  released tools.

## 8. Portable predicates and conditional entities

### 8.1 Boolean fact and predicate model

Portable WIR retains target/configuration alternatives until materialization.
The producer does not emit one artifact per target. Waystone extends its
startup-evaluated constant machinery with a small language-neutral, pure,
bounded Boolean predicate DAG supporting literals, fact references, `!`, `&&`,
`||`, `^`, and shared subexpressions. A fact reference is conceptually:

```text
FACT(FactId) -> bool
```

Facts are unnamespaced string atoms, conventionally `UPPER_SNAKE`. String
equality is identity; there are no reserved prefixes, persistent global numeric
IDs, compiler-level fact versions, or ownership namespaces. A frozen catalog or
WIR image assigns only compact local 32-bit IDs. Producer/project formulas and
target facts use the same bounded predicate representation, but their
provenance and who supplies their values remain recorded.

Runtime-variable observations are not facts for conditional compilation. Any
value that may change after materialization is ordinary executable state and
cannot select/remove WIR entities.

Version 1 predicates are Boolean only. Pointer size, memory model, layout, and
other numeric target properties remain target queries or existing late semantic
constants. A future implemented need may extend predicate operands, but v1 does
not design numeric comparisons or speculative facts. Predicates never execute
user startup WIR.

No general executable opcode repeatedly queries a fact. The selected fact
environment is bound before graph selection. Conditional entities are selected
and `configured(...)` values are folded during materialization; if a Boolean
value remains observable, the bound-constant mechanism carries its already
computed value.

### 8.2 Built-in shared fact vocabulary

The built-in extension supplies exactly this shared v1 vocabulary:

```text
OS_WINDOWS
OS_LINUX
OS_MACOSX

SYSABI_DARWIN
SYSABI_MUSL
SYSABI_GLIBC
SYSABI_WASI

ARCH_X16
ARCH_X86
ARCH_X64
ARCH_ARM64

HAS_INT64
HAS_ATOMIC
```

The vocabulary exists for two demonstrated needs: selecting native libraries,
entrypoints, declarations, and signatures; and selecting implementations by
processor capability. Fine-grained OS service discovery is not its purpose.

Windows targets additionally recognize the variant-controlled Boolean fact
`UNICODE`. A third-party extension may introduce facts such as `OS_OS2` or
`HAS_SIMD`, and may reuse a built-in spelling only with the same semantic
contract. Supporting every historical or embedded architecture out of the box
is a non-goal; extensibility exists so implemented, testable extensions can add
what they need.

The built-in meanings are:

| Fact | Contract |
|---|---|
| `OS_WINDOWS` | Windows-family target |
| `OS_LINUX` | Linux-family target |
| `OS_MACOSX` | macOS target |
| `SYSABI_DARWIN` | Darwin libc/libSystem declaration and system-binding family |
| `SYSABI_MUSL` | musl libc declaration and system-binding family |
| `SYSABI_GLIBC` | glibc declaration and system-binding family |
| `SYSABI_WASI` | direct WASI system-import ABI supplied by the concrete target; not a claim that wasi-libc exists |
| `ARCH_X16` | the project's 16-bit Intel x86-family execution target |
| `ARCH_X86` | 32-bit Intel x86 execution target |
| `ARCH_X64` | 64-bit Intel/AMD x64 execution target |
| `ARCH_ARM64` | 64-bit ARM execution target |
| `HAS_INT64` | complete ordinary signed/unsigned WIR `i64`/`u64` operation support |
| `HAS_ATOMIC` | complete v1 naturally aligned atomic exchange/compare-exchange contract |

The `SYSABI_*` facts identify concrete declaration/import families, not broad
POSIX conformance or individual services. A built-in target selects at most one.
An extension reuses one only if its functions/imports, constants, structures,
calling behavior, and selected ABI behavior are compatible with declarations
guarded by that fact. A new system ABI introduces a new atom and does not
silently acquire Camp stdlib support. Neither `SYSINT_POSIX`, `LIBC_WASI`, nor
`SYSABI_WASI_LIBC` exists in v1.

WIR `i64` and `u64` remain valid eight-byte opaque value representations when
`HAS_INT64` is false. Such a target supports declaration, layout, load/store,
copying, and ABI-defined parameter/result transport. `HAS_INT64` additionally
promises ordinary signed/unsigned arithmetic, division/remainder, bitwise
operations, shifts, comparisons, and supported scalar conversions. It does not
imply 64-bit atomics.

`HAS_ATOMIC` promises naturally aligned `nint`, `nuint`, and ordinary pointer
exchange and compare-exchange, returning the previous value, with sequentially
consistent ordering. Weak operations, explicit memory orders, atomic arithmetic,
64-bit atomic guarantees, and typespecced pointer-domain atomics are deferred.

There are no built-in pointer-size, memory-model, floating-point, libc-version,
object-format, filesystem-operation, timer-operation, or similarly fine-grained
facts. All built-in targets support floating point. Exact width/layout and
primitive behavior are reported by the target query API. The absence of every
`OS_*` fact is valid for a target without a relevant built-in OS identity;
system-ABI and OS facts remain independent. `ARCH_MSIL` is deferred to a future
extension and separate review. Such an execution-ISA target need not select a
concrete OS: all built-in `OS_*` values may remain false, externs may remain DLL
imports, and libraries perform runtime OS selection. Its .NET/runtime/import and
deployment subtleties are intentionally outside v1.

### 8.3 Conditional coverage

Versioned conditional references can gate every entity whose presence affects
selection, layout, binding, or reachability: type/layout alternatives,
fields/slots, functions, globals, imports, exports, initializers, blocks/edges,
constants, native symbols, constraints, ABI bridges, metadata records, and
debug/evaluation roots. Producer-language aliases remain producer metadata, but
their executable meaning lowers to language-neutral guarded type/layout records.
Structure operations use stable field identities rather than producer-selected
byte offsets.

Conditional metadata remains queryable before selection. Standard executable
sections may use predicate IDs in records or compact association tables; the
specified encoding avoids repeating wide predicates on every entity. Portable
WIR records declarations/formulas, not producer-host-selected values.

### 8.4 Materialization order and identity

The normative order is:

1. structurally verify the portable container, predicates, conditional
   references, and target-independent instructions/control flow;
2. pin the frozen catalog and selected target/variant context, initialize every
   Waystone fact in the artifact/catalog universe false, then apply target and
   variant values;
3. evaluate producer-declared/configured Boolean formulas, requirements, guarded
   alternatives, startup constants, aliases, constants, and native-symbol
   selections with bounded deterministic work;
4. diagnose unknown facts, contradictions, invalid DAGs, required overlap or
   exhaustiveness failures, and remove inactive entities/members;
5. resolve active type alternatives and compute active sizes, alignments, field
   offsets, and placement;
6. apply active type-spec, call-spec, conversion, qualifier, and access behavior;
7. compute reachability from entries, exports, initializers, callbacks,
   address-taken functions, and retained metadata/debug/evaluation roots;
8. resolve and verify only active, reachable imports and target operations;
9. perform light profile-appropriate optimization and table compaction; and
10. verify the materialized result and emit complete portable-to-materialized
    provenance.

Inactive fields occupy no materialized space and may shift later common-field
offsets. Inactive or unreachable imports need not exist on the host and cannot
cause binding errors. A selected reachable unsupported entity does.

A portable image contains no selected target, pointer width, endian-dependent
layout, concrete native ABI classification, chosen OS branch, native object
data, host address/handle, or target-cache table. A materialized module is
immutable executable content plus small target-fingerprinted selection, layout,
relocation, and binding side tables. It may densely renumber survivors while
mapping every relevant entity/PC and selection decision to portable origins.
Materialized modules are in-memory or explicitly temporary cache/dump artifacts
and are never accepted as portable package input.

Portable WIR may state abstract capabilities and logical imports; it simply
cannot contain a selected implementation of them.

Completion criteria:

- [ ] **COND.1** The WIR specification defines Boolean fact declarations,
  `FACT(FactId)`, predicate DAG nodes, conditional attachments, limits,
  compatibility, and evaluation order with byte-level fixtures.
- [ ] **COND.2** The built-in extension exposes exactly the v1 shared vocabulary
  in Section 8.2 plus target-recognized `UNICODE`; pointer-size, memory-model,
  floating-point, service, and `ARCH_MSIL` facts are absent.
- [ ] **COND.3** Portable verification accepts well-formed inactive alternatives
  without binding their target extensions, layouts, or imports.
- [ ] **COND.4** Deterministic diagnostics cover unknown facts, cycles, invalid
  DAGs, contradictions, overlap, missing alternatives, and selected unsupported
  behavior with target/extension context.
- [ ] **COND.5** One portable fixture containing distinct width/layout, OS,
  system-ABI, import, and calling-convention alternatives materializes on at
  least two targets without a producer rerun.
- [ ] **COND.6** An inactive import is removed before resolution while an
  otherwise identical selected import fails with source/WIR context.
- [ ] **COND.7** Target selection changes invalidate only materialized caches;
  portable bytes and hashes remain identical.
- [ ] **COND.8** Origin maps identify selected/removed alternatives and relate
  every surviving materialized location to its portable owner.
- [ ] **COND.9** Artifact scanning proves portable output contains no selected
  target values, native addresses/handles, or concrete native layouts.
- [ ] **COND.10** A `HAS_INT64=false` fixture transports opaque `i64`/`u64`
  values but rejects unsupported operations; `HAS_INT64=true` passes the complete
  ordinary operation suite.

## 9. Materialization, targets, and extensions

### 9.1 Builder, frozen catalog, and selected context

Waystone is the only target authority. Its public lifecycle has three stages:

1. mutable `TargetCatalogBuilder`, created with the statically linked built-in
   extension already registered;
2. immutable `TargetCatalog`, produced by validating and freezing the builder;
   and
3. selected `TargetContext`, produced from one catalog target and variant
   configuration.

An extension provides one or more targets. Each target declares recognized
stable identity/version/fingerprint, aliases and host-detection claims,
facts/defaults, variants/overrides, type specs and call specs with prerequisite
predicates, conversions, pointer constness/volatility requirements, exact
pointer/natural-integer/layout/placement/calling queries, native-import roles and
loading policy, ABI bridges, object/toolchain requirements, debug/artifact
support status, interpreter runtime conversion and FFI invocation, AOT lowering,
and compilation/linking of WIR inputs into its native output.

Freezing gives a compiler a stable all-target source-analysis universe. It
validates, canonicalizes, interns, and assigns compact IDs. Later builder changes
cannot affect an existing catalog/context. A builder may be discarded after
freezing; a caller that needs a different extension set creates another. Several
builders, catalogs, and contexts may coexist. Substantial runtime/AOT/linker
backend state is created only for a selected context.

The three roots are reference-counted escaped classes with independently owned
lifetimes; subordinate enumeration/query views are borrowed. The reference
counting is an ownership implementation, not a universal public handle API.
Creation/loading/freezing/selection avoid throwing constructors and report
status plus `out` errors. IDs are 32-bit; large output uses immutable views,
caller buffers, streams, or artifact sinks.

### 9.2 Deterministic aggregation and selected values

The builder loads only built-ins and extensions explicitly named by its caller.
It interns names once, shares predicate DAGs, stores fact assignments and
conditional behavior sparsely, deduplicates identical records, and never
materializes a Cartesian product of facts or variants. On freeze, stable content
ordering makes local IDs and diagnostics independent of extension load order.

Aggregation rules are:

1. identical fact strings are one Boolean identity;
2. identical type-spec or call-spec strings merge only when their declarations
   agree;
3. the type-spec and call-spec syntactic domains remain distinct;
4. target names are unique within a catalog;
5. differing conditional behavior is valid when predicates are disjoint;
6. overlapping behavior with identical results may merge; and
7. overlapping behavior with different results is a catalog error naming both
   providers and at least one concrete loaded target/variant witness.

There is no reserved fact/spec prefix, so semantic reuse of a spelling is an
extension-author responsibility. The registry detects structural conflict but
cannot infer intent from English names.

For selection, every fact in the aggregate/artifact universe starts false, the
target's values apply, then the chosen variant values apply. A fact introduced
by an unselected extension target is therefore false without requiring every
other target to recognize it. Source compilers validate spellings against the
complete frozen catalog to retain typo diagnostics.

Type specs and call specs use `_underscorelower` by convention. Built-in Windows
`_near`, `_far`, and `_huge` specs and their conversion rules require only
`OS_WINDOWS`, not `ARCH_X16`. They collapse/no-op on Windows x86/x64 and acquire
their distinct domains on Windows X16. Architecture changes selected
representation and conversion plans, not availability. Const/volatile rules use
the same conditional behavior model.

The built-in declarations include `_cdecl`, `_stdcall`, and `_pascal` call specs
under the same `OS_WINDOWS` prerequisite. Conceptually `_near` to `_far` may be
implicit and `_far` to `_near` unsafe, but the exact classification table belongs
to the target. Both conversion records still require only `OS_WINDOWS`; on
Windows targets where the domains collapse, the selected plans are no-ops.

### 9.3 Extension form and conceptual API

The first external form is a trusted host-native shared library exporting one
natural Camp-ABI registration entrypoint. It has an exact ABI handshake; a wrong
revision or host architecture fails before registration. There is no separate C
API and no `@symbol` restatement of the natural exported entrypoint. The built-in
extension is statically linked but contributes through the same host contract.

Accepted extension libraries are never unloaded during the process lifetime,
even after every builder/catalog/context referring to them is released. This
prevents dangling callbacks and foreign-runtime teardown hazards. Version 1
Waystone and Camp are statically linked and singly versioned; fact versioning is
not used to make arbitrary combinations compatible. Future Camp-written
extensions may be distributed as WIR and AOT-compiled for the host at install
time, but installation compilation/caching/signing is deferred.

The responsibility shape, not final declaration spelling, is:

```camp
namespace Wstn;

export newtype TargetId: uint;
export newtype VariantId: uint;
export newtype FactId: uint;
export newtype TypeSpecId: uint;
export newtype CallSpecId: uint;

export escaped class TargetCatalogBuilder
{
	bool loadExtension(const char[] path, out ExtensionLoadError error);
	bool freeze(out TargetCatalog* catalog, out CatalogError error);
}

export escaped class TargetCatalog
{
	uint targetCount();
	bool targetAt(uint index, out TargetInfo value);
	uint factCount();
	bool factAt(uint index, out FactInfo value);
	uint typeSpecCount();
	bool typeSpecAt(uint index, out TypeSpecInfo value);
	uint callSpecCount();
	bool callSpecAt(uint index, out CallSpecInfo value);
	bool select(TargetId target, const VariantSelection* variants,
		out TargetContext* context, out TargetSelectError error);
}

export escaped class TargetContext
{
	bool conversion(const ConversionQuery* query, out ConversionRule value);
	bool qualifierRule(const QualifierQuery* query, out QualifierRule value);
	bool runtimeConversion(const RuntimeConversionRequest* request,
		RuntimeConversionResult* result);
	bool invokeFfi(const FfiInvokeRequest* request, FfiInvokeResult* result);
	bool compileAndLink(const NativeCompileRequest* request,
		NativeCompileResult* result);
}

export bool createTargetCatalogBuilder(
	out TargetCatalogBuilder* builder, out CatalogError error);
```

### 9.4 Built-in target and variant matrix

The initial built-in conformance catalog includes at least:

- Windows X16, x86, and x64;
- Linux x86 and x64 for both glibc and musl;
- macOS x64 and ARM64 Darwin; and
- the concrete WASI target carried forward from the prototype.

This supplies a selectable target for every built-in `ARCH_*` fact and
specifically includes Linux x86 musl. The matrix is not a promise to support
every OS/architecture product. DOS, OS/2, Amiga, AVR/embedded, 6502, Z80, MSIL,
and other unusual targets are intended extension use cases only when implemented
and testable.

Windows targets provide ANSI and Unicode choices by setting `UNICODE`. Windows
X16 additionally provides `tiny`, `small`, `medium`, `compact`, `large`, and
`huge` memory-model variants, with `medium` default. Character-set selection
composes with every memory model, whether represented as independent dimensions
or equivalent concrete variant records.

Windows X16 is registered and implemented for catalog, predicate, target-query,
layout, type-spec, call-spec, qualifier, and conversion testing from the start.
Its interpreter and final AOT execution may initially report unavailable. The
test manifest classifies every target as locally executable, remotely
executable, compile-only, or catalog/binding-only. GitHub runners, emulation, or
another maintained VM service cover Linux x86, Apple Silicon, and other nonlocal
targets. Deferred execution is explicit and never suppresses binding tests.

Version 1 begins with the platform/ABI support actually exercised by the
prototype. It does not yet freeze minimum OS/libc/SDK versions, header/sysroot
digests, or exhaustive cross-version compatibility. Tests record their concrete
host, compiler, SDK/libc, and sysroot. A discovered material ABI distinction
receives the smallest tested fact or variant before support is claimed; pinned
baselines and minimum-version promises are later hardening work.

### 9.5 Materialization profiles and incremental fragments

At least these profiles are versioned:

- debug interpretation: predicate/late folding, unreachable removal, compact
  call/import/switch/field/conversion/access plans, conservative propagation and
  cleanup, table compaction, exact origins/variable ranges;
- release interpretation: additional verified compact transformations where
  profiling proves value without mandatory predecode; and
- AOT publication: the same target selection plus richer CFG/SSA/optimization
  and native lowering required by the target.

Normal debug interpretation avoids aggressive transformations unless provenance
is exact and unavailable/optimized values can be reported honestly.

The emitter/materializer accepts immutable function and module fragments and
assigns artifact-local 32-bit IDs deterministically. Fragments may remain
resident, come from mapped package images, stream, or spill. Work partitions by
function/type group/dependency SCC so complete portable and materialized images
need not coexist. Materialized caches key portable content, exact catalog/
extension/target fingerprint, selected facts/variants, profile, and runtime ABI;
they never persist process pointers or native handles.

Completion criteria:

- [ ] **TGT.1** The builder/catalog/context and extension contracts are
  reviewed, versioned, documented, and usable without a source-language
  compiler.
- [ ] **TGT.2** A builder begins with built-ins, accepts repeated explicitly
  named extensions, freezes an immutable catalog, and permits several independent
  catalogs/contexts without mutation or extension unload.
- [ ] **TGT.3** Aggregation assigns deterministic 32-bit IDs, merges compatible
  atoms/records, accepts disjoint behavior, and diagnoses overlapping conflict
  with a concrete target/variant witness independent of load order.
- [ ] **TGT.4** Built-ins and a shared-library test extension use identical host
  registration and record shapes; wrong ABI/host binaries fail cleanly and an
  accepted library remains callable after all original builders are released.
- [ ] **TGT.5** The catalog includes a selectable target for every built-in
  `ARCH_*`, Linux x86 musl, Windows `UNICODE` choices, and all Windows X16 memory
  models; each built-in fact is exercised true and false across the matrix, and
  X16 binding/spec behavior passes even while execution is unavailable.
- [ ] **TGT.6** The target manifest records local/remote/compile-only/binding-only
  status, and CI/VM evidence covers nonlocal Linux x86 and Apple Silicon without
  presenting structural support as native execution support.
- [ ] **TGT.7** `_near`, `_far`, `_huge`, and their conversions require only
  `OS_WINDOWS`; tests prove collapsed/no-op behavior on Windows x86/x64 and
  distinct selected behavior on X16.
- [ ] **TGT.8** Debug and AOT materialization from the same portable input are
  independently fingerprinted and semantically equivalent for selected code.
- [ ] **TGT.9** Constrained catalog/materialization tests measure builder peak,
  frozen retained size, and selected-context size; a synthetic large extension
  exposes accidental quadratic/Cartesian work and the real module fixture
  streams/spills within budget.
- [ ] **TGT.10** No target-specific layout, import, object, toolchain, linker,
  or packaging policy exists outside Waystone target/AOT/package modules.

## 10. Interpreter, native interoperation, and debugger substrate

### 10.1 Persistent runtime

The interpreter executes WIR as the host machine would (owner decision
2026-11-15, segment B8N). A WIR object pointer is a host address, with no
translation at the native boundary. Waystone has no heap-allocation
instruction: heap memory comes from the program's own allocator, reached as
an ordinary import that binds to the native function, or to an interpreter
service where binding to the native function cannot work (`setjmp`, `longjmp`,
and the `printf` family). The runtime places frames, `ALLOCA` areas, globals,
and read-only data in host memory. Only the host target is interpreted;
asking for another is a diagnostic. There is no checked mode and no
allocation limit: out-of-bounds access, use after free, and null dereference
behave as in native code, and a memory fault ends the process. An explicit
trap instruction is still reported as a trap result. A producing compiler that
wants checks emits them in its WIR.

`WirRuntimeModule` (renamed only through an approved API change) is the normal
runtime root. It owns/pins the verified materialized module, globals, rodata,
objects, imports, stable function slots, immutable function versions, cached
execution plans, profiling counters, and debugger state.
One-shot helpers remain conveniences implemented over it.

Execution is cooperative. A session retains frames/register banks/objects/PC
between `resume` calls and returns completed, paused, trapped, yielded, or
cancelled events. Instruction/work budgets bound WIR execution. Native calls are
atomic from the interpreter's perspective and pause/cancel becomes observable
after an uncooperative call returns.

### 10.2 Native ABI bridges

Logical native imports specify the function, calling convention, typed
signature, and an optional interpreter-provider role. Target/runtime layers own
loading, relocation, ABI classification, and call-stub generation. An unqualified
import binds only when exactly one active explicit shared-library provider
exports its symbol; zero or multiple providers are deterministic diagnostics.
The optional provider role disambiguates interpreter binding and has no native
linker meaning. Callbacks/exports are modeled by WIR ABI bridge descriptors, not
source-language naked helper functions.

Generic interpreter artifacts generate call stubs at run time, one interface
per calling convention (SysV x64 and Win64, with structures by value and no
variadic calls; arm64 can be added behind the same interface), and cache
validated library/symbol bindings for the runtime session. A WIR function value
passed to native code is a native-callable address generated as a trampoline,
one address per function, in writable-executable memory. Interpreted code may
run on native threads it did not start under a global interpreter lock: each
thread has its own execution state, one thread interprets at a time, the lock
is released around every native call and at a fixed instruction interval, and
a native thread entering through a trampoline acquires it. Parallel
interpretation and full multithreading are deferred. Packaged outputs use
artifact-specific generated assembly/object stubs. AOT lowers the same bridge
descriptors directly; a dynamic shared-library input may produce a target-owned
import artifact or loader bridge without requiring a separately supplied import
library, while raw native linker inputs participate without provider metadata.
Supported and unsupported scalar, pointer, floating, aggregate, variadic, and
callback shapes are explicit in target capabilities and diagnosed before
execution/package export.

### 10.3 Stable embedding/runtime ABI

The statically linkable runtime exposes reviewed entry points for:

- initialization/teardown and ABI version/capability query;
- loading/verifying or accepting an embedded/materialized image;
- hosted `argc`/`argv` startup and stable function invocation;
- cooperative resume, pause request, and event retrieval;
- last-error/trap query and reset across native export boundaries;
- native import resolver configuration appropriate to embedders;
- runtime/debug session creation; and
- physical frame/value inspection needed by a source-language
  debugger layer.

Plain native ABI entry points do not require a caller to implement complex Camp
interfaces across the boundary.

### 10.4 Debug mechanics

Canonical instruction bytes remain immutable. Breakpoints and temporary step
stops live in side tables/bitmaps. External pause sets an atomic/request flag;
the executing owner observes it at a safe point and creates a stop generation.
No thread reads a mutating frame stack.

A stop has monotonically increasing 32-bit identity. Physical frame, scope,
location, and value references are stop-scoped and reject stale use after
resume. The runtime exposes:

- physical stack/function/version/PC and portable origin;
- registers, locals, frame/local objects, globals, and address-space values;
- pointer values as host addresses, and trap facts;
- paged children/raw byte reads under explicit policy, performed only through
  the operating system's safe-read call so that unreadable memory is reported
  as unreadable and never crashes the session;
- explicit unavailable reasons; and
- stable function-slot replacement where old active frames retain old immutable
  versions.

Waystone remains language neutral. Logical source frames, source-variable names,
high-level value reconstruction, expression binding, and display rules belong
to producer metadata consumed above this layer.

The interpreter is not a security sandbox or a virtual machine. Direct imports can read files, write consoles, allocate, or
call the OS with normal process authority. Untrusted execution requires an
external process/OS boundary. Syscall interception, record/replay, virtual
devices, and suspension inside arbitrary native calls are post-v1 designs.

### 10.5 Baseline atomic operations

Waystone defines two v1 operations using its normal dotted mnemonic style:

```text
ATOMIC.XCHG
ATOMIC.CMPXCHG
```

Both operate on naturally aligned `nint`, `nuint`, or ordinary pointer storage,
infer width/value kind from their typed operands, return the previous destination
value, and are implicitly sequentially consistent. `ATOMIC.CMPXCHG` compares the
destination with `expected` and stores `value` only on equality. Its four logical
operands may use the ordinary extended operand descriptor representation rather
than creating type-specific opcode families.

The verifier rejects unsupported types, misalignment contracts, invalid pointer
domains, and malformed descriptors. The interpreter implements the specified
atomic semantics; every target setting `HAS_ATOMIC` lowers both operations to
native instructions, a compiler intrinsic, or a private target helper with the
same observable behavior. A helper is target implementation detail, never a
producer-language PAL or external WIR import. No v1 opcode exposes weak
compare-exchange, explicit orderings, atomic arithmetic, or typespecced pointer
domains.

Atomic completion criteria:

- [ ] **ATOM.1** The WIR specification, binary encoding, WIRS spelling,
  verifier, and disassembler agree on `ATOMIC.XCHG` and `ATOMIC.CMPXCHG`.
- [ ] **ATOM.2** Interpreter tests cover signed/unsigned natural integers and
  ordinary pointers, old-value results, compare success/failure, alignment, and
  sequentially consistent multithreaded behavior.
- [ ] **ATOM.3** Every target that sets `HAS_ATOMIC` passes the shared atomic
  suite in interpretation and AOT; a target that cannot pass leaves the fact
  false and diagnoses selected operations.
- [ ] **ATOM.4** Atomic WIR contains no import/call/helper identity in its
  portable surface, and private AOT helpers never become package/runtime ABI.

### 10.6 LOG opcode and host sink

Waystone reserves `WirOpcode.LOG = 0xA3`, the seven-value `WirLogKind` enum,
and `WirFeature.LOGGING = 6` as a narrow, permanent core exception to the
general `CALL.INTRINSIC` host-service guidance (WIR specification §30.5;
compiler architecture plan Section 12.2): `LOG` must keep working while
import/provider discovery, callsite descriptors, and calling conventions are
themselves the systems under test. It is a normal observable effect, never
debug-only metadata, and materialization/reachability/optimization must not
delete, reorder across another observable operation, duplicate, or speculate
it.

The complete normative encoding, static verification, runtime memory/
best-effort behavior, canonical rendering algorithm for all seven kinds,
input-limit normalization, and host sink contract are specified in the WIR
specification (`docs/wir/specification-draft-0.2.md` §31.3) and are not
restated here. Every kind and named boundary case has one frozen input/
expected-output vector in the shared cross-implementation specification at
`waystone-logging-conformance-vectors.md` in the workspace root,
which Waystone, beta, and bootstrap tests all target so the three
implementations are reconciled continuously rather than only at the final
conformance gate. This plan records ownership and cross-cutting obligations
only:

- `wstn-core` owns the opcode, `WirLogKind` enum, format/feature version, and
  compatibility fixtures proving `LOG`'s presence/absence round-trips under
  format 0.1/0.2.
- `wstn-verify` owns conditional ABC validation: `B` is an immediate kind,
  `C` is conditional on `B`, and generic register validation must not
  mistake either for an unconditional register operand.
- `wstn-wirs` owns canonical spelling, parser, assembler, disassembler, and
  round trips for all seven kinds plus malformed-input diagnostics.
- `wstn-runtime` owns reading host memory for rendering, bounded by the
  display policy and performed as native formatting code would, the `WirLogSink`/`WirRuntimeHost.logSink` field and its
  re-entrancy rule (wired into the runtime's existing execution-ownership/
  busy protection, not a parallel mechanism),
  `WirRuntimeOptions.logInputLimit` normalization, and the best-effort
  failure matrix across direct run, persistent start/resume, stepping, and
  native-callback re-entry.
- `wstn-cli`/`wstn-tool` own an exact-code-unit stderr sink for `waystone
  run` and debug execution commands, writing one LF after every callback,
  and `--log-limit BYTES`.
- `wstn-pack`/`wstn-aot` own lowering `LOG` to a private formatter/sink
  helper; interpreted executable packages default to stderr, embedding APIs
  offer a host sink, and omitting one deliberately discards logs under the
  public contract. The `wir_pack` generated interpreter's own opcode
  dispatch must be updated explicitly — it is a separate consumer from the
  in-process interpreter.
- materialization/reachability/optimization preserve `LOG` as specified
  above and retain its source/debug mappings.
- expression evaluation rejects `LOG` in the pure/side-effect-free evaluator
  unless a later, separately authorized product decision defines an
  explicit effectful evaluation mode.
- public docs/headers document ownership, borrowing, ordering, limits,
  concurrency, best-effort failure behavior, and the explicit absence of UTF
  decoding/validation.

Logging completion criteria:

- [ ] **LOG.1** `wstn-core` opcode/kind/feature numbers and format-version
  behavior match the WIR specification exactly and are covered by
  compatibility fixtures; existing released opcodes remain stable.
- [ ] **LOG.2** `wstn-verify` accepts every valid kind/register/memory
  combination and precisely rejects every invalid `B`, invalid `C`, wrong
  register class, and wrong pointer/address-space combination named in the
  specification.
- [ ] **LOG.3** `wstn-wirs` round-trips all seven kinds and diagnoses
  malformed kind/operand input.
- [ ] **LOG.4** `wstn-runtime` renders every kind exactly per the
  specification's boundary cases (bool zero/nonzero; signed/unsigned
  min/max; padded hex at every width; `UTF8_Z`/`UTF8_ARRAY`/`HEX_ARRAY` at
  their named boundary lengths; null/empty/`<NULL>`/`<NULL[length]>`/
  `<NUL>`/ellipsis cases) and proves that a missing sink, a refusing sink, a
  truncated value, and a null or empty input trap nothing. The best-effort
  matrix for an interpreter-detected inaccessible non-null range is
  `NO_LONGER_RELEVANT`: the interpreter detects no such range (owner decision
  2026-11-15, segment B8N), and reading memory a native formatter could not
  read ends the process.
- [ ] **LOG.5** The sink and normalized limit reach every execution path:
  direct run, `start`/any number of `resume` calls, budgeted stepping,
  every native-import/target-context combination including a null target
  context, and native callback re-entry where the target supports it; a
  sink attempting to re-enter the same execution is rejected by existing
  ownership/busy protection.
- [ ] **LOG.6** `LOG` survives materialization/reachability/optimization as
  an observable effect with intact source/debug mappings, and is rejected
  in the pure/side-effect-free expression evaluator.
- [ ] **LOG.7** `waystone run` and debug execution commands emit exact
  stderr bytes with exactly one LF per display-line callback; `--log-limit`
  normalizes per the specification.
- [ ] **LOG.8** `wstn-pack`/`wstn-aot`, including the `wir_pack` generated
  interpreter's own dispatch, implement `LOG` consistently with the
  interpreter; no released consumer treats `LOG` as an unknown no-op.
- [ ] **LOG.9** The seven-kind matrix and CLI stderr behavior close on
  macOS, Windows, and Linux with byte-identical results.

Completion criteria:

- [ ] **RUN.1** Persistent runtime API runs repeated entries/sessions without
  reparsing/rebinding immutable module data and passes leak/lifetime stress.
- [ ] **RUN.2** Cooperative event tests cover completion, yield, pause,
  cancellation, explicit trap, and pause pending across a controlled blocking
  native call.
- [ ] **RUN.3** Static runtime artifacts expose the reviewed versioned ABI and
  are consumed by both an executable stub and shared-library export stub.
- [ ] **RUN.4** Import/callback/export bridge conformance covers every declared
  supported scalar/pointer/floating/by-value structure shape on SysV x64 and
  Win64, including callbacks that native code calls later or from a thread it
  created, and rejects unsupported shapes (variadic calls) before unsafe
  invocation.
- [ ] **RUN.5** Stop-scoped frame/value APIs reject stale IDs and allow concurrent
  read-only inspection only while stopped.
- [ ] **RUN.6** `NO_LONGER_RELEVANT` (owner decision 2026-11-15, segment B8N:
  there is no checked mode). The original premise was checked-runtime fixtures
  exposing bounds, uninitialized read, lifetime, invalid pointer/address-space,
  and trap provenance. Unreadable-memory reporting by the debugger is owned by
  B8N.7 and explicit-trap provenance by RUN.2.
- [ ] **RUN.7** Breakpoint/step side tables leave canonical WIR bytes and content
  hashes unchanged.
- [ ] **RUN.8** Compatible function replacement preserves old active frames;
  incompatible signature/layout changes return restart/new-generation status.
- [ ] **RUN.9** Documentation states that the interpreter is not a sandbox or
  a virtual machine, that a WIR pointer is a host address, that a memory fault
  ends the process while an explicit trap is reported, and describes
  native-call pause limitations.

## 11. AOT, objects, and native publication

### 11.1 AOT architecture

The AOT pipeline performs the same predicate selection, constraints, layout,
and binding as interpretation, then constructs CFG/SSA as needed, preserves
overflow/pointer/field/alias/volatile/lifetime facts, optimizes under a target
profile, lowers the selected native ABI/address spaces/calling classes, and
emits native code/data/relocations/imports/exports/debug records.

Target backends own target-specific lowering and publication. The common AOT
layer owns language-neutral WIR-to-native planning and diagnostics. Interpreter
and AOT results must be behaviorally equivalent for defined programs.

### 11.2 Object formats and static libraries

Waystone provides deterministic object abstractions and writers when required
for COFF, ELF32/ELF64, and Mach-O x64/arm64. Tests cover headers, sections,
symbols, relocations, alignment, endian behavior, string tables, and malformed
requests. Direct object output removes the assembler requirement where
implemented; a platform linker may remain required.

When AOT emits a static library or another separately linked native library, it
also emits a metadata/interface WIR and manifest. The companion contains:

- preserved producer metadata sets;
- preserved/remapped producer source-to-WIR maps where applicable;
- Waystone-owned native-interface tables;
- exact target/ABI/toolchain fingerprints;
- concrete exported native symbols and active export set;
- archive identity/content hash and originating portable WIR identity;
- link/runtime requirements; and
- selected startup fact environment.

The companion is target-specific even though preserved producer API metadata
may remain target agnostic. Consumers can detect a mismatched archive, metadata
image, target, or selected environment. A generated C header is an optional
native consumer artifact, never canonical producer metadata.

### 11.3 No-C-compiler packaging

Normal `package-exe` and `package-lib` use:

1. direct object stubs where supported;
2. generated assembly stubs as fallback where an assembler/linker is supported;
3. generated C only when explicitly selected as bootstrap/diagnostic comparison.

Stubs embed/reference WIR bytes, call the stable runtime ABI, map hosted entry
signatures, expose shared-library exports, implement callback bridges, and
preserve last-error behavior. Static interpreter linking is default; shared
runtime linkage is explicit and secondary. Normal object/assembly paths never
invoke a C compiler driver. The long-term no-linker final executable writer is
out of scope until separately planned.

Completion criteria:

- [ ] **AOT.1** AOT and interpreter pass a shared defined-behavior conformance
  corpus for control flow, memory, calls, aggregates, imports, and selected
  conditional alternatives.
- [ ] **AOT.2** At least one native executable and one shared library are
  produced from portable WIR through a target backend without a C compiler.
- [ ] **AOT.3** Direct object tests cover required COFF, ELF, and Mach-O
  structures; every first-class platform is either native-smoke supported or
  has explicit tested capability diagnostics and a recorded parity item.
- [ ] **AOT.4** Object backend is default where supported, assembly is fallback,
  and generated C is explicit non-default comparison mode.
- [ ] **AOT.5** Normal packages statically link the interpreter/runtime artifact
  and run without a separately installed shared Waystone runtime.
- [ ] **AOT.6** Hosted startup, native exports/callbacks, floating values,
  pointers/strings, and trap/last-error match generated-C oracle semantics.
- [ ] **AOT.7** Static-library/native-library output includes a verified
  metadata/interface WIR and manifest; swapping any archive/metadata/target
  fingerprint is rejected.
- [ ] **AOT.8** Object, assembly, metadata, manifest, and final artifact outputs
  contain no local absolute paths and are deterministic under the declared
  reproducibility policy.
- [ ] **AOT.9** Required external assembler/linker tools and unsupported target
  combinations are reported before partial publication.

## 12. WIRS and command-line product

WIRS must grow from a debugging subset into a faithful language-neutral text
surface for released WIR features. It retains a MASM/directive-oriented style,
stable explicit IDs in lossless mode, deterministic canonical output, useful
source diagnostics, and resource-sink support for large attachments.

Required CLI roles include:

```text
waystone verify
waystone assemble
waystone disassemble
waystone run
waystone inspect-metadata / metadata-json
waystone materialize or diagnostic dump facilities
waystone package-exe
waystone package-lib
waystone-aot ...
waystone-c99 compile ...
```

Exact command spelling is reviewed before freeze. CLI wrappers stay thin over a
callable library surface. Exit codes, standard output/error ownership, atomic
file writes, overwrite policy, and diagnostic formatting are documented and
tested. Ordinary tools do not expose internal Camp concepts.

Completion criteria:

- [ ] **TOOL.1** Every standard section and released opcode/descriptor used by
  conformance fixtures has a documented WIRS spelling or an explicitly approved
  non-round-trippable classification.
- [ ] **TOOL.2** Canonical WIR→WIRS→WIR preserves executable semantics,
  metadata-table semantics, required flags, and IDs/references under the
  documented equivalence relation.
- [ ] **TOOL.3** CLI metadata inspection/export can select schemas/tables and
  stream canonical JSON without producer-language knowledge.
- [ ] **TOOL.4** CLI commands have reviewed help, exit codes, no-clobber/atomic
  output behavior, structured diagnostics, and black-box tests.
- [ ] **TOOL.5** A released archive can assemble, verify, disassemble, inspect,
  and run fixtures without Camp source or a Camp compiler installation.

## 13. C99 producer completion and hardening track

The C99 frontend remains valuable as an independent feature and a WIR stress
producer. It does not define the architecture of WIR and is not a prerequisite
for another producer beyond the specific product-foundation gates named in the
program plan.

Outstanding Segment 5 work is retained:

1. Complete pinned libpng corpus support without editing upstream selected
   sources: reproducible preprocessing/compile configuration, verified/bound
   WIR, use of the WIR-produced zlib dependency, PNG read and write/transform
   smokes, setjmp/longjmp error path, selected read/write/error callbacks,
   shared-library packaging, host calls, diagnostics, and coverage.
2. Perform final Segment 5 recalibration: update the support matrix, examine
   every major C99 language area, freeze limitations, review public/CLI APIs,
   update binary/WIRS docs, measure high-risk coverage, run zlib/libpng and full
   suites, scan privacy, and resolve/document compiler workarounds.
3. After critical self-hosting substrate is stable, continue the product track
   toward a maintainable token stream and typed C AST/HIR where corpus evidence
   justifies it, remaining C99 conformance, libc/compiler-runtime breadth,
   variadics/bitfields/volatile/initializers/native callbacks, and supported
   library packaging.

Completion criteria:

- [ ] **C99.1** Pinned libpng source/checksum/configuration is reproducible and
  selected sources compile to verified/bound WIR without source edits.
- [ ] **C99.2** libpng consumes the WIR-produced zlib dependency and passes tiny
  PNG read plus write/transform, error-path, and selected callback smokes in the
  interpreter.
- [ ] **C99.3** Packaged libpng exports pass host-call smoke where tools are
  available; offline package/ABI structure tests run everywhere.
- [ ] **C99.4** Intentional libpng failures produce actionable source/include/
  macro diagnostics and high-risk coverage is recorded.
- [ ] **C99.5** The C99 support matrix and all public/binary/WIRS documentation
  are current; every major unsupported area is explicit.
- [ ] **C99.6** zlib, libpng, deliverables, targeted packages, and full Waystone
  package suites pass at Segment 5 sign-off.
- [ ] **C99.7** Remaining compiler workarounds are removed or recorded with
  minimal reproductions and approved risk; Segment 5 is frozen after review.

## 14. Independent distribution and release infrastructure

### 14.1 Installed layout

Each platform archive contains only the Waystone product:

```text
bin/waystone[.exe]
bin/waystone-c99[.exe]
bin/waystone-aot[.exe]
bin/package helpers as required
include/generated public Waystone headers
lib/static interpreter/runtime artifacts
lib/optional shared runtime artifacts
share/package/target metadata as required
README.md
LICENSE
VERSION
```

It contains no Camp source, `campc`, local absolute paths, or undeclared build
host dependencies.

Release archive names are:

```text
waystone-<version>-linux-x86.tar.gz
waystone-<version>-linux-x64.tar.gz
waystone-<version>-macos-x64.tar.gz
waystone-<version>-macos-arm64.tar.gz
waystone-<version>-windows-x86.zip
waystone-<version>-windows-x64.zip
```

### 14.2 Workflow

Waystone owns separate release-build rehearsal and release-publish workflows.
Rehearsal builds/tests all six archives and uploads non-release artifacts.
Publish requires explicit human confirmation, committed curated release notes,
successful matrix, version consistency, checksum verification, tag creation
only after success, GitHub Release upload, and installer verification against
published assets.

Unix and PowerShell one-line installers resolve the matching platform, download
the release plus SHA-256 checksum, verify before unpacking, install to a stable
user location, support help/dry-run, and change PATH only by explicit option.
macOS arm64 and Linux x86 receive CI coverage even when unavailable locally;
cross-build-only gaps require an explicit release risk record.

Archive smoke tests run help, WIRS assemble/verify/run/disassemble, metadata
inspection, C99 compile/run, and no-C-compiler package creation where native
tools exist. README states exactly which assembler/linker is still needed for
each packaging backend and that ordinary installed use requires neither Camp,
`campc`, nor a C compiler.

Completion criteria:

- [ ] **REL.1** Installed layout, version policy, compatibility policy, support
  matrix, and external tool requirements are documented and match archives.
- [ ] **REL.2** All six named archives and SHA-256 files are reproducibly built;
  archive scans find no source-only/private/absolute-path content.
- [ ] **REL.3** Unix and PowerShell installers pass platform detection,
  checksum-failure, stable-location, help, dry-run, and optional-PATH tests.
- [ ] **REL.4** Release-build rehearsal creates and smoke-tests all archives;
  macOS arm64 and Linux x86 are represented by named CI jobs and evidence.
- [ ] **REL.5** Release-publish cannot tag/upload before confirmation, notes,
  matrix, checksums, and version checks pass; post-upload installer smoke runs.
- [ ] **REL.6** Archive smoke covers Waystone help, WIRS round trip/run,
  metadata inspection, C99 compile/run, and supported no-C-compiler packaging.
- [ ] **REL.7** Public APIs/headers, CLI help, README, WIR/WIRS docs, release
  notes, LICENSE, and VERSION are reviewed together before release.
- [ ] **REL.8** A Waystone release can be rehearsed and published without
  invoking another product's release process or changing its version.

## 15. Testing, diagnostics, and quality gates

### 15.1 Test and diagnostic policy

Waystone tests live in the Waystone project at module or project scope. There is
no synthetic cross-product integration-test module. Required suites include:

- byte-level golden and malformed WIR fixtures;
- reader/writer/verifier fuzzing and resource-limit tests;
- metadata schema/table/reference/index/JSON/WIRS conformance;
- predicate selection/reachability/materialization matrix;
- target builder/freeze/selection, extension conflict/lifetime, built-in fact,
  variant, remote/binding-only target, and synthetic large-catalog tests;
- interpreter debug/native bridge/replacement tests;
- opaque `i64`/`u64` transport and `ATOMIC.XCHG`/`ATOMIC.CMPXCHG`
  interpreter/AOT conformance;
- AOT-vs-interpreter behavioral comparison;
- object/assembly/package deterministic structure and native smokes;
- C99 focused/corpus/diagnostic tests;
- public Camp API and generated-header ABI golden tests;
- 32-bit/low-memory builds and constrained peak-memory measurements;
- release archive/installer tests; and
- privacy/reproducibility scans.

Diagnostics carry stable code, severity, WIR image/entity/PC and source location
when present, target/fact/constraint/extension context, related locations, and
actionable explanation. Higher layers must be able to adapt them without
parsing message text. Expected corrupt/unsupported/resource conditions return
ordinary results; internal invariants remain implementation failures.

Every high-risk package publishes a coverage report or a documented reason why
native/toolchain smoke sits outside Camp coverage. Coverage percentage alone is
not sign-off; the risk review identifies untested branches.

Platform-specific Waystone work uses the program's mandatory Windows, Linux,
and macOS matrix. A change to target selection, ABI/layout/calls, native bridges,
object formats, AOT lowering, link/package behavior, or platform runtime code
must exercise representative target paths for all three families before its
milestone closes. The changed native branch runs on its applicable family, and
shared catalog/materialization/publication behavior runs across the matrix.
Additional supported targets such as WASI retain their own tests. Windows X16
continues to require all declared catalog/binding/spec tests while execution is
explicitly unavailable.

Language-neutral/platform-independent reader, writer, verifier, metadata,
predicate, and general runtime code may run primarily on the implementation
platform during ordinary development. Full or risk-selected suites run on the
other two families before major Waystone gates/releases, after portability-
sensitive refactors, and in scheduled CI as insurance. Evidence records exact
host, target, toolchain, test level, and revision.

### 15.2 Documentation and comments

The Waystone project README and any necessary module README are reviewed when
module edges, external tool requirements, directory layout, or build/release
entry points change. Exported `Wstn` declarations must pass basic doc-comment
coverage and caller-language review. WIR/WIRS public terminology is consistent
across comments, specification, CLI help, generated headers, and examples.
Internal comments are reviewed for sparse explanatory value and accuracy, not
for raw coverage percentage.

### 15.3 Refactoring checkpoints

W0 establishes an initial technical-debt ledger from the imported prototype.
W1 through W4 each close with an architecture/refactoring review appropriate to
the completed layer: format/table/predicate foundations; target/materializer/
runtime boundaries; AOT/object/package/tool boundaries; and C99/release/product
boundaries. Reviews cover dependency direction, duplicate representations,
ownership, resource behavior, target leakage, diagnostics, testing seams,
naming, and documentation.

Accepted gate-scoped refactorings are implemented and pass existing plus new
regression tests before the gate closes. Deferred items name an owner,
consequence, rationale, and next trigger. A review that only adds debt entries
cannot close while an accepted in-scope refactoring remains undone.

Completion criteria:

- [ ] **QUAL.1** A single documented command runs every Waystone module and
  project test from clean generated state.
- [ ] **QUAL.2** CI includes constrained-memory/32-bit evidence, six-platform
  structure/build evidence, fuzz/malformed fixtures, and native smokes where
  runners exist.
- [ ] **QUAL.3** Diagnostic golden tests assert structured fields as well as
  rendering and contain no machine-identifying paths.
- [ ] **QUAL.4** Public API/header and binary-format compatibility baselines fail
  on unreviewed breaking changes.
- [ ] **QUAL.5** All compiler workarounds have a general minimal reproduction,
  documented local workaround, and removal/review status.
- [ ] **QUAL.6** Full suite, coverage review, privacy scan, reproducibility scan,
  deliverable build, and archive smoke pass for an independent-product release
  candidate.
- [ ] **QUAL.7** Every platform-specific Waystone milestone has recorded
  Windows/Linux/macOS evidence plus tests for each additional claimed target;
  generic suites have scheduled/risk-based insurance runs on non-implementation
  platforms.
- [ ] **QUAL.8** Product/module READMEs accurately describe current layout,
  dependencies, external tools, and build/test/release entry points.
- [ ] **QUAL.9** Every exported `Wstn` API has basic consumer-accessible
  documentation preserved in promised generated views; sampled non-trivial
  implementation code has sparse useful comments.
- [ ] **QUAL.10** W0–W4 debt ledgers exist, accepted gate-scoped refactorings are
  implemented/tested, and every deferral has the shared-policy accounting.

## 16. Sequencing and gates

Work may overlap, but format/API dependencies must be respected.

### Gate W0 — baseline and specification decisions

- [ ] **WG0.1** Beta import and completed-segment test baseline are reproducible.
- [ ] **WG0.2** Open decisions in Sections 17 are resolved and recorded before
  affected formats/APIs are implemented.
- [ ] **WG0.3** Resource envelopes and supported 32-bit test configurations are
  named.
- [ ] **WG0.4** Product/module READMEs and public comment conventions are in
  place, the three-platform CI evidence format is usable, and the imported
  prototype's initial debt/refactoring ledger is approved.

### Gate W1 — portable format foundation

- [ ] **WG1.1** All `WIR.*`, `META.*`, and `COND.*` criteria are complete.
- [ ] **WG1.2** Version/feature/preservation policy and conformance corpus are
  frozen for the first compiler-consumable release.
- [ ] **WG1.3** The W1 architecture review's accepted format/metadata/predicate
  refactorings are implemented and tested; deferrals satisfy Section 15.3.

### Gate W2 — materializer/runtime embedding foundation

- [ ] **WG2.1** All `TGT.*`, `RUN.*`, and `ATOM.*` criteria needed for host
  interpretation are complete.
- [ ] **WG2.2** Static runtime artifacts and API headers are consumable from a
  clean external embedding fixture.
- [ ] **WG2.3** The W2 target/materializer/runtime refactoring review is closed,
  including implemented accepted work and three-platform evidence for affected
  platform paths.

### Gate W3 — native targets and packaging

- [ ] **WG3.1** All `AOT.*` and `TOOL.*` criteria are complete.
- [ ] **WG3.2** No-C-compiler executable/shared-library package smokes pass on
  the declared supported platforms, with truthful gaps for others.
- [ ] **WG3.3** The W3 AOT/object/package/tool refactoring review is closed, and
  affected platform code has Windows/Linux/macOS evidence.

### Gate W4 — C99 and independent-product graduation

- [ ] **WG4.1** All `C99.*`, `REL.*`, and `QUAL.*` criteria are complete.
- [ ] **WG4.2** A full independent Waystone release rehearsal succeeds and is
  approved for publication.
- [ ] **WG4.3** The final product debt ledger, README/doc-comment review, and W4
  accepted refactorings are complete; remaining debt has approved ownership and
  revisit triggers.

## 17. Decisions to freeze before implementation/API freeze

Each item must produce a decision record, specification text, and a compatibility
fixture. Recommendations are the default unless evidence changes them.

1. **Metadata section organization:** one `METADATA_TABLES` section with set and
   table catalogs.
2. **String IDs:** require `STRING32` initially; reserve `STRING16`.
3. **Nulls:** fixed per-row bitmap, with zero also available as reference null.
4. **Indexes:** sorted indexes first; defer generic hash layout.
5. **WIR references:** typed `WIR_REF32` to versioned standard entity domains.
6. **JSON import:** specify canonical lossless JSON but defer importer until a
   real edit workflow requires it.
7. **Conditional encoding:** decide record field versus association table by
   size/compatibility measurements, while retaining one uniform semantic model.
8. **Predicate encoding:** keep target/configuration predicates Boolean and
   bounded; width/layout remain target queries or ordinary late constants, not
   numeric fact predicates or arbitrary startup MIR.
9. **Reachability roots:** freeze entry/export/init/callback/address-taken and
   metadata/debug/eval retention semantics.
10. **Materialized serialization:** allow only explicit target-fingerprinted
    temporary/cache/dump roles; never portable package role.
11. **Runtime ABI names/signatures:** review natural Wstn ABI names and keep the
    minimum stable scalar/pointer surface.
12. **Safe-point density:** measure interpreter overhead and debugger pause
    latency; document native-call limitation.
13. **First object backend:** select from host evidence while keeping COFF,
    ELF32/64, and Mach-O parity tracked.
14. **Packaging default:** object where supported, assembly fallback, generated C
    explicit bootstrap.
15. **Extension entrypoint ABI:** freeze the natural Camp declaration name,
    handshake records, host callbacks, error records, and shared-library naming
    rules while preserving builder registration and process-lifetime residency.
16. **Release support claims:** distinguish local execution, remote execution,
    compile-only, and catalog/binding-only support and never market structural
    support as native execution support.
17. **Atomic instruction encoding:** freeze the extended operand descriptor and
    binary/WIRS representation for the two specified v1 mnemonics without
    widening the semantic surface.

## 18. Explicit non-goals for this plan

- A security sandbox or managed execution environment.
- Interception/virtualization of arbitrary system or native calls.
- A JIT or mandatory interpreter-specific bytecode translation.
- A general database/reflection system in metadata tables.
- Making every standard executable section use the generic table layout.
- Target-specific portable package variants.
- WIR redistribution as the normal application/native-library delivery model.
- A fully self-contained linker/final executable writer in the first
  no-C-compiler packaging milestone.
- Completing every conceivable C99 extension before another producer may use
  stable Waystone contracts.
- A source dependency on any producer-language compiler service.

## 19. Final Waystone success criteria

- [ ] **WF.1** The WIR specification, implementation, WIRS, verifier, and
  conformance corpus agree on every released standard feature.
- [ ] **WF.2** Generic metadata tables are compact, mapped/buffered-queryable,
  structurally validated, indexed, preservable, WIRS-visible, and JSON-exportable
  without producer-schema knowledge.
- [ ] **WF.3** One target-agnostic artifact retains conditional alternatives and
  materializes correctly across multiple targets/configurations, selecting and
  pruning before target binding.
- [ ] **WF.4** Host/debug materialization is compact and source-neutral
  provenance-complete; it cannot be mistaken for portable distribution WIR.
- [ ] **WF.5** The persistent interpreter supports cooperative run, explicit
  traps, pause, physical inspection, stable versioned functions, imports,
  callbacks, and static embedding.
- [ ] **WF.6** Target plugins are the only authority for concrete target facts,
  ABI, objects, native tools, AOT, and package publication; deterministic
  builder/frozen-catalog/context lifetimes and the fixed v1 fact vocabulary pass
  their conformance matrix.
- [ ] **WF.7** Normal executable and shared-library packaging needs no C
  compiler and statically links the runtime by default.
- [ ] **WF.8** AOT native-library output carries a matching verifiable
  metadata/interface WIR and manifest.
- [ ] **WF.9** The supported C99 corpus includes zlib and libpng with truthful
  conformance documentation.
- [ ] **WF.10** Public APIs and generated headers are stable, documented,
  compatibility-tested, and usable by standalone embedders.
- [ ] **WF.11** Six platform archives, checksums, installers, release workflows,
  smoke tests, and support matrix satisfy the independent release gate.
- [ ] **WF.12** Waystone can be built, tested, versioned, rehearsed, installed,
  and released independently of the Camp compiler product release.
- [ ] **WF.13** Opaque 64-bit values remain representable without `HAS_INT64`,
  and the two baseline atomic operations pass verifier/interpreter/AOT
  conformance wherever `HAS_ATOMIC` is selected.
- [ ] **WF.14** Platform-specific target/runtime/AOT/package code passes the
  required Windows/Linux/macOS matrix and every additional claimed target has
  truthful recorded evidence.
- [ ] **WF.15** Waystone and applicable module READMEs are current, every public
  API has basic caller-accessible documentation, and non-trivial implementation
  code follows the sparse explanatory comment policy.
- [ ] **WF.16** Each Waystone gate records technical debt, implements accepted
  gate-scoped refactorings, and accounts explicitly for remaining debt.
- [ ] **WF.17** Every criterion in this document has closure evidence under the
  program plan's completion-accounting protocol.

Passing these criteria makes Waystone both a dependable substrate and a product
with its own coherent users: WIRS authors, embedders, C99 users, language
producers, debugger/tool authors, and native target/package implementers.
