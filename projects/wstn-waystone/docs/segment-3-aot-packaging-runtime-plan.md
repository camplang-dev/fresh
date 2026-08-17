# Waystone Segment 3 Plan: Imports, C99 Hardening, Non-Flat Target, AOT, Packaging, and Advanced Runtime

Status: active living plan, tightened after Segment 2 source review.

This segment moves Waystone from a self-contained flat64 interpreter prototype
to a system that can interact with outside code, compile more meaningful C99,
prove one non-flat target, and start native output. The first priority is
imports and exports. A useful C runtime cannot exist without binding external
symbols, and WIRS should make that easy: declare the dynamic library, entry
point, and signature, then call the function normally. Runtime and AOT layers
own platform-specific loading, thunking, relocation, and linker details.

This segment still does not include a direct Camp-to-WIR backend. That belongs
to a future phase 13 or later, likely as part of Camp becoming self-compiling.
Until then, Camp can target WIR indirectly by emitting C99 that a C99-to-WIR
frontend can compile.

## Specification Anchors

- Section 2.4, native-quality AOT outcomes.
- Section 2.5, support modern, legacy, and embedded C targets.
- Section 2.7, debugging and replaceable functions.
- Sections 11 and 12, memory model and target-defined semantic extensions.
- Section 13, functions, symbols, replacement, imports, and exports.
- Section 18, mutable module-instance state.
- Section 30.10 and 30.11, variadic calls and setjmp/longjmp.
- Section 33.1, loader/binder sequence including import resolution.
- Sections 34 and 35, debugger implementation and hot replacement.
- Section 36, interpreter performance guidance.
- Section 37, runtime safety and sandboxing.
- Section 38, AOT compiler architecture.
- Sections 39 through 43, native/non-flat lowering examples.
- Section 45, front-end producer guidance.
- Section 46, target package interface.
- Section 51.2 through 51.5, AOT proof, debugging/checked runtime, non-flat target, and performance refinement.
- Section 52, conformance checklists.

## Current Source Baseline

Segment 2 left the source tree in this shape:

- `waystone-core` defines format constants, section kinds, ID newtypes,
  diagnostics, opcodes, primitive/type/constant enums, and fixed record sizes
  for the current subset.
- `waystone-read`, `waystone-write`, and `waystone-verify` operate on immutable
  in-memory `.wir` images. The writer allows any section order, while emitter
  tests/examples should use canonical order.
- `waystone-wirs` currently assembles/disassembles a small single-function
  instruction subset. It does not yet understand named modules, types,
  imports, exports, rodata, globals, descriptors, or multiple functions.
- `waystone-emit` is the main producer-facing builder. `WirEmitter` is a class
  with fixed internal tables. Its current public API can build strings, basic
  types, fields, constants, globals, one rodata object, function prototypes,
  local objects, callsites, switches, debug lines, and code.
- `waystone-bind` produces a transparent `WirBoundModule` with fixed tables for
  types, fields, and constants. It currently does not store the source
  `WirImageView`, import bindings, function slots, global slots, switch tables,
  or persistent runtime state.
- `waystone-runtime` interprets a bound image directly. Runtime context,
  globals, rodata, objects, and call stack state are currently allocated for
  each `WirRuntime.run` call. `CALL.D` resolves only same-image interpreted
  functions by `WirFunctionId`.
- `waystone-c99` is deliberately tiny: simple `int` globals, simple structs
  with `int` fields, no-parameter `int` functions, integer arithmetic,
  single-statement `if`, returns, and no-argument direct function calls.
- `waystone-cli` is a library-style CLI surface using `ext-argparser`, with
  commands for `run`, `verify`, `assemble`, and `disassemble`.
- `waystone` is a thin executable wrapper over `waystone-cli`. It builds into
  ignored `bin/` artifacts and currently includes a small dynamic resolver for
  logical library `"c"` and zero-argument `cdecl int()` imports so command-line
  native import binding can be smoke-tested before general ABI thunking lands.

These facts should drive Segment 3. Do not design as though Waystone already has
a general linker, function type system, import resolver, persistent runtime
module object, or complete WIRS syntax.

## Segment Outcomes

At the end of Segment 3:

- Import/export records exist in the binary subset and are supported by reader,
  writer, verifier, emitter, WIRS, binder/runtime, and documentation.
- WIRS can declare native dynamic-library imports with library name, entry point,
  and signature, then call them as ordinary functions.
- The runtime can bind and call selected native scalar/pointer imports through
  typed thunks.
- WIR-to-WIR imports/exports have a stable first schema and manual binding path,
  even if automatic dependency discovery is deferred.
- Native callbacks into interpreted WIR are specified around callback signature
  descriptors and ABI thunk capabilities. Plain `waystone run` uses a
  build-time fixed thunk catalog; packaged interpreter artifacts and AOT output
  generate or include only the callback shapes they need.
- The C99 producer supports a practical subset large enough for meaningful real
  C library slices.
- Full VM-level varargs support exists, and native variadic imports are handled
  through ABI-aware thunk policy rather than raw host `va_list` reuse.
- One AVR-like non-flat target proves address-space, pointer-flavour,
  placement, conversion, and access semantics that flat64 cannot test.
- A prototype x64 AOT package emits assembly text for a selected scalar subset
  and preserves Stage 9 import records as native symbols or linker stubs.
- Packaging tools can attach WIR to startup stubs and begin shared-library
  export stub work.
- A `waystone` executable is available for the functionality implemented so far:
  at minimum assemble `.wirs`, disassemble `.wir`, verify `.wir`, and execute
  `.wir`.
- A `waystone-c99` executable is available for compiling the supported C subset
  to `.wir`.
- A `waystone` shared library is available for the non-C99 public APIs,
  including emitter, reader, writer, verifier, binder, runtime, WIRS, target,
  and AOT surfaces that are ready to expose.
