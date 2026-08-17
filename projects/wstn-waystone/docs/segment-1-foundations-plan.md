# Waystone Segment 1 Plan: Foundations, Binary Format, Verification, and WIRS

Status: completed and frozen as of 2026-08-17.

This segment establishes the project skeleton and the first usable Waystone
tooling loop: define the shared vocabulary, read and write `.wir` containers,
verify target-independent structure, and assemble/disassemble a deliberately
small `.wirs` subset. It is grounded primarily in the draft specification's
design goals, conformance roles, module container, structural verification,
instruction encoding, opcode allocation, wire record schemas, versioning, and
producer guidance.

Relevant specification anchors:

- Status and intended audience; Abstract.
- Section 2, especially 2.1, 2.2, 2.3, and 2.8.
- Section 7, especially Producer and Verifier roles.
- Section 17, Module container format.
- Section 19, Structural verification.
- Sections 20 through 22, Instruction encoding, opcode allocation, and general instruction rules.
- Section 45, Front-end producer guidance.
- Sections 47 and 48, Diagnostics and Versioning.
- Appendices A and E, opcode reference and suggested wire record schemas.

Relevant Camp guidance:

- `../../dev/docs/camp-llm-coding-guide.md`, especially Agent Workflow, Files/Namespaces/Build Prelude, Declarations and Visibility, Tests, Interop, and Final Self-Check.
- Stage work must use the latest development compiler at `../../dev/bin/campc`.

## Segment Outcomes

At the end of Segment 1:

- Waystone has a committed package/module structure with colocated tests.
- The core source vocabulary is defined in one place and is usable by later libraries.
- Minimal `.wir` files can be written, read back, and inspected without target binding.
- Target-independent verification rejects malformed containers and malformed instruction streams deterministically.
- A narrow `.wirs` assembler/disassembler can round-trip simple scalar functions.
- Initial public API and command-line API decisions are documented before implementation.
- Any Camp compiler bugs encountered have minimal repros and are logged in `../../dev/tests/OutstandingBugs.md`, with Waystone workarounds documented in source and here.

## Overall Checklist

- [x] Stage 1 completed: repository conventions, package skeleton, core vocabulary, and test policy.
- [x] Stage 2 completed: binary container reader/writer and golden binary fixtures.
- [x] Stage 3 completed: structural verifier and diagnostic model.
- [x] Stage 4 completed: minimal `.wirs` assembler/disassembler round trip.
- [x] Segment 1 public APIs reviewed and documented.
- [x] Segment 1 command-line surfaces reviewed and documented as deferred library-only scope.
- [x] All Segment 1 tests pass with `../../dev/bin/campc`.
- [x] No unresolved Segment 1 source workarounds remain.
- [x] Segment 1 plan frozen after completion.

## Segment 1 Sign-Off Notes

Segment 1 is signed off after code review preparation and the focused coverage
pass. The implemented scope remains library-only: no command-line frontend was
added in Segment 1, and that deferral is intentional.

Final colocated test count at sign-off:

- `waystone-core`: 7 passing tests.
- `waystone-read`: 8 passing tests.
- `waystone-write`: 3 passing tests.
- `waystone-verify`: 11 passing tests.
- `waystone-wirs`: 7 passing tests.

Coverage after the final focused test pass:

- `waystone-read` package run: 67.2% line coverage; `waystone-read/src/wir_read.camp` has 85.8% line coverage.
- `waystone-verify` package run: 78.5% line coverage; `waystone-verify/src/wir_verify.camp` has 96.2% line coverage.
- `waystone-wirs` package run: 78.9% line coverage; `waystone-wirs/src/wirs.camp` has 93.2% line coverage.

Known compiler/tooling issue discovered during sign-off:

- `BUG-082` in `../../dev/tests/OutstandingBugs.md`: `campc cover` mishandles layered package source roots and output directories. This does not require a Waystone source workaround, but coverage runs for layered packages currently need explicit `--sourcefile-root`, `--out-dir`, and `--coverage-output-dir`.

## Standing Segment Rules

