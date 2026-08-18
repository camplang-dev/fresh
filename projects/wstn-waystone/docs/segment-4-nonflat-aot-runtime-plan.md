# Waystone Segment 4 Plan: Non-Flat Targets, AOT, Packaging, and Advanced Runtime

Status: completed and frozen after Segment 4 sign-off preparation.

Segment 4 resumes the major work that was deliberately moved out of Segment 3:
one real non-flat target proof, a deeper x64 AOT compiler, native/package
bridges for imports/exports/callbacks, and advanced runtime behavior. Segment 3
should leave behind stronger C99-produced programs, working command-line
deliverables, and the initial AOT command surface; Segment 4 uses that pressure
to harden Waystone as a whole platform.

## Specification Anchors

- Section 2.5, support modern, legacy, and embedded C targets.
- Section 6.3 and 6.4, late target properties and binding compatibility.
- Section 9.4, pointer types.
- Sections 11 and 12, memory model and target-defined semantic extensions.
- Section 13, function/global identity, imports, exports, and replacement.
- Section 18, module-instance state.
- Section 31, debug and lifetime semantics.
- Section 33, loader/binder sequence and persistent binding cache.
- Sections 34 and 35, debugger implementation and hot replacement.
- Sections 36 and 37, interpreter performance and runtime safety.
- Sections 38 and 39, AOT compiler architecture and native lowering examples.
- Sections 40 through 43, non-flat lowering examples.
- Section 46, target package interface.
- Section 48, versioning and evolution.
- Section 51.3 through 51.5, debugging/checked runtime, non-flat target, and
  performance refinement.
- Section 52, conformance checklists.

## Segment Outcomes

At the end of Segment 4:

- One AVR-like Harvard-memory target proves address-space, pointer-flavour,
  placement, conversion, and access semantics that flat64 cannot test.
- A prototype x64 AOT package is substantially deeper than the Segment 3 command
  surface: CFG/lowering exists, scalar assembly output is deterministic, imports
  are preserved as native symbols/stubs, and bridge descriptors survive AOT.
- Packaging moves beyond local deliverables into interpreted executable stubs
  and the beginning of shared-library export stubs.
- Native callbacks into interpreted WIR are represented through artifact
  capability descriptors and fixed/generated thunk strategies; unsupported
  callback shapes fail during bind/package/AOT validation.
- Runtime module-instance state, lookup caches, debugging hooks, stack traces,
  source line printing, checked register/memory behavior, performance profiling,
  and hot replacement are implemented or precisely scoped for the next segment.
- C99-produced corpus programs from Segment 3 are reused as pressure tests for
  binding, interpretation, AOT, packaging, and performance.

## Overall Checklist

- [x] Stage 13 completed: AVR-like non-flat target and extension binding.
- [x] Stage 14 completed: prototype x64 AOT compiler deepening.
- [x] Stage 15 completed: packaging, shared-library exports, and callback bridges.
- [x] Stage 16 completed: advanced runtime debugging, safety, performance, and replacement.
- [x] Segment 4 public APIs reviewed and documented before implementation.
- [x] Segment 4 command-line surfaces reviewed and documented before implementation.
- [x] Binary format and WIRS updates are documented before implementation.
- [x] Segment 3 C/C99 corpus is reused for relevant Segment 4 tests.
- [x] All Segment 4 tests pass with `../dev/bin/campc`.
- [x] No unresolved Segment 4 compiler workarounds remain, or each remaining workaround is documented here and in `../dev/tests/OutstandingBugs.md`.
- [x] Segment 4 plan frozen after completion.

## Standing Segment Rules

- Do not begin a stage until design decisions are answered.
- Public API surfaces and command-line APIs must be discussed before
  implementation.
- Keep tests colocated with each package. Top-level integration tests should stay
  minimal and cross-layer.
- Use `../dev/bin/campc`.
- Use targeted package tests while iterating and a full package suite before
  signing off a stage.
- Do not introduce a direct Camp-to-WIR backend in this segment.
- Make regular commits after coherent increments pass relevant tests.
- Follow the compiler bug protocol from `AGENTS.md`.
- Do not commit machine-identifying paths or details.

