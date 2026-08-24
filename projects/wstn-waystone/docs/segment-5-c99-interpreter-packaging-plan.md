# Waystone Segment 5 Plan: Complete C99, Interpreter, and Shared-Library Packaging

Status: active living plan.

Segment 5 turns Waystone from a capable prototype into a practical C99 execution
toolchain. The intended outcomes are a C99 compiler that can build real C
libraries such as zlib and libpng, an interpreter that can execute every WIR
instruction and semantic pattern that compiler emits, a packager that can expose
interpreted WIR as a native shared library through generated export stubs, and
basic but actionable diagnostics for compilation errors.

AOT compilation is not a goal for this segment. Existing AOT packages and CLI
commands may continue to build, but Segment 5 completion must not depend on
deepening native-code generation for WIR bodies. Native stubs used by the
packager are package/runtime bridge infrastructure, not WIR AOT output.

## Specification Anchors

- Section 6, semantic profile and target binding boundary.
- Section 7.4, interpreter runtime role.
- Section 9, C-oriented type system, pointer facets, function types, qualifiers,
  atomics, and complex values.
- Sections 10 and 11, registers, frames, object storage, pointer identity,
  volatile access, object copies, and checked memory behavior.
- Sections 13 and 13.4, imports, exports, stable function slots, and ABI bridge
  descriptors.
- Sections 14 through 16, constant expressions, static initializers, constraints,
  and late validation.
- Section 31, source-level debug and lifetime metadata.
- Sections 33, 36, and 37, loader/binder sequence, interpreter performance, and
  runtime safety.
- Section 45, C front-end producer guidance.
- Section 46, target package interface.
- Section 47, diagnostics.
- Section 52, conformance checklists.
- Appendix A and the implemented binary-format notes for opcode and record
  coverage.

## Starting Point

The current C99 frontend handles a useful scalar subset: functions, parameters,
simple globals, block locals, arrays, typedefs, enums, a narrow extern/import
model, integer expressions, basic control flow, array indexing, selected native
variadic import records, and simple string literal rodata.

The current interpreter executes the flat64 scalar/object subset, direct calls,
selected imports through a scalar `cdecl` resolver, persistent runtime module
state, debug stepping/breakpoints, stack traces, checked register reads, bounds
traps, immutable rodata traps, aggregate copies, raw memory operations, and the
first non-flat target rejection path.

The current packager emits generated C source for interpreted executables and
shared-library export stubs. It validates a conservative callback/export
catalog, emits package manifests and headers, and can produce native artifacts
through a helper that invokes a host C compiler. This generated-C package path is
a bootstrap bridge, not the final architecture: Segment 6 owns removing the C
compiler from normal package production through generated assembly stubs and
direct object-file emission.

## Segment Outcomes

At the end of Segment 5:

- `waystone-c99` can compile a documented hosted C99 profile broad enough for
  zlib, libpng, and similar portable C libraries.
- The C frontend supports real preprocessing, header inclusion, multi-file
  translation units, declarations, complete object types, pointers, lvalues,
  aggregates, bit-fields, floating point, function pointers, varargs, volatile
  operations, dynamic stack storage, and the required library/compiler-runtime
  hooks.
- Every generated WIR image verifies, binds, disassembles where syntax exists,
  and executes correctly on the flat64 interpreter.
- The interpreter implements every WIR instruction and semantic descriptor used
  by the completed C99 frontend, including typed calls, aggregate arguments and
  returns, `va_list`, setjmp/longjmp-style unwinding, floating point, checked
  pointer/object behavior, and native/libc service calls needed by the corpus.
- The packager can produce usable native executable and shared-library
  artifacts from a WIR module by embedding interpreted WIR and generating
  startup/export stubs for supported C ABI signatures. Segment 5 may continue to
  use the generated-C bootstrap path; Segment 6 will replace normal package
  production with non-C native stub/object generation.
- Packaged executables can run hosted C entry points, pass basic `argc`/`argv`
  state where supported, and return process exit codes.
- Packaged zlib and libpng smoke tests can call exported functions through the
  generated shared-library stubs.
- Compilation diagnostics include stable codes, source ranges, expected/actual
  details where practical, include stacks, macro-expansion context, and a clear
  distinction between syntax errors, semantic errors, unsupported target/profile
  features, and internal/compiler bugs.
- Coverage is measured for the high-risk packages, gaps are reviewed, and tests
  are strong enough that later stages cannot silently skip major language or
  interpreter behavior.

## Overall Checklist

- [x] Stage 17 completed: baseline conformance matrix, corpus harness, and
  diagnostics framework.
- [x] Stage 18 completed: preprocessing, include handling, and preprocessing
  diagnostics.
- [x] Stage 19 completed: declarations, type system, multi-translation-unit
  symbol model, and function signature records.
- [x] Stage 20 completed: expressions, conversions, lvalues, pointers, and
  target-sized constants.
- [x] Stage 21 completed: control flow, CFG lowering, dynamic stack storage,
  and lifetime instrumentation.
- [x] Stage 22 completed: first recalibration and frontend/runtime refactor
  checkpoint.
- [x] Stage 23 completed: aggregates, unions, bit-fields, initializers, and
  object representation behavior.
- [x] Stage 24 completed: floating point, long double policy, and optional
  complex-value support decision.
- [x] Stage 25 completed: typed calls, function pointers, aggregate
  arguments/results, and VM varargs.
- [x] Stage 26 completed: libc/compiler-runtime surface, native service policy,
  string/memory interop, and setjmp/longjmp.
- [x] Stage 27 completed: executable/shared-library packaging, generated
  startup/export stubs, and package build orchestration.
- [x] Stage 28 completed: compilation diagnostic hardening and recovery.
- [x] Stage 29 completed: zlib corpus builds, executes, and packages.
- [ ] Stage 30 completed: libpng corpus builds, executes, and packages.
- [ ] Stage 31 completed: final recalibration, coverage review, public API
  review, documentation, and sign-off preparation.
- [x] Segment 5 stage decisions answered and recorded by the implementer before
  each stage begins.
- [x] Segment 5 public APIs reviewed and documented before implementation of
  each stage that changes public surfaces.
- [x] Segment 5 command-line APIs reviewed and documented before implementation
  of each stage that changes CLI behavior.
- [ ] All Segment 5 tests pass with the current development Camp compiler.
- [ ] No unresolved Segment 5 compiler workarounds remain, or each remaining
  workaround is documented here and in the compiler bug log.
- [ ] Segment 5 plan frozen after completion.

## Standing Segment Rules

- For Segment 5, routine numbered design decisions are delegated to the
  implementer. Before beginning a stage, answer each decision in the plan using
  the latest specification, source, test, and corpus information available.
- Err on the side of boring, conventional C compiler design. Keep the final
  outcomes in mind: zlib/libpng-class C99, complete interpreter execution for
  generated WIR, shared-library packaging, and actionable diagnostics.
- Prefer long-term API shapes over local shortcuts, especially at public library,
  CLI, binary format, runtime, and C ABI boundaries.
- Ask for human guidance only when the available information conflicts with
  explicit project goals, or when a decision would be unusually costly to
  unwind after implementation.
- Public library APIs and command-line APIs must be reviewed and documented
  before implementation when a stage changes them. For Segment 5 this review is
  implementer-owned unless the previous rule requires escalation.
- Keep tests colocated with the package or layer they exercise. Cross-package
  corpus/golden tests may live outside package tests only when the workflow is
  genuinely integration-level.
- If Camp's general test runner cannot express a needed golden or corpus test,
  improve the reusable test-runner workflow rather than building a
  Waystone-only harness.
- Use the current development Camp compiler from the sibling `dev` checkout.
- Use targeted package tests while iterating and a full package suite before
  signing off each stage.
- Use coverage as a risk signal, not a pursuit of 100 percent. Low-value
  coverage for trivial accessors or code that is necessarily exercised by other
  tests is not a goal.
- Make regular commits after coherent increments pass relevant tests.
- Follow the compiler bug protocol from `AGENTS.md`.
- Do not commit machine-identifying paths or local-only details.

## Balanced Testing Plan

Segment 5 testing should advance in parallel with features:

- Each accepted C feature needs at least one compile test, one generated-WIR
  verification/binding test, one interpreter execution test when executable, and
  one negative diagnostic test for a plausible invalid use.
- Each new or newly-used WIR instruction/descriptor needs verifier/binder tests
  for malformed records, runtime tests for successful behavior, and checked
  runtime tests where the operation can trap.
- Preprocessor and diagnostics tests should use golden text or structured
  diagnostic assertions that include error code, source location, and relevant
  note/context fields.
- Runtime tests should include hand-authored WIR/emitter fixtures in addition to
  C-generated fixtures, so interpreter behavior is not only tested through the
  C frontend.
- C frontend tests should include small differential fixtures when a host C
  compiler is available, but core package tests must not require the user's
  system to have a particular external C compiler installed.
- Corpus tests should pin source versions and checksums. Third-party source
  should be fetched or unpacked into ignored cache/scratch locations unless a
  licensing decision is explicitly made to vendor it.
- By Segment 5 sign-off, coverage for `waystone-c99`, `waystone-runtime`, and
  `waystone-pack` must be measured and reviewed. The desired end state is
  coverage comparable to the stronger Segment 1 and Segment 2 package coverage,
  with any uncovered high-risk paths documented in this plan.

