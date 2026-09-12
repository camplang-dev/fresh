# Beta Standard Library

This is the beta-owned working copy of the standard library. Alpha remains the
authoritative source while beta implementation is under development. Files move
from alpha only with an entry in
`../../journals/provenance/source-files.tsv`.

The working copy may temporarily omit or comment declarations that cannot yet
compile with the self-hosting compiler; every such exception is recorded in the
same provenance/status ledger. No beta build file or source may resolve into
alpha at build time.

`src/` contains the source being migrated and `tests/` contains standard-library
tests. Existing C source is retained as an explicitly tracked migration input;
the B8 standard-library work eliminates it in favor of Camp implementations,
intrinsics, and private header-faithful bindings.

`std-console.campbuild` is the B7.9 executable slice: it exposes the durable
`Std::Console.writeLine(char[])` spelling through a selected `c` provider so a
beta program can print UTF-8 text through the ordinary host-native WIR path.
It deliberately contains no broad stream, file, UTF, environment, or atomics
surface; B8 extends this same standard-library location and API.
