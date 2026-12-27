# WIRS syntax

WIRS is Waystone's low-level textual representation of WIR. It is intended for
inspection, tests, diagnostics, and deterministic WIR round trips. It exposes
WIR declarations and instructions directly; it is not a systems language and
does not infer source-language types.

This document describes the current semantic syntax, including the complete
released opcode set and its executable descriptor records. WIRS
also has a lossless complete-image form for conditions, portable imports,
debug records, metadata tables, materializations, and compatible extension
sections.

## Command-line workflow

Build the Waystone deliverables, then assemble, verify, disassemble, and run a
source file as follows (replace `bin/waystone` with `bin/waystone.exe` on
Windows):

```sh
waystone assemble hello-world.wirs -o hello-world.wir
waystone verify hello-world.wir
waystone disassemble hello-world.wir -o hello-world.canonical.wirs
waystone run hello-world.wir --target host
```

For `assemble` and `disassemble`, `INPUT` and `OUTPUT` may be `-`. This reads
standard input or writes standard output, so `waystone disassemble input.wir -o
- | waystone assemble - -o output.wir` is a supported binary/text pipeline.
File output is atomic and never overwrites an existing destination. Exit 0 is
success, exit 1 is an input, I/O, or command failure, and exit 2 is an argument
error. The two subcommands' `--help` text is the authoritative option summary.

## Complete-image form

Semantic WIRS is concise for ordinary executable code. The lossless
`wir-image` form is the canonical textual representation whenever semantic
WIRS would omit information. The disassembler selects it automatically for
metadata-only images, condition/predicate data, portable module imports,
complete debug data, target/profile/extension records, materializations, and
unknown compatible sections. Callers can also force it through
[WirsDisassembleOptions.lossless].

```wirs
wir-image 0.9 flags 0
section 28 flags 2 entries 3 entry-size 12 alignment 4 hex 010000000300000007000000...
section 29 flags 2 entries 1 entry-size 20 alignment 4 hex 010000000a000000000000000300000001000000
```

The `section` directive is:

```text
section <raw-kind> flags <uint> entries <uint> entry-size <uint> alignment <uint> hex <lowercase-hex>
```

`raw-kind` is the numeric WIR section kind. `hex` is authoritative: WIRS
recreates the exact payload, flags, record count, record size, and alignment.
This makes a released or compatible section inspectable and round-trippable
before WIRS has a convenient semantic spelling for it. The core container
reference names the standard kind numbers.

A `NAMED` type (format 0.10, specification section 9.3.1) and the `NAMED_VALUES` section (kind 41) select the
complete-image lossless form, which keeps both exactly as raw records.

Format 0.9 and later require section 40, `PARAMETERS`, including an empty table for an
image with no fixed parameters. The complete-image form preserves the table's
20-byte owner/domain/ordinal/type/name records exactly. Named declaration
parameters use this lossless form so assembly and disassembly cannot drop names.
Semantic `PROC` and `extern` parameter lists contain types without identifiers;
their fixed parameters are deliberately unnamed and have name StringId zero.
Pure `FN` types carry ABI types without declaration names. Other WIR versions
are rejected rather than interpreted as declarations with missing names. Format 0.11 adds the field owner domain (3):
the parameters of a table slot, a struct field that holds a function pointer, are named by records of the same
table, so an image whose slots have names also uses the lossless form.

### Metadata tables

Metadata belongs in the WIR file; WIRS does not need a JSON sidecar or an API
header. A metadata section uses a dedicated block so table records can be
identified while retaining their exact bytes:

```wirs
metadata begin 352 flags 2 entries 1 entry-size 0 alignment 8
metadata-header offset 0 hex 4d5442310100000040000000...
metadata-set 1 offset 64 hex 0100000001000000010000000b000000...
metadata-table 1 owner 1 offset 112 hex 010000000100000002000000...
metadata-column 1 owner 1 type 15 target-set 1 target-table 2 offset 176 hex ...
metadata-row 1 owner 1 offset 272 hex ...
metadata-index 1 owner 1 offset 224 hex ...
metadata-index-rows 1 offset 304 hex 0100
metadata-string 1 offset 272 hex 000000000b000000
; metadata string 1: "camp.metadata"
metadata-string-bytes 1 offset 320 hex 63616d702e6d65746164617461
metadata end
```