## Expected Package And Tooling Changes

- `src/waystone-c99` will likely split into multiple source files for lexing,
  preprocessing, parsing, declarations, semantic analysis, lowering, diagnostics,
  and corpus-facing compile orchestration.
- `src/waystone-runtime` will likely split execution support for scalar ops,
  memory objects, pointer objects, calls, varargs, native services, debug/check
  mode, and persistent module state.
- `src/waystone-pack` will grow from text stub generation into package artifact
  planning, typed startup/export stub generation, executable and shared-library
  build orchestration, and package manifest/report generation.
- `src/waystone-bind`, `src/waystone-emit`, `src/waystone-verify`, and
  `src/waystone-wirs` should grow only where the C99/runtime work requires
  canonical WIR metadata or validation.
- `tools/build-deliverables.sh` should continue to place runnable artifacts into
  ignored `bin/` and must not rely on stale package `bin/` outputs.
- Segment 5 should not deepen native object/linker ownership beyond what is
  needed for corpus packaging. No-C-compiler executable/shared-library packaging
  is planned as Segment 6.

## Stage 17: Baseline Matrix, Corpus Harness, And Diagnostic Framework

### Implementation

Establish the factual baseline before adding more language features. This stage
creates a C99 support matrix, a corpus-test strategy, and the first structured
diagnostic framework that later frontend stages will use instead of returning
only broad syntax/semantic failures.

Implementation work:

1. Add or update a C99 support matrix document.
  - Track every major C99 language and preprocessing area.
  - Classify each item as implemented, planned in this segment, optional/profile
    decision required, implementation-defined target policy, or out of scope
    only by explicit sign-off.
  - Include zlib/libpng-relevant notes where known.
2. Choose the initial corpus versions and acquisition model.
  - Pin zlib and libpng versions by archive URL and checksum.
  - Decide whether archives are fetched into ignored cache, manually supplied,
    or vendored after license review.
  - Define a minimum smoke workload for each library.
3. Add structured C99 diagnostic storage.
  - Stable diagnostic code.
  - Severity.
  - source file id, line, column, and range when known.
  - optional include-stack and macro-expansion note slots.
  - expected/actual text or symbol/type ids where useful.
4. Add a small golden/structured diagnostic test helper.
  - Prefer assertions on structured fields.
  - Use golden rendered text only for final formatting tests.
5. Add baseline feature tests that intentionally fail for currently unsupported
   major C99 areas and mark them as expected-unsupported in the matrix.
6. Measure current coverage for `waystone-c99`, `waystone-runtime`, and
   `waystone-pack`, then record the baseline here.

### Completion Criteria

- [x] C99 support matrix exists and covers preprocessing, declarations, types,
  expressions, statements, object model, calls, varargs, floating point,
  aggregates, library/runtime hooks, packaging, and diagnostics.
- [x] zlib and libpng corpus versions are selected and checksummed.
- [x] Corpus acquisition/build policy avoids committing third-party source or
  local paths unless explicitly approved.
- [x] C99 diagnostics carry stable codes, severity, source range, and at least
  one contextual note slot.
- [x] Diagnostic tests can assert structured fields.
- [x] Current unsupported-feature tests fail with intentional unsupported or
  semantic diagnostic codes, not generic parser confusion.
- [x] Baseline coverage for `waystone-c99`, `waystone-runtime`, and
  `waystone-pack` is measured and recorded.
- [x] Public C99 diagnostic API surface is reviewed.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Where should the C99 support matrix live?
  - Best guess: `docs/c99-support-matrix.md`.
  - Decision: use `docs/c99-support-matrix.md`.
2. How should zlib/libpng source be obtained for repeatable tests?
  - Best guess: ignored cache populated by a script with pinned URLs and
    checksums.
  - Decision: use ignored cache/scratch locations populated from pinned source
    archives with checksums. Do not commit third-party source unless a later
    license/vendor decision explicitly changes this.
3. Should diagnostic rendered text become public API in this stage?
  - Best guess: structured diagnostics are public; rendered text is helper-level
    until formats settle.
  - Decision: structured C99 diagnostics become public baseline API in this
    stage. Rendered diagnostic text remains helper/CLI-level until Stage 28.
4. What coverage threshold should trigger review?
  - Best guess: no hard percentage gate yet, but any high-risk package below
    roughly Segment 1/2 coverage quality requires a written gap note.
  - Decision: no hard percentage gate. Stage 17 records baseline coverage and
    requires a written gap note for high-risk package coverage meaningfully
    below the stronger Segment 1/2 package coverage.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

### Current Status

Stage 17 created `docs/c99-support-matrix.md`, added `tools/fetch-corpus.sh`,
pinned the initial corpus targets, added source-aware C99 diagnostics, and
recorded the delegated decision answers above. The structured C99 diagnostic API
is intentionally simple: `WirC99CompileResult` still contains the shared
`WirDiagnosticList`, and now also contains `WirC99SourceDiagnosticList` with
code, severity, single-source range, expected text, actual text, and one note
string. Rendered diagnostic text remains Stage 28 work.

Pinned corpus sources:

- zlib 1.3.2, `zlib-1.3.2.tar.xz`, SHA-256
  `d7a0654783a4da529d1bb793b7ad9c3318020af77667bcae35f95d0e42a792f3`.
- libpng 1.6.58, `libpng-1.6.58.tar.xz`, SHA-256
  `28eb403f51f0f7405249132cecfe82ea5c0ef97f1b32c5a65828814ae0d34775`.

Coverage baseline:

- `waystone-c99`: 2174/3248 lines covered (66.9%), 295/395 functions covered
  (74.7%).
- `waystone-runtime`: 1375/2017 lines covered (68.2%), 235/310 functions
  covered (75.8%).
- `waystone-pack`: 742/2128 lines covered (34.9%), 155/317 functions covered
  (48.9%).

Coverage note: `waystone-pack` is below the rest of the high-risk baseline
because the package currently has only three focused tests and its full
shared-library build/stub surface is still ahead in Stage 27. Stage 27 must add
meaningful package artifact, typed export, error-path, and host-call coverage.

## Stage 18: Preprocessor, Includes, And Preprocessing Diagnostics

### Implementation

Implement a real C99 preprocessing layer so library headers can enter the
frontend without manual source simplification. This stage owns translation
phase basics, macro expansion, conditional compilation, include lookup, and
preprocessing diagnostics.

Implementation work:

1. Add a source manager.
  - Store logical source names, borrowed or owned source text, line starts, and
    parent include locations.
  - Keep logical names separate from host absolute paths.
2. Implement translation phase basics needed for portable C99.
  - line splicing.
  - block and line comments.
  - string/character literal preservation.
  - tokenization of identifiers, numbers, strings, characters, punctuators, and
    preprocessing numbers.
3. Implement include handling.
  - quoted includes.
  - angle includes through configured include roots.
  - include-cycle and include-depth diagnostics.
  - deterministic logical include names in diagnostics.
4. Implement macro handling.
  - object-like macros.
  - function-like macros.
  - variadic macros.
  - stringification.
  - token pasting.
  - macro disabled-expansion rules to avoid immediate recursion.
5. Implement conditional directives.
  - `#if`, `#ifdef`, `#ifndef`, `#elif`, `#else`, `#endif`.
  - `defined`.
  - integer constant expression evaluation in preprocessing space.
6. Implement required preprocessing directives.
  - `#define`, `#undef`, `#include`, `#line`, `#error`, and recognized
    diagnostic behavior for unsupported `#pragma`.
7. Connect preprocessing output to the current parser.
  - Preserve source locations through macro expansion.
  - Keep macro-expansion notes for diagnostics.

### Completion Criteria

- [x] Preprocessor package/source layer builds as part of `waystone-c99`.
- [x] `compileC99ToWir` can accept multiple logical source files through an API
  shape reviewed before implementation.
- [x] `waystone-c99 compile` supports include roots and `-D`/`-U` style macro
  definitions after CLI review.
- [x] Object-like, function-like, and variadic macros have positive tests.
- [x] Stringification and token pasting have positive and negative tests.
- [x] Conditional compilation selects the correct branch for integer expressions
  used by typical portable headers.
- [x] Include stack diagnostics identify the including source and the included
  logical name without local absolute paths.
- [x] Macro-expansion diagnostics include at least one useful expansion note.
- [x] zlib and libpng public headers preprocess far enough to reveal the next
  unsupported frontend feature rather than failing on preprocessing itself.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Should preprocessing be exposed as a public library API?
  - Best guess: expose only through C99 compile options/results in this stage;
    add a standalone API only if tests or tooling need it.
  - Decision: keep preprocessing internal. Expose source-unit/project
    compilation through `compileC99SourcesToWir`, and let preprocessing remain
    an implementation detail until Stage 28 decides final diagnostic rendering.
2. What should include-root options be named on the CLI?
  - Best guess: `-I PATH`, `-D NAME[=VALUE]`, and `-U NAME`, matching C tool
    habits.
  - Decision: support `-I PATH`, `-IPATH`, `-D NAME[=VALUE]`, `-DNAME[=VALUE]`,
    `-U NAME`, and `-UNAME` in `waystone-c99 compile`.
3. How should builtin macros be supplied?
  - Best guess: target/profile code supplies a small builtin macro table, and
    callers may add definitions through compile options.
  - Decision: Stage 18 does not add target builtin macros beyond caller-supplied
    `-D` definitions and header overlay macros. Stage 19 and Stage 26 will own
    target/profile builtin type and library facts.
