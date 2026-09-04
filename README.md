# Camp Beta

This repository is the isolated development line for the self-hosting Camp
compiler, its directly integrated Waystone product, the beta standard library,
and compiler-sponsored Ext packages.

The canonical architecture is maintained in the parent planning documents:

- `../1-self-hosting-program-plan.md`
- `../2-waystone-product-plan.md`
- `../3-camp-compiler-architecture-plan.md`

Implementation follows `../B0-self-hosting-implementation-index.md` and
the numbered `../B1-*.md` through `../B11-*.md` segment plans. The `beta/`
repository is intentionally independent from the alpha development tree.

## Layout

- `docs/` — user-facing documentation suitable for publication.
- `journals/` — curated maintainer decisions, milestones, open items,
  provenance, and standards.
- `projects/` — independently buildable Camp, Waystone, standard-library, and
  sponsored Ext projects.
- `tools/` — repository validation, build, and test orchestration.
- `local/` — ignored host-local instructions and credentials; never commit it.
- `tmp/` — ignored temporary work, including migration rehearsals.

Generated `bin/`, `pub/`, `cache/`, and `tmp/` directories are ignored at every
level. `extras/` will be introduced only when syntax-highlighting or IDE assets
are ready to be maintained.

## Repository commands

Set `CAMP_BOOTSTRAP_TOOL` to the pinned alpha compiler identified by
`bootstrap.lock`, then run these commands from this directory:

```sh
./tools/build.sh --platform macos
./tools/test.sh --platform macos --suite baseline
./tools/validate.sh
./tools/clean.sh
```

Use `windows` or `linux` for the corresponding platform lane. See
`tools/README.md` for the current orchestration and validation boundaries.