The `metadata-*` labels identify sets, tables, physical column types, typed
references, rows, indexes, strings, and any unrecognized preserved bytes. Their
`offset` and `hex` fields remain authoritative. The comments before metadata
string bytes are readable annotations only; they include documentation text
without becoming a second metadata format. Camp and other producers own the
schema meaning, while Waystone owns this compact table storage and WIRS
preserves it without interpreting language-specific rows.

### Debug, conditions, and compatible sections

`DEBUG_LINES`, `DEBUG_SCOPES`, and `DEBUG_LOCATIONS` retain their spans, scope
records, instruction mappings, and variable-location records through `section`
directives. `FILES` does too when debug lines point into it; otherwise the
semantic `file` and `origin` declarations spell it, as described below. `PREDICATES` and `CONDITIONS` retain the
portable fact DAG and its entity attachments without selecting a target.
`EXTENSIONS`, `SEMANTIC_PROFILE`, and `MATERIALIZATION` use the same form for
fact/spec atoms and provenance. An unknown section is legal only when its
optional-compatible flag is set; WIRS reproduces it verbatim.

## Conditions and startup constants

Portable WIR stores target facts as string atoms and predicates as a Boolean
DAG. Condition records attach a predicate to a type, field, function, import,
export, constant, global, metadata set, metadata table, metadata row, or another
defined entity. WIRS does not evaluate those records and therefore does not
turn a portable package into target-specific text. The canonical spelling is a
lossless `section` directive for `PREDICATES` (kind 28) and `CONDITIONS` (kind
29). Their record schemas and validation rules are defined by
[predicates-v1.md](../wir/predicates-v1.md) and
[conditions-v1.md](../wir/conditions-v1.md).

Startup-evaluated constants remain ordinary constant-expression and condition
records until target materialization. A disassembly taken before materializing
is target agnostic; a disassembly of a materialized image also preserves its
materialization provenance. The [condition.wirs](examples/condition.wirs)
example shows the minimal portable section shape.

## Type specs, call specs, and compatible extensions

A type or call specification is written by its spelling, which starts with `_`.
The image lists the ones it uses in `SPECS`, and the selected target says what
each does. Target extensions declare spellings and give their entries; binding
fails for a target that has no entry for a specification in use. WIRS deliberately does not define target conversions or FFI behavior.
Use the target inspection commands to understand the selected target, and use
`section` directives to inspect or round-trip records whose semantic spelling
has not been standardized.

## Debug information

`FILES`, `DEBUG_LINES`, `DEBUG_SCOPES`, and `DEBUG_LOCATIONS` record source
documents, instruction-to-source spans, lexical scopes, and value locations.
Complete-image WIRS prints them as sections with exact record bytes. File IDs,
function IDs, instruction offsets, scopes, and locations therefore survive a
round trip even when a consumer does not interpret the source language. See
[debug.wirs](examples/debug.wirs) and the WIR container specification for
the physical record schemas.

## Source files and origins

```wirs
file "src/main.camp"
file "../lib/util.camp"
origin main file "src/main.camp" module "app"
origin T1 file "../lib/util.camp"
origin counter module "app"
```

`file "path"` adds one source file to the file table; its ID is its place among
the `file` lines. The path is relative to the project root, uses `/`, and may
begin with a run of `../`. `origin name` gives the type, global or function
`name` its source file, its module, or both, and must say at least one. The file
must have been declared by a `file` line. An origin may precede the declaration
it names, because origins are applied after every declaration is known; a name
may have one origin. The disassembler writes `file` lines first and `origin`
lines last, in table order. The container format is in
[origins-v1.md](../wir/origins-v1.md).

## Metadata table representation