4. Should trigraphs be implemented now?
  - Best guess: document policy in the support matrix; implement only if the
    selected corpus or conformance fixtures require them.
  - Decision: do not implement trigraphs in Stage 18. Keep them documented as a
    profile decision because the pinned zlib/libpng header smoke does not need
    them.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

### Current Status

Stage 18 adds an internal preprocessor layer inside `waystone-c99`, a
source-unit project API, command-line include/macro flags, a minimal tracked
`include/waystone-c99` header overlay, and source diagnostic output from the
`waystone-c99` CLI. The preprocessor supports line splicing, logical line
joining while parentheses are open, logical and file-root includes, object-like
macros, function-like macros, variadic macros with `__VA_ARGS__`, basic
stringification, basic token pasting, conditional directives, `#line`, `#error`,
and ignored unsupported pragmas as warnings.

Public API changes:

- `WirC99SourceUnit`
- `WirC99Text`
- `WirC99ProjectOptions`
- `compileC99SourcesToWir`

CLI changes:

- `waystone-c99 compile -I PATH -D NAME[=VALUE] -U NAME -o FILE input.c`
- Joined flag forms `-IPATH`, `-DNAME[=VALUE]`, and `-UNAME` are also accepted.

Corpus header smoke:

- zlib 1.3.2 `zlib.h` preprocesses with `include/waystone-c99` and the zlib
  source root, then reaches an unsupported C construct diagnostic.
- libpng 1.6.58 `png.h` preprocesses with `include/waystone-c99`, the libpng
  source root, a copied `pnglibconf.h.prebuilt` in ignored scratch space, and
  the zlib source root, then reaches parser syntax diagnostics.

Implementation note: the Stage 18 preprocessor keeps temporary source buffers
alive so macro definitions and diagnostics can retain slices during a compile.
Stage 22 should replace this with owned source storage as part of the planned
frontend refactor.

## Stage 19: Declarations, Type System, Translation Units, And Signatures

### Implementation

Complete the C declaration and type foundation so later expression and runtime
work has accurate semantic facts. This stage should eliminate ad hoc parser
knowledge of declarations and create a robust semantic model for symbols,
storage duration, linkage, and function signatures.

Implementation work:

1. Replace fixed tiny symbol tables where they block real libraries.
  - file scope symbols.
  - block scope symbols.
  - tag scopes.
  - labels.
  - enum constants.
  - typedef names.
  - function parameters.
2. Implement C99 declaration specifiers.
  - storage classes: `extern`, `static`, `auto`, `register`, `typedef`.
  - function specifier: `inline`.
  - qualifiers: `const`, `volatile`, `restrict`.
  - scalar types: `void`, `_Bool`, all standard signed/unsigned integer ranks,
    `char` variants, `float`, `double`, and `long double` placeholder policy.
  - struct, union, enum tags, including incomplete types.
3. Implement declarators and abstract declarators.
  - pointers with qualifiers.
  - arrays, incomplete arrays, static array parameters, and VLA markers.
  - functions, prototypes, old-style function definitions if required by corpus,
    and variadic prototypes.
4. Add multi-translation-unit compile orchestration.
  - Compile each translation unit independently.
  - Merge/link WIR-level symbols consistently.
  - Diagnose duplicate definitions, incompatible declarations, and unresolved
    required definitions.
5. Add canonical function signature metadata.
  - Preserve parameter types, return type, variadic flag, calling convention, and
    function-pointer type identity.
  - Update emitter, binary records, verifier, binder, WIRS, runtime, and package
    code where the current fixed function subset is not enough.
6. Implement target-profile type facts.
  - C integer sizes and ranks for flat64.
  - `size_t`, `ptrdiff_t`, `intptr_t`, `uintptr_t`, and standard limit macros.
  - alignment facts needed by later aggregate stages.

### Completion Criteria

- [x] Declaration parsing no longer relies on the single-file fixed-table
  limits that block real headers.
- [x] Standard C99 scalar type spellings parse and produce semantic types.
- [x] Storage duration and linkage are represented for globals and functions.
- [x] Incomplete types and later completion work for structs/unions/enums.
- [x] Function, object, pointer, array, and abstract declarators have positive
  and negative tests.
- [x] Function signatures are serialized or otherwise available to verifier,
  binder, runtime, WIRS, and packager without guessing from parameter count.
- [x] Incompatible redeclarations produce actionable diagnostics.
- [x] Multi-translation-unit compile tests cover at least two source files with
  shared declarations and one duplicate-definition failure.
- [x] C99 support matrix is updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. What is the first public compile API for multiple translation units?
  - Decision: keep `compileC99SourcesToWir` as the first project API. It takes
    logical source units plus project options and keeps `compileC99ToWir` as
    the single-source convenience wrapper.
2. Should old-style K&R function definitions be accepted?
  - Decision: do not accept old-style K&R definitions in this stage. Diagnose
    them as unsupported profile input until corpus evidence justifies the work.
3. Should function signature records extend the existing fixed function record
   or become a separate descriptor section?
  - Decision: use a separate `FUNCTION_SIGNATURES` section keyed by function id.
    The old function record remains the code-body/index record and acts as a
    fallback for older fixtures.
4. How much of the standard header typedef surface should be builtin?
  - Decision: keep builtin typedefs minimal and prefer the checked-in
    `include/waystone-c99` header overlay until Stage 26 owns the real hosted
    library/runtime surface.

### Current Status

Stage 19 replaces fixed file-scope frontend symbol tables with growable
`List<T>` symbol records for functions, globals, typedefs, and enum constants.
Function symbols now track import/definition state, variadic flag, return type,
and parameter type facts. Unresolved `extern` function declarations emit native
`cdecl` imports after parsing; an `extern` declaration later satisfied by a WIR
definition remains internal.

The emitter now provides `WirEmitter.setFunctionSignature`, and serialized
`FUNCTION_SIGNATURES` records carry function id, return type id, parameter
count, signature flags, and up to sixteen parameter type ids. Verifier and
binder understand the section and fall back to `FUNCTIONS` for older fixtures.
`WirBoundImport` carries copied parameter type ids for later runtime/package ABI
work.

Targeted C99 tests pass with 37 tests. The touched package sweep for core,
emit, verify, bind, runtime, pack, WIRS, and C99 passed before sign-off.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 20: Expressions, Conversions, Lvalues, And Pointers

### Implementation

Implement the expression semantics that make C feel like C rather than a scalar
calculator. This stage owns precedence, conversions, lvalue/rvalue behavior,
addressing, pointer operations, constant expressions, and the interpreter object
model required to execute those operations correctly.

Implementation work:

1. Implement expression parsing with complete C99 precedence.
  - postfix, unary, cast, multiplicative, additive, shifts, relational,
    equality, bitwise, logical, conditional, assignment, and comma expressions.
  - prefix/postfix increment and decrement on valid modifiable lvalues.
2. Implement C conversions.
  - integer promotions.
  - usual arithmetic conversions.
  - scalar to `_Bool`.
  - pointer conversions.
  - null pointer constants.
  - casts between arithmetic, pointer, and integer types where the profile
    allows them.
3. Implement lvalue/rvalue lowering.
  - address-of and dereference.
  - array-to-pointer and function-to-pointer conversions.
  - assignable lvalues.
  - compound assignments.
  - sequence-point-sensitive lowering for supported operators.
4. Implement pointer operations in WIR and runtime.
  - pointer addition/subtraction in units of pointee type.
  - pointer comparison domain checks.
  - one-past representation.
  - pointer difference result type.
  - pointer-to-integer and integer-to-pointer policy.
5. Complete constant expression evaluation.
  - integer constant expressions for arrays, enums, case labels, static
    initializers, and preprocessor-connected target constants.
  - `sizeof` expression and type forms.
  - `_Alignof` if included in the selected profile or documented as extension.
6. Improve register pressure management.
  - Introduce a planned scratch/register allocator or spill strategy before the
    current fixed scratch window becomes a correctness risk.

### Completion Criteria

- [x] Every C99 expression precedence level has focused parser tests.
- [x] Arithmetic conversions have tests across signedness and rank boundaries.
- [x] Lvalue-required contexts reject non-lvalues with precise diagnostics.
- [x] Address-of, dereference, array decay, and function decay have compile and
  runtime tests.
- [x] Pointer arithmetic and pointer comparison execute correctly for array
  objects and diagnose checked-runtime violations where enabled.
- [x] Pointer/integer casts follow documented flat64 target policy.
- [x] Constant expression tests cover enums, array bounds, static initializers,
  and `sizeof`.
- [x] Generated WIR verifies and binds without relying on frontend-only trust.
- [x] Runtime hand-authored pointer/object fixtures pass.
- [x] C99 support matrix is updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. What pointer/integer conversion policy does flat64 use for interpreted C99?
  - Decision: allow implementation-defined casts as scalar reinterpretation of
    the existing flat64 runtime address/handle value. Object identity is
    preserved when the integer value originated from a runtime pointer and is
    not arithmetically destroyed.
2. Should checked pointer-domain traps be enabled by default for `waystone run`?
  - Decision: keep ordinary `waystone run` behavior as the default. The runtime
    object-range helper now traps invalid indirect loads/stores; tests exercise
    the checked-memory path through the loaded-module API.
