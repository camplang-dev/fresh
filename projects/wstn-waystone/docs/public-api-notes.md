# Waystone Public API Notes

Status: current through Segment 5 Stage 26.

All Waystone Camp source uses namespace `Wstn`. Package boundaries are expressed
through build files and source layout, not through namespace nesting. Public type
and method names must be chosen with their final exported Camp/native symbol
shape in mind.

## Stage 1 Decisions

1. Packages use hyphenated folder names such as `waystone-core`.
2. Source namespace is always `Wstn`.
3. Components are distinguished through type and function prefixes, such as
   `WirWriter`, `WirInstruction`, or `WirTypeId`.
4. Use `public` only for declarations needed downstream.
5. Use `internal` only for declarations shared across files inside a package.
6. Use no visibility modifier for file-local implementation details.
7. Do not create header-style source files. Group code by natural ownership and
   let Camp visibility generate the public interface.

## Initial `waystone-core` Surface

The first public surface is intentionally small:

- `WirOpcode`
- `WirInstruction`
- core ID newtypes such as `WirTypeId` and `WirFunctionId`
- `WirSectionKind`
- format constants needed by binary reader/writer packages
- diagnostic severity and code enums

This surface can grow during Segment 1 when a downstream package requires it.

## Stage 2 Reader/Writer Surface

Reader-facing public names:

- `WirImageView`
- `WirHeaderView`
- `WirSectionView`
- `WirRecordView`
- `WirRecordCursor`
- `WirCodeView`
- `WirReadResult`
- `readWirImage`

Writer-facing public names:

- `WirWriter`
- `WirSectionData`

The reader API is borrowed and in-memory. It does not own image bytes and does
not perform target binding. The writer API is low level and allows caller-chosen
section order, though tests and examples should use canonical section order.

Avoid generic `getValue`/`setValue` method names unless property accessor syntax
is intentionally part of the API. Current helpers use names such as `raw`,
`sectionAt`, `findSection`, `instructionAt`, and `succeeded`.

## Stage 3 Verifier Surface

Verifier public names:

- `WirVerifier`
- `WirVerifyResult`
- `WirDiagnostic`
- `WirDiagnosticList`
- `WirDiagnosticLocation`
- `WirLocationKind`
- `verifyWirImage`

Diagnostics are structured first. Formatting helpers are intentionally deferred
until the structured model has had more use. `WirDiagnosticList` currently uses
a small fixed-capacity backing store and exposes `wasTruncated()` so callers can
tell when additional diagnostics were dropped. It can grow into an allocated
list later without changing the diagnostic field shape.

## Stage 4 WIRS Surface

WIRS public names:

- `WirsParser`
- `WirsParseResult`
- `WirsAssembler`
- `WirsAssembleResult`
- `WirsDisassembler`
- `WirsDisassembleOptions`
- `WirsLabelStyle`
- `WirsSourceFile`

The WIRS library API is in-memory. The assembler accepts borrowed source text
and returns owned `.wir` bytes on success. The disassembler reads from
`WirImageView` and returns owned source text. Filesystem IO and command-line
argument parsing remain deferred to a CLI layer.

## Segment 2 Public Surface Review

Segment 2 keeps most data shapes transparent and reserves classes for stateful
builders with internal invariants.

Emitter public names:

- `WirEmitter`
- `WirEmitOptions`
- `WirEmitResult`
- `WirImportId`
- `WirExportId`
- `WirSymbolKind`
- `WirImportSource`
- `WirCallingConvention`
- `WirExportVisibility`

`WirEmitter` is a class, not a struct. It owns large fixed-capacity builder
tables, maintains current-function state, and would be an unfriendly by-value
C ABI type. Callers should allocate it as a handle and delete it when finished.
The result type remains a transparent struct with owned `.wir` bytes and
diagnostics. Construction methods use direct verbs such as `addString`,
`addPrimitiveType`, `addFunctionPrototype`, `beginFunction`, `emit`, and
`finish`. Segment 2 also exposes `addRodataBytes` as a deliberately small
single-rodata-object hook for runtime tests and early producers; richer rodata
objects and symbolic initializer APIs belong to a later emitter pass.

