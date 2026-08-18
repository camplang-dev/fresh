# Waystone Segment 3 Plan: Imports, C99 Frontend, Runtime Interop, and Deliverables

Status: active living plan, tightened after Segment 2 source review.

This segment moves Waystone from a self-contained flat64 interpreter prototype
to a system that can interact with outside code, compile more meaningful C99,
exercise practical C library slices, and expose the current toolchain through
usable command-line/library artifacts. The first priority is
imports and exports. A useful C runtime cannot exist without binding external
symbols, and WIRS should make that easy: declare the dynamic library, entry
point, and signature, then call the function normally. Runtime and AOT layers
own platform-specific loading, thunking, relocation, and linker details.

This segment still does not include a direct Camp-to-WIR backend. That belongs
to a future self-compiling-Camp roadmap after the current Segment 3/4 plan, not
to Segment 4 Stage 13. Until then, Camp can target WIR indirectly by emitting
C99 that a C99-to-WIR frontend can compile.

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
  logical library `"c"` and raw scalar `cdecl` imports with up to eight
  integer/pointer-class arguments.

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
  descriptors and ABI thunk capabilities. Actual thunk catalogs, packaged
  callback stubs, and export callback validation move to Segment 4 Stage 15.
- The C99 producer supports a practical, documented subset large enough for
  meaningful real C library slices and useful Camp-to-C-to-WIR experiments.
- Native variadic imports are specified and at least the selected `printf`-style
  path is implemented through ABI-aware thunk policy rather than raw host
  `va_list` reuse.
- Full VM-level varargs and C bit-fields remain visible and specified enough to
  avoid design traps, but are carried forward unless they are required by the
  selected corpus.
- Non-flat target proof work is carried forward to Segment 4 Stage 13 so the
  current segment can make C99 substantially stronger first.
- A prototype `waystone-aot` executable exists and exposes the AOT/native-image
  surface developed so far, even if native image generation remains partial.
- Packaging/build tooling can place the current deliverables into ignored
  repository `bin/` artifacts.
- A `waystone` executable is available for the functionality implemented so far:
  at minimum assemble `.wirs`, disassemble `.wir`, verify `.wir`, and execute
  `.wir`.
- A `waystone-c99` executable is available for compiling the supported C subset
  to `.wir`.
- A `waystone` shared library is available for the non-C99 public APIs,
  including emitter, reader, writer, verifier, binder, runtime, WIRS, target,
  and AOT surfaces that are ready to expose.
- A `waystone-aot` executable is available for producing the selected prototype
  native artifact from `.wir` for the supported AOT subset. Deep CFG/lowering
  and fuller x64 assembly work move to Segment 4 Stage 14.
- A local build script/process places these deliverables into an ignored
  repository `bin/` directory so the tools can be added to `PATH` easily.
- Runtime diagnostics and import binding behavior are materially stronger than
  the Segment 2 interpreter.
- Runtime module-instance state and hot-path lookup structures are improved
  only where needed for larger C-produced programs and deliverables; deeper
  debugging, profiling, hot replacement, and checked memory shadowing move to
  Segment 4 Stage 16.
- Direct Camp-to-WIR remains explicitly deferred to a future self-compiling-Camp
  roadmap after the current Segment 3/4 plan.

## Overall Checklist

- [x] Stage 9 completed: imports/exports, scalar native interop, minimal CLI, and first C99 import slice.
- [x] Stage 10 completed: C99 parser/type/declarator foundation.
- [x] Stage 11 completed: C99 execution subset, native variadic imports, and practical corpus.
- [x] Stage 12 completed: deliverable executables/shared library, prototype AOT surface, and runtime/API stabilization.
- [x] Segment 3 absorbs runtime/emitter architecture items promoted from the Segment 2 post-review backlog.
- [x] Segment 3 public APIs reviewed and documented in `docs/public-api-notes.md`.
- [x] Segment 3 command-line surfaces reviewed and documented.
- [x] Segment 3 binary subset documented in `docs/binary-format-notes.md`.
- [x] End-of-segment deliverables exist in ignored `bin/`: `waystone`,
  `waystone-c99`, `waystone-aot`, and the `waystone` shared library.