- Do not start a stage until every item under that stage's "Design decisions before beginning" has an answer.
- When a decision is needed, present questions plus best-guess answers before implementation.
- Discuss public library APIs before implementing them.
- Discuss command-line APIs before implementing them.
- Keep tests colocated with the package/layer they exercise.
- Reserve top-level `tests/` for minimal cross-layer integration fixtures only.
- Prefer improving the general Camp test runner if golden/binary/diagnostic tests need features it lacks.
- Use `../pkg.camplang.org/ext-*` packages as examples of idiomatic working Camp code when needed.
- Use `../playground/projects/jsonview`, `../playground/projects/askmeansi`, and `../playground/projects/win32-forms-sample` as examples of Camp project/library dependency structure when needed.
- Make regular commits during implementation, but do not commit code that does not pass the relevant tests.
- This document is frozen for historical purposes after Segment 1 sign-off.

## Compiler Bug Protocol

If an apparent Camp compiler bug is encountered:

1. Read the relevant Camp semantics in `../../dev/docs`, starting from the LLM coding guide's canonical references.
2. Confirm that the source is valid Camp and the behavior is not a Waystone mistake.
3. Produce a minimal repro sample.
4. Log the bug in `../../dev/tests/OutstandingBugs.md`.
5. Work around it in Waystone only if practical.
6. Mark the source workaround with a concise comment.
7. Add a note to this plan under the affected stage.
8. Try to remove the workaround before freezing the segment.

## Project Structure After Segment 1

Segment 1 completed with this library-only package shape:

```text
waystone/
  docs/
    Waystone_IR_Specification_Draft_0.1.md
    segment-1-foundations-plan.md
    segment-2-execution-c99-plan.md
    segment-3-aot-packaging-runtime-plan.md
    wirs-syntax.md
    binary-format-notes.md
    public-api-notes.md

  src/
    waystone-core/
      src/
      tests/

    waystone-read/
      src/
      tests/

    waystone-write/
      src/
      tests/

    waystone-verify/
      src/
      tests/

    waystone-wirs/
      src/
      tests/

  tests/
    integration/
      fixtures/
```

Dependency direction for Segment 1:

```text
waystone-core
  -> waystone-read
  -> waystone-write
  -> waystone-verify
  -> waystone-wirs
```

`waystone-core` must not depend on filesystem, command-line, runtime binding, interpretation, AOT, or target-specific behavior.

## Stage 1: Repository Conventions, Package Skeleton, and Core Vocabulary

### Implementation

Create the initial Waystone project layout and the shared source vocabulary. This stage is intentionally not about reading files, emitting binaries, or executing anything. It gives every later layer a stable vocabulary that mirrors the draft spec without concentrating all behavior in one package.

Primary implementation areas:

- Project/package files for `waystone-core`.
- Colocated `waystone-core` tests.
- Documentation files for public API notes, binary-format notes, and `.wirs` syntax notes.
- Core declarations for:
  - format version constants;
  - magic bytes and binary alignment constants;
  - section kinds from spec Section 17.4;
  - ID wrapper/newtype choices for `TypeId`, `FieldId`, `FunctionId`, `GlobalId`, `ConstExprId`, `ConstraintId`, `StringId`, and related indexes;
  - opcode constants from spec Section 21 and Appendix A;
  - instruction format helpers from spec Section 20;
  - record kind and record-header concepts from Appendix E.1;
  - feature and section flags from spec Sections 17.3 and 48;
  - minimal diagnostic code/category vocabulary aligned with spec Section 47.
- A `docs/public-api-notes.md` draft describing intended library boundaries without freezing final APIs.
- A `docs/binary-format-notes.md` draft capturing the exact subset of the binary spec implemented in Segment 1.
- A `docs/wirs-syntax.md` placeholder with the intended incremental syntax policy.

The core vocabulary should be deliberately boring. It should not contain parsing logic, filesystem logic, byte ownership, validation passes, target binding, runtime execution, or command-line behavior.

Camp guidance to apply:

