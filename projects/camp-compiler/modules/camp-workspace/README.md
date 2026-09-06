# Camp Workspace

`camp-workspace` owns immutable normalized UTF-8 source text, provider inputs,
piece-based edits, streaming text extraction, and the bounded incremental query
store. It depends only on `camp-core`; higher compiler phases provide immutable
content fingerprints and explicit query dependencies without reversing their
module edges.

Providers normalize paths, BOM/encoding, and line endings before exposing a
`SourceText`. `SourceText.withChanges` preserves unchanged backing slices and
allocates only replacement text plus compact piece records. `writeTo` streams
borrowed source chunks to a caller-provided sink without materializing a
contiguous extracted result.

The incremental store retains one generation of compact query results and a
flattened dependency table. An atomic update records reuse or the exact
invalidation reason for each file, declaration, signature, body, configuration,
target, package, portable-artifact, and materialized-result shard. Persistent
records are versioned, checksummed, and disposable; invalid records are reported
and recomputed from source truth.