- A `waystone-aot` executable is available for producing a native image,
  executable or shared library, from `.wir` for the supported AOT subset.
- A local build script/process places these deliverables into an ignored
  repository `bin/` directory so the tools can be added to `PATH` easily.
- Runtime diagnostics, debugging hooks, profiling, and performance behavior are
  materially stronger than the Segment 2 interpreter.
- Runtime module-instance state, bound metadata caches, and hot-path lookup
  structures are designed for larger C-produced programs.
- Large-module writer/emitter behavior is measured and either optimized or
  documented as acceptable for the next segment.
- Hot replacement and checked memory shadowing are implemented only if the
  earlier Segment 3 work leaves enough room; otherwise they are precisely scoped
  for the next segment.
- Direct Camp-to-WIR remains explicitly deferred to a future phase 13+.

## Overall Checklist

- [ ] Stage 9 completed: imports/exports, C99 hardening, full varargs, and larger C corpus.
- [ ] Stage 10 completed: AVR-like non-flat target and extension binding.
- [ ] Stage 11 completed: prototype x64 AOT compiler.
- [ ] Stage 12 completed: packaging, advanced runtime, performance, and stabilization.
- [ ] Segment 3 absorbs runtime/emitter architecture items promoted from the Segment 2 post-review backlog.
- [x] Segment 3 public APIs reviewed and documented in `docs/public-api-notes.md`.
- [x] Segment 3 command-line surfaces reviewed and documented.
- [x] Segment 3 binary subset documented in `docs/binary-format-notes.md`.
- [ ] End-of-segment deliverables exist in ignored `bin/`: `waystone`,
  `waystone-c99`, `waystone-aot`, and the `waystone` shared library.
- [ ] All Segment 3 tests pass with `../dev/bin/campc`.
- [ ] No unresolved Segment 3 compiler workarounds remain, or each remaining workaround is documented here and in `../dev/tests/OutstandingBugs.md`.
- [ ] Segment 3 plan frozen after completion.

## Standing Segment Rules

- Do not begin a stage until design decisions are answered.
- Public API surfaces and command-line APIs must be discussed before
  implementation. Update `docs/public-api-notes.md` with the agreed shape.
- Keep tests colocated with each package. Top-level integration tests should stay
  minimal and cross-layer.
- Use `../dev/bin/campc`.
- Use targeted package tests while iterating and a full package suite before
  signing off a stage.
- Do not introduce a direct Camp compiler dependency on Waystone.
- Do not introduce a direct Camp-to-WIR backend in this segment.
- Use existing external C compilers as optional oracles, not as the primary WIR
  producer.
- Make regular commits after coherent increments pass relevant tests.
- Follow the compiler bug protocol from `AGENTS.md`.
- Do not commit machine-identifying paths or details.

Practical full suite command:

```sh
for build in \
  src/waystone-core/waystone-core.campbuild \
  src/waystone-read/waystone-read.campbuild \
  src/waystone-write/waystone-write.campbuild \
  src/waystone-verify/waystone-verify.campbuild \
  src/waystone-wirs/waystone-wirs.campbuild \
  src/waystone-emit/waystone-emit.campbuild \
  src/waystone-bind/waystone-bind.campbuild \
  src/waystone-target-flat64/waystone-target-flat64.campbuild \
  src/waystone-runtime/waystone-runtime.campbuild \
  src/waystone-c99/waystone-c99.campbuild \
  src/waystone-cli/waystone-cli.campbuild
do
  ../dev/bin/campc test "$build" || exit 1
done
```

## Expected Package Additions

- Stage 10 adds `src/waystone-target-avr`.
- Stage 11 adds `src/waystone-aot`.
- Stage 12 adds `src/waystone-pack` unless packaging clearly belongs inside
  `waystone-cli` after API review.
- Stage 12 adds tracked build tooling, likely under `tools/` or `scripts/`, for
  producing the ignored `bin/` deliverables.
- Do not add a separate linker package in Stage 9 unless WIR-to-WIR binding
  needs independent ownership. Prefer extending `waystone-bind`,
  `waystone-runtime`, and `waystone-cli` first.

## Stage 9: Imports/Exports, C99 Hardening, Full Varargs, and Larger Corpus

### Implementation

Stage 9 starts with symbol binding, not the C frontend. Implement enough
import/export machinery that WIRS fixtures can call host symbols, then make C99
use that same path for runtime/library calls. Avoid creating a separate import
mechanism for C99.

Implementation order:

1. Document the proposed binary and public API shape.
  - Update `docs/binary-format-notes.md` with the Stage 9 import/export subset.
  - Update `docs/public-api-notes.md` with the proposed public names before
    coding.
  - Decide the exact WIRS import/export spelling before code changes.
2. Add core vocabulary.
  - Add `WirImportId` and `WirExportId` newtypes.
  - Add fixed record-size constants for the Stage 9 import/export subset.
  - Add enums for import kind, import source, export kind, linkage/visibility,
    and native calling convention/calling class where needed.
  - Treat `IMPORTS` and `EXPORTS` as real known sections rather than reserved
    placeholders.
3. Define the minimal import/export record schema.
  - Imported functions use an ordinary `WirFunctionId` stable slot.
  - Exported functions expose an ordinary `WirFunctionId` stable slot.
  - Native-library imports store library name string id, entry-point string id,
    function id, calling convention/class, and flags.
  - WIR-to-WIR imports store logical module name string id, exported symbol name
    string id, function/global id, and flags.
  - The canonical image stores declared names and semantic requirements, never
    resolved host paths, loaded handles, or raw host pointers.
  - Function return type and parameter count continue to live on the function
    record for Stage 9. Argument type details come from callsite/register type
    metadata until a richer function type table is needed.
  - Callback/export records must preserve enough signature and calling-class
    information for a runtime, package tool, or AOT compiler to decide whether a
    native callback entry point can be supplied.
