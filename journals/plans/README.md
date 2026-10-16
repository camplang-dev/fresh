# Canonical Beta Plans

This directory contains the tracked planning authority for the beta repository:

- `1-` through `3-` define the self-hosting program, Waystone product, and
  compiler architecture.
- `B0-` indexes implementation progress.
- `B1-` through `B11-` define the numbered implementation segments.
- `camp-visible-expansion-and-lowering-report.md` records the durable semantic
  analysis that informed the B7 lowering design.
- `erased-types-implementation-plan.md` plans beta support for language
  proposal 024 once the bootstrap implements it.

Update a canonical plan in the same beta commit as the implementation change it
governs. A planning-only decision may use its own commit. Do not maintain a
second canonical copy outside this repository.
