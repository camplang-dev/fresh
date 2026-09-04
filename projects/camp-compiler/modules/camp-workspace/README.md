# Camp Workspace Source Text

`camp-workspace` owns immutable normalized UTF-8 source text, provider inputs,
piece-based edits, and streaming text extraction. It depends only on
`camp-core`; parsing and build-model dependencies arrive in later B5 stages.

Providers normalize paths, BOM/encoding, and line endings before exposing a
`SourceText`. `SourceText.withChanges` preserves unchanged backing slices and
allocates only replacement text plus compact piece records. `writeTo` streams
borrowed source chunks to a caller-provided sink without materializing a
contiguous extracted result.
