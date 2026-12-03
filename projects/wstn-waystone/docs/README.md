# Waystone documentation

This directory contains the public documentation for Waystone users, tool
authors, target authors, and embedders.

- [Commands](commands/cli.md) — command-line workflows, diagnostics, and file
  behavior.
- [WIR](wir/specification-draft-0.2.md) — the portable instruction format,
  container, source files and declaration origins
  ([origins-v1.md](wir/origins-v1.md)), predicates, conditions, metadata
  tables, atomic operations, and the `LOG` observation opcode.
- [WIRS](wirs/syntax.md) — textual syntax and runnable examples.
- Reader, writer, and verifier APIs — embedding contracts for
  [consuming](api/reader.md), [producing](api/writer.md), and
  [validating](api/verifier.md) WIR.
- Runtime — module [loading](runtime/loader.md),
  [debugging](runtime/debugging.md), [compatible replacement and events](runtime/replacement-and-events.md), [instruction coverage](runtime/coverage.md),
  ownership, execution control, and native FFI.
- [Targets](targets/builtin-targets.md) — built-in support, catalog lifecycle,
  extension ABI, specifications, conversions, and materialization.
- [Native libraries](targets/native-library-v1.md) — the companion image, the manifest and the checks before
  linking (provisional).
- [C99 support](c99/support.md) and [qualification corpus](c99/qualification-corpus.md)
  — the supported source-language subset and the workloads used to qualify it.
- WIR format decisions — rationale for [conditional entity encoding](decisions/W0.7-conditional-entity-encoding.md)
  and [Boolean predicate encoding](decisions/W0.8-boolean-predicate-encoding.md).

- [Static runtime C API](runtime/static-c-api.md) � versioned handle, allocator, and host-import contract.
