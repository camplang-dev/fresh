# wstn-wirs

`wstn-wirs` is Waystone's textual WIR assembler and deterministic disassembler.
It depends on `wstn-core`, `wstn-read`, `wstn-write`, `wstn-metadata`, and
`wstn-verify` through static `.campbuild` references.

The public entry points are `WirsParser`, `WirsAssembler`, and
`WirsDisassembler` in `src/wirs.camp`. Concise semantic WIRS is used for ordinary
code; complete-image WIRS preserves conditions, debug information, metadata,
materialization records, and compatible unknown sections exactly.

The syntax manual is [../../docs/wirs/syntax.md](../../docs/wirs/syntax.md).
Runnable and round-trip examples are under
[../../docs/wirs/examples](../../docs/wirs/examples/). Tests are split between
the baseline, semantic, atomic, and canonical-corpus sources in `tests/`.
