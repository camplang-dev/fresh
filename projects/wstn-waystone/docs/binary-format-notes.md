# Waystone Binary Format Notes

Status: current through completed Segment 4.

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

- rejection of legacy non-atomic functions that omit `REG_TYPES` entirely;
- full static type checking beyond the released atomic-operation checks;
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
- `REG_TYPES`: 4-byte `TypeId` entries, concatenated per-function vectors.
- `LOCAL_OBJECTS`: 16 bytes.
- `CALLSITES`: 16 bytes.
- `SWITCHES`: 16 bytes.
- `IMPORTS`: 32 bytes.
- `EXPORTS`: 24 bytes.
- `DEBUG_LINES`: 20 bytes.
- `CODE`: 4 bytes per instruction.

Emitter canonical order:

```text
STRINGS, TYPES, FIELDS, CONST_LITERALS, CONST_EXPR, CONSTRAINTS,
RODATA, GLOBALS, FUNCTIONS, REG_TYPES, LOCAL_OBJECTS, CALLSITES, SWITCHES,
IMPORTS, EXPORTS, DEBUG_LINES, CODE
```

The `FUNCTIONS` record stores `reg_type_first` as a zero-based `u32` entry
index at byte offset 24. Its byte at offset 20 is the register count. The
function therefore owns the half-open `REG_TYPES` range
`[reg_type_first, reg_type_first + register_count)`. Every entry is a complete
32-bit `TypeId`; no module-global register vector and no byte-truncated type ID
is valid.

Stage 13 uses the existing 24-byte `TYPES` record for the first non-flat
pointer proof. For pointer records only, the final two `u32` fields are
interpreted as extension ids:

```text
u32 id
u8  kind                  ; 2 pointer
u8  primitive             ; 0 none
u16 reserved
u32 related_type          ; pointee type
u32 count_expr            ; 0 for pointer
u32 address_space         ; 1 data, 2 program
u32 pointer_flavour       ; 1 data, 2 program
```

Older flat pointer records use data/data. Flat64 rejects required program
pointers during target binding. The AVR-like target accepts data/data and
program/program pointers and keeps rodata placement in program/flash address
space. The interpreter still rejects non-flat execution cleanly until extended
access descriptors and non-flat runtime pointer values are implemented.

## Segment 3 Import/Export Record Subset

Stage 9 begins with fixed-record import/export sections.

`IMPORTS` record, 32 bytes:

```text
u32 id
u8  symbol_kind          ; 1 function, 2 global
u8  source               ; 1 native library, 2 WIR module
u8  calling_convention   ; 1 cdecl; other reserved values diagnose unsupported
u8  reserved
u32 flags                 ; bit 0 = native variadic import
u32 function_id
u32 global_id
u32 library_name_string
u32 module_name_string
u32 entry_name_string
```

`EXPORTS` record, 24 bytes:

```text
u32 id
u8  symbol_kind          ; 1 function, 2 global
u8  visibility           ; 1 public
u8  reserved0
u8  reserved1
u32 flags
u32 function_id
u32 global_id
u32 symbol_name_string
```

The canonical image stores declared names and requirements. It does not store
resolved host paths, loaded library handles, process pointers, or generated
machine code.

Implemented verification:

- fixed `IMPORTS`/`EXPORTS` section shape;
- supported enum values for symbol kind, import source, export visibility, and
  `cdecl`;
- function/string references used by import/export records;
- `CALL.D` to a native imported function requires operand `C` to name an
  existing callsite record.

For Stage 9, `CALL.D` keeps operand `A` as the destination register and operand
`B` as the function id. Operand `C == 0` preserves the Segment 2 direct-call
behavior for internal WIR functions. Operand `C != 0` names the callsite
metadata used by native import dispatch; imported native functions require it.

Stage 11 defines `WIR_IMPORT_FLAG_VARIADIC == 1`. This marks native-library
imports whose fixed function record parameter count covers only the fixed
arguments and whose remaining actual arguments are native variadic arguments.
The flag is preserved through emitter, writer, reader, verifier, WIRS,
binder, and runtime host dispatch. It is not VM-level `va_list` support.

Stage 19 adds `FUNCTION_SIGNATURES` records as a semantic section. The existing
`FUNCTIONS` record remains the stable code body/index record; signatures are a
separate descriptor table keyed by function id. Each signature record stores:

- function id;
- return type id;
- parameter count;
- signature flags, currently sharing `WIR_IMPORT_FLAG_VARIADIC` for native C
  variadic signatures;
- up to sixteen parameter type ids.

Verifier and binder prefer this section when present and fall back to the older
function record's return type/count fields for hand-authored Segment 1 through
Segment 4 fixtures.

Stage 21 makes grouped switch descriptors producer-visible. `SWITCHES` records
keep the existing 16-byte shape, but multiple records may share the same
`switch_id`; each record maps one integer case value to a displacement relative
to the `SWITCH` instruction. A missing case falls through to the following
instruction, so C99 lowering emits an explicit default jump immediately after
the `SWITCH` instruction.

Stage 21 also begins executing the dynamic-stack opcode family in the
interpreter:

- `STACK_MARK A`: records the current runtime object-count and memory mark in
  register-indexed interpreter state.
- `STACK_RESET A`: restores the object arena to a previous mark.
- `ALLOCA_BYTES A, B`: allocates a mutable dynamic object whose byte size comes
  from register `B` and returns its address in register `A`; non-positive sizes
  trap.
- `ALLOCA_TYPE A, Bx`: allocates a dynamic object using the bound type size.
- `LIFETIME_BEGIN A`: currently records no serialized state and executes as a
  no-op.
- `LIFETIME_END A`: invalidates the addressed live runtime object so checked
  later loads/stores trap.

Known deferrals:

- platform dynamic-library loading and ABI thunks beyond the Camp resolver
  dispatch hook;
- WIR-to-WIR executable dependency binding;
- callback ABI bridge descriptor records.

Segment 4 Stage 14 adds no new serialized sections. The x64 AOT backend derives
`WirAotBridgeDescriptor` values from already-serialized import, export,
function, and callsite records during binding/lowering. Those descriptors are
public AOT metadata, not canonical `.wir` records yet, so `.wir` files remain
free of host paths, process handles, generated code pointers, object-file
relocations, or linker decisions.

Runtime-executed instruction subset:

- scalar setup and constants: `NOP`, `MOV`, `ZERO`, `UNDEF`, `LDI16`,
  `LOAD.BC`;
- integer operations: `ADD.S`, `ADD.W`, `SUB.S`, `SUB.W`, `MUL.S`, `MUL.W`,
  `DIV.S`, `DIV.U`, `REM.S`, `REM.U`, `NEG.S`, `NEG.W`, `AND`, `OR`, `XOR`,
  `NOT`, `SHL.S`, `SHL.W`, `SHR.S`, `SHR.U`, `ADDI.S`, `ADDI.W`, `CMP.EQ`,
  `CMP.NE`, `CMP.LT.S`, `CMP.LE.S`, `CMP.LT.U`, `CMP.LE.U`, `TOBOOL`;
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
