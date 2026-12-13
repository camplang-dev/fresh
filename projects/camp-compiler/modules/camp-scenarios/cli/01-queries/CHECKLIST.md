# Semantic queries — `cli/01-queries/`

- [x] **cli-01-01-semanticQueries** — `analyze` preserves summaries and trace/cache options while reporting body errors with source locations and messages; source metadata commands refuse type, signature and body errors, and valid source or WIR metadata and API comparisons keep their projections (hq#433). Migrates the command-facing facts of `cliSemanticCommandParity` and `cliMetadataReportsInvalidSource`; the direct-service image byte comparison stays a unit test.
