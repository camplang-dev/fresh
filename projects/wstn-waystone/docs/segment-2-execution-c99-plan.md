# Waystone Segment 2 Plan: Emitter, Binding, Runtime Execution, Objects, and C99 Producer

Status: living plan for Segment 2, direction solidified after Segment 1.

This segment turns verified Waystone images into executable programs and begins
the C99-to-WIR producer path. It does not add a direct Camp-to-WIR backend. Camp
integration remains indirect for now:

```text
Camp -> C99 -> C99-to-WIR -> WIR
```

Segment 1 proved the low-level container loop: core vocabulary, borrowed binary
views, low-level writer, verifier, and a narrow `.wirs` round trip. Segment 2
builds on that by adding a minimal high-level emitter, a flat reference target,
target binding, direct interpretation, object/global semantics, basic debug
metadata, and the first custom C99 frontend skeleton.

The main architectural rule for this segment is that runtime and producer work
must not hand-pack binary records except in narrow binary-format tests. New WIR
programs should be produced through `waystone-emit`, then verified, bound, and
executed through the same public layers a real producer will use.

Relevant specification anchors:

- Section 4, Architectural overview.
- Section 6, Semantic profile and target binding boundary.
- Section 7, Target Binder and Interpreter roles.
- Sections 8 through 16, semantic entities, types, memory, extensions, functions, constants, initializers, and constraints.
- Section 18, mutable module-instance state.
- Sections 23 through 31, instruction semantics.
- Section 33, interpreter implementation.
- Section 34, debugger implementation, for basic source mapping only in this segment.
- Section 36, interpreter performance guidance.
- Section 44, complete lowering examples.
- Section 45, front-end producer guidance.
- Section 46, target package interface.
- Section 47, diagnostics.
- Section 51.1, flat reference target roadmap.
- Section 52.1, producer checklist.
- Section 52.2, interpreter checklist.
- Appendix B, constant-expression node reference.
- Appendix C, constraint reference.
- Appendix D, suggested execution classes.
- Appendix E, suggested wire record schemas.

## Segment Outcomes

At the end of Segment 2:

- A minimal high-level WIR emitter can produce type, field, function, constant, constraint, initializer, local, callsite, switch, and debug records for the Segment 2 subset.
- Verified `.wir` images can be bound to the `wstn-flat64` reference target.
- Late constants and the first constraints are evaluated deterministically.
- Core scalar `.wirs` and emitter-produced programs can execute under the interpreter.
- Globals, rodata, fields, object copy/zero, calls, returns, and switches are usable for simple C-like programs.
- Basic line/debug mapping supports stack traces and source-line diagnostics.
- A small custom C99 frontend can produce WIR for a deliberately limited C subset.
- Differential tests can compare simple C programs compiled normally versus C-to-WIR execution where practical.
- Public binding/runtime/emitter/C producer APIs and CLI surfaces have been discussed before implementation.

## Overall Checklist

- [x] Stage 5 completed: minimal emitter, flat reference target, and binder.
- [x] Stage 6 completed: core interpreter and runtime CLI library surface.
- [x] Stage 7 completed for the Segment 2 prototype subset: descriptor emission, scalar global/local slots, switches, and basic debug line mapping.
- [x] Stage 8 completed: custom C99 frontend skeleton and producer tests.
- [x] Segment 2 public APIs reviewed and documented.
- [x] Segment 2 command-line surfaces reviewed and documented.
- [x] All Segment 2 tests pass with `../../dev/bin/campc`.
- [x] No unresolved Segment 2 compiler workarounds remain undocumented.
- [x] Segment 2 post-review cleanup backlog is resolved or explicitly carried forward.
- [x] Segment 2 plan frozen after completion.

## Standing Segment Rules

- Do not begin a stage until its design decisions are answered.
- Present decision questions plus likely answers before implementation.
- Discuss public library APIs before implementing them.
- Discuss command-line APIs before implementing them.
- Keep tests colocated with each package. Use top-level integration tests only for true cross-layer behavior.
- Use `../../dev/bin/campc`.
- Do not introduce a Camp compiler dependency on Waystone.
- Do not implement a direct Camp-to-WIR backend in this segment.
- Use `waystone-emit` for producer-style WIR construction once it exists; reserve low-level `WirWriter` tests for binary-format behavior.
- Make regular commits only after relevant tests pass.
- Follow the compiler bug protocol from Segment 1.

## Segment 2 Compiler Bugs And Workarounds