Stage 9 adds import/export builder verbs:

- `addNativeLibraryImport`
- `addNativeLibraryImportWithFlags`
- `addWirModuleImport`
- `addFunctionExport`

Imports and exports point at ordinary function/global ids. Stage 9 native
library imports accept `CDECL`; `SYSV`, `WIN64`, and `STDCALL` are reserved
calling convention names but diagnose as unsupported until implemented.
Stage 11 also exposes `codeOffset` and `replaceInstruction` so structured
frontends can emit forward branches and patch them after the target offset is
known.

Stage 21 adds grouped switch construction to the emitter:

- `reserveSwitch`
- `addSwitchCaseFor`

`addSwitchCase` remains available for one-record switch fixtures and old tests.
New structured producers should reserve one switch id, emit the `SWITCH`
instruction with that id, and then add every case record with
`addSwitchCaseFor`. This keeps the public surface explicit without exposing the
emitter's internal switch table layout.

## Segment 5 Stage 22 API Review

No public API renames are planned after the Stage 17 through Stage 21 review.

The C99 API remains intentionally data-oriented:

- `WirC99CompileOptions`, `WirC99ProjectOptions`, `WirC99SourceUnit`, and
  diagnostic structs are transparent Camp structs.
- Compile results own their byte buffer and expose diagnostics directly.
- The source diagnostic list remains fixed-capacity for now. Stage 28 caps
  emitted source errors at 20 before marking the list truncated.
- `renderC99Diagnostic` and `renderC99DiagnosticList` are public formatting
  helpers. The structured `WirC99SourceDiagnostic` data remains the primary API,
  but callers can use the renderer for command-line style output with
  `file:line:column`, a C99 diagnostic code, a diagnostic category, caret
  context, expected/actual text, and notes.
- `classifyC99Diagnostic` and `c99DiagnosticCategoryName` expose the Stage 28
  taxonomy: preprocessing, lexical, syntax, declaration/type, semantic
  constraint, lowering, unsupported profile, and internal.
- C99 command-line exit-code constants are part of the public source API:
  `C99_CLI_OK`, `C99_CLI_COMPILE_FAILED`, `C99_CLI_INVALID_ARGUMENTS`, and
  `C99_CLI_INTERNAL_FAILURE`.

The runtime API remains C-ABI friendly:

- `WirNativeImportResolver` is a newtype delegate callback.
- `WirRuntimeHost` is a transparent holder of callbacks and policy fields,
  not an interface that foreign callers must implement.
- `WirRuntimeModule` is a fixed struct intended to be allocated by callers that
  want persistent module state.

Stage 26 keeps native service policy inside the runtime rather than expanding
the public host callback contract. Imports whose logical library string is `c`
are first offered to built-in VM services for the current hosted-C profile:
allocation, memory/string routines, minimal formatted output, `abs`,
`setjmp`, and `longjmp`. Imports not handled by those VM services still flow to
`WirRuntimeHost.nativeImportResolver`. This preserves the ABI-friendly resolver
shape and avoids embedding host absolute paths or platform loader choices in
WIR files.

The runtime result struct now carries internal non-local-jump state used while
unwinding interpreter frames. Callers should continue to treat
`returnValue`, `trap`, `trapped`, and `succeeded()` as the stable result
surface; the longjmp fields are transparent today because Camp structs expose
fields, but they are not intended as a general host callback protocol.

The C99 header overlay in `include/waystone-c99` is part of the public source
profile. It currently models `errno` as an ordinary single-image global and
configures `assert(expr)` as a no-op for corpus-oriented builds.

The emitter remains a class/handle because it owns large mutable builder state.
The new grouped-switch methods are deliberately plain verbs and avoid property
accessor names.

Target and binder public names:

- `WirTarget`
- `makeWirFlat64Target`
- `makeWirAvrTarget`
- `WirAddressSpace`
- `WirPointerFlavor`
- `WirPlacementClass`
- `WirBindOptions`
- `WirBinder`
- `WirBindResult`
- `WirBoundModule`
- `WirBoundType`
- `WirBoundField`
- `WirBoundConst`
- `WirBoundImport`
- `bindWirImage`
- `findBoundType`
- `findBoundImport`
- `boundTypeSize`
- `boundTypeAlignment`
- `boundFieldOffset`
- `boundConstValue`

`WirBoundModule` is transparent target-derived data. It intentionally does not
store a borrowed `WirImageView`; runtime APIs take the immutable image and a
`WirBoundModule*` separately. This keeps ownership obvious, avoids hiding
pointer lifetimes inside a by-value result, and avoids copying a large bound
module across the C ABI.

Stage 13 makes `WirTarget` target-neutral rather than flat64-shaped while
keeping the by-value descriptor compact for the C ABI. It records primitive C
integer sizes, pointer size/alignment, endian mode, and capability flags.
Helper functions expose default/rodata address spaces, placement classes,
program-address support, and whether the current interpreter can execute the
target's pointer model. `makeWirFlat64Target` preserves the existing flat data
model. `makeWirAvrTarget` describes the first non-flat proof target:

- name: `wstn-avr-harvard`;
- `c_int` is 2 bytes, `c_long` is 4 bytes;
- ordinary data pointers are 2-byte data-space pointers;
- rodata uses program/flash address space and `PROGRAM_RODATA` placement;
- interpreter execution currently reports `RUNTIME_UNSUPPORTED_INSTRUCTION`
  rather than pretending program-space pointers are flat addresses.

`WirEmitter.addPointerTypeInAddressSpace` is the Stage 13 pointer API for
frontends and WIRS. The compact WIRS spelling for the selected non-flat pointer
subset is `ptr.program c_char`. C99 target-specific spelling remains deferred.
Recorded function parameter types are still not part of the current fixed
function-record subset, so WIRS can round-trip this spelling for recorded return
types but still prints placeholder parameter types during disassembly.

Stage 9 native import binding stores logical library and entry names in fixed
buffers on `WirBoundImport`. This keeps the bound module self-contained enough
for runtime dispatch while avoiding heap ownership in the binder result.

Runtime public names:

- `WirRuntimeOptions`
- `WirRuntimeTrap`
- `WirRuntimeResult`
- `WirNativeImportCall`
- `WirNativeImportResolver`
- `WirRuntimeHost`
- `WirRuntimeDebugStopReason`
- `WirRuntimeProfile`
- `WirRuntimeDebugOptions`
- `WirRuntimeDebugResult`
- `WirRuntimeFunction`
- `WirRuntimeCallsite`
- `WirRuntimeSwitchCase`
- `WirRuntimeDebugLine`
- `WirRuntimeObject`
- `WirRuntimeContext`
- `WirRuntimeModule`
- `WirRuntimeLoadResult`
- `WirRuntime`
- `runWirImage`
- `runWirImageWithHost`
- `loadWirRuntimeModule`
- `runWirRuntimeModule`
- `runWirRuntimeModuleWithHost`
- `debugWirRuntimeModule`
- `setWirRuntimeBreakpoint`
- `clearWirRuntimeBreakpoint`
- `enableWirRuntimeChecks`
- `replaceWirRuntimeFunction`
- `getWirRuntimeProfile`
- `getWirRuntimeStackDepth`
- `getWirRuntimeStackFrame`
- `inspectWirRuntimeGlobal`
- `findWirRuntimeSourceLine`
- `findWirDebugLine`

The runtime result/trap API is structured and boring: successful execution has
`trapped == false`, and runtime/binder/read failures set a diagnostic code plus
function-relative PC/debug-line fields where available. `WirRuntime.run` takes
`WirImageView` and `WirBoundModule` separately. Segment 2 runtime object support
uses an internal fixed flat64 byte-object store sufficient for globals, rodata,
locals, field access, raw memory operations, and aggregate call/return tests;
persistent module-instance state is still Segment 3 work.