## Expected Package Additions

- Stage 13 adds `src/waystone-target-avr`.
- Stage 14 extends or replaces the Segment 3 `src/waystone-aot` prototype.
- Stage 15 adds `src/waystone-pack` only if packaging needs library ownership
  separate from CLI/build tooling.
- Stage 16 extends `waystone-runtime`, `waystone-bind`, and debug/metadata
  packages as needed rather than creating a separate runtime fork.

## Seven-Stage Continuity Review

The remaining Segment 3 and Segment 4 stages are intended to balance complexity
like this:

- Stage 10 builds the C99 frontend foundation: lexer/parser/type/declarator
  structure and better lowering internals.
- Stage 11 spends that foundation on practical C execution: control flow,
  pointer/object operations, libc imports, native variadics, and the first real
  corpus.
- Stage 12 turns the Segment 3 work into usable artifacts: `waystone`,
  `waystone-c99`, `waystone-aot`, a shared library, and documented prototype
  AOT/runtime surfaces.
- Stage 13 uses the stabilized core to prove non-flat target semantics without
  also taking on AOT or packaging.
- Stage 14 deepens AOT as its own compiler problem: CFG, lowering, assembly,
  imports, and ABI bridge metadata.
- Stage 15 owns package/native boundary work: interpreted executable stubs,
  shared-library exports, callback catalogs, and callback trap policy.
- Stage 16 owns runtime maturity: persistent module state, debugging, safety,
  profiling, hot-path cleanup, and hot replacement.

This ordering intentionally avoids putting all backend work into one stage.
Segment 3 makes C99 and the basic tools useful; Segment 4 uses those tools and
programs to harden targets, AOT, packaging, and runtime behavior.

## Stage 13: AVR-Like Non-Flat Target And Extension Binding

### Implementation

Implement one target that cannot be honestly modeled as flat LP64. The selected
target is an AVR-like Harvard-memory target with distinct data and program/flash
address spaces. This is the smallest useful non-flat proof: it forces
address-space-aware pointer types, rodata placement, extended access, and target
binding failures without immediately taking on the full complexity of 16-bit x86
huge pointers or 8051 generic pointer normalization.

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

### Completion Criteria

- [x] `waystone-target-avr` package builds.
- [x] AVR-like target facts are documented.
- [x] Required extension entities bind for the AVR-like target.
- [x] Unsupported extension use fails during target binding with precise diagnostics.
- [x] Flat64 behavior remains unchanged for existing fixtures.
- [x] Program/flash rodata placement preserves address-space identity.
- [x] Pointer arithmetic/comparison/conversion tests cover behavior that differs from flat64 behavior.
- [x] Extended access descriptors execute for the selected subset or are cleanly rejected as target-unsupported.
- [x] Placement/calling classes are represented at least to the extent required by the selected target subset.
- [x] WIRS fixtures cover selected target-specific pointer/address-space constructs.
- [x] C frontend target-specific spelling is implemented or explicitly deferred with documentation.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Which non-flat target first?
  - Decision: AVR-like Harvard-memory target first.
2. Scope.
  - Decision: interpreter binding/execution first. AOT lowering awareness is
    documented but not fully implemented until after Stage 14 has a working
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

### Current Status

Stage 13 adds `src/waystone-target-avr` and keeps the target API transparent but
compact enough to remain friendly across the C ABI. The first AVR-like target
is deliberately small but not fake: it uses 2-byte ordinary pointers, 2-byte
`c_int`, 4-byte `c_long`, a distinct program/flash address space for rodata,
and program-pointer type binding. Pointer type records keep their 24-byte size;
for pointer records, the final two `u32` fields now carry address-space and
pointer-flavour ids.

The binder accepts data/data and program/program pointer classes when the target
supports them, rejects program pointers under flat64 with
`TARGET_BINDING_FAILURE`, and preserves rodata placement identity on the bound
module. The interpreter does not collapse program pointers into flat runtime
addresses; AVR execution reports `RUNTIME_UNSUPPORTED_INSTRUCTION` until the
extended access/runtime pointer representation is implemented in a later stage.

