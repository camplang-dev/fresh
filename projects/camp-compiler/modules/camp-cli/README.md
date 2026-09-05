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
conditional-source projection; all extensions are supplied before service
creation. The CLI uses GNU option spelling on every host so command lines are
portable between macOS, Windows, and Linux.

The module depends directly on the `camp-service`/`camp-build` façade,
`ext-argparser`, and `ext-json`. Its platform-local directory adapter is private
to this executable module. It does not reference Waystone modules; the service
remains the target boundary.
