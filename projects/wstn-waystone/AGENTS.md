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
- Keep publishable Waystone material organized by topic under `docs/`. Keep
  Waystone-only decisions, milestones, and unresolved work under `journals/`.
  Put records that materially govern both Camp and Waystone in the beta-root
  journal instead of duplicating them, and put disposable records in `tmp/`.
- New Camp code follows `../../journals/standards/camp-coding-style.md`;
  imported historical code need not be reformatted solely for migration.
- Use project `bin/` and `tmp/` only for generated and temporary data. Do not
  introduce source dependencies on alpha or on paths outside beta.