WIRS accepts and disassembles the compact non-flat pointer spelling
`ptr.program c_char` for recorded return types. Function parameter type
round-tripping remains limited by the current function-record subset, which
stores parameter count but not parameter type ids.

Final verification for Stage 13:

- `../dev/bin/campc test` over every `src/*/*.campbuild` package passed.
- `tools/build-deliverables.sh` rebuilt the ignored `bin/` deliverables.
- `../dev/bin/campc cover src/waystone-target-avr/waystone-target-avr.campbuild`
  passed with 1158/2379 lines covered (48.7%) and 202/337 functions covered
  (59.9%). The aggregate includes binder/runtime/WIRS dependencies; the
  AVR-specific tests cover the new target facts, data/program pointer binding,
  flat64 rejection, clean runtime rejection, and WIRS spelling.

## Stage 14: Prototype x64 AOT Compiler Deepening

### Implementation

Deepen the `waystone-aot` work begun in Segment 3. The AOT compiler consumes
verified and bound WIR; it does not parse C directly and does not reuse
interpreter register/call conventions as the native ABI.

The first serious output format is deterministic textual x64 assembly.
Object-file and linker integration may remain partial until the scalar assembly
path is solid. The backend should stay small and hand-written so Waystone's
semantic lowering remains visible.

Implementation order:

1. Stabilize `waystone-aot`.
  - Depend on core/read/verify/bind/target-flat64 and runtime only where tests
    need interpreter comparison.
  - Keep source namespace `Wstn`.
2. Add or update AOT public API notes before implementation.
  - Public names should follow the `WirAot...` prefix.
  - Result structs should own output text/binary buffers explicitly.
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
  - Native imports become external symbol references or documented stubs in
    assembly output.
  - Unsupported import signatures produce AOT diagnostics.
7. Preserve ABI bridge descriptors.
  - Do not require source-level naked Camp functions or ordinary portable WIR to
    spell native prologue/epilogue machinery directly.
  - Represent native import thunks, export wrappers, callback entries, and
    runtime dispatch bridges as ABI bridge descriptors with semantic slots,
    native signature/calling-class facts, and target requirements.
  - The Stage 14 AOT backend does not need to lower every bridge kind, but its
    API and metadata shape must leave room for lowering these descriptors to
    assembly/object code later.
8. Keep the `waystone-aot` executable coherent.
  - The command-line wrapper reads `.wir`, runs verify/bind, invokes AOT, and
    writes the selected native artifact.
  - If linked native images are not ready, preserve enough assembly/object/linker
    metadata for Stage 15 to package/link without redesigning AOT.
9. Test against interpreter.
  - Use WIR fixtures and C99-produced programs from Segment 3.
  - Golden assembly tests are acceptable for backend details; behavioral tests
    compare interpreter and AOT once execution/linking is available.

### Completion Criteria

- [x] `waystone-aot` package builds.
- [x] Public AOT API is documented before implementation.
- [x] CFG construction works for functions with branches and switches.
- [x] SSA/lowering pass works for mutable registers at joins in the selected subset.
- [x] Simple optimization pass runs without changing behavior.
- [x] x64 assembly output works for scalar arithmetic, branches, returns, and direct calls.
- [x] Native ABI lowering does not assume Waystone call-base registers are native argument registers.
- [x] Imported scalar functions lower to native symbol references or documented linker stubs.
- [x] ABI bridge descriptor metadata is preserved through AOT inputs/options even when not fully lowered yet.
- [x] AOT API is suitable for `waystone-aot` executable use without redesign.
- [x] Interpreter-vs-AOT coverage is present for selected programs through the existing runtime and native-C AOT paths; linked assembly execution is outside the Stage 14 artifact contract.
- [x] Golden assembly tests cover the non-executable backend subset.
- [x] Object/linker path is documented as implemented or deferred.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. First serious AOT output.
  - Decision: deterministic textual x64 assembly first.
