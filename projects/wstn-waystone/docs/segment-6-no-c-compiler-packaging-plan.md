# Waystone Segment 6 Plan: No-C-Compiler Native Packaging

Status: planned living plan.

Segment 6 removes the C compiler from Waystone's normal executable and
shared-library packaging loop. Segment 5 proves package semantics with generated
C stubs; Segment 6 replaces that bootstrap path with native assembly stubs,
direct object-file emission, statically linkable interpreter runtime artifacts,
and proper Linux, macOS, and Windows executable/shared-library support.
Requiring an assembler is acceptable for the first part of this segment.
Requiring a C compiler for packaging is not acceptable by Segment 6 sign-off.

The long-term fully self-contained goal, where Waystone writes final executable
and shared-library images directly or drives a bundled linker without relying on
platform link tools, remains out of scope for Segment 6. That goal should be
revisited when Camp, Waystone C99, and Waystone AOT are mature enough for the
Camp compiler and Waystone runtime to participate in their own bootstrap chain.

The primary runtime distribution model for Segment 6 is static interpreter
linking. Shared-library runtime linking must remain possible for embedders and
debugging, but it is not the normal path for packages or for future Camp
compiler integration. The expected future Camp shape is that the Waystone
interpreter is statically linked into `campc`, allowing `campc run` and debugger
flows to execute `.wir` directly and, eventually, compile and run through
in-memory WIR without exposing Waystone as a required user-facing dependency.

## Specification Anchors

- Section 13.4, imports, exports, stable function slots, and ABI bridge
  descriptors.
- Section 33, loader/binder sequence.
- Section 36, interpreter performance and runtime dispatch.
- Section 38 and 39, AOT/native packaging relation.
- Section 46, target package interface.
- Section 47, diagnostics.
- Section 52, conformance checklists.
- Existing Segment 4 notes on ABI bridge descriptors and callback thunk
  catalog direction.
- Existing Segment 5 package API and generated-C bootstrap implementation.

## Starting Point

Current `waystone package-exe` and `waystone package-lib` commands emit
self-contained generated C source, plus manifest/header sidecars. The generated
C embeds the WIR bytes and includes a compact interpreter runtime. The helper
`waystone-package-native` invokes `CC` or `cc` to produce a native executable or
shared library.

That is useful for proving semantics but is not the desired Waystone
architecture. Any step that requires a user to have a C compiler installed keeps
Waystone in proof-of-concept territory for the packaging use case. The desired
installed-toolchain shape is that Camp/Waystone can compile C99 to WIR, run WIR,
and package WIR as native executable/shared-library artifacts with no external C
compiler.

Current gaps relevant to Segment 6:

- Runtime entry points such as embedded-image startup and export invocation live
  in generated C, not in stable reusable Waystone runtime ABI entry points that
  can be statically linked into packages or into `campc`.
- Generated package stubs are C source, not native assembly or object code.
- `tools/package-native.sh` uses the C compiler driver as both compiler and
  linker.
- Direct object-file writing does not exist yet.
- Linux x86/x64, macOS x64/arm64, and Windows x86/x64 executable/shared-library
  package outputs are not first-class.
- Generated shared-library exports reject aggregates until C ABI
  classification and naming are stable.

## Segment Outcomes

At the end of Segment 6:

- Normal package production does not require a C compiler.
- `waystone package-exe` can produce a runnable native executable through a
  supported assembler/linker path and, where implemented, through direct object
  emission.
- `waystone package-lib` can produce a native shared library through a supported
  assembler/linker path and, where implemented, through direct object emission.
- Linux x86, Linux x64, macOS x64, macOS arm64, Windows x86, and Windows x64
  are first-class packaging targets at the descriptor/API level, with real
  executable/shared-library smoke coverage added as host/tool availability
  allows.
- Windows x86 and Windows x64 are first-class packaging targets near the
  beginning of the segment, including `.exe`, `.dll`, and import-library/export
  metadata where the selected linker requires it.