4. Make `CALL.D` callsite-aware.
  - Keep operand `A` as destination register and operand `B` as function id.
  - Use operand `C` as optional callsite id for Stage 9+ calls.
  - Calls with `C == 0` keep the Segment 2 behavior for simple internal calls.
  - Runtime/native imports should require `C != 0` so argument register base,
    argument count, and return type are known.
5. Extend `waystone-emit`.
  - Add import/export builder records without exposing fixed-table internals.
  - Add direct verbs such as `addNativeLibraryImport`,
    `addWirModuleImport`, and `addFunctionExport` unless API review selects
    better names.
  - Keep `WirEmitter` as a class.
  - Keep result structs transparent and owned-byte ownership explicit.
  - Preserve canonical emitter order with imports/exports before debug/code
    unless binary-format review selects a different canonical order.
6. Extend reader/verifier.
  - Validate fixed record sizes and section entry counts.
  - Validate import/export string references, function/global references, and
    unsupported flag/calling-class values.
  - Allow imported function prototypes to have no code body.
  - Continue requiring non-import implemented functions to have valid code
    ranges and terminators.
  - Diagnose direct calls to missing functions/imports and native imports that
    lack callsite metadata.
7. Extend binder/runtime around an explicit module instance.
  - Add bound import/function-slot tables to `WirBoundModule` or a new runtime
    module class after API review.
  - Introduce a runtime host/module API before adding dynamic loading. The
    Segment 2 convenience `runWirImage` wrapper may stay, but it should call the
    new path internally when imports are present.
  - Use an ergonomic host/module object for ordinary Camp callers and CLI code.
    Custom import resolution is supplied through a nominal `newtype delegate`
    resolver, not a class-override pattern and not a plain `fn` plus explicit
    context pointer. Review exact delegate/lifetime/export syntax in Camp docs
    before implementation.
  - Keep immutable image bytes separate from mutable bound/runtime state.
  - Bind imports before execution and report binding diagnostics for missing
    libraries, missing symbols, unsupported signatures, and unsupported calling
    classes. Stage 9 uses bind/load diagnostics for unresolved imports;
    delayed runtime traps may be added later when lazy binding is useful.
  - For Stage 9, implement typed native thunks for scalar integer and pointer
    arguments/returns first. Struct returns, callbacks, floating-point, and
    generic variadic native calls come after the scalar path is correct.
  - Record the callback capability model even if full callback execution lands
    in Stage 12: supported calling conventions, maximum parameter count,
    supported parameter/return classes, and unsupported-shape diagnostics.
8. Extend `waystone-cli` and add the first `waystone` executable.
  - Keep the CLI thin: filesystem IO, argument parsing, import search policy,
    exit codes.
  - Implement the reviewed Stage 9 command surface:
    `run [--entry FUNCTION] file`, `verify file`,
    `assemble -o FILE file`, and `disassemble -o FILE file`.
  - Keep the executable wrapper in `src/waystone`; keep the library CLI in
    `src/waystone-cli` so tests can exercise command behavior without owning
    the process entry point.
  - Add runtime import options only after command-line API review.
  - Use a minimal dynamic resolver only for smoke-testable development platform
    imports until general ABI thunking and remapping policy land.
9. Expand WIRS.
  - Move beyond the current single-function subset.
  - Add named functions, prototypes, basic type spelling, call syntax,
    import/export directives, simple rodata strings, and deterministic
    disassembly for the new constructs.
  - Keep MASM-leaning directive syntax. Do not use S-expression-like records.
  - Round-trip import/export fixtures through assemble/disassemble/assemble.
10. Harden C99 on top of imports.
  - Accept preprocessed input for real corpus tests during Stage 9.
  - Add `extern` declarations and simple prototype parsing.
  - Map selected known C library functions to ordinary import records, not
    runtime-only intrinsics.
  - Expand declarators, pointers, arrays, local variables, parameters, calls
    with arguments, assignments, comparisons, loops, and translation-unit
    linkage before attempting larger slices.
  - Add integer constant expressions, enums, initializer lists/designated
    initializers, and bit-fields as needed by the selected corpus.
11. Implement VM-level varargs.
  - Represent variadic callsite actual types in WIR metadata.
  - Implement `va_start`, `va_arg`, `va_copy`, and `va_end` as semantic
    intrinsics/runtime operations over a VM varargs area.
  - Native variadic imports must use ABI-aware thunks. Do not pass the VM
    varargs area as if it were a native `va_list`.
12. Specify interpreted callback/export behavior.
  - Native callbacks into interpreted WIR require native entry stubs whose
    signatures match the callback ABI exactly. A universal `void*`-parameter
    thunk is not valid.
  - Camp does not provide naked functions. The thunk catalog is therefore not
    pure Camp source: implement the ABI edge as generated or handwritten native
    C/assembly helper sources compiled into the interpreter/package artifact,
    with ordinary Camp code owning the runtime dispatcher, module state, and
    signature metadata behind that edge.
  - The generic interpreter deliverable uses a build-time fixed thunk catalog
    for impromptu `waystone run` scenarios. The catalog should be configurable
    when building the interpreter artifact: maximum parameter count, supported
    parameter/return classes, and supported calling conventions.
  - A catalog covering common scalar/pointer/floating callback signatures up to
    roughly eight parameters is the expected starting point if size remains
    reasonable.
  - Binding/loading/package validation must reject callback shapes that the
    selected runtime artifact cannot support.
  - When Waystone generates an artifact for a specific WIR image, such as an
    interpreted executable/shared-library stub or AOT native output, generate or
    include only the callback thunks required by that image.
  - If a raw function pointer is passed to native code in a way that hides the
    required signature/calling convention from the runtime or package tool, that
    use must be rejected at build/bind time unless the selected artifact's
    generic catalog covers it.
