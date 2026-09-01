# Ext AnsiTerm

This sponsored Ext package provides terminal control sequences, terminal I/O,
and ANSI event parsing. Its public ABI-visible types use `Ansi` prefixes in the
flat `Ext` namespace, for example [AnsiColor] exports naturally as
`ExtAnsiColor`.

The project is a single module with source in `src/` and tests in `tests/`.
It has no beta dependency outside the standard library.