- Follow the LLM guide's visibility rules: keep helpers private/file-local by default, use `public` only for package API.
- Use explicit integer widths for serialized ABI/binary values.
- Avoid host-specific paths and assumptions in committed source.
- Use top-level `@test` functions, colocated with the layer being tested.
- Do not invent stdlib APIs; inspect metadata/source before using library functions.

### Completion Criteria

- [x] Initial `src/waystone-core` package/module builds with `../../dev/bin/campc`.
- [x] Core opcode constants cover every opcode listed in spec Section 21 and Appendix A.
- [x] Core section constants cover every standard section listed in spec Section 17.4.
- [x] Core instruction format helpers can encode/decode `ABC`, `ABx`, `AsBx`, `Ax`, and signed 24-bit `sAx` values according to spec Section 20.
- [x] ID/index wrapper strategy is implemented and tested.
- [x] Feature/version constants exist for the current draft major/minor format policy.
- [x] Colocated core tests cover opcode values, instruction packing/unpacking, sign extension, section IDs, and basic ID behavior.
- [x] `docs/public-api-notes.md` exists and records the Stage 1 API decisions.
- [x] `docs/binary-format-notes.md` exists and records the implemented binary subset.
- [x] `docs/wirs-syntax.md` exists and records the incremental syntax policy.
- [x] No public API shape was implemented without prior discussion.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Package naming convention: should package names use `waystone-core` on disk and `Waystone::Core` in source?
  - Decision: package names use `waystone-core` style on disk. All Waystone package source files use the single namespace `Wstn`.
  - Rationale: Camp namespaces are hard prefixes on exported type/function symbols. Do not use different namespaces per package. Name public types and methods with their eventual public symbols in mind; for example, a `WirWriter.write` method should produce a public symbol shaped like `WstnWirWriter_write`.
  - Implementation note: distinguish package components through type/function prefixes such as `WirWriter`, not namespace nesting.
2. Build-file shape: one `.campbuild` per package or one segment-level build file that references packages?
  - Decision: one build file per package, plus later aggregate commands only if the normal test runner needs them.
3. ID representation: distinct newtypes over `uint`/`uint32`, or plain aliases/constants?
  - Decision: use distinct newtypes.
4. Nullable ID policy: reserve zero as `none` for all entity IDs or only where the spec explicitly needs nullable references?
  - Decision: reserve zero only for entity kinds where a nullable reference is part of the schema; document each case.
5. Opcode representation: enum, inline constants, or newtype plus constants?
  - Decision: use an enum, pending confirmation that Camp enums give us the desired explicit byte values and ergonomics.
6. Diagnostic code style: enum-like core codes now, richer diagnostic objects later?
  - Decision: define stable diagnostic codes now; defer rich diagnostic payloads to Stage 3.
7. Test naming and layout: colocated `tests/` folder per package?
  - Decision: yes, use colocated `tests/` folders per package.
8. Public API exposure level for core: should all constants/helpers be public immediately?
  - Decision: use `public` only for symbols that need to be visible downstream; use `internal` only for declarations truly shared within the module; use no visibility modifier for declarations that can be limited to a single file.
  - Implementation note: do not manually write header-style source files. Group code that naturally belongs together and let visibility modifiers define the public interface.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 2: Binary Container Reader and Writer

### Implementation

Implement the low-level binary reader and writer for immutable `.wir` containers. This stage covers the physical file/container layer from spec Section 17 and Appendix E. It does not perform semantic verification beyond the checks needed to safely walk bytes.

Primary implementation areas:

- `waystone-read`:
  - immutable byte/image view;
  - header reader for spec Section 17.2;
  - section directory reader for spec Section 17.3;
  - little-endian primitive reads;
  - bounds-checked section lookup;
  - variable-record iteration using Appendix E.1 framing;
  - instruction stream view over four-byte words;
  - no native pointers from serialized data.
- `waystone-write`:
  - low-level section builder;
  - header and section directory emission;
  - little-endian integer writing;
  - 4-byte record alignment;
  - deterministic section ordering;
  - content-hash placeholder policy or draft implementation decision;
  - no validation beyond writer invariants.
- Golden binary fixtures:
  - smallest valid empty-ish container;
  - container with strings and code;
  - malformed/truncated examples for reader safety.