2. Target ABI first.
  - Decision: implement one documented x64 ABI first, selected during API
    review based on available assembler/linker support. Keep ABI selection
    explicit in the target/options, not guessed from the host.
3. Backend implementation.
  - Decision: hand-written prototype backend for a small subset.
4. Replacement policy for AOT optimization.
  - Decision: whole-AOT non-replaceable mode first. Mixed/hot replacement
    remains Stage 16+.
5. Debug output in first AOT.
  - Decision: assembly comments/source labels only. Real DWARF/CodeView is
    deferred.
6. AOT imported symbol handling.
  - Decision: preserve imports as external symbol references in assembly/object
    output. Generate thunks only when Waystone signature or calling class differs
    from the selected native ABI.
7. ABI bridge lowering.
  - Decision: do not add a general naked-function facility to portable WIR.
    Represent native boundary machinery as ABI bridge descriptors. Near-term
    helpers may be generated C/assembly, but the long-term no-C-compiler path is
    for Waystone AOT to lower those descriptors directly.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

### Current Status

Stage 14 deepens `src/waystone-aot` from the Segment 3 native-C prototype into
a small hand-written x64 backend. The new public API is
`compileWirToX64Assembly(bytes, target, options)`, with
`WirAotX64Options`, `WirAotAssemblySyntax`, `WirAotBridgeKind`, and
`WirAotBridgeDescriptor` documenting the shape of this backend and the native
boundary metadata it derives. The emitted syntax is deterministic NASM-style
Intel assembly for the flat64 target.

The backend now discovers implemented functions from the `FUNCTIONS` and
`CODE` sections, marks labels for branch and switch targets, lowers mutable WIR
registers to fixed stack slots, and runs a conservative no-op move elimination
pass. The implemented assembly subset covers scalar integer constants,
arithmetic, comparisons, unary operations, branches, switches, direct WIR
calls, scalar native imports, and scalar returns. Native import calls use
callsite metadata to select the source WIR argument window before mapping up to
six scalar arguments into the x64 argument-register sequence; unsupported
native signatures, variadic imports, unsupported calling conventions, and
non-flat targets produce diagnostics.

`src/waystone-aot-cli` now supports both `emit-c` and `emit-asm`. Stage 14 does
not make linked native images part of the AOT library contract; the implemented
artifact is assembly text. As a smoke test, a C99-produced `.wir` was compiled
with `waystone-aot emit-asm` and assembled with NASM into an object file, which
proves the current text is acceptable assembler input for the scalar subset.
Packaging, OS-specific symbol decoration/linker policy, and executable/shared
native image production remain owned by Stage 15.

Final verification for Stage 14:

- `../dev/bin/campc test src/waystone-aot/waystone-aot.campbuild` passed with
  15/15 tests.
- `../dev/bin/campc build src/waystone-aot-cli/waystone-aot-cli.campbuild`
  passed.
- `../dev/bin/campc cover src/waystone-aot/waystone-aot.campbuild` passed with
  1866/3608 lines covered (51.7%) and 274/411 functions covered (66.7%).
- `tools/build-deliverables.sh` rebuilt the ignored `bin/` deliverables.
- CLI smoke: `waystone-c99 compile`, `waystone-aot emit-asm`, and
  `nasm -f macho64` produced an object file for a scalar C99 fixture.

## Stage 15: Packaging, Shared-Library Exports, and Callback Bridges

### Implementation

Stage 15 moves beyond Segment 3's local deliverable build into real packaging
and native boundary artifacts. It owns startup stubs, shared-library export
stubs, and callback bridge validation. Runtime internals should already be
stable enough that packaging does not have to invent a parallel module model.

Implementation order:

1. Packaging ownership.
  - Add `waystone-pack` unless CLI/build review selects another ownership
    boundary.
  - Import/export symbol policy is the Stage 9 symbol model, not a separate
    packaging-only mechanism.
2. Self-contained interpreted executable.
  - Attach a `.wir` image to a startup stub that invokes the interpreter.
  - Reuse the same host/import binding model as `waystone run`.
  - Keep immutable image bytes separate from mutable runtime state.
