# Camp Compiler

`camp-compiler` is the self-hosted compiler product. It uses the single flat
`Camp` namespace; module names organize build dependencies and never become
namespaces.

## Layout

- `modules/` contains real compiler modules, each with a matching `.campbuild`.
- `tests/` holds compiler-wide tests when a test is not owned by one module.
- `tools/` contains compiler-product orchestration when it is not repository-wide.
- `bin/` and `tmp/` are generated/temporary roots and are ignored.

During beta development, modules reference other beta modules directly through
their `.campbuild` files. The alpha compiler is an external bootstrap
executable only; it is never a source or package dependency.

## Direct module graph

Module manifests declare direct static and shared references. The graph below
covers the compiler pipeline and its shared-library clients.

| Module | Direct references |
| --- | --- |
| `camp-core` | — |
| `camp-syntax` | camp-core, ext-json |
| `camp-build` | camp-core, ext-argparser |
| `camp-target-waystone` | camp-core, shared Waystone |
| `camp-target` | camp-core, camp-target-waystone |
| `camp-symbols` | camp-core, camp-syntax |
| `camp-semantics` | camp-core, camp-syntax, camp-symbols, camp-target |
| `camp-expansion` | camp-core, camp-syntax, camp-symbols, camp-target, camp-semantics |
| `camp-lowering` | camp-core, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-expansion |
| `camp-wir` | camp-core, camp-syntax, camp-symbols, camp-semantics, camp-lowering, camp-target, camp-expansion, shared Waystone |
| `camp-metadata` | camp-core, camp-build, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-expansion, shared Waystone |
| `camp-packages` | camp-core, camp-build, camp-metadata, camp-syntax, camp-symbols, camp-semantics, shared Waystone |
| `camp-workspace` | camp-core, camp-build, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-packages, camp-metadata, camp-expansion |
| `camp-frontend` | camp-core, camp-build, camp-syntax, camp-target, camp-semantics, camp-diagnostics, camp-symbols, camp-expansion, camp-lowering, camp-wir, camp-metadata |
| `camp-lib` | camp-core, camp-build, camp-diagnostics, camp-target, camp-frontend, camp-metadata, camp-packages, camp-wir, shared Waystone |
| `campc` | shared Camp, ext-argparser, ext-json |
| `camp-testsuite` and `camp-scenarios` | shared Camp and shared Waystone |

The `camp-core` module provides stable IDs, source spans/locations, shared
statuses, service profiles, and exported API conventions. `camp-build` parses
closed beta `.campbuild` document sets into deterministic module graphs and
resolves symbolic `-d`/`-c` configuration formulas. `camp-target-waystone`
contains the opaque Waystone boundary, while `camp-target` exposes the
compiler-owned read-only target catalog façade.
`camp-workspace` provides normalized immutable source text, source providers,
ordered edits, and streaming extraction. `camp-lib` owns the public compiler,
project, analysis, build, execution and debugger APIs. `camp-syntax` provides compact UTF-8 lexical records, source trivia,
lexical diagnostics, reusable re-lexing checkpoints, and target-agnostic
conditional source regions. `camp-symbols` consumes parsed syntax to retain
deterministic declaration-only per-file index shards; it does not perform body
binding. `camp-semantics` binds nominal symbols and canonical structural type
identities, validates callable contracts, overloads, generic inference,
conversions, properties, and conditional target layouts. `camp-expansion`
exposes distinct source and expanded-ABI declaration views, flattened ABI
components, and source-linked generated-helper origins. `camp-lowering` owns
immutable target-agnostic per-body lowering records, compact provenance, and
structural verification. `camp-wir` emits verified portable WIR for executable
lowering fragments, retains instruction provenance, materializes the selected
host graph, and executes it through Waystone's in-memory interpreter.
`camp-metadata` emits
the versioned `camp.api` semantic superset and separate `camp.wir-map`
associations as ordinary language-neutral Waystone metadata tables, and reads
them through verified mapped views. `camp-packages` resolves direct
source-project references and locked WIR dependencies without restore side
effects, validates compatibility before import, and exposes public declarations
lazily by stable key. Later WIR and front-end modules are introduced only in
the segment where each gains a real implementation responsibility.

The semantic and metadata pipeline preserves top-level receiver extensions and
owner-qualified static extensions through source analysis, executable binding,
lowering, WIR execution, metadata, package lookup, and incremental workspace
queries. Receiver extensions remain member-shaped only; package reconstruction
queries them by target type and member name rather than as free declarations.
[`campc`](modules/campc/README.md) dispatches command-line requests and prints
results from the shared Camp and Waystone APIs. Compilation and execution
live in the libraries, so command-line tools and direct API callers use the
same operations.

During bootstrap, `camp-core` does not promise a stable native ABI. Native
compatibility coverage is deferred until a public ABI is deliberately
versioned; module behavior is covered through Camp `@test` suites.

`camp-testsuite` is a test-only module outside the production graph: it owns the
numbered language goldens and links the shared Camp library. See its
own README and
[`../../standards/factorytest-golden-testing.md`](../../standards/factorytest-golden-testing.md).

## Canonical allocator syntax

The beta compiler accepts `within` on parameter declarations and as an
expression or statement allocation context. It must not accept `within` as an
argument modifier. Although the alpha bootstrap compiler currently permits the
legacy form `operation(value, within allocator)`, that behavior is neither a
beta language feature nor a compatibility requirement. Beta source uses
`within (allocator) operation(value)`, and beta parser/semantic fixtures must
eventually prove that the legacy argument form is rejected.

All compiler library paths follow the allocator rules in
[`../../standards/camp-coding-style.md`](../../standards/camp-coding-style.md): a supplied
allocation context governs returned and temporary allocations transitively,
and `within (default)` requires a documented, exceptional justification.
