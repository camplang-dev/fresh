# Waystone Beta Instructions

The repository-root `AGENTS.md`, the three canonical plan documents, and the
active B-stage plan govern all work in this project. The imported documents in
`docs/segment-*.md` are historical baseline material; they do not supersede the
beta plans.

- Keep Waystone source in `modules/wstn-*/` and use the flat `Wstn` namespace.
- Treat `modules/wstn-tool`, `modules/wstn-c99-cli`, and
  `modules/wstn-aot-cli` as retained executable adapters, not new namespaces.
- Consult `../../docs/module-graph.tsv` before adding a direct dependency.
- Keep Waystone's versioning, release tooling, and public-product decisions
  independent from Camp releases.
- New Camp code follows `../../docs/camp-coding-style.md`; imported historical
  code need not be reformatted solely for migration.
- Use project `bin/` and `tmp/` only for generated and temporary data. Do not
  introduce source dependencies on alpha or on paths outside beta.