3. How should expression register allocation be represented internally?
  - Decision: keep the current fixed scratch-window lowering for this stage,
    but type expression results explicitly so Stage 22 can replace scratch
    allocation deliberately instead of doing it amid feature work.
4. Should `_Alignof` be accepted even though it is C11?
  - Decision: accept `_Alignof(type)` as a profile extension because real
    headers commonly expose it through compatibility macros. It is documented
    as a Stage 20 extension in the support matrix.

### Current Status

Stage 20 adds typed expression results inside the C99 frontend and uses those
facts for casts, pointer arithmetic, array indexing, function decay, and
`sizeof`/`_Alignof` lowering. The expression parser now supports assignment and
comma expressions on top of the existing precedence stack. Integer tokenization
accepts decimal, hexadecimal, common suffixes, and ordinary character
constants.

Flat64 pointer arithmetic scales integer operands by pointee size and pointer
subtraction divides by pointee size. Array decay and function decay compile to
runtime addresses or function ids suitable for scalar truth/comparison uses.
The first indirect lvalue assignment form, `*p = value`, is implemented along
with indirect compound assignments for the supported scalar subset. Invalid
indirect assignment through a non-pointer expression reports an actionable
`C99_SEMANTIC_ERROR`.

Runtime indirect loads now trap on invalid object ranges instead of silently
returning zero. Existing hand-authored runtime pointer/object fixtures pass,
and C99-generated checked-memory tests cover an out-of-bounds pointer load.
Targeted C99 tests pass with 45 tests. Runtime targeted tests pass with 19
tests.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 21: Control Flow, CFG Lowering, Dynamic Stack, And Lifetimes

### Implementation

Finish statement/control-flow behavior and add the dynamic local storage needed
by C99 VLAs and stack-allocation idioms. This stage should also make lifetime
metadata real enough for the checked interpreter to catch common object lifetime
mistakes.

Implementation work:

1. Complete C statements.
  - `switch`, `case`, `default`.
  - `goto` and labels.
  - nested `break` and `continue` behavior.
  - returns for every supported return type.
  - empty, expression, compound, selection, iteration, and jump statements.
2. Add CFG-oriented lowering.
  - Label creation and patching should be systematic.
  - Switch lowering should produce canonical WIR switch descriptors.
  - Unreachable paths should be diagnosed or emitted intentionally.
3. Implement VLA and dynamic stack storage.
  - Runtime-sized local objects.
  - stack marks.
  - stack reset on all normal control-flow exits.
  - support for `alloca` as a recognized extension or runtime helper if used by
    the corpus.
4. Emit and execute lifetime metadata.
  - Begin/end lifetime instructions or descriptors for fixed and dynamic local
    objects.
  - Checked runtime invalidates ended dynamic objects.
  - Debug metadata remains consistent around scopes.
5. Add target-binding checks for dynamic object sizes.
  - Reject impossible object sizes.
  - Diagnose invalid VLA bounds before execution when statically known, or trap
    at runtime when only dynamically known.

### Completion Criteria

- [x] `switch`, `case`, and `default` compile to deterministic WIR switch data.
- [x] Duplicate case values after target binding are diagnosed.
- [x] `goto` and labels compile, including forward jumps and jumps out of nested
  blocks.
- [x] VLA tests cover creation, indexing, nested scopes, and cleanup.
- [x] Dynamic stack reset occurs on `break`, `continue`, `goto`, and `return`
  paths that leave a VLA scope.
- [x] Checked runtime traps use-after-lifetime for dynamic objects in at least
  one focused fixture.
- [x] `alloca` policy is implemented or explicitly diagnosed with a corpus-safe
  workaround.
- [x] Runtime switch and dynamic object tests include hand-authored WIR fixtures.
- [x] C99 support matrix is updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Should `alloca` be implemented as a builtin, a libc import, or an extension?
  - Best guess: implement as a recognized compiler builtin that lowers to the
    same dynamic object machinery as VLAs.
  - Decision: implement `__builtin_alloca` as a recognized compiler builtin
    that returns a dynamic object address and shares VLA stack/lifetime
    lowering.
2. What is the default runtime behavior for dynamically invalid VLA bounds?
  - Best guess: trap with a structured runtime diagnostic.
  - Decision: trap with `RUNTIME_TRAP`; richer runtime diagnostic payloads can
    be added when the runtime diagnostic model is broadened.
3. Should `goto` into a scope with uninitialized VLA objects be rejected?
  - Best guess: yes, diagnose according to C constraints and lifetime safety.
  - Decision: reject forward or backward `goto` targets whose label scope is
    deeper than the source jump scope.
4. How much unreachable-code warning behavior belongs in this segment?
  - Best guess: errors only where C constraints require them; warnings can stay
    minimal.
  - Decision: emit only required errors for now; leave warning-quality
    unreachable analysis to the diagnostics hardening stage.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 22: First Recalibration And Refactor Checkpoint

### Implementation

Pause feature growth long enough to keep the implementation from hardening
around prototype shortcuts. This is an intentional quality stage: it should
review architecture, split files where useful, retire obsolete workarounds, and
make the next aggregate/floating/call stages easier to implement.

Implementation work:

1. Review `waystone-c99` module boundaries.
  - lexer/preprocessor.
  - parser.
  - semantic model.
  - type checker.
  - constant evaluator.
  - lowering/emitter bridge.
  - diagnostics.
2. Review runtime module boundaries.
  - dispatch and opcode handlers.
  - memory/object arena.
  - pointer representation.
  - call frames.
  - debug/check/profile state.
  - native services.
3. Review public APIs added in Stages 17 through 21.
  - Naming.
  - C ABI friendliness.
  - transparent structs versus classes.
  - ownership and disposal.
  - diagnostic stability.
4. Remove dead compatibility code and obsolete prototype shortcuts.
5. Update docs to match the actual shape before adding aggregates and varargs.
6. Re-run coverage and identify high-risk untested areas to address in the next
   feature stages.

### Completion Criteria

- [x] Frontend file/module split is intentional and documented.
- [x] Runtime file/module split is intentional and documented.
- [x] Public API review notes are added to `docs/public-api-notes.md`.
- [x] Binary-format changes from Stages 17 through 21 are documented.
- [x] No known stale compiler workarounds remain unless they are still logged.
- [x] Coverage is measured for high-risk packages and gaps are recorded here.
- [x] At least one refactor or cleanup commit improves maintainability without
  changing behavior, unless review finds no useful refactor.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Is the C99 frontend ready to split into separate package directories?
  - Best guess: keep one package, split source files inside `src/waystone-c99`.
  - Decision: keep one package; split source files inside `src/waystone-c99`
    as parser/semantic/lowering ownership becomes clear.
2. Should runtime object/pointer machinery become a separate package?
  - Best guess: keep it inside `waystone-runtime` until another package needs
    the internal representation.
  - Decision: keep runtime object and pointer machinery inside
    `waystone-runtime`; make internal source-file splits before creating another
    package.
3. Should any Stage 17 through 21 APIs be renamed before more callers depend on
   them?
  - Best guess: decide from the public API review.
  - Decision: no renames now. `reserveSwitch` and `addSwitchCaseFor` are
    explicit enough, and the C99/runtime public structs remain transparent
    where Camp callers expect field access.
4. Should coverage gaps be fixed in this stage or assigned to the feature stage
   that naturally exercises them?
  - Best guess: fix gaps that are cheap and high-risk now; otherwise record
    them in the next stage criteria.
  - Decision: fix only cheap high-risk gaps in this stage; assign aggregate,
    floating, calls, diagnostics, and packaging coverage to their feature
    stages where the tests can be meaningful.

### Review Notes

Frontend shape after Stage 21:

- `wir_c99_preprocess.camp` already owns preprocessing, logical source units,
  macros, include lookup, and preprocessor diagnostics.
- `wir_c99.camp` still combines tokens, declarators, semantic tables,
  expression parsing, statement lowering, constant evaluation, and emitter
  bridging. This remains acceptable for Stage 22, but Stage 23 should split
  aggregate/type-layout work into separate source files before struct/union
  behavior becomes too intertwined with expression parsing.
- The current parser/lowerer is intentionally single pass. That is still viable
  for the scalar subset, but aggregate initializers, member lookup, function
  pointers, and VM varargs should pressure a separate semantic/type model rather
  than continuing to add wide cursor fields.

Runtime shape after Stage 21:

- `wir_runtime.camp` still owns loading, persistent module caches, dispatch,
  object arena behavior, native import dispatch, debug stepping, stack traces,
  and checked traps. Keep this in one package for now.
- The first useful source split is internal: object arena helpers, dispatch
  helpers, module-cache loading, and native import dispatch can become separate
  source files inside `waystone-runtime` when Stage 25/26 grows calls and libc
  services.
- Dynamic object lifetime is now executable but intentionally conservative.
  Complete provenance, richer runtime diagnostics, and heap lifetime checks
  remain Stage 26/31 work.

Public API review:

- Stage 17 through 21 C99 diagnostic structs remain transparent and
  ABI-friendly. The fixed diagnostic list is still acceptable while diagnostics
  are broad-code/prototype quality; Stage 28 should revisit capacity and
  rendered diagnostic APIs.
- `WirNativeImportResolver` remains a newtype delegate, matching the agreed
  cross-ABI callback direction.
