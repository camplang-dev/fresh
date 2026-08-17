# Waystone Segment 3 Plan: C99 Hardening, Non-Flat Target, AOT, Packaging, and Advanced Runtime

Status: future living plan, intentionally broad.

This segment makes Waystone prove itself beyond the flat interpreter path. It
hardens the C99 producer, implements full varargs and more complete C semantics,
adds one genuinely non-flat target, proves AOT compilation, and then turns to
packaging, performance, and advanced runtime capabilities. Hot replacement and
checked memory shadowing remain important, but they are placed late because the
earlier phases must preserve the semantic structure that makes those features
possible.

This segment still does not include a direct Camp-to-WIR backend. That belongs
to a future phase 13 or later, likely as part of Camp becoming self-compiling.

Relevant specification anchors:

- Section 2.4, native-quality AOT outcomes.
- Section 2.5, support modern, legacy, and embedded C targets.
- Section 2.7, debugging and replaceable functions.
- Sections 11 and 12, memory model and target-defined semantic extensions.
- Section 13, functions, symbols, replacement, imports, and exports.
- Section 30.10 and 30.11, variadic calls and setjmp/longjmp.
- Sections 34 and 35, debugger implementation and hot replacement.
- Section 36, interpreter performance guidance.
- Section 37, runtime safety and sandboxing.
- Section 38, AOT compiler architecture.
- Sections 39 through 43, native/non-flat lowering examples.
- Section 45, front-end producer guidance.
- Section 46, target package interface.
- Section 51.2 through 51.5, AOT proof, debugging/checked runtime, non-flat target, and performance refinement.
- Section 52, conformance checklists.

## Segment Outcomes

At the end of Segment 3:

- The C99 producer supports a broad enough subset to compile meaningful real C libraries or library slices.
- Full varargs support exists through descriptors, runtime intrinsics, and AOT lowering plans.
- At least one non-flat target proves address spaces, pointer flavours, placement/calling classes, conversions, and extended accesses.
- A prototype x64 AOT path can compile verified/bound WIR to assembly or object output.
- Packaging tools can attach WIR to startup stubs and begin shared-library export stub work.
- Runtime diagnostics, debugging, profiling, and performance behavior are substantially improved.
- Runtime module-instance state, bound metadata caches, and hot-path lookup
  structures are designed for larger C-produced programs rather than only
  small Segment 2 fixtures.
- Large-module writer/emitter behavior is measured and either optimized or
  documented as acceptable for the next segment.
- Hot replacement and checked memory shadowing are either implemented or precisely scoped for follow-up if the segment becomes too large.
- Direct Camp-to-WIR remains explicitly deferred to a future phase 13+.

## Overall Checklist

- [ ] Stage 9 completed: C99 hardening, full varargs, and larger C corpus.
- [ ] Stage 10 completed: one non-flat target and extension binding.
- [ ] Stage 11 completed: prototype AOT compiler.
- [ ] Stage 12 completed: packaging, advanced runtime, performance, and long-term stabilization.
- [ ] Segment 3 absorbs any larger runtime/emitter architecture items promoted from the Segment 2 post-review backlog.
- [ ] Segment 3 public APIs reviewed and documented.
- [ ] Segment 3 command-line surfaces reviewed and documented.
- [ ] All Segment 3 tests pass with `../../dev/bin/campc`.
- [ ] No unresolved Segment 3 compiler workarounds remain, or each remaining workaround is documented here and in `../../dev/tests/OutstandingBugs.md`.
- [ ] Segment 3 plan frozen after completion.

## Standing Segment Rules

- Do not begin a stage until design decisions are answered.
- Present decision questions plus likely answers before implementation.
- Keep tests colocated with each package; keep top-level integration tests minimal and cross-layer.
- Use `../../dev/bin/campc`.
- Do not introduce a direct Camp-to-WIR backend in this segment.
- Use existing external C compilers as optional oracles, not as the primary WIR producer, unless a later decision explicitly changes this.
- Make regular commits only after relevant tests pass.
- Follow the compiler bug protocol from Segment 1.