- [x] All Segment 3 tests pass with `../dev/bin/campc`.
- [x] No unresolved Segment 3 compiler workarounds remain, or each remaining workaround is documented here and in `../dev/tests/OutstandingBugs.md`.
- [x] Segment 3 plan frozen after completion.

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
  src/waystone-cli/waystone-cli.campbuild \
  src/waystone-aot/waystone-aot.campbuild \
  src/waystone/waystone.campbuild \
  src/waystone-c99-cli/waystone-c99-cli.campbuild \
  src/waystone-aot-cli/waystone-aot-cli.campbuild \
  src/waystone-lib/waystone-lib.campbuild
do
  ../dev/bin/campc test "$build" || exit 1
done
```

## Expected Package Additions

- Stage 10 may add internal parser/type modules under `src/waystone-c99`; add a
  separate package only if the C99 frontend needs a public reusable parser API.
- Stage 12 adds `src/waystone-c99-cli` as the executable wrapper for
  `waystone-c99`.
- Stage 12 adds `src/waystone-aot` for the prototype AOT/native C emitter and
  `src/waystone-aot-cli` as the executable wrapper for `waystone-aot`.
- Stage 12 adds `src/waystone-lib` for the non-C99 shared library and
  `tools/build-deliverables.sh` for local deliverable builds.
- Do not add a separate linker package in Stage 9 unless WIR-to-WIR binding
  needs independent ownership. Prefer extending `waystone-bind`,
  `waystone-runtime`, and `waystone-cli` first.

## Segment 4 Handoff

The detailed non-flat, AOT, packaging/callback, and advanced-runtime criteria
that were originally drafted as Segment 3 Stages 10-12 are preserved in
`docs/segment-4-nonflat-aot-runtime-plan.md` and split across four later stages:

- Segment 4 Stage 13: AVR-like non-flat target and extension binding.
- Segment 4 Stage 14: prototype x64 AOT compiler deepening.
- Segment 4 Stage 15: packaging, shared-library exports, and callback bridges.
- Segment 4 Stage 16: advanced runtime debugging, safety, performance, and replacement.

Segment 3 should leave Segment 4 with stronger C99 corpus pressure, stable
import/export records, usable command-line/library deliverables, and the first
prototype AOT command surface. Segment 4 should not need to rediscover the C99
frontend basics before tackling target, AOT, package, and runtime depth.

## Stage 9: Imports/Exports, Scalar Native Interop, Minimal CLI, and First C99 Import Slice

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
  - Accept direct source snippets for Stage 9 tests. Preprocessed translation
    units and real corpus tests move to Stage 10 and Stage 11.
  - Add `extern` declarations and simple prototype parsing.
  - Map selected known C library functions to ordinary import records, not
    runtime-only intrinsics.
  - Add parameters, calls with arguments, locals, assignments, signed integer
    literals, and string literals sufficient for a first import/corpus slice.
  - Carry richer declarators, pointer operations, arrays, control-flow depth,
    translation-unit linkage, integer constant expressions, enums,
    initializer lists/designated initializers, and bit-fields into the
    rewritten C99 stages.
11. Implement VM-level varargs.
  - Carried forward. Stage 9 records the design direction only: VM varargs use
    callsite actual-type metadata and a VM varargs area. Native variadic imports
    use ABI-aware thunks and must not reuse the VM varargs area as if it were a
    native `va_list`.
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
13. Add corpus and differential policy.
  - Stage 9 adds small defined C snippets and WIRS import fixtures that exercise
    the selected import path.
  - The zlib checksum-oriented slice and external C compiler oracle policy move
    to Stage 11, where the C99 frontend is broad enough for them to be useful.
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
- [x] Unsupported callback-shape diagnostics are explicitly carried forward to Stage 12 with the selected artifact capability model.
- [x] C frontend supports the selected Stage 9 C99 import/corpus slice.
- [x] C frontend emits ordinary import records for selected external C runtime/library calls.
- [x] Full VM varargs descriptors and runtime support are carried forward to the rewritten C99 stages.
- [x] `va_*` intrinsic representation is carried forward with VM varargs.
- [x] Bit-field layout/access is carried forward because higher-priority C99 gaps come first.
- [x] Volatile access descriptors are carried forward until required by the selected C corpus.
- [x] Initializer and constant-expression coverage is carried forward to Stage 10.
- [x] Differential test policy is carried forward to Stage 11, where preprocessed corpus tests begin.
- [x] A zlib checksum-oriented or similarly meaningful external C slice is carried forward to Stage 11.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Current Status

Stage 9 landed the import/export record subset, WIRS import/export
declarations, callsite-aware native import verification, bound import metadata,
and a `WirNativeImportResolver`-based interpreter host dispatch path. C99 emits
ordinary native import records for the selected `extern int name(...);` subset.
A proper minimal `waystone` executable builds from `src/waystone` and supports
assemble, disassemble, verify, and run. When `--entry` is omitted, the CLI
resolves a function named `main`, which is required once imported prototypes can
occupy function id 1. The executable resolver dynamically loads logical library
`"c"` and supports raw scalar `cdecl` calls with up to eight
integer/pointer-class arguments, proving both zero-argument `getpid()` and
one-argument `labs(c_long)` smoke fixtures.

The C99 frontend now supports `int` function parameters, parameter references,
signed integer literals, calls with up to eight scalar/pointer arguments,
`char*` and `const char*` extern prototype parameters, register-backed `int`
locals, default-zero local declarations, initialized local declarations, simple
assignments, and string literals emitted into rodata. The current expression
lowering still uses a simple raw call window, so robust register allocation
around nested calls and addressable locals belongs to Stage 10. VM varargs,
native variadic imports, bit-fields, volatile descriptors, fuller initializer
coverage, and the first zlib-like corpus are carried forward into the rewritten
C99 stages instead of blocking Stage 9 signoff.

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

- None currently.

## Stage 10: C99 Parser, Type System, Declarators, and Translation Units

### Implementation

Stage 10 turns the C99 producer from a tiny direct parser into the beginning of
a real frontend. The goal is not full C99 yet; the goal is to create structures
that make later C99 work additive instead of a pile of special cases. Keep the
public API in-memory (`compileC99ToWir`) for now, but internally split
lexing/parsing/type lowering enough that diagnostics and future corpus work can
grow cleanly.

Implementation order:

1. Refactor `waystone-c99` internals without changing the public API.
  - Introduce token/lexer helpers for identifiers, keywords, literals,
    punctuation, comments, and source positions.
  - Keep direct source input; accept preprocessed C as ordinary source.
  - Preserve current tests while moving away from ad hoc cursor parsing.
2. Add a small C type model.
  - Represent signed/unsigned integer ranks, `char`, `short`, `int`, `long`,
    pointer types, arrays, function types, qualifiers, structs, unions, enums,
    and typedef names at the frontend level.
  - Lower only the supported subset to existing WIR types, with diagnostics for
    known-but-unsupported forms.
3. Implement declarators.
  - Support object declarations, function declarations/definitions,
    prototypes, pointer declarators, arrays, typedefs, storage class basics, and
    simple initializer attachment.
  - Keep bit-fields recognized but diagnosed/carried forward unless the chosen
    Stage 11 corpus requires them.
4. Implement scoped symbols.
  - Add file/function/block scopes, tags, typedef names, ordinary identifiers,
    external declarations, tentative definitions, and function parameters.
  - Preserve imported/native function mapping from Stage 9.
5. Lower storage and initializers.
  - Support scalar globals/locals, arrays of scalar values, string-literal array
    initialization, simple structs/unions when layout is representable, and zero
    initialization.
  - Add integer constant expressions, enum constants, `sizeof`, casts needed for
    constants, and initializer-list basics.
6. Replace the raw expression call-window shortcut.
  - Add enough temporary/register allocation to keep values live across nested
    calls and complex expressions.
  - Preserve the Stage 9 raw ABI call window only at the final call-lowering
    boundary.
7. Document the supported C99 subset.
  - Update `docs/public-api-notes.md` and add focused C99 subset notes if the
    section gets too large.
  - Diagnostics must distinguish unsupported C from syntax errors.

Spec references:

- Section 45, producer guidance.
- Section 11, storage and object model.
- Section 13, functions and symbols.
- Section 16, strings, globals, functions, callsites, imports, and exports.
- Section 24 through 30, instructions needed for expressions and calls.
- Section 52.2, producer/emitter checklist.

### Completion Criteria

- [x] C99 lexer/token helpers replace ad hoc whitespace/keyword parsing for the selected subset.
- [x] Existing Stage 9 C99 tests still pass.
- [x] C frontend type model represents the selected scalar, pointer, array, function, struct, union, enum, qualifier, and typedef forms.
- [x] Declarator parser supports selected object, function, pointer, array, typedef, and prototype forms.
- [x] Scoped symbol tables support file, function, and block scopes.
- [x] Tentative definitions and external declarations lower predictably.
- [x] Integer constant expressions, enum constants, basic casts, and `sizeof` work for supported constants.
- [x] Scalar/array/string/zero initializers lower for supported globals and locals.
- [x] Register/temp allocation preserves live values across nested supported calls.
- [x] Unsupported declarations such as bit-fields produce explicit unsupported diagnostics instead of generic syntax failures.
- [x] Supported C99 subset documentation is updated.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Frontend architecture.
  - Decision: keep one public in-memory `compileC99ToWir` API, but split the
    internals into lexer/parser/type/lowering helpers inside `waystone-c99`.
2. Preprocessor.
  - Decision: accept preprocessed input. Do not build a C preprocessor in
    Segment 3.
3. AST ownership.
  - Decision: use the smallest durable AST or typed-lowering structures needed
    to make declarators and diagnostics sane. Do not expose them publicly unless
    a later API review selects a reusable parser surface.
4. Unsupported C.
  - Decision: recognized-but-unsupported forms should produce explicit
    diagnostics so corpus gaps are easy to triage.
5. Bit-fields.
  - Decision: recognize and carry forward. Implement only if they block the
    selected Stage 11 corpus.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

### Current Status

Stage 10 keeps `compileC99ToWir` as the public in-memory API while adding
package-local token helpers, a frontend type/declarator model, typedef and enum
tracking, global symbols, block-scoped locals, array type lowering, local object
lowering for local arrays, scalar global loads, comment handling, initializer
list parsing for the selected subset, string-literal array initializer rodata
preservation, `sizeof(type)`, and safer temporary/register allocation around
calls. Unions and bit-fields are recognized and diagnosed as unsupported
semantic forms rather than generic syntax errors.

## Stage 11: C Runtime Interop, Native Variadic Imports, and Practical C Corpus

### Implementation

Stage 11 uses the stronger frontend from Stage 10 to compile meaningful C
programs and bind them to native runtime functions. This is where Waystone
starts becoming a credible C99 backend path rather than just a toy parser.

Implementation order:

1. Expand executable C control flow.
  - Add `if/else`, `while`, `do`, `for`, `break`, `continue`, comparison,
    logical operators, bitwise operators, shifts, compound assignment, prefix
    and postfix increments, conditional expressions, and `switch` as required
    by the selected corpus.
2. Expand pointer and object operations.
  - Implement address-of, dereference, pointer arithmetic, array indexing,
    member access, assignments through lvalues, struct/union copies where
    representable, and string/rodata address use.
  - Add volatile access descriptors only when the corpus needs volatile
    semantics.
3. Add selected C runtime declarations.
  - Provide a tiny declaration shim for selected libc functions used by tests.
  - Continue storing logical library names such as `"c"` in WIR; host/runtime
    policy maps them to platform libraries.
4. Implement native variadic imports.
  - Add WIRS and C99 representation for declarations such as
    `extern printf : cdecl (ptr c_char, ...) -> c_int = libc."printf"`.
  - Use ABI-aware thunking for native variadic calls. Do not represent native
    variadics as VM `va_list` reuse.
5. Carry VM varargs explicitly.
  - Record the WIR-level plan for `va_start`, `va_arg`, `va_copy`, and `va_end`
    over a VM varargs area.
  - Implement VM varargs only if selected corpus work requires C functions that
    themselves consume variable arguments; otherwise carry it forward.
6. Establish corpus and differential policy.
  - Start with small defined C files committed as tests.
  - Add a zlib checksum-oriented or similarly meaningful external C slice once
    the subset can support it.
  - Use an external C compiler only as an optional behavioral oracle.
  - Avoid undefined behavior tests except where a checked-runtime diagnostic is
    being designed.

Spec references:

- Section 30.10, variadic calls.
- Section 30.11, setjmp/longjmp, for explicit deferral unless required.
- Section 33, loader/binder sequence.
- Section 37, safety and undefined behavior policy.
- Section 45, front-end producer guidance.
- Section 51.2, AOT proof via real programs.
- Section 52.2 and 52.5, producer/runtime checklist.

### Completion Criteria

- [x] Control-flow statements needed by the selected corpus lower to WIR and execute.
- [x] Selected pointer/object operations execute: string/rodata addresses, address-of for globals and arrays, raw dereference loads, array indexing, and array element assignments.
- [x] Struct/union member access and representable aggregate copies are explicitly carried forward; the selected Stage 11 corpus does not require them.
- [x] Selected C runtime declarations map to ordinary WIR imports through C99 `extern` parsing.
- [x] WIRS supports native variadic import declaration syntax.
- [x] C99 emits native variadic import callsites for selected `printf`-style declarations.
- [x] Runtime host dispatch can call the selected native variadic import path; the generic CLI executable's true libc `printf` bridge is carried forward until runtime-memory-to-native-string bridging and ABI-aware variadic thunking are designed.
- [x] VM varargs are carried forward with precise scope: implement `va_start`, `va_arg`, `va_copy`, and `va_end` over a VM-managed varargs area when a selected corpus requires C functions that consume variable arguments.
- [x] Volatile access descriptors are carried forward until a selected corpus requires volatile semantics.
- [x] Bit-fields are carried forward until higher-priority C99 gaps are closed.
- [x] Differential test policy is documented.
- [x] A zlib checksum-oriented or similarly meaningful checksum slice compiles to WIR and executes relevant tests.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Current Status

Stage 11 expands the executable C99 subset enough for meaningful loop-heavy
integer programs. Implemented statement/expression coverage includes
`if/else`, `while`, `do/while`, `for`, `break`, `continue`, comparisons,
logical operators, bitwise operators, shifts, division/remainder, unary
negation/not, conditional expressions, compound assignment, and prefix/postfix
increments. Expression lowering now uses a high scratch register window so
locals survive multi-operand expressions and loop updates.

Implemented object coverage is intentionally selected rather than complete:
local/global arrays can be addressed, indexed, read, and assigned through
element lvalues; string literals still lower into rodata and pass runtime
addresses to host resolvers. Full pointer lvalue assignment, member access,
struct/union copies, volatile descriptors, and C bit-fields remain later work.

Native variadic imports are represented by `WIR_IMPORT_FLAG_VARIADIC` on the
ordinary import record. WIRS supports declarations such as
`extern printf : cdecl (ptr c_char, ...) -> c_int = libc."printf"` and preserves
the variadic marker during disassembly. C99 emits the same flag for variadic
`extern` prototypes. Runtime host dispatch passes the flag through
`WirNativeImportCall`; tests cover a variadic scalar resolver path. The generic
`waystone` executable still uses the Stage 9 raw scalar dynamic thunk catalog
and does not yet implement a true libc `printf` bridge, because WIR runtime
addresses are not native C string pointers.

### Design Decisions Before Beginning

1. First practical corpus.
  - Decision: zlib checksum-oriented slice remains the preferred first
    meaningful external C target. If zlib pulls in too much unsupported C too
    early, choose an equivalently meaningful compression/checksum slice and
    record why.
2. Native variadic priority.
  - Decision: implement native `printf`-style variadic imports before full VM
    varargs because C runtime interop needs native variadics earlier.
3. VM varargs.
  - Decision: keep VM varargs separate from native variadic imports. VM varargs
    use callsite actual-type metadata and a VM-managed argument area.
4. External oracle.
  - Decision: external C compiler comparisons are optional and test-only. They
    must not become required to build Waystone.
5. Undefined behavior.
  - Decision: keep corpus programs defined. UB-focused checked diagnostics move
    to a later runtime-safety stage.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 12: Deliverables, Prototype AOT Surface, Runtime Stabilization, and Carry-Forward Plan

### Implementation

Stage 12 packages the functionality developed so far into the required
deliverables and stabilizes the public surfaces. It should resist becoming a
grab bag: the required result is that a user can put Waystone tools on `PATH`,
compile supported C to WIR, assemble/disassemble/verify/run WIR, and invoke the
prototype AOT/native-image path for the supported subset.

Implementation order:

1. Add deliverable build tooling.
  - Produce ignored `bin/waystone`, `bin/waystone-c99`, `bin/waystone-aot`, and
    a `waystone` shared library artifact.
  - Clean stale output before rebuilding.
  - Keep local scratch files under ignored `tmp/`.
2. Add `waystone-c99` executable.
  - Command surface: compile supported C/preprocessed C to `.wir`.
  - Keep command-line API thin and documented before implementation.
  - Route compilation through the same in-memory `compileC99ToWir` API used by
    tests.
3. Add `waystone-aot` package/executable.
  - Start with the smallest honest native-image surface: deterministic assembly,
    object, executable, or shared-library output for the supported subset,
    depending on what is feasible after API review.
  - Preserve Stage 9 imports as external symbols or linker stubs.
  - Unsupported signatures produce diagnostics.
  - Do not assume Waystone registers are native ABI argument registers.
4. Add the `waystone` shared library.
  - Expose non-C99 APIs that are ready for use: emitter, reader, writer,
    verifier, binder, runtime, WIRS, target, and AOT surfaces that survive API
    review.
  - Exclude the C99 compiler from this shared library.
5. Stabilize runtime/module API where needed.
  - Improve persistent module/runtime state, import binding caches, and lookup
    structures only where corpus or deliverables show pressure.
  - Keep immutable image bytes separate from mutable runtime state.
6. Preserve ABI bridge and callback decisions.
  - Record callback capability descriptors and unsupported-shape diagnostics for
    runtime/package/AOT artifacts, then hand actual thunk work to Segment 4
    Stage 15.
  - Generic `waystone run` uses no runtime native code generation; future
    callback entry stubs come from a fixed thunk catalog or artifact-specific
    generated helpers.
  - Long-term no-C-compiler bootstrap path remains WIR ABI bridge descriptors
    lowered directly by Waystone AOT.
7. Freeze carry-forward work.
  - Non-flat AVR-like target proof moves to Segment 4 Stage 13.
  - Deep debugging, profiling, hot replacement, checked memory shadowing,
    complete VM varargs, bit-fields, and larger C corpus expansion are either
    completed if already unblocked or precisely carried forward to Segment 4 or
    a later C99/runtime segment.

Spec references:

- Sections 16.5 and 16.6, import/export tables.
- Section 18, module-instance state.
- Section 33, loader/binder sequence.
- Sections 34 and 35, debugging and hot replacement.
- Section 36, performance.
- Section 37, safety/sandboxing/checked memory.
- Section 38 and 39, AOT/native packaging relation.
- Section 51.2 through 51.5, AOT, debugging/checked runtime, non-flat target,
  and performance refinement.
- Section 52, conformance checklists.

### Completion Criteria

- [x] Build process writes ignored `bin/waystone`, `bin/waystone-c99`, `bin/waystone-aot`, and the `waystone` shared library.
- [x] `waystone` executable can assemble/disassemble `.wirs`, verify `.wir`, and execute `.wir`.
- [x] `waystone-c99` executable can compile the supported C subset to `.wir`.
- [x] `waystone` shared library exposes emitter, verification, execution, and other non-C99 public APIs that are ready.
- [x] `waystone-aot` executable can produce the selected native artifact for the supported subset, or clearly emits the closest implemented artifact with diagnostics.
- [x] Prototype AOT API is documented before implementation.
- [x] Native ABI lowering does not assume Waystone call-base registers are native argument registers.
- [x] Imported scalar functions lower to native symbol references or documented linker stubs in AOT output.
- [x] Runtime/module API improvements needed by deliverables are implemented and documented.
- [x] Callback capability model is documented and linked to Segment 4 Stage 15 for executable thunk/package enforcement.
- [x] Non-flat target proof is explicitly scheduled for Segment 4 Stage 13.
- [x] Deep debugging, hot replacement, checked memory shadowing, and full VM varargs are implemented or precisely carried forward to Segment 4/later stages.
- [x] Public API and CLI docs are updated.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Current Status

Stage 12 adds the deliverable package surface and closes Segment 3.
`tools/build-deliverables.sh` moves existing ignored `bin/` artifacts into
ignored `tmp/stale-bin-*`, builds serially, and creates convenience links:
`bin/waystone`, `bin/waystone-c99`, `bin/waystone-aot`, and the target shared
library link such as `bin/libwaystone.dylib`.

`src/waystone-c99-cli` builds the `waystone-c99` executable. Its command shape
is `waystone-c99 compile -o FILE file`, and it routes through
`compileC99ToWir`.

`src/waystone-aot` adds `compileWirToNativeC`, a prototype AOT API that emits
deterministic C source for a scalar subset. It verifies and binds the input
before emission, emits ordinary C calls for internal WIR calls, emits fixed
scalar native imports as external C symbol references, and diagnoses
unsupported opcodes/signatures.

`src/waystone-aot-cli` builds the `waystone-aot` executable. Its command shape
is `waystone-aot emit-c -o FILE file`.

`src/waystone-lib` builds a shared library artifact named `waystone`, excluding
the C99 frontend and including the current non-C99 core/read/write/verify/WIRS/
emitter/target/binder/runtime/CLI/AOT public surfaces. It also exports
`waystoneLibraryApiVersion` as a tiny presence/version check.

Runtime/module APIs did not need structural changes beyond the Stage 11 import
flag pass-through for the Stage 12 deliverables. Persistent module instances,
deeper import caches, callback thunk enforcement, package stubs, and advanced
debug/safety/runtime state continue into Segment 4 where they have clearer
pressure from non-flat/AOT/package work.

### Design Decisions Before Beginning

1. Required Segment 3 deliverables.
  - Decision: produce `waystone`, `waystone-c99`, `waystone-aot`, and a
    `waystone` shared library into ignored `bin/`. These expose implemented
    functionality and do not need to be feature-complete.
2. Shared library scope.
  - Decision: the `waystone` shared library excludes the C99 compiler. It
    includes non-C99 public APIs that are ready for external use.
3. Build script output location.
  - Decision: ignored repository `bin/`. Scratch/intermediate files go under
    ignored `tmp/`.
4. AOT output.
  - Decision: select the smallest honest native artifact during Stage 12 API
    review. Deterministic assembly is acceptable if executable/shared-library
    linking is not yet ready, but the `waystone-aot` executable must expose
    that limitation clearly.
5. Package boundary.
  - Decision: prefer build tooling and thin CLI ownership first; add
    `waystone-pack` only if a reusable library abstraction is useful.
6. Callback thunk strategy.
  - Decision: no runtime native code generation. Generic interpreter callback
    support uses a fixed thunk catalog; artifact-specific outputs may include
    exact generated helpers. Camp owns dispatcher/metadata, while the native ABI
    edge is generated C/assembly until Waystone AOT can lower ABI bridge
    descriptors directly. Segment 3 records and exposes this model; Segment 4
    Stage 15 implements it.
7. Direct Camp-to-WIR backend.
  - Decision: no. Explicitly defer to a future self-compiling-Camp roadmap after
    the current Segment 3/4 plan.
8. Non-flat target sequencing.
  - Decision: carry the AVR-like target proof into Segment 4 Stage 13.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Segment 3 Sign-Off

Segment 3 is frozen after completion. The final assessment added focused AOT
tests for named-main entry selection, explicit entry selection, branch and
comparison emission, scalar native import preservation, native variadic import
diagnostics, and invalid input diagnostics.

Coverage at sign-off is intentionally practical rather than exhaustive:

- `waystone-c99`: 2075/2876 lines covered (72.1%), 273/339 functions covered
  (80.5%).
- `waystone-runtime`: 1166/1685 lines covered (69.2%), 201/260 functions
  covered (77.3%).
- `waystone-wirs`: 1116/1508 lines covered (74.0%), 187/253 functions covered
  (73.9%).
- `waystone-aot`: improved from 1309/3144 lines covered (41.6%) and 209/361
  functions covered (57.9%) to 1547/3144 lines covered (49.2%) and 233/361
  functions covered (64.5%). This package still reports lower aggregate
  coverage because it pulls the broad C99/read/verify/bind/runtime dependency
  stack, but the Stage 12 AOT API's meaningful success, unsupported, import,
  entry-selection, branch, and invalid-input paths are now covered.

Final verification:

- `../dev/bin/campc test` over every `src/*/*.campbuild` package passed.
- `tools/build-deliverables.sh` rebuilt the ignored `bin/` deliverables.