- The reusable Waystone runtime exposes stable ABI entry points that can be
  linked statically into packages and future `campc` artifacts. A shared runtime
  library remains possible, but static interpreter embedding is the primary
  implementation and testing focus.
- Runtime ABI entry points cover embedded WIR startup, interpreted function
  invocation, last-error state, package/runtime initialization, and debugger/run
  hooks needed by future `campc run`.
- Generated assembly/object stubs embed or reference WIR bytes, call the stable
  runtime ABI, map hosted `main` signatures, expose shared-library exports, and
  preserve the callback/last-error policy from Segment 5.
- Direct object emission can produce relocatable package stub objects without an
  assembler for at least one supported object format, with an explicit path to
  Mach-O, ELF, and COFF parity.
- The generated-C bootstrap path remains available for debugging and comparison,
  but is not the default claim for no-C-compiler packaging.
- Build scripts put no-C-compiler package deliverables and static runtime
  artifacts into ignored `bin/` or `tmp/`, never tracked source.
- Documentation tells users exactly which external native tools are still
  required: assembler/linker for the assembly backend, linker only for direct
  object emission, and no C compiler for either normal Segment 6 path.

## Overall Checklist

- [ ] Stage 32 completed: platform ABI/runtime packaging foundation, static
  interpreter runtime artifacts, and Windows baseline.
- [ ] Stage 33 completed: assembler-based package stubs and no-C-compiler
  executable/shared-library packaging.
- [ ] Stage 34 completed: direct object-file package stub emission.
- [ ] Stage 35 completed: cross-platform packaging integration, documentation,
  coverage review, and sign-off preparation.
- [ ] Segment 6 package paths no longer require a C compiler for normal
  executable/shared-library packaging.
- [ ] Linux x86/x64, macOS x64/arm64, and Windows x86/x64 package targets are
  first-class in descriptors, diagnostics, and documentation.
- [ ] Windows x86/x64 package support is usable and documented.
- [ ] Static interpreter linking is the primary package/runtime path; shared
  runtime linking remains possible but secondary.
- [ ] Generated-C package mode remains available but is documented as bootstrap
  and diagnostic support.
- [ ] All Segment 6 public package/runtime/CLI APIs are reviewed before being
  frozen.
- [ ] All Segment 6 tests pass with the current development Camp compiler.
- [ ] No unresolved Segment 6 compiler workarounds remain, or each remaining
  workaround is documented here and in the compiler bug log.
- [ ] Segment 6 plan frozen after completion.

## Standing Segment Rules

- Removing the C compiler from packaging is the primary architectural goal.
  Do not introduce a new required C compilation step in normal package flows.
- Requiring an assembler and linker is acceptable in Stage 33. Requiring only a
  linker is the target for Stage 34 and later.
- Treat Linux x86/x64, macOS x64/arm64, and Windows x86/x64 as first-class
  platform targets in descriptors, diagnostics, and public APIs.
- Treat Windows x86 and Windows x64 as first-class targets from the start of the
  segment, not ports at the end.
- Optimize design and tests around Waystone as an underlying engine for Camp:
  statically linked into `campc`, able to run/debug `.wir`, and not necessarily
  exposed to casual Camp users.
- Prefer statically linking the interpreter runtime into packaged artifacts and
  future Camp compiler artifacts. Dynamic/shared runtime linking is useful for
  embedders and diagnostics but should not drive the default architecture.
- Prefer boring platform conventions:
  - cdecl/stdcall-style x86 and Win64 calling convention plus COFF/PE
    terminology on Windows.
  - i386 System V, System V x64, and ELF terminology on Linux.
  - macOS x64, macOS arm64, and Mach-O terminology on macOS.
- Keep WIR bytes and package manifests free of local absolute paths.
- Keep tests colocated with the package or layer they exercise.
- Use targeted tests while iterating and a full package suite before signing off
  each stage.
- Use generated-C packages only as a comparison oracle or debugging aid during
  this segment, not as evidence that no-C-compiler packaging is complete.
