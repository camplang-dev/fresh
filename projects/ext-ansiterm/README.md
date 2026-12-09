# Ext AnsiTerm

This sponsored Ext package provides terminal control sequences, terminal I/O,
and ANSI event parsing. Its public ABI-visible types use `Ansi` prefixes in the
flat `Ext` namespace, for example [AnsiColor] exports naturally as
`ExtAnsiColor`.

The project is a single module with source in `src/` and tests in `tests/`.
It has no beta dependency outside the standard library.

## Package

`package.ini` and `package.campbuild` pack the library alone (`src/`, no tests): `campc package package.campbuild`. The package
`ext-ansiterm` at version `0.1.0` is one `.wir` (`ext-ansiterm_0.1.0.wir`) holding the library and its manifest. Consumers name it with `--use ext-ansiterm@0.1`
after `campc restore`, or use the project directly with `--project-reference`; `tools/smoke-ext-packages.sh` checks that both give the
same result. The project was imported from the sponsored package repository (`design/provenance/imports.md`).