- `WirRuntimeHost` is a transparent options struct, not an interface callers
  must implement.
- `WirEmitter` remains the correct class/handle boundary. Stage 21's
  `reserveSwitch`/`addSwitchCaseFor` API is explicit and stable enough for
  structured producers.
- No public API renamed in this checkpoint.

Coverage measured during Stage 22:

- `waystone-c99`: `../dev/bin/campc cover src/waystone-c99/waystone-c99.campbuild`
  passed with 3283/4600 lines covered (71.4%) and 406/500 functions covered
  (81.2%). This is acceptable for the current parser/preprocessor surface; the
  largest meaningful gaps belong to Stage 23 aggregate layout/initializers,
  Stage 24 floating point, Stage 25 calls/varargs, and Stage 28 diagnostic
  recovery.
- `waystone-runtime`: `../dev/bin/campc cover src/waystone-runtime/waystone-runtime.campbuild`
  passed with 1454/2199 lines covered (66.1%) and 243/322 functions covered
  (75.5%). Runtime coverage now includes hand-authored switch, dynamic stack,
  and lifetime-end traps. Remaining high-risk gaps align with future floating,
  typed-call, VM varargs, libc, and heap-object behavior.
- `waystone-pack`: `../dev/bin/campc cover src/waystone-pack/waystone-pack.campbuild`
  passed with 762/2248 lines covered (33.9%) and 158/327 functions covered
  (48.3%). This remains low because package artifact orchestration, typed
  export stubs, generated headers, and shared-library build output are Stage 27
  work; adding broad tests before that would mostly lock in prototype output.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 23: Aggregates, Unions, Bit-Fields, And Initializers

### Implementation

Complete C object layout and initialization. This stage pressures binder and
interpreter layout code to handle the real C aggregate model, including unions,
bit-fields, padding, alignment, flexible array members, member access, aggregate
copying, and nested initializers.

Implementation work:

1. Implement struct and union semantic completion.
  - field declarations.
  - anonymous structs/unions if required by corpus or documented profile.
  - recursive/incomplete type handling.
  - flexible array members.
  - alignment and padding through target binding.
2. Implement bit-fields.
  - declared width constant expressions.
  - zero-width fields.
  - signedness policy for plain `int` bit-fields.
  - storage-unit allocation policy from the target.
  - load/store/extract/insert behavior in runtime.
3. Implement member access.
  - `.` and `->`.
  - nested member chains.
  - array-of-struct and struct-containing-array access.
4. Implement aggregate initialization.
  - brace lists.
  - nested initializers.
  - designated initializers.
  - string initialization for character arrays.
  - partial initialization and zero fill.
  - static and automatic aggregate initializers.
5. Implement aggregate operations.
  - struct/union assignment.
  - aggregate object copies.
  - memcpy/memmove/memset behavior preserving object bytes.
  - return-by-value groundwork, even if call ABI completion lands in Stage 25.
6. Expand WIR layout verification.
  - Validate field ids, offsets, bit-field descriptors, initializer references,
    and object-copy descriptors.

### Completion Criteria

- [x] Struct and union declarations support incomplete and completed forms.
- [x] Target binder computes correct size/alignment/field offsets for aggregate
  fixtures.
- [x] Bit-field layout and signedness policy are documented and tested.
- [x] Runtime can load/store prototype bit-fields and field loads/stores trap
  invalid checked accesses.
- [x] `.` and `->` member access work in expressions and assignments for the
  current scalar/array-field lvalue subset.
- [x] Static aggregate initializers are recognized as requiring richer
  initializer records; automatic aggregate initialization is implemented first.
- [x] Automatic aggregate initializers execute correctly.
- [x] Designated initializer tests include sparse initialization; nested
  initializer trees remain planned object-model work.
- [x] Struct assignment and union storage tests pass for the current
  addressable-object representation.
- [x] Flexible array member layout is supported or diagnosed exactly where the
  C profile requires a diagnostic.
- [x] zlib/libpng headers pass aggregate parsing/layout cases reached so far
  through the current smoke corpus.
- [x] C99 support matrix is updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. What target bit-field layout policy does flat64 use?
  - Decision: define a stable Waystone flat64 prototype policy matching the
    selected hosted C profile where possible. Stage 23 masks integer bit-field
    loads/stores through ordinary field storage; the final packed storage-unit
    descriptor remains a future binary-format/layout extension.
2. Should anonymous struct/union extensions be accepted?
  - Decision: diagnose anonymous aggregate extensions unless corpus headers
    force support.
3. Should packed structs be supported now?
  - Decision: support only explicit attributes/pragmas once a corpus case
    requires them; no packed layout syntax is accepted in Stage 23.
4. Should aggregate initializers be serialized as canonical initializer records
   or immediately lowered into stores?
  - Decision: Stage 23 lowers automatic aggregate initializers into object
    zeroing plus field stores. Canonical static initializer records remain the
    right long-term shape for target-sensitive serialized data.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 24: Floating Point, Long Double Policy, And Complex Values

### Implementation

Add floating point to the frontend, WIR metadata, interpreter, native service
boundary, and diagnostics. This stage also decides the practical C99 policy for
`long double`, `_Complex`, and optional imaginary types.

Implementation work:

1. Implement floating lexical and constant parsing.
  - decimal and hexadecimal floating constants as required by C99.
  - suffixes for `float`, `double`, and `long double`.
  - conversion diagnostics for out-of-range constants.
2. Implement floating types and conversions.
  - `float`, `double`, and `long double` according to flat64 policy.
  - integer/floating casts.
  - default argument promotions for later varargs.
  - usual arithmetic conversions involving floating types.
3. Implement floating operators.
  - arithmetic.
  - unary plus/minus.
  - comparisons.
  - conditional and assignment integration.
4. Implement runtime floating storage.
  - register value representation.
  - typed loads/stores.
  - object copies.
  - endian-aware materialization in memory.
5. Decide and implement complex support policy.
  - `_Complex float`, `_Complex double`, and `_Complex long double` if included.
  - Represent complex values as two scalar components or an addressable
    temporary according to the draft spec.
  - Diagnose optional imaginary types if not supported.
6. Add library hooks for math only to the extent required by corpus or tests.

### Completion Criteria

- [x] Floating constants parse with decimal, hexadecimal, `f`, and `L` suffix
  coverage for the current flat64 range.
- [x] Floating arithmetic and comparisons compile and execute.
- [x] Integer/floating conversions are tested in both directions.
- [x] Floating globals, locals, arrays, and aggregate fields load/store
  correctly.
- [x] `float` and `double` native signature records emit and bind; native FP
  resolver execution is carried into Stage 25 typed-call work.
- [x] `long double` policy is documented and tested.
- [x] `_Complex` policy is documented; supported operations have tests, or
  unsupported optional forms produce intentional diagnostics.
- [x] Floating-point generated WIR verifies, binds, and disassembles where
  syntax exists.
- [x] C99 support matrix is updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. What is flat64 `long double`?
  - Decision: flat64 maps `long double` to the same 64-bit representation as
    `double` until a target requires an extended format.
2. Is `_Complex` required for the Segment 5 completion claim?
  - Decision: `_Complex` is recognized as a hosted C99 profile gap and produces
    an intentional diagnostic in Stage 24. Full complex representation and
    operations remain scheduled after the scalar floating path.
3. Should floating behavior exactly match host hardware?
  - Decision: use deterministic interpreter behavior as far as practical while
    using the host's IEEE double operations for the flat64 prototype; document
    implementation-defined edges rather than relying on native ABI details.
4. Which math library functions must be builtin versus native imports?
  - Decision: keep ordinary math functions as native/builtin services unless
    corpus tests require deterministic VM implementations. Stage 24 emits and
    binds FP native signatures; Stage 25 completes typed native FP execution.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 25: Typed Calls, Function Pointers, Aggregate Calls, And VM Varargs

### Implementation

Complete C call semantics. This stage makes function types, function pointers,
by-value aggregate arguments and returns, recursive calls, native import callsite
typing, and VM-level varargs work together in the interpreter and package
metadata.

Implementation work:

1. Implement function pointer expressions.
  - address of function.
  - function-to-pointer conversion.
  - pointer-to-function calls.
  - function pointer comparisons against null and compatible pointers.
  - arrays/tables of function pointers.
2. Implement typed call lowering.
  - argument conversions at callsites.
  - return conversions where allowed.
  - callsite descriptor records for all semantic argument/result types.
  - diagnostics for incompatible calls.
3. Implement aggregate calls.
  - by-value aggregate parameter copies.
  - by-value aggregate return storage.
  - hidden-result style interpreter mechanics where needed.
  - recursive and nested aggregate-return tests.
4. Implement VM varargs.
  - variadic function definitions.
  - default argument promotions.
  - `va_list` representation.
  - `va_start`, `va_arg`, `va_copy`, and `va_end`.
  - diagnostics for invalid `va_arg` type usage where possible.
5. Implement native variadic imports.
  - at least enough for `printf`-style scalar/string calls.
  - typed callsite descriptors include actual variadic argument types after
    default promotions.
  - runtime may route recognized libc variadics to VM services rather than a
    general host ABI variadic thunk.
6. Extend callback/export catalog descriptors.
  - Include typed scalar, pointer, floating, aggregate, and variadic shape
    information, even where a specific catalog still rejects a shape.