Stage 9 adds `WirRuntime.runWithHost` and `runWirImageWithHost` for native
imports. `WirNativeImportResolver` is a nominal delegate newtype, not an
interface/class implementation contract and not a `fn` plus explicit context.
The resolver receives `WirNativeImportCall`, which carries logical library and
entry names, `cdecl`, import flags, up to eight scalar arguments, and a scalar
return slot. Stage 11 defines `WIR_IMPORT_FLAG_VARIADIC`; native variadic
imports are represented as ordinary imports with that flag set and fixed
argument count stored on the function record. The existing import-free runtime
APIs remain valid and report
`UNRESOLVED_IMPORT` if imported code is called without a host.

Stage 16 adds `WirRuntimeModule` as the persistent loaded-module API. It keeps
the borrowed immutable image view separate from mutable runtime state, owns the
bound module, persistent globals/rodata/object arena, and precomputed caches for
functions, callsites, switches, and debug lines. The old `runWirImage` and
`runWirImageWithHost` convenience APIs remain available and continue to create a
temporary runtime context per call.

`runWirRuntimeModule` and `runWirRuntimeModuleWithHost` execute against the
persistent module state, so globals survive multiple calls. Debug execution uses
`debugWirRuntimeModule`, `WirRuntimeDebugOptions`, and
`WirRuntimeDebugResult`; stepping and breakpoints stop through side tables
without rewriting canonical instruction bytes. Stack inspection is exposed
through `getWirRuntimeStackDepth` and `getWirRuntimeStackFrame` after traps.
`findWirRuntimeSourceLine` uses the loaded debug-line cache, and
`inspectWirRuntimeGlobal` exposes selected scalar global reads.

`enableWirRuntimeChecks` turns on selected checked behavior. Checked register
initialization traps on selected uninitialized reads, and checked memory mode
uses the object table's bounds and immutable-object checks as the current shadow
model. `replaceWirRuntimeFunction` updates an interpreted stable function slot
to another already-bound function version in the same image; active trapped
frames keep their recorded function identities for inspection. `getWirRuntimeProfile`
returns lightweight counters for executed instructions and cached lookup use.

CLI public names:

- `WirCliCommand`
- `WirCliOptions`
- `WirCliResult`
- `parseWirCliArgs`
- `disposeWirCliOptions`
- `runWirCliArgs`
- `runWirCliArgsWithHost`

The CLI layer uses `ext-argparser`. `parseWirCliArgs` returns owned `string`
fields for input and output paths; callers that only parse must call
`disposeWirCliOptions`.

Current command surface:

```text
waystone run [--entry FUNCTION] file
waystone verify file
waystone assemble -o FILE file
waystone disassemble -o FILE file
waystone package-exe -o FILE file
waystone package-lib -o FILE file
waystone-c99 compile -o FILE file
waystone-aot emit-c -o FILE file
waystone-aot emit-asm -o FILE file
```

`runWirCliArgs` uses the import-free runtime convenience path.
`runWirCliArgsWithHost` accepts an explicit `WirRuntimeHost` and is the path used
by the `waystone` executable when native import resolution is needed. The first
executable wrapper lives in `src/waystone` and builds into ignored `bin/`
artifacts. Stage 9 intentionally keeps filesystem IO, command parsing, and the
small dynamic smoke-test resolver in the executable/CLI layer rather than in the
runtime core. When `--entry` is omitted, the CLI resolves a function named
`main`; if no such function can be found, it falls back to function id 1.

The executable host currently supports logical library `"c"` through a tiny
dynamic raw-scalar thunk catalog: `cdecl` only, up to eight integer/pointer-class
arguments, and a raw scalar return slot. This is sufficient for early imports
such as `getpid()` and `labs(c_long)`, but it is not a full native ABI layer.
The library/runtime resolver path can observe and handle native variadic import
flags; the generic executable does not yet implement a libc-aware `printf`
bridge because WIR rodata addresses are runtime addresses, not native `char*`
pointers. Floats, structs, struct returns, type-preserving callsite metadata,
and general ABI-aware native variadic thunking remain later work.