- If an external assembler, linker, SDK, or platform tool is optional in a test,
  skip or mark that smoke test clearly when the tool is not present. Core unit
  tests must still cover object/assembly text structure without requiring every
  platform tool to be installed.
- Follow the compiler bug protocol from `AGENTS.md`.

## Expected Package And Tooling Changes

- `src/waystone-pack` should keep owning package semantics, catalog validation,
  manifests, and CLI-facing package plans.
- Add a package such as `src/waystone-object` for object-file vocabulary and
  writers if direct object emission becomes more than a few private helpers.
- Add a package such as `src/waystone-platform` or keep platform descriptors in
  `waystone-pack` only if the surface remains small. Do not scatter COFF/ELF/
  Mach-O constants through unrelated packages.
- `src/waystone-lib` must expose stable runtime ABI entry points used by native
  stubs. These names must be reviewed for C ABI clarity before implementation.
- `src/waystone-cli` should expose package backend selection without making
  ordinary users understand every intermediate file.
- `tools/build-deliverables.sh` should place `waystone`, `waystone-c99`,
  `waystone-aot`, `waystone-package-native`, the Waystone static interpreter
  runtime archive/object, the optional Waystone shared/runtime library, and any
  platform helper scripts into ignored `bin/`.
- `tools/package-native.sh` may remain as the generated-C bootstrap helper, but
  a new no-C-compiler helper or CLI path should own assembler/linker and object
  linking flows.

## Balanced Testing Plan

- Each runtime ABI function added for native packaging needs unit tests at the
  library/API level and at least one package smoke test that calls it from a
  generated stub.
- Each assembly backend needs deterministic text tests plus a native smoke test
  when the assembler/linker are available. Descriptor/text tests must cover
  Linux x86/x64, macOS x64/arm64, and Windows x86/x64 even when not all native
  toolchains are installed locally.
- Each object writer needs binary structure tests for headers, sections,
  symbols, relocations, alignments, and string tables.
- Each linked artifact class needs at least one smoke:
  - executable entry returning a scalar status.
  - executable printing through interpreted WIR/libc import when available.
  - shared-library exported scalar function called from a host.
  - shared-library pointer/string export where supported.
  - floating export where supported.
  - trap path preserving last-error state.
- Windows x86/x64 tests must include PE/COFF structure checks even when a
  Windows linker is not available on the current development host.
- Optional platform integration tests may be gated by tool availability, but the
  no-C-compiler promise must be validated on at least one real platform before
  Segment 6 sign-off.
- Coverage should be measured for `waystone-pack`, any new object/platform
  package, and the runtime ABI/static-link additions. Native smoke tests should
  be recorded separately because linked artifact execution is outside Camp
  coverage.

## Stage 32: Platform ABI, Runtime ABI, Static Runtime Artifacts, And Windows Baseline

### Implementation

Make package/runtime/native-platform boundaries explicit before generating
assembly or object files. This stage brings Windows x86/x64 into the plan early,
defines every first-class desktop package target, and creates the reusable
runtime ABI/static runtime artifacts that native stubs will call.

Implementation work:

1. Define package target/platform descriptors.
  - platform family: Linux, macOS, Windows.
  - architecture: x86, x64, arm64 where supported.
  - first-class target names: `linux-x86`, `linux-x64`, `macos-x64`,
    `macos-arm64`, `windows-x86`, `windows-x64`.
  - object format: Mach-O, ELF, COFF.
  - executable/shared-library artifact naming.
  - symbol prefix/export rules.
  - pointer size and endianness.
  - supported calling conventions.
  - required external tools for assembly/link paths.
2. Define the stable runtime C ABI for native stubs.
  - embedded WIR startup.
  - startup with `argc`/`argv`.
  - interpreted function invocation by stable function id.
  - last-error query and reset.
  - package/runtime initialization and teardown handle.
  - debugger/run hooks required by future `campc run`.
