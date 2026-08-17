# Waystone Binary Format Notes

Status: living notes through Segment 2.

These notes track the subset of the draft binary format implemented by the
current source tree. The authoritative design remains
`Waystone_IR_Specification_Draft_0.1.md`.

## Stage 1 Subset

Stage 1 defines shared constants and source vocabulary only. It does not yet
read or write `.wir` files.

Defined in `waystone-core`:

- draft format version `0.1`;
- eight-byte magic sequence `WSTN\r\n\x1a\n`;
- known header, section-directory, record-header, and instruction sizes;
- standard section kinds from spec Section 17.4;
- opcode allocation from spec Section 21 and Appendix A;
- fixed-width instruction packing helpers for `ABC`, `ABx`, `AsBx`, and `Ax`.

No content hash behavior is implemented yet.

## Stage 2 Subset

Stage 2 adds low-level in-memory reader and writer packages.

Implemented reader behavior:

- borrowed immutable `const byte[]` image views;
- header view over the draft 92-byte header;
- section-directory view over 40-byte entries;
- little-endian `u16`, `u32`, and `u64` decoding;
- basic header validation for magic, major version, header size, file size, and
  section-directory range;
- section payload range and alignment checks;
- variable-record cursor using 4-byte-aligned `RecordHeader` framing;
- code view that reads fixed 4-byte instructions.

Implemented writer behavior:

- low-level in-memory `WirWriter`;
- caller-supplied section order;
- deterministic little-endian header and section directory emission;
- exact-size owned `byte[]` output;
- zero module UUID and zero content hash;
- caller-provided section bytes copied into aligned payload positions.

Known deferrals:

- real content hash generation and verification;
- overlap detection between non-directory sections;
- unknown required/optional section policy, which belongs to the verifier;
- schema validation for specific variable-record kinds;
- filesystem IO, which belongs to CLI layers.

## Stage 3 Verifier Subset

Stage 3 adds target-independent structural verification over reader views.

Implemented verification:

- reader failure codes are converted into structured verifier diagnostics;
- unknown section kinds greater than the current standard section range are
  rejected;
- `CODE` byte size must be a multiple of the fixed 4-byte instruction size;
- `FUNCTIONS` records use the draft 60-byte fixed function record subset;
- function code ranges must fit inside the `CODE` section;
- opcodes must be defined and must not use reserved/future ranges without a
  feature declaration;
- branch targets are checked inside the containing function for `JMP`,
  `BR.ZERO`, `BR.NONZERO`, and short compare branches;
- implemented functions must end in a terminator;
- register operands are range-checked against the function register count.
- unknown required features in the `FEATURES` section are rejected;
- optional unknown sections are ignored only when their flags mark them as
  ignorable.

Known deferrals:

- full static type checking through `REG_TYPES`;
- descriptor table kind/range checks;
- import/export consistency;
- debug metadata verification.

## Segment 2 Emitter/Runtime Record Subset

Segment 2 adds producer-owned fixed-record sections for the first binding and
runtime subset. These records follow the draft appendix shape where the draft is
specific, and stay deliberately small where the draft is still fluid.

Implemented fixed record sizes:

- `TYPES`: 24 bytes.
- `FIELDS`: 20 bytes.
- `CONST_LITERALS`: 16 bytes.
- `CONST_EXPR`: 24 bytes.
- `CONSTRAINTS`: 12 bytes.
- `GLOBALS`: 16 bytes.
- `FUNCTIONS`: 60-byte Segment 1 subset.
- `LOCAL_OBJECTS`: 16 bytes.
- `CALLSITES`: 16 bytes.
- `SWITCHES`: 16 bytes.
- `DEBUG_LINES`: 20 bytes.
- `CODE`: 4 bytes per instruction.

Emitter canonical order:

```text
STRINGS, TYPES, FIELDS, CONST_LITERALS, CONST_EXPR, CONSTRAINTS,
RODATA, GLOBALS, FUNCTIONS, REG_TYPES, LOCAL_OBJECTS, CALLSITES, SWITCHES,
DEBUG_LINES, CODE
```

Runtime-executed instruction subset:

- scalar setup and constants: `NOP`, `MOV`, `ZERO`, `UNDEF`, `LDI16`,
  `LOAD.BC`;
- integer operations: `ADD.S`, `ADD.W`, `SUB.S`, `SUB.W`, `MUL.S`, `MUL.W`,
  `ADDI.S`, `ADDI.W`, `CMP.EQ`, `CMP.NE`, `CMP.LT.S`, `CMP.LE.S`, `TOBOOL`;
- address and storage subset: `ADDR.LOCAL`, `ADDR.GLOBAL`, `ADDR.RODATA`,
  `ADDR.FIELD`, `LOAD`, `STORE`, `LOAD.FIELD`, `STORE.FIELD`,
  `LOAD.GLOBAL`, `STORE.GLOBAL`, `LOAD.LOCAL`, `STORE.LOCAL`,
  `OBJECT.ZERO`, `OBJECT.COPY`, `MEMCPY`, `MEMMOVE`, `MEMSET`;
- control flow: `JMP`, `BR.ZERO`, `BR.NONZERO`, `SWITCH`;
- calls/returns/traps: `CALL.D`, `RET`, `RET.VOID`, `TRAP`, `UNREACHABLE`,
  `DEBUG.TRAP`.

Known deferrals:

- full semantic descriptor validation for globals, locals, callsites, switches,
  and debug records beyond fixed-record shape checks;
- persistent module-instance object identity and richer symbolic initializer
  trees;
- exported native executable `main` for the CLI;
- full `.wirs` syntax for Segment 2 descriptors.
