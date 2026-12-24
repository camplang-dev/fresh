# Waystone Beta Instructions

The repository-root `AGENTS.md`, the three canonical plan documents, and the
active B-stage plan govern all work in this project.

- Keep Waystone source in `modules/wstn-*/` and use the flat `Wstn` namespace.
- Treat `modules/wstn-tool`, `modules/wstn-c99-cli`, and
  `modules/wstn-aot-cli` as retained executable adapters, not new namespaces.
- Declare every direct dependency as a static `.campbuild` project reference;
  the repository structure validator derives the graph from those references.
- Keep Waystone's versioning, release tooling, and public-product decisions
  independent from Camp releases.
- `wstn-c99` is frozen at the subset `docs/c99/support.md` describes. Change it only to fix a defect that a current
  user of it hits; don't grow it into a tree-and-second-pass compiler.
- Keep publishable Waystone material organized by topic under `docs/`.
  Format decisions live in `docs/decisions/`. Track milestones and open work in
  `camp/hq`. Put disposable records in `tmp/`.
- New Camp code follows `../../docs/contributing/coding-style.md`;
  imported historical code need not be reformatted solely for migration.
- Use project `bin/` and `tmp/` only for generated and temporary data. Do not
  introduce source dependencies on alpha or on paths outside beta.