The `metadata begin`/`metadata end` block is the canonical complete-image form
of `METADATA_TABLES`. Each line identifies the physical record role and offset;
its lowercase hexadecimal bytes are authoritative. Readable metadata-string
comments are annotations and may be discarded. Camp or another producer owns
the table schemas, while Waystone owns only the language-neutral table storage.
See [metadata-tables-v1.md](../wir/metadata-tables-v1.md) for column types,
references, key widths, indexes, and mapping constraints, and
[metadata.wirs](examples/metadata.wirs) for a complete table.

## Lexical rules

- Source is UTF-8 and is divided into lines by LF. A preceding CR is whitespace.
- Space, tab, CR, and LF are whitespace. Whitespace separates tokens except
  where punctuation already provides a boundary.
- `;` starts a comment that continues to the end of the line. A semicolon in a
  quoted string is ordinary text.
- Keywords, directives, primitive names, calling conventions, and instruction
  mnemonics are case-insensitive. User-defined identifiers retain their spelling
  and are compared case-insensitively.
- An identifier is a nonempty token delimited by whitespace or the punctuation
  used by its declaration. Generated identifiers use `T` followed by a decimal
  type ID, `K` followed by a decimal constant-expression ID, and `L` followed by
  a decimal instruction offset. Source may use descriptive identifiers instead.
- A quoted byte string begins and ends with `"`. Its source characters are UTF-8
  encoded. `\\0`, `\\n`, `\\r`, `\\t`, `\\\\`, `\\"`, and `\\xHH` name exact bytes.
  An invalid escape is an assembly error; strings may therefore contain NUL and
  other non-text bytes without relying on host text encoding.
- Decimal integers have optional leading `-`. Hexadecimal integers use `0x` or
  `-0x`. Hex digits are case-insensitive.
- Commas separate list items and operands. A comma inside parentheses belongs to
  the nested list. `:` separates a field or constant value from its type. `->`
  separates parameters from a function return type. `.` joins a library alias
  and quoted entry-point name.
- Blank and comment-only lines have no effect.

## File and declaration order

One semantic WIRS file describes one WIR module. There is no module wrapper.
Declarations add records to the module in source order, and the assembler assigns
32-bit WIR IDs in that order. Disassembly uses stable `T<ID>`, `K<ID>`, and
`L<instruction-offset>` names where WIR has no retained source name.

A declaration may refer only to an earlier type, constant, library, or function.
This makes assignment of IDs deterministic and prevents ambiguous forward
resolution. Exports may precede the function they name because they are resolved
after all declarations. Identifiers may not be reused across types, constants,
libraries, and functions.

The top-level declaration categories are:

```wirs
name TYPE type-expression
name STRUCT "tag"
name UNION "tag"
name EQU integer : type
name RODATA [ALIGN power-of-two] = byte-literal
name GLOBAL [READONLY] type [= constant]
library alias = "native-library-name"
extern name : convention (parameter-types) -> return-type = alias."entry-name"
export function-name
name PROC (parameter-types) -> return-type
```

## Types

WIRS requires every type to be declared. A function, parameter, register, field,
constant, pointer target, or array element may not silently default to `c_int`.

### Primitive types

Each released WIR primitive has one spelling:

```wirs
Bool      TYPE b1
Char      TYPE c_char
Short     TYPE c_short
Int       TYPE c_int
Long      TYPE c_long
LongLong  TYPE c_llong
UChar     TYPE uchar
UShort    TYPE ushort
UInt      TYPE uint
ULong     TYPE ulong
ULongLong TYPE ullong
Void      TYPE void
Float     TYPE f32
Double    TYPE f64
NativeInt TYPE nint
NativeUInt TYPE nuint
I8        TYPE i8
U8        TYPE u8
I16       TYPE i16
U16       TYPE u16
I32       TYPE i32
U32       TYPE u32
I64       TYPE i64
U64       TYPE u64
```

The declaration creates a distinct WIR type record even when two primitive
records use the same primitive kind. The exact-width integers use 1, 2, 4 or
8 bytes and take their alignment from the target's C data model. The C types
take both size and alignment from that model.

### Pointer types

```wirs
IntPointer TYPE PTR(DATA, DATA) Int
CodePointer TYPE PTR(PROGRAM, PROGRAM) Char
```

