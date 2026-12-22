# camp-wir

`camp-wir` turns immutable Camp lowering fragments into verified portable
Waystone WIR. It retains Camp-owned instruction provenance alongside the
portable image, can select a host materialization through the narrow target
boundary, and runs the verified image in Waystone's in-memory interpreter.

The module owns no source binding or CLI surface. Its public seam is
`emitCampWir` (and `emitCampWirWithAvailability` for conditional programs),
which return a `CampWirModule` or one `CampWirDiagnostic`, and
`createCampWirExecution`, which creates the persistent `CampWirExecutionSession`
that Camp can drive through Waystone. Emission records and provenance stay internal.
It consumes explicit lowering representations rather than guessing from a
semantic type ID. The portable scalar table covers `VOID`, `BOOL(1)`, signed
and unsigned 8/16/32/64-bit integers, native signed/unsigned integers,
32/64-bit floating point, and the current opaque `void*` pointer carrier.
Local address and raw-pointer load/store use explicit lowering operands. Target
layout remains lowering-owned; its completed aggregate and storage descriptors
select the WIR object type or backing byte array without inventing a Camp name.

Source layout: `camp_wir_emit.camp` translates bodies, globals and native
imports; `camp_wir_conditions.camp` adds availability-conditioned functions and
facts and the module requirement records (one entity-kind-18 record for the requirement and one per computed contribution,
each with a description string; `conditions-v1.md`); `camp_wir_module.camp` holds the emitted module and its instruction maps;
`camp_wir_execution.camp` materializes the selected host graph and owns the
execution session; `camp_wir_types.camp` has the diagnostic and result types.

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
outside this interpreted path.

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
| conditional branch | `BR_ZERO` then `JMP`; a second `JMP` when the target is far |
| scalar / void return | `RET` / `RET_VOID` |

The table lists the core sequences. Features the language lowers earlier
(lambdas, iterators, async state, interface dispatch) arrive here as ordinary
lowering instructions, calls and storage operations.

## Registers, capacity and failures

A function body may use at most 255 WIR registers at once. The emitter reuses a
value's register after its last use and shares scratch registers between calls,
addresses, and field operations with matching types. When a body still needs
more, the emitter spills values to typed local objects and reloads them through
scratch registers. A call
carries at most 16 arguments. Hard format limits are 65535 functions per module
(a direct call names its callee through a callsite descriptor and `ADDR_FUNC`
carries a 16-bit function number), 65535 local objects per function (an instruction names one by its
number within its function; `LOCAL_OBJECT_LIMIT` reports a function with more) and a 31-bit stride or allocation size.
A conditional branch has a 16-bit displacement, 32767 instructions forward or
32768 back, and an unconditional jump a 24-bit one. A conditional branch that
cannot reach its target is widened: it skips the jump that follows it, to a
second jump inserted there, and keeps its opcode. Only bodies with such a branch
take the extra pass. A branch farther than a jump reaches, 8388607 instructions
forward or 8388608 back, reports `BRANCH_RANGE_EXCEEDED`.

Every failure is a `CampWirDiagnostic` and publishes no module. A code names
the cause: `FUNCTION_CAPACITY_EXCEEDED`, `REGISTER_CAPACITY_EXCEEDED`,
`CALL_ARGUMENT_LIMIT`, `FORMAT_LIMIT` and `LOCAL_OBJECT_LIMIT` are limits of the input size;
`BRANCH_RANGE_EXCEEDED` is a jump past 24 bits; `UNSUPPORTED_LOWERING` is reserved for a scalar or native calling convention
that WIR has no form for; `INVALID_LOWERING` is an internal invariant failure
that the caller reports as an internal error. `EMISSION_FAILED` covers a failed
scratch allocation. Tests lower the limits through `CampWirEmissionLimits`.

`long` and `ulong` arithmetic is emitted as the verified WIR scalar operations on every target; a target
without `HAS_INT64` refuses to bind the function that uses it, naming the function (Waystone
`INT64_ARITHMETIC_UNAVAILABLE`). `camp-wir` still rejects an operation whose
representation is not explicit rather than inventing an accessor or target
conversion rule. `LIFETIME_END` closes a runtime object to all subsequent
accesses; it preserves Waystone's bounded allocation accounting without treating
a raw address as a host allocation handle.

Every generated WIR instruction—including direct-call argument moves and both
conditional branch instructions—has exactly one `CampWirInstructionMap` with
its source lowering instruction, function, program counter, `SymbolId`, and
source location. A module is published only after Waystone verification and
after the map count equals the emitted instruction count.

## Debug records

`CampWirExportRow` records each logical export's source declaration, including
exported static storage and ABI tables. Module publication copies these records
into the producer's private metadata map for native-library identity checks.