## Stage 9: C99 Hardening, Full Varargs, and Larger Corpus

### Implementation

Grow the custom C99 frontend and producer from skeleton to practical compiler frontend for meaningful C code. This stage should still be incremental: compile curated library slices before attempting whole projects.

Primary implementation areas:

- More complete C declarator handling.
- Translation units and linkage.
- Header/preprocessor strategy.
- Integer constant expressions and enum behavior.
- Initializer completeness, including designated initializers.
- Bit-fields.
- Volatile and access descriptors.
- Floating and conversion edge cases as needed.
- Full variadic calls:
  - variadic callsite actual type records;
  - `va_start`, `va_arg`, `va_copy`, `va_end` intrinsics;
  - interpreter varargs area;
  - native import thunk policy.
- Library/import modeling for common C runtime functions.
- Differential tests against external compiler output where practical.
- Curated real-C corpus:
  - small single-file programs;
  - selected zlib/libpng-like slices;
  - focused conformance cases for target-sensitive semantics.

Spec references:

- Section 6.2, preprocessor boundary.
- Section 9.3, enumerations.
- Section 9.6, structures/unions and bit-fields.
- Section 11.6, volatile accesses.
- Section 14 and 16, constants and constraints.
- Section 24.7 and 24.8, bit-field instructions.
- Section 30.10, variadic calls.
- Section 45, front-end producer guidance.
- Section 52.1, producer checklist.

### Completion Criteria

- [ ] C frontend supports the selected practical C99 subset.
- [ ] Full varargs descriptors and runtime support work for interpreted execution.
- [ ] `va_*` intrinsics are represented and documented.
- [ ] Bit-field layout/access works for flat target.
- [ ] Volatile access descriptors work for flat target.
- [ ] Initializer and constant-expression coverage is broad enough for selected corpus.
- [ ] Differential test policy is stable and documented.
- [ ] At least one meaningful external C library slice compiles to WIR and executes relevant tests.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. C preprocessor strategy: build custom preprocessor, require preprocessed input temporarily, or hybrid?
  - Best guess: hybrid; accept preprocessed input early, then grow custom preprocessing for package ingestion.
2. First real C corpus target.
  - Best guess: start with small curated code, then zlib slice before larger libraries.
3. Varargs internal representation.
  - Best guess: VM varargs area described by callsite actual types, not native ABI layout.
4. Native libc strategy for interpreted runtime.
  - Best guess: typed service/thunk layer, not raw host ABI reuse.
5. How strict to be about undefined behavior in frontend tests.
  - Best guess: defined C programs only for differential tests; separate checked-runtime diagnostics later.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 10: One Non-Flat Target and Extension Binding

### Implementation

Implement one target that cannot be honestly modeled as flat LP64. This stage exists to catch accidental assumptions in the binder, interpreter, emitter, C frontend, and tests.

Candidate targets from the spec:

- AVR flash/data spaces.
- 8051 data/idata/xdata/code/generic pointers.
- 16-bit x86 near/far/huge pointers and far calls.

Primary implementation areas:

- Extension IDs and namespacing for address spaces, pointer flavours, placement classes, and calling classes.
- Target package binding for selected non-flat target.
- Pointer value representation for selected target.
- Extended `LOAD.X`, `STORE.X`, `VLOAD`, `VSTORE` behavior as needed.
- Pointer conversion descriptors.
- Placement constraints.
- Calling-class binding where selected target requires it.
- Non-flat late constants and constraints.
- C frontend extension spelling strategy, if source tests use target-specific qualifiers.
- Tests that pass on the non-flat target and fail with precise binding diagnostics on unsupported targets.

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