3. Implement runtime ABI entry points in the Waystone runtime library.
  - Avoid requiring callers to implement interfaces across the ABI.
  - Use plain exported functions and ABI-friendly scalar/pointer parameters.
  - Keep ownership and lifetime rules explicit.
4. Produce statically linkable interpreter runtime artifacts.
  - runtime object or static archive for supported host targets.
  - stable symbol set for startup, invocation, last-error, and debugger/run
    entry points.
  - shared runtime library remains buildable for direct embedders and dynamic
    linking tests, but is not the default package model.
5. Update the packager to produce a package plan independent of generated C.
  - selected backend.
  - target platform.
  - stub kind.
  - embedded WIR symbol.
  - static runtime artifact dependency.
  - optional shared runtime dependency.
  - required exports.
  - generated intermediate paths.
6. Add Windows x86/x64 baseline support.
  - COFF/PE naming and symbol-export model.
  - x86 cdecl/stdcall-style scalar classification.
  - Win64 calling convention classification for supported scalar types.
  - `.exe`, `.dll`, and import-library/linker expectations.
  - diagnostics when required Windows tools are absent.
7. Preserve generated-C bootstrap mode.
  - Keep it available behind an explicit backend name.
  - Use it as a comparison oracle in tests.

### Completion Criteria

- [ ] Package target/platform descriptors exist and cover `linux-x86`,
  `linux-x64`, `macos-x64`, `macos-arm64`, `windows-x86`, and `windows-x64` at
  the metadata/API level.
- [ ] Windows x86 and Windows x64 have explicit object format, calling
  convention, symbol, export, executable, shared-library, and import-library
  policy.
- [ ] Stable runtime ABI entry point names and signatures are reviewed and
  documented before implementation.
- [ ] Waystone runtime provides statically linkable interpreter artifacts with
  the runtime ABI entry points needed by native stubs.
- [ ] Waystone shared/runtime library remains available as an optional embedding
  and dynamic-link artifact.
- [ ] Runtime ABI entry points can run an embedded image, invoke a function by
  id, report/reset last-error state, support `argc`/`argv` startup, and expose
  debugger/run hooks suitable for future `campc run`.
- [ ] Package planning separates semantic package intent from generated-C,
  assembly, and object backends.
- [ ] Package planning treats static interpreter linking as the primary runtime
  model and shared runtime linking as optional.
- [ ] Generated-C bootstrap mode remains available and explicitly named.
- [ ] Diagnostics identify unsupported platform/backend/tool combinations
  without local absolute paths.
- [ ] Targeted runtime, packager, and shared-library tests pass.
- [ ] Full package suite passes before the stage is checked off.
- [ ] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. What package target names should be used?
  - Decision: use `linux-x86`, `linux-x64`, `macos-x64`, `macos-arm64`,
    `windows-x86`, and `windows-x64`.
2. What runtime ABI naming convention should exported functions use?
  - Best guess: `WstnWirRuntime...` or `WstnWaystone...` names that read well
    from C and avoid exposing implementation classes.
3. Should runtime ABI calls use opaque handles or stateless one-shot calls?
  - Best guess: provide an opaque package/module handle for reusable library
    exports, plus one-shot helpers for simple executable startup.
4. How should Windows support be tested on non-Windows hosts?
  - Best guess: binary/descriptor tests always run; real link/run tests are
    gated on available Windows-capable assembler/linker or a Windows host.
5. Should generated-C mode remain the default?
  - Best guess: no. Keep generated C as `c-bootstrap`; make assembly/object
    backends the default as soon as they are usable on the selected host.
6. Is static or shared interpreter linking primary?
  - Decision: static interpreter linking is primary for packages and future
    `campc`; shared runtime linking remains possible but secondary.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 33: Assembler-Based Native Packaging

### Implementation

Replace generated C package stubs with generated assembly stubs for the first
no-C-compiler package path. This stage may require an assembler and linker, but
it must not require a C compiler.

Implementation work:

1. Add assembly stub generation.
  - executable startup stub.
  - shared-library export stubs.
  - embedded WIR bytes in a read-only/data section.
  - relocation references to statically linked runtime ABI functions.
  - platform symbol decoration and section syntax.
2. Implement calling convention stubs for the first-class targets.
  - Linux x86 scalar/pointer/integer/floating argument movement.
  - System V x64 scalar/pointer/integer/floating argument movement.
  - macOS x64 scalar/pointer/integer/floating argument movement.
  - macOS arm64 scalar/pointer/integer/floating argument movement.
  - Windows x86 scalar/pointer/integer/floating argument movement.
  - Win64 scalar/pointer/integer/floating argument movement.
  - return-value movement.
  - stack alignment, red-zone, shadow-space, frame-pointer, and unwind policy.
  - last-error/trap policy.
3. Wire assembler/linker orchestration.
  - discover or configure assembler/linker tools.
  - link package stubs with the static interpreter runtime artifact by default.
  - allow shared runtime linkage as an explicit non-default option.
  - support Windows x86/x64 `.exe` and `.dll` paths early.
  - avoid invoking `cc`, `cl`, or any C compiler driver for the normal path.
  - place generated `.asm`, `.o`/`.obj`, `.exe`, `.dll`/`.dylib`/`.so`, and
    manifests under ignored `bin/` or `tmp/`.
4. Update CLI.
  - backend selection for `package-exe` and `package-lib`.
  - clear diagnostics when a backend is unsupported on the selected platform.
  - generated-C bootstrap backend remains explicitly selectable.
5. Add native smoke tests.
  - executable scalar return.
  - executable hosted startup.
  - shared-library exported scalar call.
  - shared-library pointer/string call.
  - floating call where supported.
  - trap path and `WstnWaystoneLastError`/successor runtime ABI function.

### Completion Criteria

- [ ] `waystone package-exe` can generate assembly stubs for at least one real
  host platform without generating C.
- [ ] `waystone package-lib` can generate assembly export stubs for at least one
  real host platform without generating C.
- [ ] Assembly descriptor/text coverage exists for Linux x86/x64, macOS
  x64/arm64, and Windows x86/x64.
- [ ] Windows x86 and Windows x64 assembly syntax, symbol decoration, stack
  alignment, shadow space where applicable, and export/link policy are
  implemented or explicitly gated by tool availability.
- [ ] The assembler/linker path links the interpreter runtime statically by
  default, with shared runtime linkage only through an explicit option.
- [ ] The assembler/linker path never invokes a C compiler driver in normal
  no-C-compiler mode.
- [ ] Packaged executable smoke passes through assembler/linker path.
- [ ] Packaged shared-library smoke passes through assembler/linker path.
- [ ] Hosted startup and last-error behavior match Segment 5 generated-C
  semantics.
- [ ] Generated assembly is deterministic and covered by text/golden tests.
- [ ] Generated-C bootstrap output remains available and tested.
- [ ] Public CLI backend selection is documented.
- [ ] Relevant targeted tests pass.
- [ ] Full package suite passes before the stage is checked off.
- [ ] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Which assembly syntax should be emitted first for each platform?
  - Best guess: NASM-style Intel for x86/x64 ELF/Mach-O where practical, MASM
    or NASM COFF for Windows depending on linker availability, and Apple/LLVM
    integrated assembler syntax for macOS arm64 if needed.
2. Which external assembler/linker should be preferred?
  - Best guess: prefer `nasm` plus platform linker or `lld` family tools where
    available, because this avoids using C compiler drivers as link frontends.
3. How should runtime artifact discovery work?
  - Best guess: package manifests store logical static runtime artifact names;
    local scripts/CLI resolve them to ignored `bin/` artifacts or configured
    paths. Shared runtime discovery is explicit and secondary.
4. How much aggregate export support belongs here?
  - Best guess: only implement aggregate ABI stubs after scalar/pointer/floating
    stubs work across the selected platforms.
5. Should assembly files be kept by default?
  - Best guess: keep them in `tmp/` or `bin/` for inspectability during this
    segment; later make cleanup configurable.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 34: Direct Object-File Package Stub Emission