An emitted `CampWirModule` keeps the Camp-private records a debugger needs, because Camp WIR carries no portable debug
lines: `CampWirSourceRow` (instruction to source position), `CampWirFunctionRow`, `CampWirVariableRow` (a parameter or local
with its Camp type, its storage as an argument index, a position among the function's local objects, or a field of the
frame a generator or async function runs on, and the
instruction where its declaration takes effect) and `CampWirFieldRow` (a declared field of a struct or class with its
Camp type and the identity the runtime knows it by). `CampWirExecutionSession` projects Waystone's break, step and pause
facilities (`addBreakpoint`, `debugStart`, `debugContinue`, `debugStep`, `copyDebugFrames`) and reads values of the current
stop (`readDebugVariable`, `readDebugBytes`, `readDebugFieldExtent`, `readDebugMemory`). Local object identities count across the whole module, while a
running frame numbers its own locals from zero: the variable rows hold the position inside the function.
`CampWirExecutionSession.replaceCode(candidate, target, issues)` loads the candidate beside the running module and asks
Waystone for a compatible replacement (the result is `OK`, `NO_CHANGE`, `RESTART_REQUIRED` with the reasons, or a refusal);
`CampWirDebugFrame.generation` and `CampWirDebugEvent.generation` name the module generation each paused frame runs.

## Source files and origins

The image records where each function, global and type was declared (`wstn-waystone/docs/wir/origins-v1.md`): the `FILES`
table holds each declaring source file once, and the `ORIGINS` table gives each entity its file and its module's name. The
caller passes `CampWirAssumptions.projectDirectory`, the logical directory of the root build file, and
`CampWirAssumptions.moduleNames`; a path is written relative to that directory with `/` separators, a source outside it
with a leading run of `../`. Logical paths never name the directory a checkout lives in, so one project built from two
checkouts gives the same bytes. An empty `projectDirectory` records neither table, and an entity with no symbol, no
document or no path has no row. Camp WIR still carries no `DEBUG_LINES`; positions stay in the Camp-private rows above.

## Module graph

`camp-syntax` → `camp-symbols` → `camp-semantics` → (`camp-expansion`) →
`camp-lowering` → `camp-wir` → Waystone WIR. `camp-target` separately owns the target
catalog. A build selects no target; after the image exists, execution resolves the host (or the target a test
names), and a persistent execution session takes ownership of it. The portable verified image remains
Camp-owned and is passed directly, with the facts of that target, to a persistent
Waystone in-memory interpreter session. Inactive guarded imports remain
portable but are excluded by Waystone before selected-host validation or
resolution. No C compiler, subprocess,
WIRS parser, or serialize/re-read loop participates in execution.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-semantics`, `camp-expansion`, `camp-lowering`, `camp-target`,
`wstn-core`, `wstn-bind`, `wstn-emit`, `wstn-materialize`, `wstn-read`,
`wstn-runtime`, `wstn-target`, `wstn-target-flat64`, and `wstn-verify`.

## C names

Given the declarations, the signature set and the type system, the name string of each function, global,
struct type and field record is the name that declaration has in the C the bootstrap compiler generates
(`camp_wir_names.camp`), so a C view of the image needs no Camp tables to spell it. A record the
compiler makes takes the name of the declaration it serves and a suffix, such as `_asyncResume`,
`_literal` or `_array`. The fields of an async frame that
receive what an `await` site delivers are `await<n>_result` and `await<n>_error`, and a frame keeps a
`sizeof`, `typenameof` or `vtableof` parameter under the parameter's name. Names are not unique: a
consumer that needs unique identifiers numbers the repeats. Without that information a record keeps a placeholder (`camp.body`, `camp.static`,
`camp.aggregate` or `camp.field`). Locals and registers have no names.

## Module loading contract (B9.3)

The contract is [`design/MODULE_LOADING_CONTRACT.md`](../../../../design/MODULE_LOADING_CONTRACT.md).
**Exports (B9.5).** `emitCampWirWithAvailability` given the signature set and the type system emits one
function export per body of kind `SOURCE` whose declaration is `public` or `export` and so is every
type that encloses it (`camp_wir_exports.camp`), under the link name `semanticWriteLinkName` spells
(`camp-semantics`, `camp_link_name.camp`; the contract's 5.1 has the spelling), with the declaration's own
availability as the condition of the export. An explicit entry body is also exported as `main`. A call
with neither argument, as in a hand-built fragment, exports nothing. **Static storage (B9.6 slice D).** A global that is the storage of a `public` or `export` static field
(`LoweringGlobalDescriptor.getStaticField`) is exported under the field's link name with the field's availability. A
global that lowering marked as imported (`getModuleImport`: the field of a project compiled apart, named by
`getProviderName`) is emitted without an initializer and with a `WIR_MODULE` global import of that name, so the
provider's storage is the only instance. **Not yet:** one `WIR_MODULE` import per distinct callee with the provider's interface
fingerprint, the module's name and the fact declarations of project flags (sections 3, 5.3 and 7).
