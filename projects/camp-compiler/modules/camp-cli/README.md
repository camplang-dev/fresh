# Camp CLI

`camp-cli` builds the initial `campc` executable. It is a thin Camp client of
the exported `camp-service` API: it creates a finite `BATCH_LEGACY` service,
opens a workspace, parses a file, and projects only public syntax-tree and
diagnostic queries.

## Parse

```sh
campc parse INPUT.campbuild --result-format json --diagnostics
```

For a Camp source input, the default text result identifies its document and
root syntax ID. For a `.campbuild` input, the CLI discovers the input module and
the transitive static-reference modules, loads that closed document universe
through `Workspace.loadBuildModel`, and reports every selected Camp source using
the same syntax projection. Native source directives remain part of the build
model but are not parsed as Camp documents. JSON wraps the Camp source documents
with bounded project/module/source counts. It does not expose parser tables or
other compiler internals. `--diagnostics` adds stable diagnostic
code/severity/message and primary/related locations to either result shape.

`parse` accepts `--target TARGET`, repeated `--waystone-extension PATH`,
`--budget BYTES`, `-d`/`--declare NAME=EXPRESSION`, and
`-c`/`--configure NAME=EXPRESSION`. A target request selects the public
conditional-source projection and is retained by the service for semantic and
metadata queries in the same invocation; all extensions are supplied before
service creation. The CLI uses GNU option spelling on every host so command
lines are portable between macOS, Windows, and Linux.

Direct static references: `camp-core`, `camp-syntax`, `camp-build`,
`camp-target`, `camp-service`, `ext-argparser`, and `ext-json`. Its
platform-local directory adapter is private to this executable module. It does
not reference Waystone modules; the service remains the target boundary.

## Semantic and metadata queries

```sh
campc analyze INPUT.camp --result-format json --cache-stats --dependency-trace
campc metadata emit INPUT.camp --output OUTPUT.wir
campc metadata json INPUT.camp
campc api compare BASELINE.wir CANDIDATE.wir
```

`analyze` publishes one immutable source snapshot and reports its semantic
summary and structured diagnostics. `--cache-stats` appends only bounded totals;
`--dependency-trace` streams the completed body-query observations and is never
enabled implicitly. Neither option changes the semantic result.

`metadata emit` writes a complete metadata-only WIR artifact containing the
versioned `camp.api` and `camp.wir-map` sets. `metadata json` opens the same
artifact shape from source or WIR and writes its deterministic JSON projection
only to the requested output stream. `metadata json --max-declarations COUNT`
and `--max-bytes BYTES` bound that projection. `api compare` accepts source or WIR inputs
and reports bounded stable-key API differences through the same compiler-service
operation used by direct clients.

The commands use these exit codes: `0` for a completed conforming operation,
`1` for invalid input, I/O, or semantic diagnostics, `2` for command misuse, and
`3` when `api compare` completed successfully but found API differences.

## Alpha differential fixtures

`tests/alpha-differential/` is the deliberately small behavior-oracle corpus
used at the B6 gate. It is not an `@test`: alpha is a separate bootstrap
executable and beta's Camp test runner must not own, modify, or build it. The
portable paired invocation is `ALPHA_CAMPC dump declarations FIXTURE.camp
--nostdlib` and `campc metadata json FIXTURE.camp`; compare the public
declaration set. For `unchecked-throw.camp`, pair alpha's command with `campc
analyze FIXTURE.camp --result-format json`. Its difference is reviewed in the
B6.5 checked-error criterion: alpha accepts the source, while beta deliberately
reports a semantic diagnostic. Compiler maintainers own this exception and must
replace it with a self-hosted differential runner once that runner can invoke a
pinned external behavior oracle without adding host scripts. The fixtures are
not included by the module's `tests/*.camp` build glob.