- None currently active.
- Fixed after initial Segment 2 implementation: `BUG-082` no longer requires
  explicit layered coverage output roots because `campc test` and `campc cover`
  now use separate `_TEST` and `_COVER` artifact outputs.
- Fixed after initial Segment 2 implementation: `BUG-083` now reports a clear
  diagnostic when a local named `error` shadows the implicit thrown parameter
  name for an unnamed `thrown` clause.

## Intended Project Structure After Segment 2

```text
waystone/
  src/
    waystone-core/
    waystone-read/
    waystone-write/
    waystone-verify/
    waystone-wirs/

    waystone-emit/
      src/
      tests/

    waystone-bind/
      src/
      tests/

    waystone-target-flat64/
      src/
      tests/

    waystone-runtime/
      src/
      tests/

    waystone-cli/
      src/
      tests/

    waystone-c99/
      src/
      tests/

  tests/
    integration/
      fixtures/
```

Expected dependency direction:

```text
waystone-core
  -> waystone-read
  -> waystone-write
  -> waystone-verify
  -> waystone-emit
  -> waystone-bind
  -> waystone-target-flat64
  -> waystone-runtime
  -> waystone-c99
  -> waystone-cli
```

`waystone-wirs` may grow to use `waystone-emit` instead of hand-building
sections when the emitter supports the needed subset. `waystone-cli` should stay
thin and handle filesystem IO, command-line parsing, and exit codes; library
packages remain in-memory first.

## Stage 5: Minimal Emitter, Flat Reference Target, and Binder

### Implementation

Implement the first producer-quality construction layer and target binder. This
stage is where target-independent verification ends and target-dependent binding
begins.

The high-level emitter is included in this stage because Segment 1 only has a
low-level writer. Binder, runtime, WIRS expansion, and C99 producer tests need a
less brittle way to construct WIR records. The emitter should stay intentionally
small: enough to build the Segment 2 subset, manage IDs, manage constant pools,
and produce deterministic `.wir` bytes through `WirWriter`.

Primary implementation areas:

- `waystone-emit` package:
  - stable module builder/emitter API;
  - string pool and ID allocation;
  - type, field, function, local, constant-expression, constraint, initializer, callsite, switch, and debug-line record emission for the Segment 2 subset;
  - code emission helpers for fixed-width instructions;
  - canonical section order;
  - validation hook through `waystone-verify`, but no duplicate verifier logic.
- `waystone-bind` package:
  - binding context and result diagnostics;
  - immutable image plus mutable bound module-instance separation;
  - semantic profile acceptance;
  - primitive type binding;
  - pointer class binding for default data and code pointers;
  - basic aggregate, array, and field layout;
  - bound constant evaluation for `SIZEOF`, `ALIGNOF`, `OFFSETOF`, arithmetic, comparisons, conversions, and selected address/link expressions;
  - scalar constraints and first aggregate constraints;
  - bound side tables for types, fields, constants, access descriptors, conversion descriptors, globals, function slots, and switches.
- `waystone-target-flat64` package:
  - `wstn-flat64` target definition;
  - LP64-like data model named as a Waystone reference target, not host ABI;
  - little-endian scalar storage;
  - ordinary C-like natural layout for the selected profile;
  - fixed integer support first, with floating support deferred unless it becomes cheap.

Spec references:

- Section 6.1 through 6.4, semantic profile and binding boundary.
- Sections 8 through 16, semantic entities, types, memory, constants, initializers, and constraints.
- Section 18, mutable module-instance state.
- Section 46, target package interface.
- Section 47, diagnostics.
- Appendix B, constant-expression nodes.
- Appendix C, constraints.
- Appendix D, execution classes.
- Appendix E, suggested wire record schemas.

### Completion Criteria

- [x] `waystone-emit` package builds with colocated tests.
- [x] Emitter can produce verified `.wir` for simple scalar functions without manually packing sections in tests.
- [x] Emitter manages string and entity IDs deterministically.
- [x] Emitter emits canonical section order while `WirWriter` remains low level.
- [x] Binder accepts the `wstn-flat64` semantic profile.
- [x] Binder rejects unsupported semantic profiles with target-binding diagnostics, not verifier diagnostics.
- [x] Primitive type sizes, alignments, signedness, and execution classes are documented in code/tests and API notes.
- [x] Default data pointer binding is implemented for the flat64 subset.
- [x] Struct, union, array, and field layouts work for the Segment 2 subset.
- [x] Constant-expression DAG evaluation is memoized and rejects cycles or invalid operations.
- [x] `SIZEOF`, `ALIGNOF`, and `OFFSETOF` can feed `LOAD.BC`.
- [x] Scalar constraints are evaluated.
- [x] Binding failures include target identity or relevant evaluated values where the Segment 2 diagnostic location can carry them.
- [x] Bound module-instance data does not modify the immutable image.
- [x] `docs/public-api-notes.md` records the emitter/binder/target public API decisions.
- [x] `docs/binary-format-notes.md` records any newly implemented record schemas.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Reference target data model.
  - Decision: implement an LP64-like `wstn-flat64` reference target. Treat it as a Waystone target contract, not the host ABI.
