# Canonical Beta Plans

This directory contains the tracked planning authority for the beta repository:

- `1-` through `3-` define the self-hosting program, Waystone product, and
  compiler architecture.
- `B0-` indexes implementation progress.
- `B1-` through `B11-` define the numbered implementation segments. `B8N-` is
  a segment inserted between B8 and B9. `B10-` indexes B10's four
  sub-segments, `B10D-`, `B10P-`, `B10N-`, and `B10F-`, which run in that order.
- `superseded/` keeps replaced plans unchanged as history (the B9 and B10
  plans replaced on 2026-11-19). They are not planning authority.
- `camp-visible-expansion-and-lowering-report.md` records the durable semantic
  analysis that informed the B7 lowering design.
- `erased-types-implementation-plan.md` plans beta support for language
  proposal 024 once the bootstrap implements it.
- `codebase-health-analysis.md` is the 2026-11-16 design review of the beta tree
  (performance and technical debt), with a status section.
- `H-codebase-health.md` plans its work packages as stages H0 to H12 and the
  closing gate HQ. It is not a numbered B segment and is not read by the plan
  inventory tool.

Update a canonical plan in the same beta commit as the implementation change it
governs. A planning-only decision may use its own commit. Do not maintain a
second canonical copy outside this repository.