- [ ] One non-flat target is selected and documented.
- [ ] Required extension entities bind for the selected target.
- [ ] Unsupported extension use fails during target binding with precise diagnostics.
- [ ] Pointer arithmetic/comparison/conversion tests cover behavior that differs from flat target behavior.
- [ ] Extended access descriptors execute or are cleanly rejected as target-unsupported.
- [ ] Placement/calling classes are represented at least to the extent required by the selected target subset.
- [ ] C frontend can emit selected target-specific pointer/address-space constructs or `.wirs` fixtures cover them.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Which non-flat target first?
  - Best guess: AVR flash/data if we want a contained address-space/access proof; 16-bit x86 if we want near/far pointer arithmetic pressure earlier.
2. Scope: interpreter-only non-flat target first, or AOT-aware from the start?
  - Best guess: interpreter binding/execution first; AOT lowering awareness documented but not fully implemented until Stage 11.
3. Source extension spelling for C frontend.
  - Best guess: keep namespace-explicit internal representation; choose source spelling only after target selection.
4. Pointer representation in runtime.
  - Best guess: target-specific opaque value or object-handle form rather than forcing flat numeric addresses.
5. How much placement/calling-class behavior to implement.
  - Best guess: enough to prove the selected target's semantics, not all extension machinery at once.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 11: Prototype x64 AOT Compiler

### Implementation

Build the first AOT proof. The AOT compiler consumes verified and bound WIR; it does not parse C directly and does not use interpreter register/call conventions as the native ABI.

Primary implementation areas:

- `waystone-aot` package.
- CFG construction from mutable-register WIR.
- Internal SSA lifting.
- Constant folding and simple cleanup.
- Preservation of semantic facts:
  - signed no-overflow from `.S`;
  - wrapping from `.W`;
  - field identity before offset lowering;
  - pointer/address-space facts;
  - volatile and alias information where supported.
- x64 backend choice:
  - emit assembly first; or
  - emit object files directly; or
  - use a small backend abstraction.
- Native ABI lowering for direct calls, scalar returns, and selected aggregate cases.
- Object/relocation or assembly/linker integration.
- Interpreter-vs-AOT differential tests.

Spec references:

- Section 38, AOT compiler architecture.
- Section 39, native lowering examples for modern targets.
- Section 45, producer guidance.
- Section 52.3, AOT compiler checklist.

### Completion Criteria

- [ ] AOT package builds.
- [ ] CFG construction works for functions with branches and switches.
- [ ] SSA lifting works for mutable registers at joins.
- [ ] Simple optimization pass runs without changing behavior.
- [ ] x64 output works for scalar arithmetic and direct calls.
- [ ] Native ABI lowering does not assume Waystone call-base registers are native argument registers.
- [ ] Interpreter-vs-AOT tests pass for selected programs.
- [ ] Object/assembly output path is documented.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. First AOT output: assembly text, object file, or linker-invoked executable?
  - Best guess: assembly text first, then object/linker integration.
2. Target ABI first: System V AMD64, Microsoft x64, or host-selected?
  - Best guess: System V AMD64 if developing primarily on macOS-like Unix; decide based on actual supported host/toolchain.
3. Backend implementation: hand-written prototype or integrate an existing backend?
  - Best guess: hand-written prototype for a tiny subset to keep dependency and semantics visible.
4. Replacement policy for AOT optimization.
  - Best guess: whole-AOT non-replaceable mode first; mixed/hot replacement later.
5. Debug output in first AOT.
  - Best guess: none or line comments in assembly; real DWARF/CodeView later.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 12: Packaging, Advanced Runtime, Performance, and Stabilization

### Implementation

Turn the working system into a more complete platform. This stage is intentionally broad and may be split later if Segment 3 becomes too large. It gathers packaging/stubs, runtime debugging depth, hot replacement, checked memory shadowing, sandboxing policy, and performance refinement.

Primary implementation areas:

- Packaging/build tools:
  - attach `.wir` to startup stub;
  - produce self-contained interpreted executable;
  - shared library stubs for exported WIR functions;
  - import/export symbol policy;
  - linker integration, likely starting with `lld-link` or platform equivalent if still desired.