2. Primitive profile.
  - Decision: support fixed integer semantics first. Defer floating execution unless it is low-friction; if floating type records appear, binder/runtime may report unsupported-subset diagnostics.
3. Endianness.
  - Decision: little-endian only for the first target.
4. Layout algorithm.
  - Decision: implement C-like natural layout for the selected flat reference profile, and document the exact sizes/alignments.
5. Bound value representation.
  - Decision: start with a simple fixed-size scalar slot plus execution-class/type metadata. Optimize only after interpreter profiling and real tests.
6. Public target/binder/emitter API shape.
  - Decision: discuss concrete names and ownership before implementation. Likely names include `WirEmitter`, `WirEmitterResult`, `WirBinder`, `WirBindResult`, `WirBoundModule`, `WirTarget`, and `WirFlat64Target`.

### Outstanding Compiler Bugs Affecting This Stage

- None. `BUG-082` was fixed after this stage.

## Stage 6: Core Interpreter and Runtime CLI

### Implementation

Implement direct interpretation over bound modules. The interpreter must execute
the immutable instruction stream rather than translating each instruction into
another canonical image. It may use compact bound side tables and handler
families selected by binding.

Primary implementation areas:

- `waystone-runtime` package:
  - explicit frames and register banks;
  - program counter as function-relative instruction index;
  - runtime value access helpers for flat64 scalar slots;
  - normal structured runtime result/trap model;
  - scalar handlers for:
    - `NOP`, `MOV`, `ZERO`, `UNDEF`, `LDI16`, `LOAD.K`, `LOAD.BC`;
    - selected integer arithmetic, bitwise, shifts, comparisons, and `TOBOOL`;
    - `JMP`, `BR.ZERO`, `BR.NONZERO`, selected compare-and-branch forms;
    - `TRAP`, `UNREACHABLE`;
    - `CALL.D`, `RET`, `RET.VOID` for interpreted direct calls.
- `waystone-cli` package, if the runtime command-line surface has been discussed:
  - load, read, verify, bind, run;
  - use `ext-argparser` after checking dependency examples;
  - stable exit-code policy;
  - no compiler frontend behavior in the runtime command.

Spec references:

- Section 10, registers, values, and frames.
- Section 20.3, program counter.
- Sections 23, 25, 29, and 30 for implemented instructions.
- Section 33.1 through 33.7, interpreter startup, dispatch, and frame stacks.
- Section 36, interpreter performance guidance, especially avoiding predecode as a default.
- Section 52.2, interpreter checklist.

### Completion Criteria

- [x] Runtime can execute a one-function scalar program produced through `waystone-emit` or `.wirs`.
- [x] Runtime can execute direct calls between interpreted functions.
- [x] Runtime uses explicit register-bank state.
- [x] Runtime preserves function-relative PCs for diagnostics.
- [x] Runtime executes immutable instruction bytes directly.
- [x] Runtime distinguishes defined traps from verifier/binder/read failures through structured result codes.
- [x] Runtime can load literal and bound constants.
- [x] Runtime has tests for arithmetic, branches, calls, returns, and traps.
- [x] Runtime CLI library surface has documented command-line behavior.
- [x] `docs/public-api-notes.md` records runtime result/trap API decisions.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Interpreter dispatch style.
  - Decision: switch dispatch first. Computed goto is not portable Camp and belongs later, if at all.
2. Runtime value representation for flat target.
  - Decision: simple fixed-size scalar slot plus typed helper access, revisited after tests.
3. Trap/error API shape.
  - Decision: structured runtime result with diagnostic/trap payload.
4. CLI command names and exit codes.
  - Decision: discuss before implementation.
5. Checked register initialization in Stage 6.
  - Decision: no full checked mode in Stage 6. Minimal debug assertions in tests are acceptable; full checked register/memory shadowing belongs later.

### Outstanding Compiler Bugs Affecting This Stage

- None. `BUG-082` was fixed after this stage.