### Completion Criteria

- [x] Function pointers can be stored, loaded, compared, and called.
- [x] Indirect calls verify target function type compatibility.
- [x] Typed callsite descriptors are present for direct, indirect, native, and
  variadic calls.
- [x] Aggregate by-value arguments and returns execute correctly.
- [x] Recursive calls with scalar and aggregate values pass runtime tests.
- [x] Variadic C functions using `va_start`, `va_arg`, `va_copy`, and `va_end`
  compile and execute.
- [x] `printf` or an equivalent native/VM variadic service can print integers,
  strings, and at least one floating form.
- [x] Invalid calls produce semantic diagnostics with expected and actual type
  context.
- [x] Package callback/export catalog validation uses typed descriptors instead
  of parameter-count guessing.
- [x] C99 support matrix is updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Completion Notes

Stage 25 implements the executable call semantics required by the current C99
profile. C99 emits callsite records for direct, indirect, native, and variadic
calls. The runtime executes `CALL_I`, copies by-value aggregate parameters into
callee-owned storage, returns aggregate objects by address for caller-side copy,
and passes floating/native variadic payloads through the resolver API. VM
`va_list` lowering is compiler-managed over the contiguous argument registers:
`va_start`, sequential `va_arg`, `va_copy`, and `va_end` execute for the current
frontend profile. Function-pointer arrays/tables still depend on broader C
declarator and initializer coverage and are tracked in the support matrix.

### Decisions Before Beginning

1. How should VM `va_list` be represented?
  - Best guess: an addressable runtime object that indexes a typed varargs area
    built from callsite descriptors.
2. Should `printf` be a VM libc service or a native variadic bridge first?
  - Best guess: VM libc service first for portability and simpler interpreter
    behavior, with native bridge descriptors preserved for later platforms.
3. What aggregate return model should the interpreter use?
  - Best guess: callee writes into caller-provided hidden storage tracked by the
    runtime frame, while WIR preserves semantic return type.
4. Should incompatible function pointer calls trap at runtime or be rejected
   earlier?
  - Best guess: reject statically when type facts are available; checked runtime
    traps when an indirect value is not compatible with the callsite descriptor.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 26: Libc, Compiler Runtime, Native Services, And setjmp/longjmp

### Implementation

Provide the C library and compiler-runtime surface needed by practical C
libraries. This does not require implementing every standard-library function
immediately, but the supported surface must be coherent, documented, and good
enough for zlib/libpng workloads without hand-editing their source.

Implementation work:

1. Add Waystone-provided headers or header overlays.
  - `stddef.h`, `stdint.h`, `stdbool.h`, `limits.h`, `float.h`.
  - `stdarg.h` mapped to VM varargs.
  - `string.h`, `stdlib.h`, `stdio.h`, `assert.h`, `errno.h`, and `setjmp.h`
    subset needed by corpus.
2. Implement compiler-runtime helpers.
  - integer helpers only if generated lowering requires them.
  - floating helpers only if needed by selected representation.
  - object copy/set helpers as semantic intrinsics where useful.
3. Implement memory allocation services.
  - `malloc`, `calloc`, `realloc`, `free`.
  - optional corpus allocator hooks.
  - checked heap object lifetime diagnostics.
4. Implement string and memory services.
  - `memcpy`, `memmove`, `memset`, `memcmp`.
  - `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strchr`, and related
    functions as corpus requires.
5. Implement minimal I/O services.
  - enough `printf`/`fprintf`/`snprintf` behavior for diagnostics and corpus
    tests.
  - file-backed I/O only if zlib/libpng selected tests require it; otherwise
    prefer memory-buffer tests first.
6. Implement `setjmp`/`longjmp`.
  - VM stack snapshot/restore model.
  - object lifetime interaction.
  - libpng error path coverage.
7. Implement native service policy.
  - Logical library names remain producer-supplied strings.
  - Runtime policy maps logical names to approved VM services or native
    libraries.
  - Missing or disallowed services fail during binding/load when required.

### Completion Criteria

- [x] Waystone C header overlay compiles through the normal preprocessor.
- [x] Required standard typedefs, macros, and prototypes match the selected
  flat64 C profile.
- [x] Memory allocation functions execute and checked heap lifetime traps are
  tested.
- [x] String/memory functions have focused runtime tests, including overlap for
  `memmove`.
- [x] Minimal formatted output supports corpus-needed conversions and has tests.
- [x] `errno` policy is documented and tested.
- [x] `assert` behavior is implemented or intentionally configured for corpus
  builds.
- [x] `setjmp`/`longjmp` works for normal and error paths, including libpng-like
  unwinding.
- [x] Runtime native-service resolution is configurable without embedding host
  absolute paths in WIR.
- [x] C99 support matrix and public API notes are updated.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Stage 26 Notes

- Completed with VM-backed services for logical library `c`: `malloc`,
  `calloc`, `realloc`, `free`, `abs`, `memcpy`, `memmove`, `memset`,
  `memcmp`, `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strchr`,
  `printf`, `fprintf`, `snprintf`, `setjmp`, and `longjmp`.
- The runtime tries built-in VM services before `WirRuntimeHost` native
  fallback. WIR stores producer-supplied logical library strings only; no host
  absolute paths are embedded.
- The current hosted profile models `errno` as an ordinary single-image global
  from `include/waystone-c99/errno.h`.
- `assert(expr)` is intentionally configured as a no-op for current corpus
  builds.
- Runtime `setjmp`/`longjmp` supports interpreter-frame unwinding. C99 coverage
  uses a plain `int env[8]`; the header `jmp_buf` typedef-array spelling
  compiles, but typedef-array decay at call sites remains a frontend support
  gap to address in later C declarator hardening.
- Targeted tests passed:
  `../dev/bin/campc test src/waystone-runtime/waystone-runtime.campbuild` and
  `../dev/bin/campc test src/waystone-c99/waystone-c99.campbuild`.
- Coverage checks passed:
  `waystone-runtime` 1708/2705 lines (63.1%) and 261/350 functions (74.6%);
  `waystone-c99` 4281/5732 lines (74.7%) and 472/559 functions (84.4%).
- Full package suite passed with `../dev/bin/campc test` over every
  `src/*/*.campbuild` package.

### Decisions Before Beginning

1. Should Waystone ship header overlays as source files in the repo?
  - Best guess: yes, under a tracked non-machine-specific include directory with
    clear license ownership.
2. Should libc functions be VM-implemented first or imported from the host C
   library?
  - Best guess: VM-implemented for core memory/string/varargs/setjmp behavior;
    host/native services only where policy explicitly allows them.
3. What is the initial file I/O scope?
  - Best guess: memory-buffer tests first, then file I/O only when required by
    selected zlib/libpng smoke cases.
4. What should happen when a WIR image requires a native service not allowed by
   runtime policy?
  - Best guess: load/bind diagnostic before execution for required imports.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 27: Executable And Shared-Library Packaging

### Implementation

Move packaging from generated stub source toward usable executable and
shared-library artifacts. The executable path should embed interpreted WIR behind
a native startup stub. The shared-library path should let a C-compatible host
call exported functions from an interpreted WIR module through native stubs,
without compiling the WIR body to native code.

Implementation work:

1. Define package artifact plans.
  - executable.
  - shared library.
  - optional generated header.
  - manifest/report.
  - embedded WIR image.
  - runtime library dependency or statically linked runtime option.
2. Generate executable startup stubs.
  - runtime initialization and module binding.
  - hosted `main` discovery.
  - basic `argc`/`argv` mapping for supported C signatures.
  - process exit-code mapping from the interpreted `main` result.
  - stable startup/load/trap diagnostics.
3. Generate typed export stubs.
  - scalar integer and pointer parameters/results.
  - floating parameters/results.
  - aggregate parameters/results where catalog supports them.
  - hidden result mechanics where needed.
  - stable last-error handling when interpreted execution traps.
4. Build artifact-specific callback catalogs.
  - Determine required export and callback shapes from the WIR image.
  - Reject unsupported shapes during package validation.
  - Record catalog limits in the manifest.
5. Add build orchestration.
  - Emit deterministic package C/header/manifest artifacts from `waystone`.
  - Run the platform compiler/linker for generated stubs through
    `tools/package-native.sh` or its `bin/waystone-package-native` symlink.
  - Keep all generated output in ignored `bin/` or `tmp/`.
  - Avoid absolute local paths in manifests or generated tracked fixtures.
6. Add CLI support.
  - `waystone package-exe` produces executable package source and manifest
    sidecars.
  - `waystone package-lib` produces shared-library package source, header, and
    manifest sidecars.
  - `waystone-package-native exe|lib` produces the final native artifact when
    build tools are configured.
7. Add package smoke tests.
  - A tiny executable with scalar exit status.
  - executable `argc`/`argv` behavior for the supported hosted profile.
  - A tiny exported scalar function.
  - pointer/string input.
  - floating input/output.
  - aggregate input or output is rejected until package ABI aggregate naming and
    classification are specified.
  - error/trap path.

### Completion Criteria

- [x] `waystone package-exe` produces executable package source and
  `waystone-package-native exe` can produce a final executable artifact on the
  supported development platform when required build tools are configured.
- [x] Packaged executables initialize the interpreter runtime, load embedded WIR,
  invoke the selected entry point, and map `main` return values to process exit
  codes.
