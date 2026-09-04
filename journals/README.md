# Maintainer journals

This directory is a small, curated record for future maintainers. It is not an
audit trail and is not part of the published user documentation.

Keep a file here only when it records a consequential decision, a concise
milestone, unresolved work with a concrete revisit trigger, active migration
provenance, or an active maintainer standard. Before adding it, ask whether the
information will still help after the current stage and whether source, tests,
Git history, or the canonical plans already preserve it better.

Do not retain raw logs, generated inventories, command transcripts, routine test
counts, per-stage evidence files, copied plan criteria, scratch investigations,
or passing regression results. Those belong in ignored `tmp/`, `local/`, CI
artifacts, executable tests, or Git history.

Update `milestones.md` only for an outcome worth finding without searching Git.
Keep only unresolved work in `open-items.md`; delete resolved rows. Remove
migration provenance when its migration is complete. Retain a decision only
while its rationale still affects compatibility or future design.

Every directory named `docs/` in beta is reserved for organized, user-facing
material suitable for publication.

Product-specific records belong in the owning project's `journals/` directory.
This root journal owns Camp compiler records and decisions that materially
govern more than one beta product. Link across ownership boundaries only when
it helps discovery; do not keep duplicate copies.