The first `PTR` facet is the WIR address space and the second is the pointer
flavor. Each facet is `NONE`, `DATA`, or `PROGRAM`. They are written separately
because WIR preserves them separately; WIRS does not infer one from the other.

The pointee, address space, and flavor determine pointer compatibility.
Convert before moving a value between different pointer types, including
pointers to and from `void`. Use `PTR.CONVERT` for a pointer-to-pointer
conversion and `PTR.TO.INT` or `INT.TO.PTR` to convert between pointers and
integers. A zero literal can create a null value of its declared pointer type.

Images with static function-signature records currently use lossless WIRS.
It preserves the function type, its fixed parameter and return types, the
calling convention, and the pointer's code address space and flavor.

### Arrays and constants

```wirs
UInt TYPE uint
Char TYPE c_char
K1 EQU 64 : UInt
NameBuffer TYPE ARRAY Char, K1
```

An array count names an earlier constant expression. Signed integer literals
and every released symbolic constant expression can be written directly:

```wirs
K2 EQU SIZEOF(UInt)
K3 EQU ALIGNOF(UInt)
K4 EQU OFFSETOF(F1)
K5 EQU ADD(K1, K2)
K6 EQU SUB(K5, K3)
K7 EQU MUL(K6, K4)
```

`OFFSETOF` takes the canonical numeric field label emitted by the disassembler.
`BYTES` takes a declared `RODATA` name and may only initialize a global that is a fixed array of fixed-width integer
units: the global starts as those bytes, followed by zero bytes up to its size. Nothing follows it in the chain.
A global's other initial values are typed steps over the zero object, each into a destination that a path names.
`INITFIELD(F1)` is the path node of the field with the canonical numeric label `F1` of the object the path reaches;
an optional second operand names the outer path node (`INITFIELD(F2, K7)`). `INITELEM(K3, UInt)` is the path node of the
element of an array whose index is the earlier constant `K3` and whose element type is `UInt`; it takes the same
optional outer path. A path is written in a step as `K<n>`, or `-` for the whole global.
`INITSTORE(K4, K8, UInt)` stores the earlier constant `K4`, a literal of the destination's type, in the destination
`K8` names, whose type is `UInt`. `INITADDR(G1, K8, PtrInt)` stores the address of the global with the canonical numeric
label `G1`, and `INITFUNC(1, K8, PtrFn)` the code address of the function with the numeric ID `1`, defined or imported.
Each takes a type, the destination's pointer type for an address step, and an optional fourth operand that names the next
step of the chain. A verifier rejects a path that does not name a field or element of the object it reaches, a value or
address that the destination's type does not hold, and an ID that is not in the functions section.
`SIZEOF` and `ALIGNOF` take a declared type name. `ADD`, `SUB`, and `MUL` take
two earlier constant names. Literal constants retain their explicit result type
after `:`. In a type position, a primitive WIR spelling such as `c_int` may also
be used directly; the assembler creates one shared implicit primitive record for
that spelling when no declared name is available.

### Structures and unions

```wirs
Int TYPE c_int
Pair STRUCT "Pair"
    FIELD "left" : Int
    FIELD "right" : Int
Pair ENDS

Scalar UNION "Scalar"
    FIELD "integer" : Int
Scalar ENDS
```

`FIELD` is required in canonical output. The opening identifier must be repeated
before `ENDS`. Fields appear in WIR field-record order. A field type must already
be declared. Nested `STRUCT` and `UNION` declarations are not permitted.

## Data and storage

`RODATA` declares a named, immutable byte object. Its name is a relocatable WIR
RODATA ID, rather than an offset into an implicit module-wide blob. The compact
RODATA section contains a descriptor table followed by the exact byte payload,
so tools can map the records without copying the bytes.

```wirs
message RODATA ALIGN 8 = "Hello, World!\n\0"
table   RODATA = BYTE { 0x00, 0x7F, 0x80, 0xFF }
empty   RODATA = BYTE { }
padding RODATA = ZERO 64
layout  RODATA ALIGN 16 = INIT 8 { 0: BYTE { 0x11, 0x22 } | 4: ZERO 4 }
```