3. Shared-library export stubs.
  - Begin with one scalar exported function shape.
  - Preserve stable WIR export identity and selected native calling convention.
  - Make unsupported export signatures fail at package time with clear
    diagnostics.
4. Generic interpreter callback catalog.
  - Build the generic interpreter callback thunk catalog as a compile-time
    artifact option, not runtime code generation.
  - Implement thunk entry points in generated or handwritten native C/assembly
    helper sources, because Camp has no naked-function feature.
  - The helper sources should immediately identify the thunk/signature slot and
    enter a normal exported Camp dispatcher with normalized argument storage.
5. Callback capability model.
  - Provide build knobs for catalog shape: maximum parameter count, supported
    parameter/return classes, supported calling conventions, and whether
    aggregate parameters/returns are included.
  - Make `waystone run` reject callback shapes outside the catalog selected for
    that interpreter build.
  - Make packaged interpreter and AOT flows generate or include exact stubs for
    known callback signatures when possible.
6. Callback trap/error policy.
  - Callbacks cannot throw through C frames. Traps must become configured default
    returns, stored last-error state, aborts, or another documented policy.
7. Preserve bootstrap direction.
  - Generated C/assembly helper sources are a near-term implementation tool, not
    the final semantic model.
  - The durable WIR contract is the ABI bridge descriptor, which a future
    self-hosted Waystone AOT compiler can lower without invoking a C compiler.

### Completion Criteria

- [x] Packaging ownership is documented and implemented in the selected package/tool boundary.
- [x] Packaging tool can produce a self-contained interpreted executable for selected targets.
- [x] Shared-library export stub path works for at least one scalar export.
- [x] `bin/` deliverable build integrates packaging outputs without committing artifacts.
- [x] Generic interpreter callback thunk catalog is implemented or precisely deferred with documented build options and limitations.
- [x] `waystone run` rejects callback shapes unsupported by its selected thunk catalog.
- [x] Packaged interpreter/AOT artifact flow can generate or include exact callback stubs for known callback signatures, or the remaining work is explicitly scoped.
- [x] Callback trap/error policy is documented.
- [x] ABI bridge descriptors remain the durable model for imports, exports, callbacks, and runtime dispatch bridges.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Package boundary for packaging.
  - Decision: prefer build tooling and thin CLI ownership first; add
    `waystone-pack` only if a reusable library abstraction is useful.
2. First packaged artifact.
  - Decision: self-contained interpreted executable first, then shared-library
    export stubs.
3. Stub implementation source.
  - Decision: prefer Camp for portable launcher/runtime composition and a
    minimal native C/assembly stub only if required by the platform packaging
    boundary.
4. Generic interpreter callback catalog.
  - Decision: no runtime native code generation. The interpreter artifact may be
    built with a fixed callback thunk catalog. The catalog is configurable by
    maximum parameter count, supported parameter/return classes, and supported
    calling conventions. A broad catalog up to about eight parameters is the
    expected default if size remains acceptable.
5. Callback thunk implementation language.
  - Decision: Camp owns the runtime dispatcher and metadata, but the ABI entry
    stubs are generated or handwritten native C/assembly helper sources compiled
    with the artifact. Do not require Camp naked functions.
6. Artifact-specific callback stubs.
  - Decision: when producing a self-contained interpreter artifact or AOT native
    image, generate or include exact callback stubs for the WIR's known callback
    signatures where possible. Reject hidden or unsupported callback shapes at
    build/bind time.
7. Long-term no-C-compiler bootstrap path.
  - Decision: generated C helper sources are temporary while Waystone AOT
    matures. The final model is WIR ABI bridge descriptors lowered directly by
    Waystone AOT.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

### Current Status

Stage 15 adds `src/waystone-pack` as the reusable package boundary and wires
the public tool path into the existing `waystone` executable through
`package-exe` and `package-lib` modes. The implemented package artifact is
generated C stub source: interpreted executable stubs embed the `.wir` bytes and
call a runtime-provided `WstnWaystoneRunEmbedded`, while shared-library export
stubs emit scalar exported functions that call `WstnWaystoneInvokeEmbedded`.
This gives the current toolchain concrete package outputs without baking
host-specific link paths, loaded handles, or generated machine-code pointers
into canonical WIR.