Stage 12 adds two thin executable wrappers. `src/waystone-c99-cli` builds the
`waystone-c99` executable and routes `compile -o out.wir input.c` through the
in-memory `compileC99ToWir` API. `src/waystone-aot-cli` builds the
`waystone-aot` executable and routes `emit-c -o out.c input.wir` and
`emit-asm -o out.asm input.wir` through the prototype AOT APIs. These wrappers
currently use fixed-form argument parsing rather than the shared `waystone-cli`
parser; their command surface is small and intentionally stable enough for
smoke testing.

C99 producer public names:

- `WirC99CompileOptions`
- `WirC99CompileResult`
- `WirC99SourceUnit`
- `WirC99Text`
- `WirC99ProjectOptions`
- `WirC99SourceRange`
- `WirC99SourceDiagnostic`
- `WirC99SourceDiagnosticList`
- `compileC99ToWir`
- `compileC99SourcesToWir`

The C99 producer API is deliberately in-memory. It returns owned `.wir` bytes
and diagnostics, and it emits through `WirEmitter`; it does not hand-pack binary
sections. The Segment 2 subset accepts simple `int` globals, simple `struct`
declarations with `int` fields, no-parameter `int` functions, and no-argument
direct function calls. Stage 9 adds a narrow `extern int name(...);`
declaration subset that emits ordinary `cdecl` native import records against
logical library `"c"` and callsite-aware `CALL.D` instructions for calls to
those prototypes. Supported prototype parameters are currently `int`, `char*`,
and `const char*`; the string pointer forms are accepted so simple C runtime
calls can receive string literal addresses. The Stage 9 expression subset
includes `int` function parameters, calls with up to eight scalar/pointer
arguments, parameter references, signed integer literals, register-backed `int`
locals, default-zero local declarations, initialized local declarations, simple
assignments, and string literals emitted into one rodata blob. Arguments are
currently lowered into the runtime's raw `r0..` call window. Richer declarators,
addressable locals, pointer operations, VM varargs, and bit-fields are carried
forward into the C99-focused follow-up stages.

Stage 10 keeps the same public API but substantially strengthens the internal
frontend. The supported subset now has comment-aware token helpers, a small
frontend type model for scalar integer ranks, qualifiers, pointers, arrays,
function types, structs, enums, typedef names, and recognized unsupported unions.
Declarators cover objects, functions, prototypes, pointers, arrays, and
typedefs. File/function/block symbols are tracked well enough for typedefs, enum
constants, globals, parameters, and block-scoped locals. Scalar globals can be
used in expressions, array globals and local arrays lower to WIR array/local
object records with zero/default initialization, string-literal array
initializers preserve the string bytes in rodata, and integer constants,
initializer-list syntax, enum constants, and `sizeof(type)` are accepted in the
supported constant subset. Unsupported bit-fields and unions produce
`C99_SEMANTIC_ERROR` instead of generic syntax failures.

Stage 11 keeps the same public API and expands the implemented executable
subset. The frontend now lowers `if/else`, `while`, `do/while`, `for`, `break`,
`continue`, comparison operators, logical operators, bitwise operators, shifts,
division/remainder, unary negation/not, conditional expressions, compound
assignment, prefix/postfix increments, native variadic extern declarations,
array indexing, and selected array element assignments. It uses a high scratch
register window for expression lowering so local registers are not clobbered
while compiling loop and checksum-style code. Native variadic C declarations
such as `extern int printf(const char*, ...);` emit ordinary `"c"` native
import records with `WIR_IMPORT_FLAG_VARIADIC`.

Still unsupported in the C99 frontend: `switch`, full pointer lvalue
assignment, struct/union member access in expressions, struct/union copies,
volatile access descriptors, VM-level `va_*`, bit-fields, floating-point calls,
and a real C preprocessor/header model.