`BYTE { ... }` accepts decimal or hexadecimal values from 0 through 255 and is
the canonical spelling when data is not concise printable text. `ZERO count`
creates exactly `count` zero bytes. `ALIGN` is a positive power of two; omitted
alignment is one. Canonical output uses a quoted form for ordinary printable
ASCII (including escaped NUL/control characters) and `BYTE` for arbitrary bytes.

`INIT size { ... }` is an offset-based byte initializer. Each `offset:` fragment
contains an ordinary byte literal (`"..."`, `BYTE { ... }`, or `ZERO count`) and
fragments are separated by `|`; semicolon remains the WIRS comment marker.
Unspecified bytes are zero-filled. A fragment must fit within `size`, and two
fragments may not initialize the same byte. This makes zero-fill and overlap
errors explicit while preserving the exact final byte sequence in WIR.

`GLOBAL` declares module storage. Its optional initializer names an earlier WIR
constant expression; omitted initialization is zero storage. `READONLY` marks a
global that no instruction stores to; its initializer is as static as any global's.
`LOCAL` appears in a `PROC` before `REGISTERS`, belongs to that function, and
creates a WIR local-object record. A function's local objects are numbered from
one in declaration order, and an instruction such as `ADDR.LOCAL` names one by
that number within its own function.

```wirs
Int TYPE c_int
K1 EQU 7 : Int
value GLOBAL Int = K1

main PROC () -> Int
    scratch LOCAL Int
    REGISTERS Int, Int
    ADDR.GLOBAL r1, value
    LDI16 r0, 0
    RET r0
main ENDP
```

`ADDR.RODATA rN, name` and `ADDR.GLOBAL rN, name` resolve the named storage to
its WIR ID. They preserve relocatable symbolic intent in source instead of
requiring an author to hard-code a numeric offset or ID.

## Functions, imports, and exports

### Defined functions

```wirs
Int TYPE c_int

addOne PROC (Int) -> Int
    REGISTERS Int, Int
    LDI16 r1, 1
    ADD.S r0, r0, r1
    RET r0
addOne ENDP
```