The reader should produce safe views and diagnostic results rather than throwing unstructured failures. The writer should be intentionally low level: it writes what it is told, and later verifier stages decide whether the image is valid Waystone.

Spec references:

- Section 17.1, general binary rules.
- Section 17.2, header.
- Section 17.3, section directory.
- Section 17.4, standard sections.
- Section 17.5, IDs and indexes.
- Appendix E.1, variable-record framing.
- Section 48, format versioning and features.

### Completion Criteria

- [x] `waystone-read` package builds and has colocated tests.
- [x] `waystone-write` package builds and has colocated tests.
- [x] Reader rejects invalid magic.
- [x] Reader rejects unsupported major version.
- [x] Reader rejects header sizes smaller than the known header.
- [x] Reader rejects section directory ranges outside the file.
- [x] Reader rejects overlapping sections unless a future spec feature explicitly allows it.
- [x] Reader rejects section alignment violations.
- [x] Reader rejects variable records whose sizes underflow, overflow, or leave their section.
- [x] Writer can emit a minimal module with header, section directory, and selected sections.
- [x] Writer emits deterministic little-endian output.
- [x] Reader can read writer output without loss.
- [x] Golden binary tests cover valid and invalid cases.
- [x] `docs/binary-format-notes.md` is updated with exact implemented sections and unsupported fields.
- [x] No target binding or semantic validation leaks into reader/writer APIs.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Reader ownership model: borrow immutable bytes from caller, own copied bytes, or support both?
  - Decision: start with borrowed immutable byte views; add owned convenience later.
2. Error model: return diagnostic lists, first error, or thrown errors?
  - Decision: return structured result plus diagnostics; avoid exceptions as control flow.
3. Header `content_hash`: implement real hash in Stage 2 or write zero and verify policy later?
  - Decision: write zero for draft files and document that content hash verification is deferred.
4. Section ordering: enforce spec-order writer output?
  - Decision: writer is low-level and allows any section order. Tests and examples should always use canonical section order.
5. Unknown section handling: should reader classify only, leaving required/optional rejection to verifier?
  - Decision: reader classifies and exposes; verifier enforces required unknown section policy.
6. Golden fixture storage: binary files committed, generated from `.wirs`, or constructed in tests?
  - Decision: start with tiny committed binaries plus writer-generated round trips.
7. Public API names for image, section, record, and writer builder types.
  - Decision: use `WirImageView`, `WirHeaderView`, `WirSectionView`, `WirRecordView`, `WirRecordCursor`, `WirCodeView`, `WirWriter`, and `WirSectionData`.
  - Rationale: reader-facing types are borrowed views over immutable bytes; writer-facing types are active construction/output helpers. Keep `Reader` out of most type names because the public reader API is the view surface.
  - Implementation note: be intentional with methods named `getValue` and `setValue`, since they are eligible for Camp property accessor syntax. If property syntax is not intended, choose a more specific method name such as `raw`, `readX`, `writeX`, `findX`, or `sectionAt`.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 3: Structural Verifier and Diagnostic Model

### Implementation

Implement the first target-independent verifier. This layer consumes `waystone-read` views and `waystone-core` definitions and enforces the static container and instruction-stream rules that do not require target binding.

The verifier must stay within the Verifier role from spec Section 7.2. It must not decide pointer sizes, aggregate layouts, constant-expression values that require a target, import resolution, switch table representation, function replacement, or runtime execution classes.

Primary implementation areas:

- `waystone-verify`:
  - verification context;
  - diagnostic collector;
  - source-less diagnostic formatting;
  - header/section policy verification;
  - required/unknown feature policy;
  - string offset and UTF-8 checks where strings are present;
  - fixed-record and variable-record shape checks for implemented record kinds;
  - type graph shallow validation for Segment 1 subset;
  - function record and code range validation for Segment 1 subset;
  - instruction decoding and opcode validity;
  - reserved operand byte checks for implemented opcodes;
  - branch target validation within the same function;
  - control-falloff checks for functions in the Segment 1 subset;
  - register index checks when function register counts are available;
  - local reference table range checks for the Segment 1 subset.