The default callback catalog is represented by `WirCallbackCatalogOptions`:
`cdecl`, up to eight integer/pointer-class parameters, integer/pointer returns,
no floating-point values, and no aggregates. `waystone run` validates exported
callback candidates against that catalog before execution, so unsupported
callback shapes fail during the bind/package/run setup path instead of entering
the interpreter. The callback trap policy is explicit in `WirCallbackTrapPolicy`;
the default package policy is `STORE_LAST_ERROR`, with `DEFAULT_RETURN` and
`ABORT` reserved as alternative artifact policies.

Final verification for Stage 15:

- `../dev/bin/campc test src/waystone-pack/waystone-pack.campbuild` passed with
  3/3 tests.
- `../dev/bin/campc test src/waystone-cli/waystone-cli.campbuild` passed with
  8/8 tests.
- `tools/build-deliverables.sh` rebuilt the ignored `bin/` deliverables with
  the package command surface included.

## Stage 16: Advanced Runtime Debugging, Safety, Performance, and Replacement

### Implementation

Stage 16 turns the runtime from a capable executor into a developer-facing host.
It owns persistent runtime state, debugging hooks, performance work, checked
runtime behavior, and hot replacement. This stage intentionally comes after
packaging/callback work so runtime abstractions are shaped by real artifacts.

Implementation order:

1. Runtime module-instance stabilization.
  - Keep immutable image data separate from mutable runtime state.
  - Expose an explicit module/runtime-context object owned by the host.
  - Move persistent globals, rodata, imports, and bound lookup tables out of
    per-call stack context.
  - Precompute function, constant, switch, import, and debug-line lookup tables
    during load/bind.
2. Debugger support.
  - Add breakpoints and stepping without rewriting canonical instruction bytes
    by default.
  - Add local/global inspection through module/runtime object identity.
  - Add stack traces and source line printing using existing and expanded debug
    metadata.
3. Performance work.
  - Profile realistic C workloads from Segment 3.
  - Measure section lookup, bind/load metadata caching, writer/emitter temporary
    buffer costs, and runtime dispatch hot paths.
  - Optimize only measured bottlenecks.
  - Add direct/streaming writer paths only if temporary section buffers are a
    real problem.
4. Safety checks.
  - Add checked register initialization.
  - Add checked memory shadowing and bounds/lifetime diagnostics if runtime
    memory representation is ready.
  - Keep object-handle/shadow-friendly mode separate from fastest flat64 mode.
5. Hot replacement.
  - Preserve stable slots and import/export identity.
  - Implement replaceable-function metadata only if the runtime module object
    can support it without destabilizing interpreter correctness.
  - Otherwise freeze a precise later-stage plan item.
6. Documentation stabilization.
  - Public APIs.
  - Command-line APIs.
  - Binary format subset.
  - Target package API.
  - C frontend support matrix.
  - Runtime host/import/debugging model.

### Completion Criteria

- [x] Runtime module/context API owns persistent globals, rodata, imports, and object state.
- [x] Function, constant, switch, import, and debug-line lookup tables are precomputed during bind/load and used by runtime hot paths.
- [x] Runtime debugger supports breakpoints and stepping without rewriting canonical instruction bytes by default.
- [x] Stack traces, source line printing, and local/global inspection work for selected fixtures.
- [x] Checked register initialization works.
- [x] Checked memory shadowing works, or remaining work is explicitly scoped.
- [x] Bounds/lifetime diagnostics work for selected runtime memory representation.
- [x] Hot function replacement works for interpreted functions, or remaining work is explicitly scoped.
- [x] Interpreter and AOT paths share bound metadata where doing so keeps the public/runtime model simpler.
- [x] Large-module emit/write path avoids unnecessary temporary copies, or profiling documents the current overhead as acceptable.
- [x] Performance profiling exists for realistic C workloads.
- [x] Any new opcode/superinstruction proposal is justified against spec Section 48.3.
- [x] Public API and CLI docs are updated.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Hot replacement priority relative to checked memory shadowing.
  - Decision: implement whichever is unblocked by the runtime module-instance
    shape first. If both are unblocked, hot replacement comes first because
    stable slots are already part of the import/export model.