`PROC` creates the WIR function and function-signature records. Parameters are a
comma-separated list of declared types. The return type after `->` is mandatory.
An optional [call specification](#type-specs-call-specs-and-compatible-extensions)
between `PROC` and `(`, such as `_stdcall`, selects the convention; without one the
function uses the target's default. A final `...` marks a variadic signature.
The signature's static function type carries these properties in WIR 0.5.

Function types can also be named explicitly, for example
`Callback TYPE FN _stdcall (Int) -> Int`, then used as the target of a `PTR`
type. This semantic form describes DATA address space and DATA pointer flavor,
with up to 16 fixed parameters. Other function-type facets or longer signatures
use the complete-image form so disassembly preserves their information.

The first statement must be exactly one `REGISTERS` declaration. Its list gives
the static WIR type of each register in register-number order; an empty list is
valid. A function ends with the same identifier followed by `ENDP`.

Parameter values occupy the function's initial registers by WIR convention. WIRS
records both the parameter signature and complete register vector; it does not
infer one from the other. A source with the old `function ... registers ...`
header is rejected because that form omitted the types needed for exact WIR.

### Native imports

```wirs
Char TYPE c_char
Int TYPE c_int
CharPointer TYPE PTR(DATA, DATA) Char

library libc = "c"
extern printf : (CharPointer, ...) -> Int = libc."printf"
```

A call specification is written before the parameter list, as in `: _stdcall (`.
`...` is accepted only as the final item of an imported signature.
The library alias must be declared first. Native imports map directly to WIR
native-library import records.

### Exports

```wirs
export main
```

An export names a function in the same module. Duplicate exports are rejected.

## Labels and operands

A label is an identifier followed immediately by `:` on its own logical line.
Labels are local to the current function. The canonical disassembler emits one
label for each instruction as `L0`, `L1`, and so on. Branch displacements are
converted to these symbolic labels.

A register operand is `r` followed by a decimal number from 0 through 65535. It
must be within the current `REGISTERS` vector. A register above 255 is encoded
with a register bank prefix (specification section 20.7), which the assembler
inserts and the disassembler prints on the same line as the instruction it
precedes; a prefix is never written on a line of its own. An immediate operand is a decimal
or hexadecimal integer accepted by its opcode. A direct call target is an
earlier function name followed by a parenthesized comma-separated register list:

```wirs
CALL.D r0, helper(r0, r1)
```

The semantic syntax recognizes these instruction forms:

```wirs
NOP
RET.VOID
RET r0
LDI16 r0, -7
MOV r0, r1
ADD.S r0, r1, r2
ATOMIC.XCHG r0, r1, r2
ATOMIC.CMPXCHG r0, r1, r2
CALL.D r0, function(r0)
JMP label
BR.ZERO r0, label
BR.NONZERO r0, label
```

## Complete instruction spelling

Every released WIR opcode has a canonical semantic spelling. The ordinary forms
above remain preferred for the compact, common instructions. The complete
inspection form is deliberately explicit about the fixed WIR encoding:

```wirs
INST ADD.W ABC 0, 1, 2
INST LOAD.BC ABX 0, 1
INST LDI16 ASBX 0, -7
INST JMP AX -1
```

`ABC` supplies the three encoded fields, each a byte, or up to 65535 where the
opcode takes a register in that operand, `ABX` supplies one byte (or a register
up to 65535) and one
unsigned 16-bit field, `ASBX` supplies one byte and one signed 16-bit field,
and `AX` supplies the signed 24-bit field. The mnemonic selects one required
form; the assembler does not infer a field, a type, or a reference from an
omitted operand. This form covers memory, integer/floating arithmetic,
conversion, pointer, control-flow, direct/indirect call, aggregate, stack,
debug, atomic, and wide instruction families.

### Mnemonic and operand reference

The released instruction families and their normative operand meanings are:

| Family | Opcodes | Reference |
|---|---|---|
| Core and stack | `NOP` through `ASSUME` | [WIR specification §21.1](../wir/specification-draft-0.2.md#211-core-opcodes) |
| Memory, objects, atomics | `LOAD` through `ATOMIC.CMPXCHG` | [§21.2](../wir/specification-draft-0.2.md#212-memory-and-object-opcodes) |
| Integer and Boolean | `ADD.S` through `TOBOOL` | [§21.3](../wir/specification-draft-0.2.md#213-integer-and-boolean-opcodes) |
| Floating point | `FADD` through `FCMP.LE` | [§21.4](../wir/specification-draft-0.2.md#214-floating-opcodes) |
| Conversions | `SEXT` through `INT.TO.PTR` | [§21.5](../wir/specification-draft-0.2.md#215-conversion-opcodes) |
| Pointers | `PADD` through `PTR.CANON` | [§21.6](../wir/specification-draft-0.2.md#216-pointer-opcodes) |
| Control flow | `JMP` through `UNREACHABLE` | [§21.7](../wir/specification-draft-0.2.md#217-control-flow-opcodes) |
| Calls and returns | `CALL.D` through `RET.OBJECT` | [§21.8](../wir/specification-draft-0.2.md#218-call-and-return-opcodes) |
| Debug and lifetime | `DEBUG.TRAP`, `LIFETIME.BEGIN`, `LIFETIME.END` | [§21.9](../wir/specification-draft-0.2.md#219-debug-and-lifetime-opcodes) |
| Wide encodings | `LOAD.X.W` through `CALL.I.W` | [Appendix A](../wir/specification-draft-0.2.md#appendix-a-compact-opcode-reference) |

The disassembler's `INST <mnemonic> <format>` form is canonical for every
released opcode not listed among the compact forms above. The mnemonic table is
tested against every value accepted by `isWirOpcodeDefined`.

Callsite and grouped-switch records are written in the owning function before
the instruction stream:

```wirs
callsite1 CALLSITE r0, 2, T1
switch1 SWITCHCASE 7, L4
INST CALL.I ABC 0, 1, 1
INST SWITCH ABX 0, 1
```

The callsite operands are first argument register, argument count, and result
type. A `SWITCHCASE` names the switch ID, case value, and target label; several
records with the same switch name form one grouped WIR switch descriptor. When
the target is not an instruction label in the current function, use `OFFSET
signed` to preserve its exact relative displacement.

When a disassembler reads an opcode that is not released WIR, it writes a
syntactically valid deliberate error instead of inventing an instruction:

```wirs
error unsupported-opcode bytes 0xF1, 0x12, 0x34, 0x56
```

The bytes are the encountered instruction word in file byte order. The
assembler recognizes this directive and fails with
`WIRS_UNSUPPORTED_OPCODE`; it never substitutes `NOP` or executable raw data.

## Diagnostics and canonical output

The semantic assembler reports a source file ID, line, column, directive
category, expected form, and stable WIR diagnostic code. In particular it
distinguishes missing types, unknown types, duplicate symbols, invalid ordering,
invalid signatures, and missing register vectors. It does not create placeholder
types or substitute `c_int`.

Canonical semantic disassembly writes:

1. primitive type records;
2. literal constants;
3. composite type and field records;
4. named RODATA and global storage;
5. imports and exports; and
6. every defined function, its local storage, callsite and switch descriptors,
   and its instructions.

Generated type, constant, and label names reflect their WIR IDs. Function,
field, aggregate-tag, library, entry-point, and export names use retained WIR
strings. Missing required semantic records are written as `?`, which is
deliberately not assemblable and therefore cannot be mistaken for a successful
round trip.

## Intentional differences from MASM

WIRS follows MASM's line-oriented form, `PROC`/`ENDP`, `STRUCT`/`UNION`/`ENDS`,
`EQU`, labels, comma-separated operands, and semicolon comments. It differs only
where WIR requires information or behavior that MASM does not represent:

| WIRS difference | WIR-specific reason |
|---|---|
| Types use `name TYPE expression`. | WIR assigns IDs to semantic type records; CPU storage-size names are insufficient. |
| `PTR(address-space, flavor) target` has two facets. | WIR stores address space and pointer flavor independently for non-flat targets. |
| Array counts name constant expressions. | WIR array records refer to a constant-expression ID, not an assembler-time byte count. |
| Fields carry quoted names and explicit types. | WIR retains field identity and semantic type rather than only byte offsets. |
| `PROC` includes typed parameters, a return type and an optional convention. | WIR associates each signature with its static ABI function type. |
| `REGISTERS` gives every register's type. | WIR registers are per-function typed values, not untyped physical CPU registers. |
| Native imports use `library` and `extern` records. | WIR preserves library, entry point, signature, flags, and calling convention as structured records. |
| Functions may call only earlier declarations. | Deterministic single-pass ID assignment avoids an implicit linker or source-language declaration model. |
| Canonical labels are instruction offsets. | WIR branches store relative instruction displacements and do not retain source label names. |
| Missing semantic information prints as `?`. | Canonical output must fail loudly rather than invent a type or produce a misleading module. |
| One file has no `SEGMENT`, `.MODEL`, or module wrapper. | The WIR container, not a CPU object-file model, is the module boundary. |

These differences are representational, not high-level conveniences. WIRS does
not add classes, overload resolution, implicit conversions, target selection, or
source-language control flow.

## Examples and multi-module use

The [examples](examples/) directory contains canonical sources for Hello World,
control flow, data and structures, direct/indirect calls, conditions, debug
mappings, metadata, and a provider/consumer module pair.

Multi-module linking is an API operation: assemble each source independently,
create one `WirRuntimeModuleInput` per named image, and pass all inputs to
`linkWirRuntimeModules`. WIR-module import records are retained by complete-image
WIRS. The runtime loader resolves them transactionally before initialization;
it is not a textual include or source concatenation facility.

## Evolution rule

Any change that introduces a standard WIR construct or encoding must also
confirm an existing semantic WIRS spelling or add one, add a
round-trip fixture, and update this manual. Compatible producer-specific
sections may continue to use complete-image `section` spelling.

Global-subobject address descriptors and steps (WIR kinds 42/43) select the complete-image lossless form, preserving both typed paths and their root identities exactly.