13. Add corpus and differential tests.
  - Start with small defined C programs and WIRS import fixtures.
  - Then add a zlib checksum-oriented slice as the first real-C corpus target.
  - Use an external C compiler only as an optional behavioral oracle.
  - Prefer exact runtime behavior for defined programs. Undefined behavior tests
    belong to checked-runtime diagnostics later.

Proposed WIRS shape for API review:

```asm
library libc = "c"
extern puts : cdecl (ptr c_char) -> c_int = libc."puts"
export main

function main returns c_int registers 4 params 0
    addr.rodata r0, hello
    call r1, puts(r0)
    ldi16 r0, 0
    ret r0
end

rodata hello bytes "hello", 0
```

The `library` directive stores a producer-supplied logical/library string. The
runtime host may remap that string through policy. `extern` uses a formal
declaration style: local WIRS name, calling convention, signature, and optional
native binding. Stage 9 accepts `cdecl`; other calling convention names may be
reserved and diagnosed as unsupported until implemented. Exports omit explicit
native names until C99 or packaging work requires them.

### Completion Criteria

- [x] `docs/binary-format-notes.md` documents the Stage 9 import/export subset.
- [x] `docs/public-api-notes.md` documents the Stage 9 public APIs before implementation.
- [x] Import/export core IDs, enums, and record-size constants exist.
- [x] Import/export binary records are emitted and read for the selected subset.
- [x] Reader, writer, verifier, emitter, and WIRS support the selected import/export subset.
- [x] `CALL.D` callsite-id behavior is documented, emitted, verified, and interpreted.
- [x] WIRS supports native import declarations naming dynamic library, entry point, and signature.
- [x] WIRS supports named functions, function prototypes, calls by imported name, exports, and deterministic disassembly for the Stage 9 subset.
- [x] Runtime exposes a host/module import resolution API and uses it before execution.
- [x] Command-line runtime can resolve at least one native import on the development platform, or the platform limitation is precisely documented.
- [x] Imported scalar integer/pointer functions can be called from interpreted WIR through the Stage 9 host resolver.
- [x] Missing or incompatible imports produce diagnostics rather than runtime crashes.
- [x] WIR-to-WIR import/export schema is present and documented, with executable cross-module calls precisely deferred.
- [x] Callback/export signature descriptors and artifact capability checks are documented.
- [ ] Unsupported callback shapes produce binding/package diagnostics for the selected runtime artifact.
- [ ] C frontend supports the selected practical C99 subset for the first corpus.
- [x] C frontend emits ordinary import records for selected external C runtime/library calls.
- [ ] Full VM varargs descriptors and runtime support work for interpreted execution.
- [ ] `va_*` intrinsics are represented and documented.
- [ ] Bit-field layout/access works for flat64 when required by the selected corpus.

### Current Status

The first Stage 9 implementation pass landed the import/export record subset,
WIRS import/export declarations, callsite-aware native import verification,
bound import metadata, and a `WirNativeImportResolver`-based interpreter host
dispatch path. C99 now emits ordinary native import records for the narrow
`extern int name();` subset. A proper minimal `waystone` executable now builds
from `src/waystone` and supports assemble, disassemble, verify, and run. When
`--entry` is omitted, the CLI now resolves a function named `main`, which is
required once imported prototypes can occupy function id 1. The executable
resolver dynamically loads logical library `"c"` and supports raw scalar
`cdecl` calls with up to eight integer/pointer-class arguments, proving both
zero-argument `getpid()` and one-argument `labs(c_long)` smoke fixtures. The
remaining Stage 9 work is intentionally still visible: general command-line
dynamic loading/remapping, type-preserving callsite metadata, floating/struct
ABI thunks, variadic imports/VM varargs, unsupported callback-shape capability
diagnostics, pointers/string literals in C99, bit-field support, and the larger
practical C corpus. The C99 frontend now supports `int` function parameters,
parameter references, signed integer literals, calls with up to eight integer
arguments, register-backed `int` locals, default-zero local declarations,
initialized local declarations, and simple assignments.
- [ ] Volatile access descriptors work for flat64 when required by the selected corpus.
- [ ] Initializer and constant-expression coverage is broad enough for the selected corpus.
- [ ] Differential test policy is stable and documented.
- [ ] At least one zlib checksum-oriented or similarly meaningful external C slice compiles to WIR and executes relevant tests.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. C preprocessor strategy.
  - Decision: Stage 9 accepts preprocessed input for real corpus work. A custom
    preprocessor is deferred. The small direct-source tests may continue to use
    the in-memory C99 parser.
2. First real C corpus target.
  - Decision: start with small defined C programs, then a zlib
    checksum-oriented slice before broader zlib/libpng-style work.
3. Varargs internal representation.
  - Decision: VM varargs area described by callsite actual types. Native
    variadic calls require ABI-aware thunks and are not raw host `va_list`
    reuse.
4. Native libc strategy for interpreted runtime.
  - Decision: import ordinary external functions through typed resolver/thunk
    records. WIRS can name the dynamic library, entry point, and signature
    directly; runtime/AOT handles platform linkage.
5. WIRS import syntax shape.
  - Decision: use formal declaration-style syntax rather than sentence-like
    declarations. The selected Stage 9 spelling is broadly:
    `library alias = "logical-name"` and
    `extern name : cdecl (args) -> ret = alias."entry"`. Avoid `includelib`.
    Record exact syntax in `docs/public-api-notes.md` before implementation.
6. First native import signatures.
  - Decision: scalar integer and pointer arguments/returns first. Floating,
    structs, callbacks, and native variadic imports follow after the scalar
    path, with structs and variadic imports prioritized soon after Stage 9
    because they are needed for realistic C runtime calls such as `printf`.
7. Native callbacks into interpreted WIR.
  - Decision: no runtime native code generation in the interpreter. The generic
    interpreter uses a build-time fixed thunk catalog. Packaged interpreter
    artifacts and AOT outputs may generate exact native callback stubs for the
    WIR image being built.