### Implementation

Remove the assembler requirement for supported packaging paths by emitting
relocatable object files directly. The linker may still be required.

Implementation work:

1. Add object-file writer infrastructure.
  - shared section/symbol/relocation abstractions.
  - alignment and endian helpers.
  - deterministic string table/symbol table ordering.
  - diagnostics for unsupported relocations or platform features.
2. Implement the first direct object backend.
  - Choose the current best platform from Stage 33 evidence.
  - Emit executable startup and shared-library export stub objects.
  - Embed WIR bytes in an object section.
  - Relocate calls/data references to statically linked runtime ABI functions
    and embedded WIR.
3. Add COFF support for Windows x86/x64.
  - `.text`, `.rdata`, symbols, relocations, section flags.
  - i386 and x64 COFF relocation variants required by package stubs.
  - export/link metadata needed by the selected Windows linker.
  - import library or definition-file strategy where required.
4. Add ELF and Mach-O support or explicit parity plan.
  - ELF32 and ELF64 package stubs for Linux x86/x64.
  - Mach-O x64 and Mach-O arm64 package stubs for macOS x64/arm64.
  - Implement whichever non-Windows format is selected for the first real host
    smoke, and keep tests for any temporarily unimplemented formats at
    descriptor/diagnostic level.
5. Wire package object backend.
  - `package-exe` and `package-lib` can emit object files and link them without
    an assembler.
  - Generated assembly backend remains available for diagnostics and comparison.

### Completion Criteria

- [ ] Object writer package or equivalent package-local infrastructure exists
  with documented ownership.
- [ ] Object writer tests cover headers, sections, symbols, relocations,
  alignments, and string tables.
- [ ] At least one supported platform emits linked runnable package artifacts
  from direct object files with no C compiler and no assembler.
- [ ] COFF object emission for Windows x86/x64 is implemented or has concrete
  failing diagnostics and tests for unsupported linker/tool combinations.
- [ ] ELF32/ELF64 and Mach-O x64/arm64 object coverage exists at either
  linked-smoke level or descriptor/binary-structure diagnostic level.
- [ ] Direct object package links use the static interpreter runtime by default.
- [ ] Direct object executable package smoke passes.
- [ ] Direct object shared-library package smoke passes.
- [ ] Object backend output matches runtime ABI and callback catalog validation.
- [ ] Generated assembly and generated-C bootstrap modes remain available for
  comparison.
- [ ] Public object/package APIs are reviewed and documented.
- [ ] Relevant targeted tests pass.
- [ ] Full package suite passes before the stage is checked off.
- [ ] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Which object format is implemented first?
  - Best guess: choose COFF first if Windows tooling is ready; otherwise choose
    the current host object format for fastest smoke coverage while keeping
    Windows x86/x64 COFF in the same stage.
2. Should object writing be a new package?
  - Best guess: yes if more than one object format is implemented; use
    `waystone-object` to avoid making `waystone-pack` own file-format minutiae.
3. Should the object backend also emit static libraries?
  - Best guess: not required in this stage; executable and shared-library
    packaging are the goal.
4. How should import libraries be produced on Windows?
  - Best guess: use the selected linker/library tool from platform descriptors
    first; direct import-library writing is future work unless trivial.
5. Should object files embed WIR bytes or reference external `.wir` files?
  - Best guess: embed WIR bytes for self-contained packages; external reference
    mode can be added later for development.
6. Should object packages link the interpreter statically?
  - Decision: yes by default. Shared runtime linkage remains explicit and
    secondary.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 35: Integration, Documentation, And No-C-Compiler Sign-Off

### Implementation

Close Segment 6 by making the no-C-compiler package path the documented normal
workflow, reviewing public surfaces, hardening Windows support, and recording
what remains for the future fully self-contained linker/executable-writer goal.

Implementation work:

1. Recalibrate package backend defaults.
  - object backend default where supported.
  - assembly backend fallback where object backend is not implemented.
  - generated-C bootstrap explicit only.
2. Finalize Windows support.
  - x86 and x64 `.exe` smoke where tools/host are available.
  - x86 and x64 `.dll` export smoke where tools/host are available.
  - import-library/export metadata policy.
  - diagnostics for missing Windows linker/assembler tools.
3. Review package/runtime public APIs.
  - runtime ABI names and signatures.
  - package options/results.
  - platform descriptors.
  - object writer APIs.
  - CLI commands and flags.
4. Review documentation.
  - README no-C-compiler package examples.
  - public API notes.
  - binary/object-format notes.
  - Windows packaging notes.
  - generated-C bootstrap caveats.
  - future self-contained linker/loader goal.
5. Add final smokes.
  - C99 hello-world executable packaged without C compiler.
  - exported checksum-style shared library packaged without C compiler.
  - static-interpreter package smoke proving no shared Waystone runtime is
    required by default.
  - Windows x86/x64 package artifact smoke where tools/host are available.
  - explicit generated-C bootstrap comparison smoke.
6. Measure tests and coverage.
  - `waystone-pack`.
  - runtime ABI additions.
  - object writer package.
  - CLI backend selection.
  - native smoke outcomes outside Camp coverage.

### Completion Criteria

- [ ] Normal documented package workflows do not require a C compiler.
- [ ] Normal documented package workflows statically link the interpreter
  runtime by default.
- [ ] `waystone package-exe` can produce a runnable executable on the selected
  supported platform through no-C-compiler packaging.
- [ ] `waystone package-lib` can produce a loadable shared library on the
  selected supported platform through no-C-compiler packaging.
- [ ] Linux x86/x64, macOS x64/arm64, and Windows x86/x64 package targets are
  documented with backend/tool/runtime status.
- [ ] Windows x86/x64 `.exe` and `.dll` package flows are implemented or
  explicitly gated with tested diagnostics when local tools are unavailable.
- [ ] Generated-C bootstrap mode is documented as non-default diagnostic support.
- [ ] README and public API notes describe required external tools exactly:
  assembler/linker, linker-only, or generated-C bootstrap.
- [ ] Binary/object-format notes document the object records emitted by
  Waystone.
- [ ] Package manifests contain no local absolute paths and describe backend,
  platform, static runtime dependency, optional shared runtime dependency, and
  tool requirements.
- [ ] Documentation records the future Camp integration model: the interpreter
  can be statically linked into `campc`, `campc run` can run/debug WIR directly,
  and standalone package production need not expose Waystone to casual Camp
  users.
- [ ] Public API surface is reviewed for conventional Camp style and C ABI
  friendliness.
- [ ] Native smoke tests pass for executable and shared-library package flows.
- [ ] Coverage is measured for high-risk packages and reviewed.
- [ ] `tools/build-deliverables.sh` produces expected ignored artifacts.
- [ ] Full package suite passes.
- [ ] Repository scan finds no machine-identifying tracked paths/details.
- [ ] No unresolved compiler workaround remains undocumented.
- [ ] Segment 6 plan is ready to freeze after human review.
- [ ] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Which backend becomes the default?
  - Best guess: object backend where implemented, assembly backend where object
    backend is not implemented, generated-C only when explicitly requested.
2. What does Segment 6 claim about no-C-compiler support?
  - Best guess: Waystone can package supported WIR as executables/shared
    libraries without a C compiler on the documented supported platform(s);
    assembler/linker or linker-only requirements remain documented.
3. Is full linker/executable writing in scope?
  - Decision: no. Preserve it as a future goal after Camp/Waystone bootstrap
    maturity.
4. Should generated-C packaging be removed?
  - Best guess: no. Keep it for debugging and comparison, but make it clearly
    non-default.
5. Are static libraries required for sign-off?
  - Best guess: static interpreter runtime archives/objects are required;
    user-facing static library package output is not required. Executables and
    shared libraries are the package deliverables.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.
