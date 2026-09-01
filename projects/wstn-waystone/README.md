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
