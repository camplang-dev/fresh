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

## Quick start

You need a bootstrap Release `campc` at or after the minimum version recorded in `tools/README.md` ("Minimum bootstrap
version"). From a fresh clone, run the install script with the bootstrap's path (it also accepts `CAMP_BOOTSTRAP_TOOL`
or `campc` on the path; on Windows use `tools\install.ps1 -Bootstrap PATH`):

```sh
tools/install.sh /path/to/bootstrap/campc
```

It runs `tools/build-release.sh`: it builds `bin/campc` and the standard library image `lib/std/std.wir` (the only file of
`lib/std`; about four minutes the first time), checks them with Hello World and a `List<int>` program, and builds and
tests the Ext projects with the new compiler. `bin/campc` needs no environment variable: it finds `lib/std/std.wir`
beside its `bin` directory.

Write and run a first program (`tmp/` is ignored by Git):

```sh
mkdir -p tmp/hello && cd tmp/hello
printf -- '--artifact exec\n--name hello\nhello.camp\nhello_test.camp\n' > hello.campbuild
printf 'export int main()\n{\n\tConsole.writeLine("HELLO WORLD");\n\treturn 0;\n}\n' > hello.camp
printf 'requires (TEST_MODULE);\nnamespace Checks;\n\n@test\nvoid holds(thrown Std::Assertion*)\n{\n\tStd::assert(1 + 1 == 2);\n}\n' > hello_test.camp
../../bin/campc run hello.campbuild
../../bin/campc test hello.campbuild
```

`run` prints `HELLO WORLD`; `test` reports one passed test. `../../bin/campc --version` prints one line, `v<version>+<commit>`.

A build file is not required. `campc run hello.camp` builds and runs the one source file with the implicit standard
library, and `campc test hello.camp` runs its tests; several files and patterns (`src/*.camp`) work too, and a build file combines with them (`campc run hello.campbuild extra.camp`). A command that
names nothing works on the only `.campbuild` of the current directory (`campc run`), as the bootstrap does, but only
when the directory holds no loose `.camp` files (here `hello.camp` is loose, so name `hello.campbuild`). See
`projects/camp-compiler/modules/camp-cli/README.md` for the command line.

## Repository commands

Set `CAMP_BOOTSTRAP_TOOL` to a bootstrap Release `campc` at or after the
minimum version recorded in `tools/README.md`, then run these commands from
this directory:

```sh
./tools/build-debug.sh
./tools/validate.sh
./tools/clean.sh
```

`build-debug.sh` is the everyday build; `build-release.sh` promotes a committed tree to `bin/` and `lib/` (see
`tools/README.md`). See
`tools/README.md` for the current orchestration and validation boundaries and
`TESTING.md` for how to run, write and keep tests.