- Diagnostic documentation:
  - stable diagnostic code naming;
  - severity policy;
  - owner/location policy for records and instruction PCs.

Spec references:

- Section 2.8, deterministic verification.
- Section 7.2, verifier role.
- Section 17, container format.
- Section 19, structural verification checklist.
- Sections 20 through 22, instruction encoding and general instruction rules.
- Section 47, diagnostics.
- Section 48.2, feature declarations.
- Appendix E records implemented in Segment 1.

### Completion Criteria

- [x] `waystone-verify` package builds and has colocated tests.
- [x] Verifier accepts the Stage 2 writer's minimal valid module.
- [x] Verifier rejects malformed headers and sections with stable diagnostic codes.
- [x] Verifier rejects unknown required features.
- [x] Verifier ignores optional unknown sections only when their flags allow it.
- [x] Verifier rejects invalid opcodes, including `FF`.
- [x] Verifier rejects reserved opcode ranges not implemented by the declared feature set.
- [x] Verifier checks four-byte code alignment and function code ranges.
- [x] Verifier checks branch targets for implemented branch opcodes.
- [x] Verifier checks function control flow cannot fall off for implemented functions.
- [x] Verifier checks register indexes against declared register count.
- [x] Verifier distinguishes verifier failure from target-binding failure in API and diagnostics.
- [x] Diagnostic tests include expected diagnostic code and stable message fragment or structured payload.
- [x] `docs/public-api-notes.md` is updated with verifier API decisions.
- [x] `docs/binary-format-notes.md` is updated with verifier subset details.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. Diagnostic transport: structured diagnostics only, formatted text helpers, or both?
  - Decision: structured diagnostics with optional formatting helpers.
2. Verifier strictness: enforce all canonical unused operand bytes immediately?
  - Decision: yes for implemented opcodes, with explicit TODOs for future feature-permitted relaxation.
3. Function subset: what minimum function/type records must exist before verifier can check code?
  - Decision: implement enough `FUNCTIONS`, `REG_TYPES`, and `CODE` shape to check simple scalar functions.
4. Type checking depth: only register/category checks for Segment 1, or full static opcode type checks?
  - Decision: begin with range/control checks and basic register type availability; defer full semantic type checking to Segment 2.
5. Expected-diagnostic test style: exact text, code-only, or code plus selected fields?
  - Decision: code plus selected fields; avoid brittle full-text golden tests unless formatting itself is under test.
6. Public API names for verifier result, diagnostic, severity, and location types.
  - Decision: use `WirVerifier`, `WirVerifyResult`, `WirDiagnostic`, `WirDiagnosticList`, `WirDiagnosticLocation`, and `WirLocationKind`.
  - Implementation note: keep diagnostics structured first. Add formatting helpers only after the structured model is settled.
  - Naming note: prefer helper names such as `succeeded`, `hasErrors`, `firstErrorCode`, `formatDiagnostic`, and `locationText` over generic `getValue`/`setValue` shapes.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.

## Stage 4: Minimal WIRS Assembler and Disassembler

### Implementation

Implement the first `.wirs` source format and round-trip tooling. This is not intended to finalize the full assembly language. It is a deliberately narrow human-authored fixture format that covers the Segment 1 binary and verifier subset while leaving syntax room for descriptors, metadata, target binding, debug records, and future source-level conveniences.

Primary implementation areas:

- `docs/wirs-syntax.md`:
  - lexical policy;
  - comments;
  - module-level declarations for the Segment 1 subset;
  - labels;
  - simple function declarations;
  - register count/type annotations for minimal verification;
  - instruction spelling policy using spec mnemonics;
  - immediate syntax;
  - section/directive extension policy.
- `waystone-wirs`:
  - tokenizer/parser for the Segment 1 subset;
  - assembler to `waystone-write`;
  - disassembler from `waystone-read`;
  - label resolution for relative branches;
  - stable canonical formatting;
  - syntax diagnostics separate from binary verifier diagnostics.