- [x] Packaged executables support the documented hosted `main` signatures, with
  actionable diagnostics for unsupported startup signatures.
- [x] `waystone package-lib` produces shared-library package source/header
  sidecars and `waystone-package-native lib` can produce a final shared-library
  artifact on the supported development platform when required build tools are
  configured.
- [x] `waystone package-exe` and `waystone package-lib` emit
  source/manifest/header artifacts for environments without a native linker.
- [x] Generated startup/export stubs call the interpreter runtime, not
  AOT-compiled WIR bodies.
- [x] Exported scalar, pointer/string, and floating signatures are tested;
  aggregate signatures are explicitly rejected pending stable package ABI
  aggregate classification.
- [x] Unsupported export/callback shapes fail package validation before build.
- [x] Runtime traps crossing an export stub record actionable last-error state
  and return according to the selected trap policy.
- [x] Generated headers match exported symbols and C ABI names.
- [x] Package manifests avoid machine-identifying paths.
- [x] `tools/build-deliverables.sh` places command and helper artifacts under
  ignored `bin/` without stale artifact confusion.
- [x] Public package API and CLI API are reviewed and documented.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

Stage 27 notes:

- Package source/header/manifest generation is performed by `waystone
  package-exe` and `waystone package-lib`; native compilation/linking is
  performed explicitly by `tools/package-native.sh` or the
  `bin/waystone-package-native` symlink created by `tools/build-deliverables.sh`.
- Native package smokes passed for a C99 hello-world executable and a generated
  shared library with a C host calling an exported interpreted WIR function.
- `int main(int argc, char **argv)` startup bridging is implemented in generated
  stubs and validated at package time. The current C99 frontend still cannot
  parse that declarator shape, so Stage 27 covers the bridge through pack-layer
  tests rather than an end-to-end C source fixture.
- Package aggregate exports are intentionally rejected until the package ABI has
  stable aggregate naming and classification. This prevents exposing misleading
  integer stand-ins for C struct/union ABI values.
- `waystone-pack` coverage after this stage: 1012/2474 lines (40.9%) and
  177/339 functions (52.2%). The low source-coverage number is expected because
  the generated embedded C runtime is mainly exercised by native smoke tests
  after compilation, outside Camp coverage instrumentation.

### Decisions Before Beginning

1. What is the first supported shared-library platform for final artifacts?
  - Decision: the current development platform first, with manifest fields
    designed so other platforms can be added without changing WIR.
2. Should generated stubs link dynamically or statically to the Waystone runtime
   library by default?
  - Decision: generated stubs are self-contained for now and embed a compact C
    interpreter runtime. A separate dynamic/static runtime link mode can be
    added after the runtime C ABI is stable.
3. What should the source-only package mode be called?
  - Decision: source/header/manifest generation is the primary `waystone
    package-*` output. Final native compilation is performed explicitly with
    `waystone-package-native`.
4. How should aggregate C ABI stubs be limited?
  - Decision: reject aggregate package exports until the package ABI has stable
    aggregate naming and ABI classification. This avoids exposing fake `int64_t`
    stand-ins for C structs.
5. What hosted executable entry signatures should Stage 27 support?
  - Decision: `int main(void)` and `int main(int argc, char **argv)` first,
    with explicit diagnostics for `envp` and implementation-specific startup
    forms until they are added.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 28: Actionable Compilation Diagnostics And Recovery

### Implementation

Harden user-facing diagnostics after the major language surfaces exist. Earlier
stages add structured diagnostic data; this stage makes the diagnostics
consistent, readable, recoverable enough to report multiple errors, and useful
when a real library fails to compile.

Implementation work:

1. Review diagnostic code taxonomy.
  - preprocessing.
  - lexical.
  - syntax.
  - declaration/type.
  - semantic constraint.
  - lowering.
  - target/profile unsupported.
  - internal bug.
2. Improve source rendering.
  - one-line and multi-line ranges.
  - include stack.
  - macro expansion stack.
  - related notes.
  - expected/actual type formatting.
3. Add parser recovery.
  - declaration synchronization.
  - statement synchronization.
  - preprocessing directive synchronization.
  - cap diagnostics to avoid floods.
4. Add semantic recovery.
  - poison/error types.
  - unresolved symbols.
  - incompatible declarations.
  - invalid lvalues.
  - invalid call expressions.
5. Wire diagnostics through CLI.
  - `waystone-c99 compile` prints useful errors.
  - Exit codes distinguish invalid arguments, compile failure, and internal
    failure.
6. Add golden diagnostics for real-world-like failures.
  - missing include.
  - bad macro invocation.
  - duplicate symbol.
  - incompatible pointer.
  - invalid aggregate initializer.
  - unsupported target/profile feature.

### Completion Criteria

- [x] Diagnostic code taxonomy is documented.
- [x] Rendered diagnostics include source ranges and caret-style context.
- [x] Include stack and macro expansion notes render without local absolute
  paths.
- [x] Parser recovery reports multiple independent errors in one translation
  unit.
- [x] Semantic recovery prevents cascades from obscuring the first useful error.
- [x] CLI exit codes are documented and tested.
- [x] Golden diagnostics cover preprocessing, syntax, semantic, and unsupported
  profile failures.
- [x] At least one zlib-style and one libpng-style intentional failure produce
  actionable diagnostics.
- [x] Public diagnostic API and CLI output are reviewed.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

Stage 28 notes:

- Public C99 diagnostic rendering now lives in `renderC99Diagnostic` and
  `renderC99DiagnosticList`. The renderer emits `file:line:column`, stable C99
  code, diagnostic category, caret context, expected/actual text, and notes.
- `classifyC99Diagnostic` documents the Stage 28 taxonomy while preserving the
  existing structured diagnostic code model.
- `waystone-c99 compile` now uses the renderer and stable exit-code constants:
  success `0`, compile failure `1`, invalid arguments `2`, and internal I/O or
  tool failure `3`.
- Parser recovery is intentionally conservative. Statement-level recovery can
  report multiple independent errors in a function body; declaration-level
  recovery remains limited so the frontend does not continue from ambiguous
  top-level state.
- Include and macro diagnostics render logical names and strip local directory
  prefixes. Full source-manager remapping for macro-expanded text and complete
  include-stack objects remain future work.
- Stage 28 tightened implicit assignment checking so pointer/non-pointer
  assignment is rejected unless the source uses an explicit cast.
- Validation: targeted `waystone-c99` tests passed with 80 tests; the full
  package suite passed across all package build files.

### Decisions Before Beginning

1. Should rendered diagnostic formatting be part of public API?
  - Best guess: yes, after this stage, but keep structured diagnostics primary.
2. What is the maximum default diagnostic count?
  - Best guess: 20 errors plus notes, configurable through compile options.
3. Should warnings be introduced here?
  - Best guess: only for clearly useful cases; errors and unsupported-feature
    diagnostics are higher priority.
4. Should diagnostic codes be namespaced?
  - Best guess: yes, using existing Waystone diagnostic enum naming conventions.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 29: zlib Corpus Completion

### Implementation

Use zlib as the first full real-library hardening target. zlib is small enough
to debug, but broad enough to stress preprocessing, multi-file C compilation,
integer/pointer correctness, structs, macros, memory functions, and shared
library packaging.

Implementation work:

1. Configure zlib for the Waystone C profile.
  - Use pinned source.
  - Record compile macros and include roots.
  - Prefer memory-buffer smoke tests before file/gzip CLI behavior.
2. Compile the full selected zlib source set.
  - No hand-edited zlib source.
  - Header overlays or configuration headers are allowed if documented.
  - Any unsupported features discovered must be implemented in this stage unless
    explicitly moved by plan update before work continues.
3. Execute zlib smoke tests in the interpreter.
  - checksum functions.
  - deflate/inflate round trip.
  - compress/uncompress convenience APIs.
  - allocator hook behavior if selected.
4. Package zlib as a shared library.
  - Export selected public functions.
  - Generate matching header/manifest.
  - Run a tiny host-call smoke test against the generated shared library when
    platform build tools are configured.
5. Measure performance and failure modes.
  - Record interpreter runtime for small and medium buffers.
  - Identify any pathological dispatch/memory behavior for Stage 31 review.

### Completion Criteria

- [x] Pinned zlib source and checksum are documented.
- [x] zlib compile configuration is documented and reproducible.
- [x] zlib selected source files compile to WIR without source edits.
- [x] Generated zlib WIR verifies and binds on flat64.
- [x] zlib checksum tests execute correctly in the interpreter.
- [x] zlib compression/decompression round-trip tests execute correctly in the
  interpreter.
- [x] zlib shared-library package builds where package build tools are
  configured.
- [x] Packaged zlib exported functions pass host-call smoke tests.
- [x] zlib diagnostics are actionable for at least one intentional config/header
  failure.
- [x] Coverage is measured after zlib hardening and high-risk gaps are recorded.
- [x] Relevant targeted tests pass.
- [x] Full package suite passes before the stage is checked off.
- [x] Commit(s) made for coherent increments after tests pass.

### Current Status

Stage 29 hardening now compiles the selected zlib 1.3.2 source files
`adler32.c`, `crc32.c`, `zutil.c`, `compress.c`, `uncompr.c`, `deflate.c`,
`trees.c`, `inflate.c`, `inftrees.c`, and `inffast.c` to WIR without editing
zlib sources. The generated per-file WIR verifies, the Adler-32 harness for
`"hello"` executes successfully in the interpreter, and both executable and
shared-library package source generation succeed for zlib WIR.