Segment 5 Stage 17 adds `WirC99SourceDiagnosticList` beside the existing shared
`WirDiagnosticList` in `WirC99CompileResult`. The shared diagnostic list remains
the compatibility path used by existing verifier/emitter/runtime consumers.
The C99 source diagnostic list is the frontend-specific public baseline for
actionable compilation diagnostics: stable code, severity, single-source range,
and borrowed expected/actual/note text. Stage 17 intentionally keeps rendered
diagnostic text out of the public API; Stage 28 will decide the final rendering
surface after preprocessing, include stacks, macro expansion notes, and recovery
exist.

Stage 18 keeps `compileC99ToWir` as the single-source convenience API and adds
`compileC99SourcesToWir` for source-unit/project compilation. The project API
accepts transparent `WirC99SourceUnit` values and `WirC99ProjectOptions` with
wrapped text slices for include roots, `-D` definitions, and `-U` undefinitions.
The `WirC99Text` wrapper is intentional because Camp does not support arrays of
expanded `const char[]` values directly, and the wrapper is a clearer C ABI
shape anyway.

The Stage 18 preprocessor is not a standalone public API. It is an internal
layer used by C99 compilation. It supports line splicing, logical line joining
for open parentheses, quoted and angle includes through logical source units and
include roots, object-like/function-like/variadic macros, basic stringification
and token pasting, conditional directives, `#line`, `#error`, and ignored
unsupported pragmas as warnings. Rendered CLI diagnostics now include the first
source diagnostic line/column and expected/actual/note fields, but the final
rendering API remains Stage 28 work.

Stage 19 keeps the `compileC99SourcesToWir` project API and makes it the
multi-translation-unit entry point. Source units still compile as one merged WIR
image after preprocessing; the frontend now tracks file-scope functions,
globals, typedefs, and enum constants in growable `List<T>` symbol tables
instead of fixed prototype arrays. Function declarations distinguish unresolved
extern/native imports from definitions, so a later definition of an `extern`
prototype does not also emit a native import.

Stage 19 adds one public emitter method and one binary-format section:

- `WirEmitter.setFunctionSignature`
- `FUNCTION_SIGNATURES`

`setFunctionSignature` copies return type, parameter type ids, parameter count,
and signature flags into emitter-owned metadata. `FUNCTION_SIGNATURES` records
are keyed by function id and are preferred by verifier and binder when present;
older WIR fixtures that only have `FUNCTIONS` records still bind through the
legacy return-type/parameter-count fields. `WirBoundImport` now exposes copied
parameter type ids for native import dispatch and later package/stub decisions.

Stage 20 does not add new public C99 compile entry points. It strengthens the
existing producer/runtime behavior behind those APIs: expression results carry
frontend type facts internally, casts use the flat64 scalar/pointer
reinterpretation policy, `sizeof(type)` and `_Alignof(type)` lower through the
constant path, and pointer arithmetic scales by pointee size before emitting
ordinary WIR arithmetic over flat64 runtime addresses.

The runtime now treats invalid indirect `LOAD` addresses as traps through the
same object-range machinery already used for stores. This makes checked pointer
fixtures actionable while preserving the existing `WirRuntimeResult` and
`WirRuntimeTrap` surface.

AOT public names:

- `WirAotOptions`
- `WirAotAssemblySyntax`
- `WirAotBridgeKind`
- `WirAotBridgeDescriptor`
- `WirAotX64Options`
- `WirAotResult`
- `compileWirToNativeC`
- `compileWirToX64Assembly`

The Stage 12 AOT API is deliberately honest and narrow. It reads, verifies, and
binds `.wir` bytes, then emits deterministic C source for a scalar subset:
register setup, integer arithmetic/comparison/branches, internal direct calls,
fixed scalar native imports as C `extern int64_t` references, and scalar
returns. It does not assume Waystone call-base registers are native ABI
registers; generated calls are ordinary C calls based on callee/callsite
metadata. Unsupported opcodes or signatures produce diagnostics rather than
silently generating misleading native code.