- Advanced debugging:
  - local/global inspection;
  - richer location lists;
  - breakpoints via immutable-code debug loop;
  - stepping;
  - debug expression side evaluator.
- Hot replacement:
  - stable function slot updates;
  - version lifetime tracking;
  - active frame behavior;
  - debugger/profiler references.
- Checked runtime:
  - checked register initialization;
  - checked memory shadowing;
  - use-after-lifetime and bounds diagnostics;
  - optional sandbox policies.
- Runtime architecture:
  - persistent module-instance state owned outside individual function frames;
  - stable execution-context API for globals, object storage, imports, and
    debugger/profiler state;
  - precomputed runtime lookup tables for functions, constants, switches, and
    debug line mappings;
  - shared bound metadata shape for interpreter and AOT where practical.
- Performance:
  - realistic C workload profiling;
  - dispatch and side-table layout measurements;
  - default vs extended memory path tuning;
  - section lookup and metadata-cache measurements during bind/load/runtime;
  - large-module emitter/writer copy and allocation measurements;
  - direct or streaming writer path if temporary section buffers become a
    bottleneck;
  - selected semantic superinstructions only if justified.
- Documentation stabilization:
  - public APIs;
  - command-line APIs;
  - binary format subset;
  - target package API;
  - C frontend support matrix.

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

- [ ] Packaging tool can produce a self-contained interpreted executable for selected targets.
- [ ] Shared-library export stub scope is implemented or precisely deferred with documentation.
- [ ] Runtime debugger supports breakpoints and stepping without rewriting canonical instruction bytes by default.
- [ ] Hot function replacement works for interpreted functions, or remaining work is explicitly scoped.
- [ ] Checked register initialization works.
- [ ] Checked memory shadowing works, or remaining work is explicitly scoped.
- [ ] Bounds/lifetime diagnostics work for selected runtime memory representation.
- [ ] Runtime globals and module-instance mutable state persist outside a single function invocation.
- [ ] Function, constant, switch, and debug-line lookup tables are precomputed during bind/load and used by runtime hot paths.
- [ ] Interpreter and AOT paths share bound metadata where doing so keeps the public/runtime model simpler.
- [ ] Large-module emit/write path avoids unnecessary temporary copies, or profiling documents the current overhead as acceptable.
- [ ] Performance profiling exists for realistic C workloads.
- [ ] Any new opcode/superinstruction proposal is justified against spec Section 48.3.
- [ ] Public API and CLI docs are updated.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Split Stage 12 into multiple segments?
  - Best guess: likely yes after Stage 11; keep it as one placeholder until the project tells us where the complexity lands.
2. First packaging artifact: executable stub or shared library stub?
  - Best guess: executable stub first.
3. Stub implementation language and platform.
  - Best guess: native C/Camp stub once runtime ABI is stable enough.
4. Hot replacement priority relative to checked memory shadowing.
  - Best guess: implement hot replacement first if stable slots are already mature; checked memory shadowing if runtime diagnostics are the nearer pain.
5. Runtime memory representation for checked mode.
  - Best guess: object-handle/shadow-friendly mode separate from fastest flat mode.
6. Persistent binding cache in Stage 12?
  - Best guess: only after profiling shows startup binding cost matters.
7. Direct Camp-to-WIR backend?
  - Best guess: no. Explicitly defer to future Phase 13+ and self-compiling Camp work.
8. Runtime execution-context API.
  - Best guess: expose an explicit module-instance/runtime-context object
    owned by the host, with function calls borrowing it instead of allocating
    globals per call.
9. Metadata cache ownership.
  - Best guess: compute caches during bind/load and keep them behind bound
    module/runtime internals unless a public inspection API needs them.
10. Writer optimization direction.
  - Best guess: keep the low-level writer simple, then add a direct/final-buffer
    section writer or measured emitter finish path for large modules.
11. Segment 3 benchmark corpus.
  - Best guess: use the Stage 9 curated C corpus for bind, emit, interpret,
    disassemble, and later AOT measurements so performance work follows real
    pressure.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.
