# camp-wir

`camp-wir` turns immutable Camp lowering fragments into verified portable
Waystone WIR. It retains Camp-owned instruction provenance alongside the
portable image, can select a host materialization through the narrow target
boundary, and runs the verified image in Waystone's in-memory interpreter.

The module owns no source binding or CLI surface. Its B7.3 public seam is limited
to emitting/copying a verified module and creating a persistent execution
session for `camp-service`; emission records and provenance remain internal.
It consumes explicit lowering representations rather than guessing from a
semantic type ID. The portable scalar table covers `VOID`, `BOOL(1)`, signed
and unsigned 8/16/32/64-bit integers, native signed/unsigned integers,
32/64-bit floating point, and the current opaque `void*` pointer carrier.
Local address and raw-pointer load/store use explicit lowering operands. Target
layout remains lowering-owned; its completed aggregate and storage descriptors
select the WIR object type or backing byte array without inventing a Camp name.

`CALL_EXTERN` emits a WIR native-import declaration and verified callsite. The
foreign spelling remains distinct from the Camp name; `@import("name")` is
interpreter provider metadata only and has no AOT-linker meaning. Native calls
execute with ordinary host-process authority, not within a sandbox.

The portable record carries the native entrypoint, scalar signature, callsite,
calling convention, and the symbolic selected call-spec plus its opaque plan
identity. At materialization the target context reselects that call-spec and
routes through the extension provider retained by the rule; a mismatched plan
is rejected rather than falling back to a default ABI bridge. The record
deliberately carries no resolved library handle or physical path. The
execution-session input supplies final-configuration-selected providers, caches
their bindings, and reports missing library, missing symbol,
ambiguous unqualified provider, unsupported call, and invocation failures
separately. `--link`, `--framework`, and AOT import/link configuration remain
outside this interpreted B7.8 path.

## Core sequences

The implemented representation-driven mapping is deliberately explicit:

| Camp lowering sequence | WIR sequence |
| --- | --- |
| `PARAMETER` | `MOV` from the parameter register |
| small integer or boolean `CONSTANT` | `LDI16` |
| wider representable integer `CONSTANT` | typed constant record, then `LOAD_BC` |
| `LOAD` / `STORE` local | `LOAD_LOCAL` / `STORE_LOCAL` (or `MOV` for parameters) |
| `COPY` | typed `MOV` after exact representation validation |
| `CONVERT` | `MOV`, `SEXT`, `ZEXT`, `TRUNC`, `BITCAST`, `ITOF_*`, `FTOI_*`, `FEXT`, or `FTRUNC` selected from source and destination representations |
| pointer conversion | `PTR_CONVERT`, `PTR_TO_INT`, or `INT_TO_PTR` |
| `ADDRESS_OF` local / pointer-form `LOAD` or `STORE` | `ADDR_LOCAL` / `LOAD` / `STORE` |
| `FIELD_LOAD` / `FIELD_STORE` | `LOAD_FIELD` / `STORE_FIELD` through the selected field record |
| `ELEMENT_LOAD` / `ELEMENT_STORE` | stride calculation, byte-address addition, then `LOAD` / `STORE` |
| `ARRAY_SLICE` | stride calculation and byte-address addition, producing the adjusted view pointer while lowering retains the paired count carrier |
| `ALLOCATE` | `ALLOCA_TYPE` of the selected aggregate or implementation-only backing array |
| `CONSTRUCT` | resolved initializer call, then the allocated storage pointer |
| `DESTROY` | resolved destructor call |
| `FREE` | `LIFETIME_END` on the owned runtime object |
| signed, unsigned, or floating arithmetic/comparison | matching signed, unsigned, or floating WIR operation |
| `CALL_DIRECT` | argument `MOV` instructions, then `CALL_D` |
| `CALL_INDIRECT` | argument `MOV` instructions, then `CALL_I` |
| conditional branch | `BR_ZERO` then `JMP` |
| scalar / void return | `RET` / `RET_VOID` |

Each direct call receives its own contiguous scratch span. That avoids changing
the WIR register type of a reused argument slot when calls with different
representations appear in one function; the bounded 255-register profile turns
an excessive sequence into an atomic capacity diagnostic.

`int64` and `uint64` are opaque transport representations when the selected
target lacks `HAS_INT64`; lowering rejects their arithmetic before emission. On
a target that advertises the capability, `camp-wir` emits the existing verified
WIR scalar operations. `camp-wir` still rejects an operation whose
representation is not explicit rather than inventing an accessor or target
conversion rule. `LIFETIME_END` closes a runtime object to all subsequent
accesses; it preserves Waystone's bounded allocation accounting without treating
a raw address as a host allocation handle.

Every generated WIR instruction—including direct-call argument moves and both
conditional branch instructions—has exactly one `CampWirInstructionMap` with
its source lowering instruction, function, program counter, `SymbolId`, and
source location. A module is published only after Waystone verification and
after the map count equals the emitted instruction count.

## Module graph

`camp-syntax` → `camp-symbols` → `camp-semantics` → `camp-lowering` →
`camp-wir` → Waystone WIR. `camp-target` separately owns the selected target
context; a persistent execution session takes ownership of the resolved target
when supplied by its owning compilation. The portable verified image remains
Camp-owned and is passed directly, with selected final facts, to a persistent
Waystone in-memory interpreter session. Inactive guarded imports remain
portable but are excluded by Waystone before selected-host validation or
resolution. No C compiler, subprocess,
WIRS parser, or serialize/re-read loop participates in execution.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-semantics`, `camp-lowering`, `camp-target`,
`wstn-core`, `wstn-bind`, `wstn-emit`, `wstn-materialize`, `wstn-read`,
`wstn-runtime`, `wstn-target`, `wstn-target-flat64`, and `wstn-verify`.
