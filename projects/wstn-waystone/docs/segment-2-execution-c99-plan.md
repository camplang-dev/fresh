# Waystone Segment 2 Plan: Binding, Runtime Execution, Objects, and C99 Producer

Status: future living plan, intentionally less concrete than Segment 1.

This segment turns verified Waystone images into executable programs and begins
the C99-to-WIR producer path. It does not add a direct Camp-to-WIR backend. Camp
integration remains indirect for now:

```text
Camp -> C99 -> C99-to-WIR -> WIR
```

The segment focuses on the flat reference target, target binding, constant and
constraint evaluation, the core interpreter, object/global semantics, basic
debug metadata, and the first custom C99 frontend skeleton. The goal is to
harden Waystone through C producer pressure while keeping the Camp compiler
independent of Waystone until a much later self-compiling effort.

Relevant specification anchors:

- Section 4, Architectural overview.
- Section 6, Semantic profile and target binding boundary.
- Section 7, Target binder and Interpreter roles.
- Sections 8 through 16, semantic entities, types, memory, extensions, functions, constants, initializers, and constraints.
- Section 18, mutable module-instance state.
- Sections 23 through 31, instruction semantics.
- Section 33, interpreter implementation.
- Section 34, debugger implementation, for basic source mapping only in this segment.
- Section 44, complete lowering examples.
- Section 45, front-end producer guidance.
- Section 46, target package interface.
- Section 47, diagnostics.
- Section 51.1, flat reference target roadmap.
- Section 52.2, interpreter checklist.

## Segment Outcomes

At the end of Segment 2:

- Verified `.wir` images can be bound to a flat reference target.
- Late constants and the first constraints are evaluated deterministically.
- Core scalar `.wirs` programs can execute under the interpreter.
- Globals, rodata, fields, object copy/zero, calls, returns, and switches are usable for simple C-like programs.
- Basic line/debug mapping supports stack traces and source-line diagnostics.
- A small custom C99 frontend can produce WIR for a deliberately limited C subset.
- Differential tests can compare simple C programs compiled normally versus C-to-WIR execution where practical.
- Public binding/runtime/C producer APIs and CLI surfaces have been discussed before implementation.

## Overall Checklist

- [ ] Stage 5 completed: flat reference target package and binder.
- [ ] Stage 6 completed: core interpreter and runtime CLI.
- [ ] Stage 7 completed: objects, globals, calls, switches, and basic debug metadata.
- [ ] Stage 8 completed: custom C99 frontend skeleton and producer tests.
- [ ] Segment 2 public APIs reviewed and documented.
- [ ] Segment 2 command-line surfaces reviewed and documented.
- [ ] All Segment 2 tests pass with `../../dev/bin/campc`.
- [ ] No unresolved Segment 2 compiler workarounds remain, or each remaining workaround is documented here and in `../../dev/tests/OutstandingBugs.md`.
- [ ] Segment 2 plan frozen after completion.

## Standing Segment Rules

- Do not begin a stage until its design decisions are answered.
- Present decision questions plus likely answers before implementation.
- Keep tests colocated with each package. Use top-level integration tests only for true cross-layer behavior.
- Use `../../dev/bin/campc`.
- Do not introduce a Camp compiler dependency on Waystone.
- Do not implement a direct Camp-to-WIR backend in this segment.
- Make regular commits only after relevant tests pass.
- Follow the compiler bug protocol from Segment 1.

## Stage 5: Flat Reference Target and Binder

### Implementation

Implement the first target binder and module-instance state. This stage is where target-independent verification ends and target-dependent binding begins. The reference target should be deliberately simple but architecturally honest: flat data/code spaces, little-endian scalar storage, LP64-ish pointer behavior unless decided otherwise, ordinary primitive alignment, and no non-flat extensions yet.

Primary implementation areas:

- `waystone-bind` package.
- `targets/flat64` or equivalent package/module.
- Semantic profile acceptance.
- Primitive type binding.
- Pointer class binding for default data and code pointers.
- Basic aggregate, array, and field layout.
- Bound constant evaluation for `SIZEOF`, `ALIGNOF`, `OFFSETOF`, arithmetic, comparisons, conversions, and selected address/link expressions.
- Constraint evaluator for scalar predicates and first aggregate predicates.
- Bound side tables for:
  - types;
  - fields;
  - constants;
  - access descriptors;
  - conversion descriptors;
  - switches, initially maybe placeholder;
  - globals and function slots, initially simple.
- Binding diagnostics that include target identity and source/entity location when available.

Spec references:

- Section 6.1 through 6.4, semantic profile and binding boundary.
- Section 9, type system.
- Section 11, object and memory model.
- Section 12, target-defined semantic extensions.
- Section 14, constant system.
- Section 16, constraint language and processing order.
- Section 18, mutable module-instance state.
- Section 46, target package interface.
- Section 47, diagnostics.

