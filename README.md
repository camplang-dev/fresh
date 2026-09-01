# Camp Beta

This repository is the isolated development line for the self-hosting Camp
compiler, its directly integrated Waystone product, the beta standard library,
and compiler-sponsored Ext packages.

The canonical architecture is maintained in the parent planning documents:

- `../1-self-hosting-program-plan.md`
- `../2-waystone-product-plan.md`
- `../3-camp-compiler-architecture-plan.md`

Implementation follows `../B0-self-hosting-implementation-checklist.md` and
the numbered `../B1-*.md` through `../B11-*.md` segment plans. The `beta/`
repository is intentionally independent from the alpha development tree.

## Layout

- `docs/` — repository-wide guidance, planning evidence, and project-neutral docs.
- `projects/` — independently buildable Camp, Waystone, standard-library, and
  sponsored Ext projects.
- `tools/` — portable repository validation, build, test, and migration tools.
- `local/` — ignored host-local instructions and credentials; never commit it.
- `tmp/` — ignored temporary work, including migration rehearsals.

Generated `bin/`, `pub/`, `cache/`, and `tmp/` directories are ignored at every
level. `extras/` will be introduced only when syntax-highlighting or IDE assets
are ready to be maintained.

## Initial commands

Once the bootstrap tooling is established, run these commands from this
directory:

```sh
./tools/validate-style.sh tests/style-fixtures/valid
./tools/check-b1-scope.sh
```

The cross-platform build/test entry points are added later in Segment B1 and
are documented in `tools/README.md` when available.