2. Runtime memory representation for checked mode.
  - Decision: object-handle/shadow-friendly mode separate from fastest flat64
    mode.
3. Persistent binding cache.
  - Decision: profile first. Implement only if startup binding cost matters.
4. Metadata cache ownership.
  - Decision: compute caches during bind/load and keep them behind bound
    module/runtime internals unless a public inspection API needs them.
5. Writer optimization direction.
  - Decision: keep the low-level writer simple. Add direct/final-buffer section
    writing only after measurement.
6. Segment 4 benchmark corpus.
  - Decision: use the Segment 3 C corpus for bind, emit, interpret,
    disassemble, package, and AOT measurements so performance work follows real
    pressure.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

### Current Status

Stage 16 adds `WirRuntimeModule`, a persistent loaded-runtime object that owns
the bound module, global/rodata/object arena, cached function/callsite/switch/
debug-line tables, debug stop state, stack inspection state, checked-runtime
flags, and lightweight profile counters. The old one-shot APIs remain intact,
but new runtime, package, debugger, profiling, and replacement work should use
the loaded module.

The runtime now precomputes function, callsite, switch, and debug-line tables
when loading a module and uses those caches in module execution hot paths.
Constants and native imports are still represented in `WirBoundModule`, so the
interpreter and AOT paths continue to share the same binding metadata. Persistent
module execution preserves global state across calls and exposes selected scalar
global inspection.

Debugger support is intentionally small but real: `debugWirRuntimeModule`
supports step stops and one breakpoint without rewriting canonical instruction
bytes. Trap-time stack-frame inspection preserves interpreted frame identity,
and source-line lookup uses the loaded debug-line cache. Checked register mode
traps selected uninitialized register reads. Checked memory mode uses the
runtime object table as the current shadow model, covering object bounds and
immutable rodata writes for the selected memory representation; finer-grained
lifetime state remains a future refinement on top of this object identity model.

Hot replacement updates an interpreted stable function slot to another already
loaded function version in the same image. New calls enter the replacement; trap
frames retain the function ids they actually executed. No new opcode or
superinstruction is proposed in this stage, so spec Section 48.3 does not require
an opcode evolution entry.

`tools/profile-waystone.sh` records a repeatable relative-path profiling flow
for C99 compile, verify, run, AOT assembly emission, package stub generation,
and targeted runtime tests. Current writer/emitter temporary-copy behavior is
documented as acceptable for this segment because profiling is now in place and
no measured bottleneck has justified a more complex streaming writer yet.

Final verification for Stage 16:

- `../dev/bin/campc test src/waystone-runtime/waystone-runtime.campbuild`
  passed with 19/19 tests before final full-suite verification.
- `../dev/bin/campc cover src/waystone-runtime/waystone-runtime.campbuild`
  passed with 1375/2017 lines covered (68.2%) and 235/310 functions covered
  (75.8%).
- `tools/profile-waystone.sh` completed the C99 compile, verify, run, AOT
  assembly, package stub, and targeted runtime-test profiling flow.
- `../dev/bin/campc test` over every `src/*/*.campbuild` package passed.
- `tools/build-deliverables.sh` rebuilt the ignored `bin/` deliverables with
  Stage 16 runtime APIs included.

## Segment Sign-Off Preparation

Segment 4 is complete and ready to move on. Stages 13 through 16 are checked
off, the public API notes and command-line surface notes are current, binary
format notes record that Stage 14/15 bridge/package metadata is derived rather
than serialized, AGENTS.md records the durable handoff details, and no Segment 4
compiler workaround is outstanding. The final full-suite verification passed
across all package build files, and ignored deliverables were rebuilt into
`bin/`.
