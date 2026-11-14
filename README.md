# Camp Beta

This repository is the isolated development line for the self-hosting Camp
compiler, its directly integrated Waystone product, the beta standard library,
and compiler-sponsored Ext packages.

The canonical architecture is tracked in `journals/plans/`:

- `journals/plans/1-self-hosting-program-plan.md`
- `journals/plans/2-waystone-product-plan.md`
- `journals/plans/3-camp-compiler-architecture-plan.md`

Implementation follows `journals/plans/B0-self-hosting-implementation-index.md`
and the numbered `journals/plans/B1-*.md` through `journals/plans/B11-*.md`
segment plans. Update canonical plans in the same beta commit as the work they
govern, except for a reviewed planning-only commit. The `beta/` repository is
intentionally independent from the alpha development tree.

## Layout

- `docs/` — user-facing documentation suitable for publication.
- `journals/` — curated maintainer decisions, milestones, open items,
  provenance, standards, and canonical plans.
- `projects/` — independently buildable Camp, Waystone, standard-library, and
  sponsored Ext projects.
- `tools/` — repository validation, build, and test orchestration.
- `local/` — ignored host-local instructions and credentials; never commit it.
- `tmp/` — ignored temporary work, including migration rehearsals.

Generated `bin/`, `pub/`, `cache/`, and `tmp/` directories are ignored at every
level. `extras/` will be introduced only when syntax-highlighting or IDE assets
are ready to be maintained.

## Repository commands

Set `CAMP_BOOTSTRAP_TOOL` to a bootstrap Release `campc` at or after the
minimum version recorded in `tools/README.md`, then run these commands from
this directory:

```sh
./tools/build.sh --platform macos
./tools/test.sh --platform macos --suite baseline
./tools/validate.sh
./tools/clean.sh
```

Use `windows` or `linux` for the corresponding platform lane. See
`tools/README.md` for the current orchestration and validation boundaries.