8. Callback capability validation.
  - Decision: the selected runtime/artifact declares supported callback calling
    conventions, maximum parameter count, parameter/return classes, and
    aggregate support. Binding or packaging rejects WIR that requires unsupported
    callback shapes.
9. WIR-to-WIR dependency identity.
  - Decision: logical module name plus exported symbol name first. Module UUID
    and content-hash constraints are added when reproducibility requires them.
10. Dynamic library loading policy.
  - Decision: the WIR image stores declared library names and requirements, not
    local paths or handles. Runtime hosts may remap library names and search
    paths by policy. The Stage 9 command-line runtime may load declared library
    names by default so imports are easy to test; CLI flags for remapping/search
    policy require command-line API review.
11. Runtime API ownership.
  - Decision: introduce an explicit runtime host/module shape for imports and
    persistent state rather than expanding `runWirImage` into a hidden global
    loader. The convenience wrapper may remain for import-free programs.
    Ordinary Camp callers and CLI code may use an ergonomic host/module object.
    Custom resolver behavior must be represented as a nominal `newtype delegate`
    so context travels with the callable. Do not model the source API as a class
    override pattern or as `fn` plus an explicit `void*` context. Review exact
    delegate syntax, escaping/lifetime requirements, and exported ABI projection
    before implementation.
12. Undefined behavior in frontend tests.
  - Decision: differential tests use defined C programs only. Checked-runtime
    UB diagnostics are Stage 12 work unless needed earlier for safety.
13. Fixed native import thunk scope.
  - Decision: implement `cdecl` only for the first fixed thunk catalog. Support
    integer/pointer-class values represented in raw runtime register slots, with
    returns in the same raw scalar slot. Start with up to eight parameters.
    Floats, structs, struct returns, and native variadics are explicitly outside
    this fixed-call path.
14. Native thunk ownership.
  - Decision: keep the first dynamic thunk catalog in the `waystone` executable
    host layer, not in `waystone-runtime`. The runtime continues to expose the
    resolver delegate API. Extract a shared host/native package only when
    packaging or shared-library host code needs the same implementation.
15. Dynamic library policy.
  - Decision: WIR stores logical library names such as `"c"`. The Stage 9 CLI
    host uses a small built-in mapping for `"c"` to the platform C runtime.
    Search paths and remapping flags are deferred until command-line API review.
16. Native variadic imports.
  - Decision: implement fixed scalar native calls first. Add `printf`-style
    native variadic imports as a separate ABI-aware path, with WIRS syntax such
    as `extern printf : cdecl (ptr c_char, ...) -> c_int = libc."printf"`.
17. VM varargs sequencing.
  - Decision: native variadic imports and VM-level varargs are related but
    separate. Implement enough native variadic import support for C runtime
    calls before implementing WIR functions that use `va_start`, `va_arg`,
    `va_copy`, and `va_end`.
18. Callback capability diagnostics.
  - Decision: add capability metadata and diagnostics before actual callback
    thunks. The selected runtime/artifact declares calling conventions, maximum
    parameter count, parameter/return classes, and aggregate support; binding or
    packaging rejects unsupported callback/export shapes.
19. Next C99 slice.
  - Decision: after native fixed calls, prioritize function parameters, function
    calls with arguments, local variables, assignments, pointers, and string
    literals sufficient for calls like `strlen`, `puts`, and later `printf`.
20. CLI diagnostics.
  - Decision: add minimal command-line diagnostics now. On failures, print the
    command and diagnostic/trap code information. Pretty diagnostic formatting
    remains deferred.

### Outstanding Compiler Bugs Affecting This Stage

- BUG-084: array-returning functions with `thrown` lower call-site hidden
  parameters in the wrong order. This affects helper APIs that would naturally
  return owned byte arrays while using a thrown file-error channel. Current
  workaround: CLI file reads use explicit `bool` plus `out byte[]` and
  `out IoError` instead of `byte[] ... (thrown IoError)`.

## Stage 10: AVR-Like Non-Flat Target And Extension Binding

### Implementation

Implement one target that cannot be honestly modeled as flat LP64. The selected
Stage 10 target is an AVR-like Harvard-memory target with distinct data and
program/flash address spaces. This is the smallest useful non-flat proof: it
forces address-space-aware pointer types, rodata placement, extended access, and
target binding failures without immediately taking on the full complexity of
16-bit x86 huge pointers or 8051 generic pointer normalization.

Implementation order:

1. Add `waystone-target-avr`.
  - The package depends on `waystone-core` and later on binder/runtime packages
    only if needed by tests.
  - The namespace remains `Wstn`.
2. Add extension vocabulary needed by the target.
  - Address spaces: data and program/flash.
  - Pointer flavours: data pointer and program pointer.
  - Placement classes: default data and rodata/program placement.
  - Calling classes only if needed for the selected fixtures.
3. Extend type and pointer records carefully.
  - Do not break flat64 fixtures.
  - Keep flat pointers as the default existing shape.
  - Add extension-backed pointer/address-space fields only where the binary
    subset and binder can validate them.
4. Extend binder behavior.
  - Bind selected extension ids to AVR-like target facts.
  - Reject unsupported address-space, pointer-flavour, placement, and access
    combinations during binding, not during execution.
  - Evaluate late constants and constraints that depend on selected pointer
    widths or placement facts.
5. Extend runtime behavior.
  - Execute enough `LOAD.X`, `STORE.X`, `VLOAD`, or `VSTORE` behavior to prove
    program-space reads, or cleanly diagnose unsupported extended accesses.
  - Do not represent program-space pointers as ordinary flat64 addresses unless
    that representation preserves address-space identity.
6. Add WIRS fixtures first.
  - Use WIRS to express address-space and placement constructs before teaching
    the C99 frontend target-specific spelling.
  - Add C99 source spelling only after the internal representation works.

Spec references:

- Section 2.5, support modern, legacy, and embedded C targets.
- Section 6.3 and 6.4, late target properties and binding compatibility.
- Section 9.4, pointer types.
- Section 12, target-defined semantic extensions.
- Section 24.3 and 24.4, extended and volatile access forms.
- Section 27.5 and 27.6, pointer conversion instructions.
- Section 28, pointer instruction semantics.
- Sections 40 through 43, non-flat examples.
- Section 46, target package interface.
- Section 51.4, one non-flat target.

### Completion Criteria

- [ ] `waystone-target-avr` package builds.
- [ ] AVR-like target facts are documented.
- [ ] Required extension entities bind for the AVR-like target.
- [ ] Unsupported extension use fails during target binding with precise diagnostics.
- [ ] Flat64 behavior remains unchanged for existing fixtures.
- [ ] Program/flash rodata placement preserves address-space identity.
- [ ] Pointer arithmetic/comparison/conversion tests cover behavior that differs from flat64 behavior.
- [ ] Extended access descriptors execute for the selected subset or are cleanly rejected as target-unsupported.
- [ ] Placement/calling classes are represented at least to the extent required by the selected target subset.
- [ ] WIRS fixtures cover selected target-specific pointer/address-space constructs.
- [ ] C frontend target-specific spelling is implemented or explicitly deferred with documentation.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Which non-flat target first?
  - Decision: AVR-like Harvard-memory target first.
2. Scope.
  - Decision: interpreter binding/execution first. AOT lowering awareness is
    documented but not fully implemented until after Stage 11 has a working
    baseline.
3. Source extension spelling for C frontend.
  - Decision: WIRS fixtures first. C spelling is deferred until the internal
    extension representation is proven.
4. Pointer representation in runtime.
  - Decision: use target-specific opaque/object-handle-style values that retain
    address-space identity. Do not collapse non-flat pointers to raw flat64
    numbers.
5. Placement/calling-class scope.
  - Decision: implement enough placement behavior for data vs program/flash
    objects. Calling classes are represented only if required by the selected
    fixtures.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 11: Prototype x64 AOT Compiler

### Implementation

Build the first AOT proof in a new `waystone-aot` package. The AOT compiler
consumes verified and bound WIR; it does not parse C directly and does not reuse
interpreter register/call conventions as the native ABI.

The first output format is deterministic textual x64 assembly. Object-file and
linker integration are documented but not required before the scalar assembly
path works. The first backend should be small and hand-written so Waystone's
semantic lowering remains visible.

Implementation order:

1. Add `waystone-aot`.
  - Depend on core/read/verify/bind/target-flat64 and runtime only where tests
    need interpreter comparison.
  - Keep source namespace `Wstn`.
2. Add AOT public API notes before implementation.
  - Proposed public names should follow the `WirAot...` prefix.
  - Result structs should own output text buffers explicitly.
3. Build function discovery and CFG.
  - Reuse verified `FUNCTIONS` and `CODE` sections.
  - Handle branches, returns, and switches in the subset selected for tests.
4. Add a small intermediate lowering.
  - Lift mutable WIR registers enough to reason about joins and straight-line
    arithmetic.
  - Constant-fold only where signed/wrapping semantics are preserved.
5. Emit x64 assembly for flat64 scalar subset.
  - Start with integer arithmetic, comparisons, branches, direct calls,
    returns, globals/rodata addresses only where already bound.
  - Lower native ABI arguments from Waystone callsite/register metadata; do not
    assume Waystone register numbers are native argument registers.
6. Preserve imports.
  - Stage 9 native imports become external symbol references or documented
    stubs in assembly output.
  - Unsupported import signatures produce AOT diagnostics.
7. Preserve ABI bridge descriptors.
  - Do not require source-level naked Camp functions or ordinary portable WIR to
    spell native prologue/epilogue machinery directly.
  - Represent native import thunks, export wrappers, callback entries, and
    runtime dispatch bridges as ABI bridge descriptors with semantic slots,
    native signature/calling-class facts, and target requirements.
  - The Stage 11 AOT backend does not need to lower every bridge kind, but its
    API and metadata shape must leave room for lowering these descriptors to
    assembly/object code later.
8. Keep the eventual `waystone-aot` executable in view.
  - The Stage 11 library API should be shaped so a thin command-line wrapper can
    read `.wir`, run verify/bind, invoke AOT, and write a native image in Stage
    12.
  - If Stage 11 cannot produce a linked native image yet, it must still preserve
    enough assembly/object/linker metadata for Stage 12 to add that wrapper
    without redesigning the AOT package.
9. Test against interpreter.
  - Use WIR fixtures and C99-produced programs from Stage 9.
  - Golden assembly tests are acceptable for backend details; behavioral tests
    compare interpreter and AOT only once execution/linking is available.

Spec references:

- Section 38, AOT compiler architecture.
- Section 39, native lowering examples for modern targets.
- Section 45, producer guidance.
- Section 52.3, AOT compiler checklist.

### Completion Criteria

- [ ] `waystone-aot` package builds.
- [ ] Public AOT API is documented before implementation.
- [ ] CFG construction works for functions with branches and switches.
- [ ] SSA/lowering pass works for mutable registers at joins in the selected subset.
- [ ] Simple optimization pass runs without changing behavior.
- [ ] x64 assembly output works for scalar arithmetic, branches, returns, and direct calls.
- [ ] Native ABI lowering does not assume Waystone call-base registers are native argument registers.
- [ ] Imported scalar functions lower to native symbol references or documented linker stubs.
- [ ] ABI bridge descriptor metadata is preserved through AOT inputs/options even when not fully lowered yet.
- [ ] AOT API is suitable for a `waystone-aot` executable wrapper without redesign.
- [ ] Interpreter-vs-AOT tests pass for selected programs when executable linking is available.
- [ ] Golden assembly tests cover the non-executable backend subset.
- [ ] Object/linker path is documented as implemented or deferred.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. First AOT output.
  - Decision: deterministic textual x64 assembly first.