- `waystone-cli` draft command:
  - only if the CLI surface has been discussed;
  - likely subcommands: assemble, disassemble, verify;
  - use `ext-argparser` only after confirming dependency/package setup.

Spec references:

- Section 20, instruction encoding.
- Section 21, opcode allocation and mnemonics.
- Sections 23 through 30 for implemented instruction spelling and semantics.
- Section 17 records needed by the assembled subset.
- Section 45.3, register allocation guidance.
- Section 45.4, control flow guidance.
- Section 45.5, field/access descriptor guidance, deferred but syntax-reserved.
- Section 47, diagnostics.

Initial `.wirs` scope should likely include:

- module declaration with format/profile placeholders;
- function declaration with register count and parameter count;
- primitive register types for `b1`, `c_int`, and selected exact-width integers;
- labels;
- `NOP`, `MOV`, `ZERO`, `UNDEF`, `LDI16`, `LOAD.K` for integer literals if constants are ready;
- integer arithmetic subset;
- `CMP.*`;
- `JMP`, `BR.ZERO`, `BR.NONZERO`, short compare branches if verifier supports them;
- `RET`, `RET.VOID`;
- comments and stable disassembly order.

### Completion Criteria

- [x] `docs/wirs-syntax.md` describes the implemented Stage 4 syntax.
- [x] `waystone-wirs` package builds and has colocated parser/assembler/disassembler tests.
- [x] Minimal `.wirs` files assemble into `.wir` bytes.
- [x] Assembled `.wir` files pass Stage 3 verification.
- [x] Disassembler emits canonical `.wirs` for the implemented subset.
- [x] Assemble/disassemble/assemble round trips produce equivalent verified modules.
- [x] Label resolution handles forward and backward relative branches.
- [x] Syntax diagnostics report line/column and stable diagnostic codes.
- [x] If CLI commands are implemented, their API and option names were discussed first and documented in `docs/public-api-notes.md`.
- [x] If `ext-argparser` is used, dependency and API usage were checked before coding.
- [x] Cross-layer integration tests are minimal and only cover full assemble/verify/disassemble loops.
- [x] Relevant tests pass.
- [x] Commit(s) made for coherent increments after tests pass.

### Design Decisions Before Beginning

1. `.wirs` style: directive-heavy assembly, S-expression-like records, or readable block syntax?
  - Decision: lean toward MASM-style assembly syntax, while borrowing readable examples from the Waystone draft spec where they fit. S-expression-like records are explicitly out of scope.
  - Implementation note: MASM syntax probably will not cover every Waystone construct cleanly. Use directives or structured blocks for metadata-heavy constructs when needed.
2. Type spelling: mirror spec names exactly (`c_int`, `b1`) or use friendlier aliases?
  - Decision: mirror spec names exactly in canonical disassembly.
3. Literal syntax: decimal/hex integer support in Stage 4?
  - Decision: support decimal and `0x` hexadecimal for integers.
4. Label syntax: `name:` labels or directive labels?
  - Decision: use `name:` for code labels.
5. Canonical disassembly: preserve user labels or generate deterministic labels?
  - Decision: generate deterministic labels; preserving original names can come later through debug/source metadata.
6. CLI scope in Segment 1: library only, or include basic `waystone assemble|disassemble|verify`?
  - Decision: include CLI only if package/dependency setup is low-friction; library functionality is required either way.
7. CLI command name: `waystone`, `wirc`, or separate tools?
  - Decision: start with one `waystone` frontend and subcommands, unless we prefer Unix-style separate tools.
8. Public parser/assembler API names and ownership model.
  - Decision: use `WirsParser`, `WirsParseResult`, `WirsAssembler`, `WirsAssembleResult`, `WirsDisassembler`, `WirsDisassembleOptions`, and `WirsLabelStyle`.
  - Ownership model: library APIs are in-memory. Parser/assembler accept borrowed source text. Parse/assemble results own diagnostics and produced output as needed. Disassembler reads from `WirImageView`, not directly from filesystem paths. CLI handles filesystem IO.
  - Implementation note: expose `WirsToken` only if public token access becomes truly necessary.

### Outstanding Compiler Bugs Affecting This Stage

- None yet.
