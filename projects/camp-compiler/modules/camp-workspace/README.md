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