2. Target ABI first.
  - Decision: implement one documented x64 ABI first, selected during Stage 11
    API review based on available assembler/linker support. Keep ABI selection
    explicit in the target/options, not guessed from the host.
3. Backend implementation.
  - Decision: hand-written prototype backend for a small subset.
4. Replacement policy for AOT optimization.
  - Decision: whole-AOT non-replaceable mode first. Mixed/hot replacement
    remains Stage 12+.
5. Debug output in first AOT.
  - Decision: assembly comments/source labels only. Real DWARF/CodeView is
    deferred.
6. AOT imported symbol handling.
  - Decision: preserve Stage 9 imports as external symbol references in
    assembly/object output. Generate thunks only when Waystone signature or
    calling class differs from the selected native ABI.
7. ABI bridge lowering.
  - Decision: do not add a general naked-function facility to portable WIR.
    Represent native boundary machinery as ABI bridge descriptors. Near-term
    helpers may be generated C/assembly, but the long-term no-C-compiler path is
    for Waystone AOT to lower those descriptors directly.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 12: Packaging, Advanced Runtime, Performance, and Stabilization

### Implementation

Turn the working system into a more complete platform without hiding unfinished
areas. Stage 12 gathers packaging/stubs, runtime debugging depth, performance,
and the late safety/replacement goals. If the segment becomes too large, hot
replacement and checked memory shadowing may be precisely scoped for a later
segment, but they must not disappear from the roadmap.

Implementation order:

1. Runtime module-instance stabilization.
  - Keep immutable image data separate from mutable runtime state.
  - Expose an explicit module/runtime-context object owned by the host.
  - Move persistent globals, rodata, imports, and bound lookup tables out of
    per-call stack context.
  - Precompute function, constant, switch, import, and debug-line lookup tables
    during load/bind.
2. Packaging tools.
  - Add `waystone-pack` unless CLI review selects another ownership boundary.
  - First artifact is a local deliverable build process that writes tools and
    libraries into ignored `bin/`.
  - Then produce a self-contained interpreted executable stub.
  - Shared-library export stubs follow after executable packaging works.
  - Import/export symbol policy is the Stage 9 symbol model, not a separate
    packaging-only mechanism.
  - Packaged interpreter artifacts may generate or include exact callback entry
    stubs for the WIR image being packaged instead of relying only on the
    generic interpreter thunk catalog.
3. End-of-segment deliverable artifacts.
  - `bin/waystone`: command-line frontend for assemble, disassemble, verify, and
    run. It may expose only the implemented subset, but each command must call
    the same library APIs used by tests.
  - `bin/waystone-c99`: command-line frontend for compiling supported C input to
    `.wir`. It must not pull the C99 compiler into the `waystone` shared
    library.
  - `bin/waystone-aot`: command-line frontend for producing a native image,
    executable or shared library, from `.wir` for the supported AOT subset.
  - `bin/<waystone shared library>`: shared library exposing non-C99 Waystone
    APIs, including emitter, verification, and execution surfaces. Exact file
    extension is platform-specific.
  - The tracked build script should clean stale deliverables before rebuilding
    and should not rely on committed `bin/` artifacts.
4. CLI completion.
  - Add native executable `main` for `waystone`, `waystone-c99`, and
    `waystone-aot`, while keeping test harness behavior isolated.
  - Review and document command surfaces for assemble, disassemble, verify, run,
    c99 compile, aot compile, package, and any shared-library options before
    implementation.
5. Debugger support.
  - Add breakpoints and stepping without rewriting canonical instruction bytes
    by default.
  - Add local/global inspection through module/runtime object identity.
  - Add stack traces and source line printing using existing and expanded debug
    metadata.
6. Performance work.
  - Profile realistic Stage 9 C workloads.
  - Measure section lookup, bind/load metadata caching, writer/emitter temporary
    buffer costs, and runtime dispatch hot paths.
  - Optimize only measured bottlenecks.
  - Add direct/streaming writer paths only if temporary section buffers are a
    real problem.
7. Safety and replacement.
  - Add checked register initialization.
  - Add checked memory shadowing and bounds/lifetime diagnostics if runtime
    memory representation is ready.
  - Add interpreted hot function replacement if stable slots and version
    lifetime are ready.
  - Precisely document remaining work if either checked memory shadowing or hot
    replacement is deferred.
8. Callback/export support.
  - Build the generic interpreter callback thunk catalog as a compile-time
    artifact option, not runtime code generation.
  - Implement thunk entry points in generated or handwritten native C/assembly
    helper sources, because Camp has no naked-function feature. The helper
    sources should immediately identify the thunk/signature slot and enter a
    normal exported Camp dispatcher with normalized argument storage.
  - Provide build knobs for catalog shape: maximum parameter count, supported
    parameter/return classes, supported calling conventions, and whether
    aggregate parameters/returns are included.
  - Make `waystone run` reject callback shapes outside the catalog selected for
    that interpreter build.
  - Make packaged interpreter and AOT flows generate or include exact stubs for
    known callback signatures when possible.
  - Keep callback trap/error policy explicit: callbacks cannot throw through C
    frames, so traps must become configured default returns, stored last-error
    state, aborts, or another documented policy.
  - Preserve the bootstrap path: generated C/assembly helper sources are a
    near-term implementation tool, not the final semantic model. The durable WIR
    contract is the ABI bridge descriptor, which a future self-hosted Waystone
    AOT compiler can lower without invoking a C compiler.
9. Documentation stabilization.
  - Public APIs.
  - Command-line APIs.
  - Binary format subset.
  - Target package API.
  - C frontend support matrix.
  - Runtime host/import/debugging model.

Spec references:

- Section 13, function/global identity and replacement.
- Section 18, module-instance state.
- Section 31, debug and lifetime semantics.
- Section 33.12, persistent binding cache.
- Section 34, debugger implementation.
- Section 35, hot replacement.
- Section 36, interpreter performance guidance.
- Section 37, runtime safety and sandboxing.
- Section 38.13, whole-AOT and mixed modes.
- Section 48, versioning and evolution.

