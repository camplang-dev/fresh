# Camp Workspace

`camp-workspace` owns immutable normalized UTF-8 source text, provider inputs,
piece-based edits, streaming text extraction, and the bounded incremental query
store. It composes the syntax, symbol, target, and semantic modules for internal
incremental semantic queries; those lower modules do not depend on the workspace.

Providers normalize paths, BOM/encoding, and line endings before exposing a
`SourceText`. `SourceText.withChanges` preserves unchanged backing slices and
allocates only replacement text plus compact piece records. `writeTo` streams
borrowed source chunks to a caller-provided sink without materializing a
contiguous extracted result.

The incremental store retains one generation of compact query results and a
flattened dependency table. A transaction probes normalized inputs and completed
dependency results before computation, records the actual deterministic output
identity for each miss, and publishes only a complete generation. Equal outputs
remain stable after recomputation so downstream queries can still be reused.
Traces report the exact reason for each reuse or recomputation across file,
semantic, configuration, target, package, portable-artifact, and materialized
result shards. Persistent records are versioned, checksummed, and disposable;
invalid records are reported and recomputed from source truth.

Analysis caches use three bounded policies. Compilation-only analysis retains
one recent semantic partition with one worker and enables no LSP caches. Basic
IDE and full-service analysis retain progressively larger recent sets and use
bounded worker counts. A cache result borrows its immutable snapshot only until
the next cache mutation; eviction discards reconstructible state, and re-query
must reproduce its canonical semantic and diagnostic bytes.

Direct static references: `camp-core`, `camp-build`, `camp-syntax`,
`camp-symbols`, `camp-target`, `camp-semantics`, `camp-expansion`,
`camp-packages`, and `camp-metadata`. Target identity is part of every target-sensitive semantic
query input, so a cache entry cannot cross selected target configurations.

The concurrent analysis test remains a Camp `@test`. Race qualification rebuilds
that same test with the host C toolchain's thread sanitizer enabled for compile
and link, then runs `campc test camp-workspace.campbuild --filter
'*workspaceSemanticWorkerParity*'`. This native instrumentation cannot be
expressed as a Camp assertion. Compiler maintainers own this narrow external
qualification; its B6.7 result is recorded in the compiler milestone journal,
and B6.16's review found no concurrent-cache change that invalidates it.
Revisit the exception when Camp can configure a portable sanitizer option.

Peak resident-set qualification is the narrow external measurement exception:
the OS measures the generated cache-profile `@test` process because querying
process RSS from the test would add platform APIs and perturb the result. Run the
generated test executable under the host's peak-RSS tool after `campc test
camp-workspace.campbuild --filter '*incrementalAnalysisCacheProfiles*'`.
Compiler maintainers own this narrow external observation; the B6.16 baseline
is recorded in the compiler readiness journal. Revisit the exception when a
portable test API can report unperturbed process RSS.
