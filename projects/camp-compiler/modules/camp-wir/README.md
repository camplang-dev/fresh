# camp-wir

`camp-wir` turns immutable Camp lowering fragments into verified portable
Waystone WIR. It retains Camp-owned instruction provenance alongside the
portable image, can select a host materialization through the narrow target
boundary, and runs the verified image in Waystone's in-memory interpreter.

The module owns no source binding or CLI surface. Its B7.3 public seam is limited
to emitting/copying a verified module and creating a persistent execution
session for `camp-service`; emission records and provenance remain internal.
It accepts only explicit `VOID`, `BOOL(1)`, and non-native
`SIGNED_INTEGER(32)` lowering records; no semantic type ID is guessed. The
initial Waystone interpreter representation uses `C_INT` registers, with
boolean values normalized to zero or one, until B7.4 introduces
width-sensitive scalar rules.

## B7.2 sequences

The current scalar mapping is deliberately small and exact:

| Camp lowering sequence | WIR sequence |
| --- | --- |
| `PARAMETER` | `MOV` from the parameter register |
| integer or boolean `CONSTANT` | `LDI16` |
| `LOAD` / `STORE` local | `LOAD_LOCAL` / `STORE_LOCAL` (or `MOV` for parameters) |
| signed arithmetic or comparison | matching `*_S` arithmetic or `CMP_*` instruction |
| `CALL_DIRECT` | argument `MOV` instructions, then `CALL_D` |
| conditional branch | `BR_ZERO` then `JMP` |
| scalar / void return | `RET` / `RET_VOID` |

Every generated WIR instruction—including direct-call argument moves and both
conditional branch instructions—has exactly one `CampWirInstructionMap` with
its source lowering instruction, function, program counter, `SymbolId`, and
source location. A module is published only after Waystone verification and
after the map count equals the emitted instruction count.

## Module graph

`camp-syntax` → `camp-symbols` → `camp-semantics` → `camp-lowering` →
`camp-wir` → Waystone WIR. `camp-target` separately owns the selected target
context; `camp-wir` borrows its opaque context only for host materialization.
The portable verified image remains Camp-owned and is passed directly to a
persistent Waystone in-memory interpreter session. No C compiler, subprocess,
WIRS parser, or serialize/re-read loop participates in execution.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-semantics`, `camp-lowering`, `camp-target`,
`wstn-core`, `wstn-bind`, `wstn-emit`, `wstn-materialize`, `wstn-read`,
`wstn-runtime`, `wstn-target`, `wstn-target-flat64`, and `wstn-verify`.