### Completion Criteria

- [ ] Runtime module/context API owns persistent globals, rodata, imports, and object state.
- [ ] Function, constant, switch, import, and debug-line lookup tables are precomputed during bind/load and used by runtime hot paths.
- [ ] Tracked build script/process creates an ignored `bin/` deliverable directory.
- [ ] `bin/waystone` can assemble `.wirs`, disassemble `.wir`, verify `.wir`, and execute `.wir` for supported subsets.
- [ ] `bin/waystone-c99` can compile supported C input to `.wir`.
- [ ] `bin/waystone-aot` can produce a native image, executable or shared library, from `.wir` for the supported AOT subset.
- [ ] `bin/` contains a `waystone` shared library exposing non-C99 public APIs, including emitter, verification, and execution APIs.
- [ ] Generic interpreter callback thunk catalog is implemented or precisely deferred with documented build options and limitations.
- [ ] `waystone run` rejects callback shapes unsupported by its selected thunk catalog.
- [ ] Packaged interpreter/AOT artifact flow can generate or include exact callback stubs for known callback signatures, or the remaining work is explicitly scoped.
- [ ] Packaging tool can produce a self-contained interpreted executable for selected targets.
- [ ] Shared-library export stub scope is implemented or precisely deferred with documentation.
- [ ] Native executable CLI entry points are implemented for `waystone`, `waystone-c99`, and `waystone-aot`, or any platform limitation is precisely documented.
- [ ] Runtime debugger supports breakpoints and stepping without rewriting canonical instruction bytes by default.
- [ ] Stack traces, source line printing, and local/global inspection work for selected fixtures.
- [ ] Checked register initialization works.
- [ ] Checked memory shadowing works, or remaining work is explicitly scoped.
- [ ] Bounds/lifetime diagnostics work for selected runtime memory representation.
- [ ] Hot function replacement works for interpreted functions, or remaining work is explicitly scoped.
- [ ] Interpreter and AOT paths share bound metadata where doing so keeps the public/runtime model simpler.
- [ ] Large-module emit/write path avoids unnecessary temporary copies, or profiling documents the current overhead as acceptable.
- [ ] Performance profiling exists for realistic C workloads.
- [ ] Any new opcode/superinstruction proposal is justified against spec Section 48.3.
- [ ] Public API and CLI docs are updated.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Split Stage 12 into another segment?
  - Decision: keep Stage 12 as the stabilization stage for now. If Stage 9-11
    expand heavily, complete packaging/runtime stabilization first and defer hot
    replacement or checked memory shadowing explicitly.
2. First packaging artifact.
  - Decision: local `bin/` deliverable build first, executable stubs next,
    shared-library export stubs after that.
3. Stub implementation language and platform.
  - Decision: prefer Camp once exported native `main` is practical; use a
    minimal native C stub only if required by the platform packaging boundary.
4. Required Segment 3 deliverables.
  - Decision: by Segment 3 sign-off, produce `waystone`, `waystone-c99`,
    `waystone-aot`, and a `waystone` shared library into ignored `bin/`. These
    tools expose the implemented functionality so far and do not need to be
    feature-complete.
5. Shared library scope.
  - Decision: the `waystone` shared library excludes the C99 compiler. It
    includes non-C99 public APIs that are ready for external use, especially
    emitter, reader/writer, verifier, binder, runtime, WIRS, target, and AOT
    APIs.
6. Build script output location.
  - Decision: ignored repository `bin/`. The script cleans stale artifacts
    before rebuilding and leaves `bin/` uncommitted.
7. Generic interpreter callback catalog.
  - Decision: no runtime native code generation. The interpreter artifact may be
    built with a fixed callback thunk catalog. The catalog is configurable by
    maximum parameter count, supported parameter/return classes, and supported
    calling conventions. A broad catalog up to about eight parameters is the
    expected default if size remains acceptable.
8. Callback thunk implementation language.
  - Decision: Camp owns the runtime dispatcher and metadata, but the ABI entry
    stubs are generated or handwritten native C/assembly helper sources compiled
    with the artifact. Do not require Camp naked functions.
9. Artifact-specific callback stubs.
  - Decision: when producing a self-contained interpreter artifact or AOT native
    image, generate or include exact callback stubs for the WIR's known callback
    signatures where possible. Reject hidden or unsupported callback shapes at
    build/bind time.
10. Long-term no-C-compiler bootstrap path.
  - Decision: generated C helper sources are a temporary implementation path
    while Waystone AOT matures. The final model is that WIR carries ABI bridge
    descriptors and Waystone AOT emits the native bridge code directly, allowing
    Camp/WIR-built tools to provide callback/export/import bridges without an
    external C compiler.
11. Hot replacement priority relative to checked memory shadowing.
  - Decision: implement whichever is unblocked by the runtime module-instance
    shape first. If both are unblocked, hot replacement comes first because
    stable slots are already part of the import/export model.
12. Runtime memory representation for checked mode.
  - Decision: object-handle/shadow-friendly mode separate from fastest flat64
    mode.
13. Persistent binding cache.
  - Decision: profile first. Implement only if startup binding cost matters.
14. Direct Camp-to-WIR backend.
  - Decision: no. Explicitly defer to future phase 13+ and self-compiling Camp
    work.
15. Metadata cache ownership.
  - Decision: compute caches during bind/load and keep them behind bound
    module/runtime internals unless a public inspection API needs them.
16. Writer optimization direction.
  - Decision: keep the low-level writer simple. Add direct/final-buffer section
    writing only after measurement.
17. Segment 3 benchmark corpus.
  - Decision: use the Stage 9 curated C corpus for bind, emit, interpret,
    disassemble, and AOT measurements so performance work follows real pressure.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.