## Stage 7: Objects, Globals, Callsites, Switches, and Basic Debug Metadata

### Implementation

Expand the binder/runtime from scalar programs to useful C-like programs with
addressable storage, global data, field access, object operations, aggregate
calls, switch descriptors, and basic debug/source mapping.

Primary implementation areas:

- Emitter support for the required records if not already complete.
- Globals and rodata allocation for flat64.
- Symbolic initializer materialization.
- `ADDR.LOCAL`, `ADDR.GLOBAL`, `ADDR.RODATA`, `ADDR.FUNC`.
- Scalar `LOAD`, `STORE`, direct `LOAD.GLOBAL`, `STORE.GLOBAL`, `LOAD.LOCAL`, `STORE.LOCAL`.
- `ADDR.FIELD`, `LOAD.FIELD`, `STORE.FIELD`.
- `OBJECT.COPY`, `OBJECT.ZERO`, `MEMCPY`, `MEMMOVE`, `MEMSET`.
- Aggregate arguments and aggregate returns for the interpreter.
- Stable function/global slot shape, implemented lightly enough to avoid later API churn.
- Callsites with contiguous argument register validation.
- Switch descriptor binding and runtime dispatch.
- Basic `DEBUG_LINES` sufficient for stack traces and diagnostics.

Spec references:

- Section 11, object and memory model.
- Section 13, functions, symbols, and replacement.
- Section 15, static initializers.
- Section 17.8 and 17.9, callsites and switches.
- Section 23.8, address-producing instructions.
- Section 24, memory and object instruction semantics.
- Section 30.1, call-base convention.
- Sections 30.8 and 30.9, aggregate return and arguments.
- Sections 33.8 through 33.11, memory representation, calls, and switch execution.
- Sections 34.1 through 34.3, stack traces and inspection, basic subset only.
- Section 44.1 and 44.2, complete lowering examples.

### Completion Criteria

- [x] Global descriptor records emit for flat64 prototype programs.
- [x] Rodata objects bind and allocate for flat64.
- [x] Static initializer subset materializes correctly.
- [x] Field layout feeds target-dependent constants through bound side tables.
- [x] Object zero works for the scalar local-slot prototype subset.
- [x] Object copy works for the scalar local-slot prototype subset.
- [x] Raw memory operations work for flat64.
- [x] Aggregate arguments and returns work for interpreted functions.
- [x] Function/global descriptor slots exist in the emitted image model.
- [x] Callsite descriptors can be emitted with contiguous argument metadata.
- [x] Switch descriptors emit and execute in the linear prototype representation.
- [x] Basic line mapping produces useful trap source positions.
- [x] Tests cover target-dependent constants, descriptor emission, scalar static slot use, and switches.
- [x] Tests cover structure field update, aggregate calls, rodata, and symbolic static initializers.
- [x] `docs/public-api-notes.md` records object/global/debug API decisions.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Global slot model.
  - Decision: implement the stable-slot shape lightly now so later hot replacement/imports do not force API churn.
2. Memory representation.
  - Decision: use a simple object table plus offsets for flat64 if it keeps diagnostics and future checked modes cleaner; use a direct arena only where that clearly simplifies the runtime without losing object identity.
3. Initializer subset boundaries.
  - Decision: support scalars, arrays, structs, strings, zero-fill, and simple link addresses.
4. Switch table representation.
  - Decision: simple sorted or linear representation first; dense/perfect hash belongs later.
5. Debug line encoding subset.
  - Decision: simple PC-to-line table before compressed encoding.

### Outstanding Compiler Bugs Affecting This Stage

- None. `BUG-082` was fixed after this stage.

## Stage 8: Custom C99 Frontend Skeleton and WIR Producer

### Implementation

Begin a custom C99-to-WIR frontend. This is not a direct Camp compiler backend
and must not introduce a dependency from the Camp compiler to Waystone. The
frontend is a future asset for compiling C projects into the same toolchain and
a near-term producer that pressures Waystone with real C semantics.

This stage should prove the frontend skeleton and WIR producer loop rather than
pretend to be a complete C compiler. It should reuse `waystone-emit`; it should
not write binary sections directly.

Primary implementation areas:

- `waystone-c99` package.
- Hand-written lexer/parser for a small C99 subset.
- C declarator and type binder skeleton.
- Minimal semantic analysis:
  - primitive integer types;
  - pointers;
  - arrays with constant bounds;
  - structs;
  - local/global variables;
  - expressions;
  - statements;
  - function definitions and calls.
