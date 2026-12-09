# Ext Argument Parser

This sponsored Ext package provides declarative command-line parsing in the
flat `Ext` namespace. Its public types use the `Arg` domain prefix.

It is a single module with source in `src/`, tests in `tests/`, and no direct
beta dependency other than the standard library. Package publication remains a
later beta milestone; development dependencies are direct build references only.

## Package

`package.ini` and `package.campbuild` pack the library alone (`src/`, no tests): `campc package package.campbuild`. The package
`ext-argparser` at version `0.1.0` is one `.wir` (`ext-argparser_0.1.0.wir`) holding the library and its manifest. Consumers name it with `--use ext-argparser@0.1`
after `campc restore`, or use the project directly with `--project-reference`; `tools/smoke-ext-packages.sh` checks that both give the
same result. The project was imported from the sponsored package repository (`design/provenance/imports.md`).

