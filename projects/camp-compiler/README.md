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

The direct static references are intentionally explicit; a consumer does not
repeat a dependency's transitive references.

| Module | Direct references |
| --- | --- |
| `camp-core` | — |
| `camp-syntax` | camp-core, ext-json |
| `camp-build` | camp-core, ext-argparser |
| `camp-target-waystone` | camp-core, wstn-core, wstn-target |
| `camp-target` | camp-core, camp-target-waystone |
| `camp-symbols` | camp-core, camp-syntax |
| `camp-semantics` | camp-core, camp-syntax, camp-symbols, camp-target |
| `camp-expansion` | camp-core, camp-syntax, camp-symbols, camp-target, camp-semantics |
| `camp-lowering` | camp-core, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-expansion |
| `camp-wir` | camp-core, camp-syntax, camp-symbols, camp-semantics, camp-lowering, camp-target, wstn-core, wstn-bind, wstn-emit, wstn-materialize, wstn-read, wstn-runtime, wstn-target, wstn-target-flat64, wstn-verify, camp-expansion |
| `camp-metadata` | camp-core, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-expansion, wstn-core, wstn-read, wstn-write, wstn-metadata |
| `camp-packages` | camp-core, camp-build, camp-metadata, wstn-core, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-expansion |
| `camp-workspace` | camp-core, camp-build, camp-syntax, camp-symbols, camp-target, camp-semantics, camp-packages, camp-metadata, camp-expansion |
| `camp-service` | camp-core, camp-syntax, camp-build, camp-target, camp-workspace, camp-symbols, camp-semantics, camp-metadata, camp-expansion, camp-lowering, camp-wir |
| `camp-native` | camp-core, wstn-core, wstn-verify, wstn-target, wstn-toolchain, wstn-aot |
| `camp-cli` | camp-core, camp-syntax, camp-build, camp-target, camp-service, camp-native, ext-argparser, ext-json |
| `camp-testsuite` (test only) | camp-build, camp-service |

The `camp-core` module provides stable IDs, source spans/locations, shared
statuses, service profiles, and exported API conventions. `camp-build` parses
closed beta `.campbuild` document sets into deterministic module graphs and
resolves symbolic `-d`/`-c` configuration formulas. `camp-target-waystone`
contains the opaque Waystone boundary, while `camp-target` exposes the
compiler-owned read-only target catalog façade. `camp-native` is the bridge from the
command line to Waystone's C delivery tree and C toolchain, which `camp-cli` may not reference directly.
`camp-workspace` provides normalized immutable source text, source providers,
ordered edits, and streaming extraction. `camp-service` provides the initial
owning service/workspace/snapshot façade, frozen target root, finite memory
policy, and the bridge from resolved build/target configuration into source
projection. `camp-syntax` provides compact UTF-8 lexical records, source trivia,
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
`camp-cli` is the `campc` executable: a thin client of the public service API
with `parse`, `analyze`, `build`, `run`, `metadata` and `api compare` commands.
`build` and `run` compile a closed project to verified portable WIR and execute
it in the in-memory Waystone interpreter; see its README. `camp-service` owns
compilation (`compileProject`), the diagnostic catalog and the execution
session, so the CLI and direct API callers share one path.

During bootstrap, `camp-core` does not promise a stable native ABI. Native
compatibility coverage is deferred until a public ABI is deliberately
versioned; module behavior is covered through Camp `@test` suites.

`camp-testsuite` is a test-only module outside the production graph: it owns the
numbered language goldens and links `camp-service` as a shared project. See its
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