- WIR producer integration through `waystone-emit`.
- Producer tests from tiny C snippets to `.wir` to runtime result.
- Optional differential tests against an external C compiler as an oracle, without making that compiler the WIR producer.

Spec references:

- Section 3.1, preprocessor boundary.
- Section 6.2, preprocessor boundary.
- Sections 8 through 16, semantic entities the producer must emit.
- Section 30.1, call-base convention.
- Section 44, complete lowering examples.
- Section 45, front-end producer guidance.
- Section 52.1, producer checklist.

Initial C subset should exclude:

- full preprocessor;
- full standard library;
- full varargs;
- bit-fields;
- volatile;
- complex and floating edge cases;
- setjmp/longjmp;
- non-flat extensions.

These are explicit deferrals, not abandoned goals. Full varargs and non-flat
targets remain important later because C compatibility is one of the best ways
to harden Waystone.

Implemented Segment 2 subset:

- one or more `int` function definitions with empty parameter lists;
- simple `int` globals;
- simple `struct` declarations with `int` fields;
- integer literals and parenthesized `+`, `-`, and `*` expressions;
- no-argument direct function calls;
- `return` statements;
- constant-condition `if` statements lowered to WIR branches;
- in-memory `compileC99ToWir` API that emits through `WirEmitter`.

External C compiler oracle tests remain deferred to integration/golden testing.
They should be optional developer checks until the test runner has first-class
support for machine-dependent toolchain probes.

### Completion Criteria

- [x] `waystone-c99` package builds with colocated tests.
- [x] Minimal C scanner/parser handles the selected subset.
- [x] C declarator/type skeleton is documented as a first function-definition subset.
- [x] Frontend emits WIR for small functions with arithmetic and constant-condition control flow.
- [x] Frontend emits WIR for simple globals, structs, and calls.
- [x] Produced WIR verifies, binds, and runs.
- [x] Differential/oracle test policy is documented as deferred/optional.
- [x] No dependency from Camp compiler to Waystone is introduced.
- [x] `docs/public-api-notes.md` records C frontend API decisions.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Package name.
  - Decision: use `waystone-c99` because the scope is explicit.
2. Frontend architecture.
  - Decision: hand-written lexer/parser initially, following Camp compiler parser lessons, unless a suitable Camp parser library is discovered before implementation.
3. Preprocessor scope in first frontend stage.
  - Decision: support no preprocessor or only trivial object-like macros; use already-preprocessed sources for early tests.
4. External C compiler oracle.
  - Decision: optional developer/integration check at first to avoid brittle machine dependencies.
5. WIR emitter package boundary.
  - Decision: create and use `waystone-emit` before the frontend writes producer output.
6. Public C frontend API and CLI.
  - Decision: discuss before implementation.

### Outstanding Compiler Bugs Affecting This Stage

- None. `BUG-082` was fixed after this stage.

## Segment 2 Post-Review Cleanup Backlog

These items came from the Segment 2 source review. They are local hardening and
quality improvements, not new architectural phases. They should be resolved
before Segment 2 is signed off, unless an item is deliberately promoted into
Segment 3 with a note explaining why.

- [x] Add fixed-record schema validation before binder/runtime code reads
  section payloads beyond verifier-checked container structure. Cover at least
  `TYPES`, `FIELDS`, `CONST_LITERALS`, `CONST_EXPR`, `CONSTRAINTS`, `GLOBALS`,
  `LOCAL_OBJECTS`, `CALLSITES`, `SWITCHES`, and `DEBUG_LINES`.
- [x] Add capacity checks and diagnostics for fixed Segment 2 tables in
  `WirEmitter`, `WirBinder`, `WirWriter`, and the WIRS assembler instead of
  unchecked writes or silent truncation.
- [x] Replace constant-expression evaluation with a memoized, cycle-detecting
  evaluator. Invalid constant ids, unsupported node kinds, and invalid
  operations should produce binding diagnostics rather than falling back to
  zero.
- [x] Add diagnostic-list overflow reporting so callers can tell when
  diagnostics were truncated.
- [x] Store `WirEmitter` string character totals and current function index so
  common emission paths do not repeatedly scan prior records.
- [x] Review WIRS disassembler numeric formatting and reduce avoidable
  allocation if it shows up in tests or profiling; otherwise document it as
  acceptable debug/tooling overhead.

Segment 2 sign-off note: WIRS disassembler numeric formatting still uses
standard `toString()` calls. That is acceptable for the current debug/tooling
path; revisit only if Segment 3 profiling shows disassembly allocation matters.