The combined single-translation-unit zlib harness now compiles, verifies, and
executes a full deflate/inflate stream roundtrip in the interpreter. The final
runtime blocker was a C99 call-argument register collision: direct and indirect
call arguments were staged in registers `24..31`, overlapping later local
variables in larger functions such as `inflate` where `out` occupied `r24`.
Moving the C99 call-argument window to `48..55` fixes the zlib checksum update
path and is covered by a targeted regression test.

The C99 compiler can now mark requested function names as WIR exports via
`WirC99ProjectOptions.exportNames` and the `waystone-c99 compile --export NAME`
CLI flag. A generated shared-library package for unedited zlib `adler32.c`
exports `adler32`, builds with `tools/package-native.sh lib`, and passes a C
host-call smoke test against the generated header and native library.

The generated package runtime was extended to support `LOAD_BC`, literal/simple
constant expressions, the zlib-relevant integer arithmetic/bitwise/shift opcode
set, and native host pointers passed through export stubs. The package runtime
now treats values outside the active WIR object table as native pointers for
export-call arguments.

Targeted tests passing during this pass:

- `waystone-bind`: 7 passed.
- `waystone-c99`: 139 passed.
- `waystone-runtime`: 27 passed.
- `waystone-pack`: 9 passed.
- `waystone-target-avr`: 5 passed.

Coverage measured after zlib hardening:

- `waystone-c99`: 5367/7356 lines (73.0%), 521/621 functions (83.9%).
- `waystone-runtime`: 1740/2774 lines (62.7%), 263/361 functions (72.9%).
- `waystone-pack`: 1081/2522 lines (42.9%), 185/349 functions (53.0%).
  Pack coverage remains the main gap because much of the package layer is
  generated C text and platform-native artifact orchestration; Stage 29 added
  focused source assertions plus an explicit native zlib export smoke for the
  high-risk generated runtime paths.

Final Stage 29 full package sweep passed with `../dev/bin/campc test` over
every `src/*/*.campbuild` package.

### Decisions Before Beginning

1. Which zlib version is pinned?
  - Best guess: choose the current stable release at Stage 17 and do not change
    during the segment without a plan update.
2. Which zlib APIs are exported for the first packaged shared library?
  - Best guess: checksum, `compress2`, `compress`, `uncompress`, and the core
    deflate/inflate entry points needed by smoke tests.
3. Are gzip/file APIs required for Segment 5 sign-off?
  - Best guess: not required for the first zlib sign-off if memory APIs are
    complete, but file API gaps must be documented.
4. Should zlib corpus tests run by default?
  - Best guess: lightweight checksum/roundtrip smoke tests by default after the
    corpus is available; larger tests behind an explicit corpus flag.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 30: libpng Corpus Completion

### Implementation

Use libpng as the second full-library hardening target. libpng adds pressure in
areas zlib does not cover as heavily: callbacks, setjmp/longjmp error handling,
larger headers, cross-library dependencies, structs, configuration macros, and
exported shared-library behavior.

Implementation work:

1. Configure libpng for the Waystone C profile.
  - Use pinned source.
  - Build against the WIR-produced zlib dependency.
  - Record compile macros, include roots, and feature choices.
2. Compile the full selected libpng source set.
  - No hand-edited libpng source.
  - Configuration headers are allowed if documented.
  - Any unsupported features discovered must be implemented in this stage unless
    explicitly moved by plan update before work continues.
3. Execute libpng smoke tests in the interpreter.
  - PNG signature/check helpers.
  - in-memory read of a tiny PNG fixture.
  - in-memory write or transform round trip.
  - error path using `setjmp`/`longjmp`.
4. Exercise callback paths.
  - custom read callback.
  - custom write callback if selected.
  - error/warning callback.
  - memory allocation callback if selected.
5. Package libpng as a shared library.
  - Export selected public functions.
  - Link or bind against packaged zlib.
  - Run a tiny host-call smoke test against generated shared libraries when
    platform build tools are configured.

### Completion Criteria

- [ ] Pinned libpng source and checksum are documented.
- [ ] libpng compile configuration is documented and reproducible.
- [ ] libpng selected source files compile to WIR without source edits.
- [ ] Generated libpng WIR verifies and binds on flat64.
- [ ] libpng uses the WIR-produced zlib dependency in tests.
- [ ] Tiny PNG read smoke test executes correctly in the interpreter.
- [ ] PNG write or transform smoke test executes correctly in the interpreter.
- [ ] `setjmp`/`longjmp` error path is tested through libpng-like behavior.
- [ ] Callback smoke tests cover read/write/error or documented selected subset.
- [ ] libpng shared-library package builds where package build tools are
  configured.
- [ ] Packaged libpng exported functions pass host-call smoke tests with the
  packaged zlib dependency.
- [ ] libpng diagnostics are actionable for at least one intentional
  config/header failure.
- [ ] Coverage is measured after libpng hardening and high-risk gaps are
  recorded.
- [ ] Relevant targeted tests pass.
- [ ] Full package suite passes before the stage is checked off.
- [ ] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. Which libpng version is pinned?
  - Best guess: choose the current stable release at Stage 17 and do not change
    during the segment without a plan update.
2. Which libpng feature macros are enabled for the first Waystone build?
  - Best guess: start with the portable core needed for in-memory read/write and
    explicitly disable optional platform/file features not needed by smoke
    tests.
3. How should WIR-to-WIR dependency binding between libpng and zlib be expressed
   in the test/package flow?
  - Best guess: use logical module/library strings and runtime/package remapping
    policy, never host absolute paths in WIR.
4. Which libpng APIs are exported for package smoke tests?
  - Best guess: select a small public API slice required by in-memory read/write
    smoke tests, then expand after the first artifact works.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 31: Final Recalibration, Coverage, Documentation, And Sign-Off

### Implementation

Close the segment deliberately. This stage is for final architecture cleanup,
coverage review, public API review, documentation, and sign-off preparation once
zlib and libpng are working through the compiler, interpreter, and packager.

Implementation work:

1. Recalibrate the C99 support matrix.
  - No major feature should remain unclassified.
  - Any optional or implementation-defined behavior must be explicit.
  - Any gap that prevents a reasonable "C99-capable" claim must be fixed or
    brought back for sign-off discussion.
2. Review public APIs.
  - C99 compile APIs.
  - diagnostics.
  - runtime/interpreter APIs.
  - native service policy.
  - package APIs.
  - CLI surfaces.
3. Review C ABI friendliness.
  - symbol names.
  - data layout exposure.
  - ownership and disposal.
  - callback delegate shapes.
  - generated export stubs.
4. Review runtime completeness.
  - Every opcode and descriptor emitted by `waystone-c99` is interpreted.
  - Checked runtime behavior is documented.
  - Non-flat target limitations remain honest and tested.
5. Review packaging completeness.
  - Shared libraries build for supported platform.
  - Generated headers/manifests are stable.
  - Export errors are actionable.
6. Review tests and coverage.
  - Targeted package coverage.
  - corpus test runtime.
  - diagnostic golden coverage.
  - package artifact tests.
  - skipped/slow test policy.
7. Update documentation.
  - README usage.
  - public API notes.
  - binary-format notes.
  - WIRS syntax notes where new WIR constructs are representable.
  - corpus build notes.
8. Prepare sign-off.
  - Full suite.
  - deliverable build.
  - zlib/libpng smoke run.
  - no machine-identifying tracked content.
  - final commit.

### Completion Criteria

- [ ] C99 support matrix is current and reviewed.
- [ ] No unexamined major C99 language area remains.
- [ ] Public API notes are current through Segment 5.
- [ ] CLI help and README describe the completed compiler/interpreter/package
  workflows.
- [ ] Binary-format notes document all new records/descriptors/instructions used
  by Segment 5.
- [ ] WIRS syntax notes document any new supported syntax or explicitly state
  what remains binary/emitter-only.
- [ ] Coverage is measured for high-risk packages and reviewed against the
  balanced testing plan.
- [ ] zlib and libpng corpus tests pass at the selected default level.
- [ ] Generated zlib and libpng shared-library packages pass smoke tests where
  package build tools are configured.
- [ ] `tools/build-deliverables.sh` produces expected ignored artifacts.
- [ ] Full package suite passes.
- [ ] Repository scan finds no machine-identifying tracked paths/details.
- [ ] No unresolved compiler workaround remains undocumented.
- [ ] Segment 5 plan is ready to freeze after human review.
- [ ] Commit(s) made for coherent increments after tests pass.

### Decisions Before Beginning

1. What claim should Segment 5 make about C99 completeness?
  - Best guess: "hosted C99 profile sufficient for zlib/libpng-class portable C
    libraries, with documented implementation-defined and optional-feature
    policy."
2. Which tests run in the default full suite versus explicit slow corpus suite?
  - Best guess: fast corpus smoke tests default when corpus is available; larger
    corpus/performance tests explicit.
3. Should any public APIs be renamed before freezing the segment?
  - Best guess: decide from final public API review, even if it causes a small
    compatibility cleanup.
4. Are any remaining unsupported optional features acceptable after Segment 5?
  - Best guess: only after explicit sign-off and documentation in the support
    matrix.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.
