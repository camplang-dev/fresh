# Waystone

Waystone is an independently versioned and released product hosted in the beta
monorepo. Its implementation modules share the flat `Wstn` namespace and live
under `modules/`; their names are build boundaries, not namespaces.

The imported baseline and its history are recorded in
`../../docs/migration/wstn-waystone-provenance.tsv`. Future Camp releases pin a
compatible Waystone identity, but Waystone release/version metadata never uses a
Camp release version.

## Layout

- `modules/` — buildable `wstn-*` modules and retained baseline tool adapters.
- `docs/` — Waystone product documentation and retained historical plans.
- `tools/` — Waystone-only build, packaging, profiling, and release support.
- `bin/` and `tmp/` — ignored deliverable and temporary roots.

The canonical direct dependency graph is in `../../docs/module-graph.tsv` and
is validated by the repository tooling. Current imported source remains a
baseline; its historical internal file names are not a beta namespace policy.

The standard metadata-table implementation is isolated in `wstn-metadata` and
depends on the core container, reader, writer, and verifier modules. It owns
language-neutral physical storage and does not define Camp metadata semantics.

The target lifecycle begins in `wstn-target`: mutable builders freeze immutable
catalog generations, and selected contexts pin those generations independently.
See [docs/target-catalog-lifecycle.md](docs/target-catalog-lifecycle.md).
The built-in fact vocabulary, variants, and support states are recorded in
[docs/builtin-target-matrix.md](docs/builtin-target-matrix.md).
Target specification, conversion, qualifier, and FFI-plan queries are described
in [docs/target-specs-and-conversions.md](docs/target-specs-and-conversions.md).
`wstn-materialize` depends on the target catalog plus the core reader, writer,
and verifier. It owns conditional graph selection, profiles, fragments,
provenance, and cache identity; see
[docs/target-materialization.md](docs/target-materialization.md).

## Initial command-line surface

Build `modules/wstn-tool/wstn-tool.campbuild` to produce `bin/waystone`. The B2
tool supports `assemble`, `verify`, `disassemble`, `run`, `inspect-metadata`,
`metadata-json`, `package-exe`, `package-lib`, `targets`, `target inspect`, and
`materialize`. Assembly and disassembly are
thin wrappers over `WirsAssembler`/`WirsDisassembler`; metadata export calls the
same bounded streaming API available to embedders.

```sh
bin/waystone assemble -o sample.wir sample.wirs
bin/waystone verify sample.wir
bin/waystone inspect-metadata sample.wir
bin/waystone metadata-json --set 7 --table 11 sample.wir
bin/waystone disassemble -o sample.lossless.wirs sample.wir
bin/waystone targets
bin/waystone target inspect windows-x16 --variant memory=large --variant unicode=true
bin/waystone materialize --target linux-x64-musl --profile debug -o sample.host.wir sample.wir
```

See [docs/cli.md](docs/cli.md) for exit codes, stream ownership, and atomic
no-clobber output behavior. Container, predicates, metadata, JSON, and lossless
WIRS details are defined by the versioned documents in `docs/`.

See [docs/wirs-syntax.md](docs/wirs-syntax.md) for the semantic WIRS lexical
rules, declarations, typed functions, operands, and MASM compatibility notes.

See [docs/atomic-operations.md](docs/atomic-operations.md) for the portable
exchange/compare-exchange contract and target capability rules.