### Completion Criteria

- [ ] Binder accepts the selected flat reference semantic profile.
- [ ] Binder rejects unsupported semantic profiles with target-binding diagnostics, not verifier diagnostics.
- [ ] Primitive type sizes, alignments, signedness, and execution classes are documented.
- [ ] Default data and code pointer bindings are implemented.
- [ ] Struct, union, array, and field layouts work for Segment 2 subset.
- [ ] Constant-expression DAG evaluation is memoized and rejects cycles or invalid operations.
- [ ] `SIZEOF`, `ALIGNOF`, and `OFFSETOF` can feed `LOAD.BC`.
- [ ] Scalar constraints and selected aggregate constraints are evaluated.
- [ ] Binding failures include target identity and relevant evaluated values.
- [ ] Bound module-instance data does not modify the immutable image.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Reference target data model: LP64, LLP64, or explicitly named custom flat64?
  - Best guess: LP64-like flat64 because it is natural on the current development host, but name it as a Waystone reference target rather than host ABI.
2. Primitive profile: fixed `int`/`long` widths and floating support in first binder?
  - Best guess: support fixed integer profile first; defer floating execution if it slows the stage.
3. Endianness: little-endian only for first target?
  - Best guess: yes.
4. Layout algorithm: implement C-like natural layout now or minimal deterministic layout?
  - Best guess: C-like natural layout for the selected profile, documented as the flat reference target contract.
5. Bound value representation in Camp: value union/class/newtype strategy?
  - Best guess: choose a simple representation first; optimize only after interpreter profiling.
6. Public target package API shape.
  - Best guess: discuss before implementation.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 6: Core Interpreter and Runtime CLI

### Implementation

Implement direct interpretation over bound modules. The interpreter must execute the immutable instruction stream rather than translating each instruction into another canonical image. It may use internal helper tables and execution classes selected by binding.

Primary implementation areas:

- `waystone-runtime` package.
- Explicit frames and register banks.
- Program counter as function-relative instruction index.
- Core scalar handlers:
  - `NOP`, `MOV`, `ZERO`, `UNDEF`, `LDI16`, `LOAD.K`, `LOAD.BC`;
  - selected integer arithmetic, bitwise, shifts, comparisons, and `TOBOOL`;
  - `JMP`, `BR.ZERO`, `BR.NONZERO`, selected compare-and-branch forms;
  - `TRAP`, `UNREACHABLE`;
  - `CALL.D`, `RET`, `RET.VOID` for interpreted direct calls.
- Runtime diagnostic/trap model.
- Runtime CLI to run a verified and bound `.wir` file, if CLI surface has been discussed.

Spec references:

- Section 10, registers, values, and frames.
- Section 20.3, program counter.
- Sections 23, 25, 29, and 30 for implemented instructions.
- Section 33.1 through 33.7, interpreter startup, dispatch, and frame stacks.
- Section 36, performance guidance, especially avoiding predecode as a default.

### Completion Criteria

- [ ] Runtime can execute a one-function scalar program.
- [ ] Runtime can execute direct calls between interpreted functions.
- [ ] Runtime uses explicit frame and register-bank state.
- [ ] Runtime preserves function-relative PCs for diagnostics.
- [ ] Runtime executes immutable instruction bytes directly.
- [ ] Runtime distinguishes defined traps from verifier/binder failures.
- [ ] Runtime can load literal and bound constants.
- [ ] Runtime has tests for arithmetic, branches, calls, returns, and traps.
- [ ] Runtime CLI, if implemented, has documented command-line behavior.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Interpreter dispatch style: switch dispatch first?
  - Best guess: yes; computed goto is not portable Camp and belongs later if at all.
2. Runtime value representation for flat target.
  - Best guess: simple fixed-size scalar slot plus typed helper access, revisited after tests.
3. Trap/error API shape.
  - Best guess: structured runtime result with diagnostic/trap payload.
4. CLI command names and exit codes.
  - Best guess: discuss before implementation.
5. Checked register initialization in Stage 6?
  - Best guess: no, except maybe minimal debug assertions in tests; full checked register mode belongs later.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 7: Objects, Globals, Callsites, Switches, and Basic Debug Metadata

### Implementation

Expand the binder/runtime from scalar programs to useful C-like programs with addressable storage, global data, field access, object operations, aggregate calls, switch descriptors, and basic debug/source mapping.

Primary implementation areas:

- Globals and rodata allocation for flat target.
- Symbolic initializer materialization.
- `ADDR.LOCAL`, `ADDR.GLOBAL`, `ADDR.RODATA`, `ADDR.FUNC`.
- Scalar `LOAD`, `STORE`, direct `LOAD.GLOBAL`, `STORE.GLOBAL`, `LOAD.LOCAL`, `STORE.LOCAL`.
- `ADDR.FIELD`, `LOAD.FIELD`, `STORE.FIELD`.
- `OBJECT.COPY`, `OBJECT.ZERO`, `MEMCPY`, `MEMMOVE`, `MEMSET`.
- Aggregate arguments and aggregate returns for the interpreter.
- Callsites with contiguous argument register validation.
- Switch descriptor binding and runtime dispatch.
- Basic `DEBUG_LINES` sufficient for stack traces and diagnostics.

Spec references:

- Section 11, object and memory model.
- Section 13, stable function/global identity, initially simple.
- Section 15, static initializers.
- Section 17.8 and 17.9, callsites and switches.
- Section 23.8, address-producing instructions.
- Section 24, memory and object instruction semantics.
- Section 30.1, call-base convention.
- Sections 30.8 and 30.9, aggregate return and arguments.
- Sections 33.10 and 33.11, calls and switch execution.
- Sections 34.1 through 34.3, stack traces and inspection, basic subset only.
- Section 44.1 and 44.2, complete lowering examples.

### Completion Criteria

- [ ] Global and rodata objects bind and allocate for flat target.
- [ ] Static initializer subset materializes correctly.
- [ ] Field layout feeds field access instructions through bound side tables.
- [ ] Object zero uses semantic zero and does not assume all-bits-zero unless proven by target binding.
- [ ] Object copy and raw memory operations work for the flat target.
- [ ] Aggregate arguments and returns work for interpreted functions.
- [ ] Switch descriptors bind and execute.
- [ ] Basic line mapping produces useful stack traces.
- [ ] Tests cover structure field update, target-dependent constants, static data, aggregate calls, and switches.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Global slot model: implement stable slots now or simple direct bound globals?
  - Best guess: implement the stable-slot shape lightly now so later hot replacement/imports do not force API churn.
2. Memory representation: direct flat arena, object handles, or hybrid for flat target?
  - Best guess: simple object table plus offsets may be better for diagnostics; decide based on interpreter simplicity.
3. Initializer subset boundaries.
  - Best guess: scalars, arrays, structs, strings, zero-fill, and simple link addresses.
4. Switch table representation.
  - Best guess: choose simple sorted/linear first; dense/perfect hash later.
5. Debug line encoding subset.
  - Best guess: simple PC-to-line table before compressed encoding.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 8: Custom C99 Frontend Skeleton and WIR Producer

### Implementation

Begin a custom C99-to-WIR frontend. This is not a direct Camp compiler backend and should not introduce a dependency from the Camp compiler to Waystone. The frontend is a future asset for compiling C projects into the same toolchain and a near-term producer that pressures Waystone with real C semantics.

Primary implementation areas:

- `waystone-c99` or `waystone-cfront` package, naming to be decided.
- Lexing and parsing for a small C99 subset.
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
- WIR emitter integration through `waystone-emit`, if that package exists by then.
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

Initial C subset should likely exclude:

- full preprocessor;
- full standard library;
- full varargs;
- bit-fields;
- volatile;
- complex and floating edge cases;
- setjmp/longjmp;
- non-flat extensions.

Those are not forgotten; they become explicit Segment 3 hardening work.

### Completion Criteria

- [ ] C frontend package builds with colocated tests.
- [ ] Minimal C lexer/parser handles the selected subset.
- [ ] C declarator/type skeleton is documented and tested.
- [ ] Frontend emits WIR for small functions with arithmetic and control flow.
- [ ] Frontend emits WIR for simple globals, structs, and calls if Stage 7 support is ready.
- [ ] Produced WIR verifies, binds, and runs.
- [ ] Differential/oracle test policy is documented.
- [ ] No dependency from Camp compiler to Waystone is introduced.
- [ ] Relevant tests pass.
- [ ] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Package name: `waystone-c99`, `waystone-cfront`, or another name?
  - Best guess: `waystone-c99` because the scope is explicit.
2. Frontend architecture: hand-written lexer/parser or parser generator?
  - Best guess: hand-written initially, following Camp compiler parser lessons, unless a suitable Camp parser library exists.
3. Preprocessor scope in first frontend stage.
  - Best guess: support no preprocessor or only trivial object-like macros; use already-preprocessed sources for early tests.
4. External C compiler oracle: required for tests or optional developer check?
  - Best guess: optional developer/integration check at first to avoid brittle machine dependencies.
5. WIR emitter package boundary.
  - Best guess: create/solidify `waystone-emit` before the frontend writes low-level records directly.
6. Public C frontend API and CLI.
  - Best guess: discuss before implementation.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.