Stage 14 adds deterministic textual x64 assembly output through
`compileWirToX64Assembly`. The current syntax is `NASM_INTEL`; the first target
contract is flat64 with 8-byte little-endian data pointers. The backend builds a
small function/label discovery pass, lowers WIR registers to fixed stack slots,
runs a conservative no-op move elimination pass, and emits scalar integer
arithmetic, comparisons, branches, switches, direct WIR calls, returns, and
native import calls.

Native import lowering uses callsite metadata for the source WIR argument
window, then maps up to six scalar arguments into the selected x64 register
sequence. Imported scalar functions are emitted as external symbols. Unsupported
native signatures, variadic imports, non-`cdecl` imports, and non-flat targets
produce diagnostics rather than partial code.

`WirAotBridgeDescriptor` is the public semantic shape for native boundary
metadata. Stage 14 uses it for native import validation and reserves bridge
kinds for WIR calls, export wrappers, callback entries, and runtime dispatch
bridges. It is intentionally not a serialized binary record yet; the current
`.wir` file continues to store canonical import/export/callsite facts while AOT
derives bridge descriptors during binding/lowering.

Packaging public names:

- `WirPackageArtifactKind`
- `WirCallbackTrapPolicy`
- `WirCallbackCatalogOptions`
- `WirPackageOptions`
- `WirPackageResult`
- `defaultWirCallbackCatalog`
- `defaultWirPackageOptions`
- `packageWirImage`
- `validateWirRunCallbackCatalog`

Stage 27 expands `src/waystone-pack` into the first usable packaging boundary.
It reads, verifies, and binds `.wir` bytes, validates exported function and
startup shapes against a fixed callback catalog, and emits owned text artifacts
for executable and shared-library package paths. `INTERPRETED_EXECUTABLE` emits
a self-contained C launcher that embeds the WIR image, includes a compact
interpreter runtime, discovers `main`, supports `int main(void)` and
`int main(int argc, char **argv)`, and maps the interpreted result to the native
process exit code.

`SHARED_LIBRARY` emits self-contained C export stubs and a generated C header.
Export stubs currently cover integer, pointer/string, and floating scalar
parameters/results in the supported callback catalog. The generated header
declares exported symbols and `WstnWaystoneLastError`, which reports traps that
cross an export stub. Aggregate exports remain rejected until the public package
ABI has stable aggregate layout/classification names that can be represented
honestly to C callers.

The `waystone package-exe` and `waystone package-lib` CLI modes write generated
C source plus a `.manifest` sidecar; shared-library packages also write a
matching `.h` sidecar. The ignored `tools/package-native.sh` helper, symlinked
as `bin/waystone-package-native` by `tools/build-deliverables.sh`, compiles
those generated sources into platform-native executable or shared-library
artifacts using `CC` or `cc`.

The default callback catalog is scalar and conservative: `cdecl`, integer and
pointer return classes, up to eight parameters, no floating-point parameters,
and no aggregate parameters/returns. `waystone run` uses the same catalog
validation before executing an image, so exported callback shapes unsupported by
the selected interpreter artifact fail before execution. Callback traps do not
throw through native frames; the default policy is `STORE_LAST_ERROR`, and
`ABORT` emits native stubs that abort after a trapped interpreted call.

Shared library build:

- `src/waystone-lib/waystone-lib.campbuild`
- artifact name `waystone`
- excludes `waystone-c99`
- includes core/read/write/verify/WIRS/emitter/flat64/AVR/bind/runtime/CLI/AOT
  and package public surfaces that are currently ready
- exposes `waystoneLibraryApiVersion` as a small exported presence check

C ABI review notes:

- Public structs are simple data with no accessor-only ceremony.
- Large mutable builders are handles/classes.
- Owned arrays and strings are explicit result fields; disposal expectations
  are documented where ownership crosses a call.
- Public names retain the `WstnWir...` prefix shape and avoid generic
  `getValue`/`setValue` naming.
