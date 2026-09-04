# Waystone maintainer journals

This directory contains only durable records owned specifically by Waystone:
consequential product decisions, concise milestones, and unresolved work with
concrete revisit triggers. It follows the repository-wide journal protocol in
`../../../AGENTS.md`.

Waystone user and implementer documentation belongs in `../docs/`. Disposable
investigations, logs, generated inventories, and routine test output belong in
the ignored `../tmp/` directory. Do not duplicate cross-product records here;
records that materially govern both the Camp compiler and Waystone belong in
the repository-level `../../../journals/` directory.

- `decisions/` records Waystone format decisions whose rationale still affects
  compatibility.
- `milestones.md` summarizes lasting Waystone product outcomes.
- `open-items.md` contains only unresolved Waystone limitations.
- `c99-qualification.md` retains the active hosted-C99 corpus pins and workload
  until portable automated qualification owns them.
