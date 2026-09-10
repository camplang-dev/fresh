# B4. Waystone Runtime Foundation and Semantic WIRS

Status: implementation segment 4 of 11  
Depends on: B3  
Canonical references: Waystone Sections 9–13; compiler Sections 12–14

## Segment outcome

Deliver the persistent Waystone interpreter foundation already established in
B4.1–B4.5, then make WIRS a complete, semantic, MASM-inspired textual form of
released WIR. WIRS must be suitable for inspecting Camp lowering, authoring
standalone programs, and deterministic WIR-to-WIRS-to-WIR-to-WIRS round trips.
The interpreter remains a development execution engine and error-trapping aid,
not a sandbox or redistributable runtime environment. Cancellation, debugger,
inspector, compatible replacement, and runtime hardening move together to the
pre-lowering runtime-readiness block at the end of B6.

## Entry requirements

- Target catalogs, bindings, profiles, and extension runtime-query hooks pass B3.
- Executable inputs are verified B2 WIR and bound to one B3 context.
- B2.9's structural lossless WIRS baseline is available. B4.6–B4.10 replace its
  diagnostic/raw-record fallback as the primary authoring and inspection surface
  with semantic syntax for the complete released WIR model.

## B4.1 — Runtime ownership and persistent instances

Work:

- Specify/create runtime, loaded-module, execution, thread, value, and retained
  view lifetimes, using the canonical reference-counted roots only where
  independent sharing requires them and ordinary owned/borrowed views elsewhere.
- Permit repeated calls and module reuse without process restart; expose explicit
  close for deterministic hosts and safe final-release behavior for GC wrappers.

Tests:

- Exercise ownership graphs, cycles prohibited by design, repeated load/call,
  early owner release, finalizer-only cleanup, and refcount overflow.

Completion criteria:

- [x] The ownership table names the retaining edge and release operation for
  every public runtime object.
- [x] A module executes 10,000 calls in one runtime while load count remains one
  and memory returns within the documented retained-cache bound.
- [x] Releasing handles in every legal order passes leak/use-after-free checking.
- [x] A fixture C#-style finalizer path reclaims all owning native façades without
  requiring routine manual disposal or a universal retain/release protocol.
- [x] A commit with trailer `Beta-Stage: B4.1` is reachable from `HEAD`.

## B4.2 — Verified loader, linker, and initialization

Work:

- Load mapped/buffered modules, verify or consume trusted verification proof,
  link active imports, allocate runtime data, and evaluate startup constants.
- Reject target/catalog/profile mismatches before initializer execution.

Tests:

- Cover multi-module links, missing/duplicate imports, initialization order,
  startup constants, and corrupt proof/mismatch cases.

Completion criteria:

- [x] A three-module fixture links and initializes in the specified deterministic
  order from both mapped and buffered readers.
- [x] No initializer executes in any missing-import, invalid-WIR, target, catalog,
  or profile mismatch fixture.
- [x] Startup-evaluated condition/constants have their selected values recorded
  in runtime inspection output.
- [x] The loader can request one module fragment without decoding all unrelated
  function bodies.
- [x] A commit with trailer `Beta-Stage: B4.2` is reachable from `HEAD`.

## B4.3 — Interpreter core and checked traps

Work:

- Implement the canonical opcode set needed by beta bootstrap programs, explicit
  frames/locals/operand storage, calls/returns/branches/memory operations, and
  deterministic checked traps.
- Avoid recursion on the native stack for interpreted calls.

Tests:

- Use per-opcode fixtures, deep call chains, invalid memory/arithmetic/control
  operations, and interpreter/AOT-semantics goldens where available.

Completion criteria:

- [x] Every implemented opcode has success and invalid-input tests tied to its
  specification entry.
- [x] A 100,000-frame interpreted call fixture finishes or traps at the configured
  interpreter-frame limit without exhausting the host call stack.
- [x] Divide-by-zero, invalid conversion, bounds failure, and invalid indirect
  call produce distinct stable trap records with instruction/function IDs.
- [x] The core executes the committed arithmetic, control-flow, aggregate, and
  memory smoke programs identically on the three hosts.
- [x] A commit with trailer `Beta-Stage: B4.3` is reachable from `HEAD`.

## B4.4 — Native memory and general FFI

Work:

- Execute ordinary Camp/native file, console, and other system calls directly
  through typespec/callspec-driven extension hooks.
- Support native pointers/values, marshaling, callbacks required by v1, dynamic
  library/import lookup, and precise failure traps; promise no sandboxing.

Tests:

- Call host fixture libraries across scalar, pointer, structure, error, and
  calling-convention cases on all three platforms.

Completion criteria:

- [x] Each supported native type/callspec fixture round-trips values exactly and
  reports qualifier/conversion errors before invocation.
- [x] The interpreter calls a platform fixture library and receives a callback
  on macOS, Windows, and Linux.
- [x] Missing library, symbol, unsupported callspec, and native invocation failure
  are distinguishable in returned trap/diagnostic records.
- [x] Runtime documentation explicitly states that interpreted native/system
  calls execute with the host process's authority.
- [x] A commit with trailer `Beta-Stage: B4.4` is reachable from `HEAD`.

## B4.5 — Atomic opcodes and intrinsic semantics

Work:

- Add Waystone-style opcodes `ATOMIC.XCHG` and `ATOMIC.CMPXCHG` for the widths and
  ordering supported by v1; connect interpreter and target capability queries.
- Define operation when `HAS_ATOMIC` is absent without removing 64-bit opaque
  storage support when `HAS_INT64` is absent.

Tests:

- Run single-thread semantic, contention, alignment, unsupported-capability, and
  64-bit opaque load/store fixtures.

Completion criteria:

- [x] Opcode specification, assembler/disassembler, verifier, and interpreter
  agree on encodings and operands for both atomic operations.
- [x] Contended exchange/compare-exchange fixtures produce their exact expected
  final counts on every host/width declared supported.
- [x] A target without `HAS_ATOMIC` rejects reachable atomic operations during
  binding and permits inactive ones.
- [x] `int64` and `uint64` retain/copy/compare as opaque 64-bit values on a
  simulated target without `HAS_INT64`, while arithmetic is rejected.
- [x] A commit with trailer `Beta-Stage: B4.5` is reachable from `HEAD`.

## B4.6 — Semantic WIRS grammar, declarations, and types

Work:

- Define a documented, MASM-inspired lexical and grammatical model for WIRS,
  leaning toward MASM spelling, ordering, directives, labels, operands, and
  declaration forms whenever WIR does not force a different representation.
- Represent modules, symbols, IDs, type declarations, primitive and pointer
  types, address spaces, arrays, structures, unions, fields, function
  signatures, typed parameters/returns/registers, constants, and multiple
  functions without inferred placeholder types.
- Keep WIRS deliberately low level. It is a textual spelling of WIR constructs,
  encodings, descriptors, and metadata, not a second high-level language.

Tests:

- Assemble and disassemble focused declarations/types plus mixed multi-function
  modules, including every released primitive and composite type form.
- Reject ambiguous types, duplicate IDs, invalid declaration ordering where WIR
  requires ordering, and every former silent `c_int` or placeholder fallback.

Completion criteria:

- [x] The committed grammar defines every token, separator, comment, literal,
  identifier, label, directive, declaration, and operand category used by B4.
- [x] One WIRS fixture containing every released primitive/pointer/address-space
  type plus arrays, structures, unions, and fields assembles to the exact
  expected type/declaration records and disassembles canonically.
- [x] A multi-function fixture preserves exact signatures, typed parameters,
  returns, registers, constants, symbol IDs, and cross-function references.
- [x] Missing or ambiguous type information produces a stable source diagnostic;
  the assembler has no silent placeholder or default-`c_int` path.
- [x] The syntax review records every place WIRS intentionally differs from MASM
  and gives the WIR-specific reason for the difference.
- [x] A commit with trailer `Beta-Stage: B4.6` is reachable from `HEAD`.

## B4.7 — Data, storage, and initialization syntax

Work:

- Add semantic syntax for UTF-8/string literals, escaped bytes, raw byte blocks,
  named read-only data, mutable globals, storage declarations, alignment,
  initializers, zero fill, locals, symbolic addresses, relocatable references,
  and the constant expressions already representable in released WIR.
- Preserve exact embedded bytes even when they are not valid text, while making
  ordinary strings concise enough for handwritten programs.

Tests:

- Round-trip empty, ASCII, UTF-8, embedded-NUL, escaped-control, and arbitrary
  byte data; global/local storage, alignment, zero-fill, and symbolic-reference
  fixtures; and a native `printf` Hello World module.

Completion criteria:

- [x] The byte corpus assembles and disassembles with exact length and byte
  equality, including embedded NUL and all 256 byte values.
- [x] Storage fixtures preserve declared mutability, section, size, alignment,
  initializer, zero-fill, local lifetime, and symbolic relocation targets.
- [x] A five-to-ten-line WIRS Hello World source imports `printf` from the host C
  library, passes an ordinary string literal, assembles, verifies, and runs.
- [x] Invalid escape, overflow, overlapping initializer, invalid alignment, and
  unresolved-symbol fixtures produce exact source-span diagnostics.
- [x] A commit with trailer `Beta-Stage: B4.7` is reachable from `HEAD`.

## B4.8 — Complete instruction and descriptor syntax

Work:

- Give every released standard WIR opcode and operand form a semantic WIRS
  spelling, including memory, integer/floating arithmetic, conversions, pointer
  operations, branches/switches, direct/indirect/native calls, aggregate and
  bit-field operations, stack/lifetime operations, traps/debug operations,
  atomics, wide operands, and all associated call-site, switch, memory, and
  reference descriptors.
- When a disassembler encounters an unsupported opcode/encoding, emit a valid
  WIRS error directive such as
  `error unsupported-opcode bytes 0xF1, 0x12, 0x34, 0x56`. Preserve the exact
  encountered bytes and location. The assembler must recognize this directive
  and deliberately fail with a stable diagnostic; it must never silently emit a
  substitute instruction or treat the bytes as a no-op.

Tests:

- Generate one focused fixture per released opcode/descriptor form, plus mixed
  control-flow and call graphs, atomic operations, wide operands, malformed
  operands, and synthetic unsupported-opcode byte sequences.

Completion criteria:

- [x] The opcode matrix has an assembling and disassembling fixture for every
  released standard WIR opcode and every descriptor/operand alternative.
- [x] Each opcode fixture reconstructs the expected opcode, flags, result/value
  types, operands, references, and descriptor records without semantic defaults.
- [x] Every malformed operand or descriptor fixture fails at the exact WIRS span
  and produces no partial output artifact.
- [x] Unsupported opcode bytes disassemble to the documented error directive
  containing those exact bytes; assembling that otherwise valid WIRS file fails
  with the designated unsupported-opcode diagnostic.
- [x] The disassembler never represents an unknown instruction as `nop`, raw
  executable data, an invented mnemonic, or syntactically invalid WIRS.
- [x] A commit with trailer `Beta-Stage: B4.8` is reachable from `HEAD`.

## B4.9 — Conditions, imports, debugging, and metadata syntax

Work:

- Represent WIR/native module imports, function/global exports, predicates,
  conditional entities, startup constants, facts, type/call specs, debug source
  files/spans/scopes/locations, generic Waystone metadata tables, typed table
  references, indexes, and preserved compatible extension/optional sections.
- Make textual metadata part of the WIRS document rather than requiring a
  detached JSON/API-header sidecar; retain exact row/reference meaning while
  keeping language-specific schemas opaque to Waystone.

Tests:

- Round-trip target-agnostic conditional packages, active/inactive imports,
  source maps, nested scopes, table schemas/rows/references/indexes, doc-comment
  data, metadata-only WIR, and preserved unknown compatible sections.

Completion criteria:

- [x] A conditional package preserves every predicate DAG, entity attachment,
  startup constant, fact atom, spec atom, and inactive import across a complete
  round trip without selecting a target.
- [x] A debug fixture preserves exact normalized source path, span, scope,
  instruction mapping, and variable-location records.
- [x] A metadata fixture preserves schema, primitive column kinds, optionality,
  rows, typed references, indexes, strings, raw bytes, and doc-comment content.
- [x] Metadata-only WIR and an unknown-compatible-section fixture each survive
  WIR-to-WIRS-to-WIR without acquiring executable content or losing bytes.
- [x] WIRS assembly/disassembly requires neither JSON metadata nor an API header.
- [x] A commit with trailer `Beta-Stage: B4.9` is reachable from `HEAD`.

## B4.10 — Canonical round trip, CLI, documentation, and WIRS gate

Work:

- Define deterministic canonical formatting and prove complete
  WIR-to-WIRS-to-WIR-to-WIRS behavior for every released construct supported by
  the current reader/writer. Semantic and identity equality are required; where
  the binary writer is canonical, byte equality is required too.
- Ship a deliberate `waystone assemble`/`waystone disassemble` experience with
  clear help, stdin/stdout and named-file workflows, stable exit codes, precise
  file/line/column diagnostics, atomic output publication, overwrite policy,
  deterministic formatting, and composition with `verify`, `inspect`, and `run`.
- Write a usable WIRS syntax manual—not a one-page README—covering lexical rules,
  declarations, types, data/storage, functions, every instruction family,
  imports/exports, conditions/startup constants, specs, debug information,
  metadata tables, canonical formatting, and explicit error directives. Include
  a mnemonic/operand reference or exact link to one.
- Provide tested examples for Hello World through a native import, data and
  structures, branches/loops/switch, direct and indirect calls, target-agnostic
  conditions, metadata, debug mappings, and a multi-module program.
- Perform WIRS architecture, usability, memory, and debt/refactoring review and
  implement every gate-blocking refactor.
- Establish the continuing rule that each later stage which begins emitting a
  new standard WIR construct or encoding—not a Camp high-level construct—must
  confirm its existing semantic WIRS spelling or add the spelling, round-trip
  fixture, and documentation in that same stage.

Tests:

- Run generated and curated canonical round-trip corpora on all three hosts;
  execute every CLI and documentation example; exercise stdin/stdout, overwrite,
  malformed input, unsupported opcode, interrupted write, and large-file cases.

Completion criteria:

- [x] For every valid canonical corpus input, `WIR1 -> WIRS1 -> WIR2 -> WIRS2`
  produces byte-identical `WIRS1`/`WIRS2`, equivalent IDs/references/semantics,
  and byte-identical `WIR1`/`WIR2` wherever canonical binary equality applies.
- [x] The corpus accounts for every released reader/writer construct and opcode;
  every unsupported opcode corpus entry produces the explicit non-assemblable
  error directive with exact encountered bytes.
- [x] `waystone assemble --help` and `waystone disassemble --help` document every
  option and exit code; stdin/stdout and file workflows pass on all three hosts,
  failed assembly leaves no new or partially overwritten destination, and
  diagnostics name exact source spans.
- [x] `projects/wstn-waystone/docs/wirs-syntax.md` contains the committed lexical,
  declaration/type, data/storage, function, instruction, import/export,
  condition, debug, metadata, canonical-format, error-directive, and
  mnemonic/operand-reference sections.
- [x] A contributor unfamiliar with the implementation can use only that manual
  and the committed `projects/wstn-waystone/docs/examples/wirs/` sources to
  author, assemble, verify, disassemble, and run the Hello World, control-flow,
  data/structure, native-call, condition, debug, metadata, and multi-module
  examples.
- [x] Every WIRS public API has caller-oriented docs, the README accurately
  explains project dependencies and entry points, and all documentation examples
  are executed by the documentation test lane.
- [x] The B4 WIRS debt register has no unresolved gate blocker; implemented
  refactorings have regression tests.
- [x] A commit with trailer `Beta-Stage: B4.10` is reachable from `HEAD`.

## Segment gate and hands-on result

B5 may start only after all B4 criteria and its B0 box are checked. A developer
can then write `tmp/hello.wirs` using the published syntax manual and run:

```sh
projects/wstn-waystone/bin/waystone assemble tmp/hello.wirs -o tmp/hello.wir
projects/wstn-waystone/bin/waystone verify tmp/hello.wir
projects/wstn-waystone/bin/waystone disassemble tmp/hello.wir -o tmp/hello.1.wirs
projects/wstn-waystone/bin/waystone assemble tmp/hello.1.wirs -o tmp/hello.2.wir
projects/wstn-waystone/bin/waystone disassemble tmp/hello.2.wir -o tmp/hello.2.wirs
cmp tmp/hello.1.wirs tmp/hello.2.wirs
projects/wstn-waystone/bin/waystone run tmp/hello.2.wir --target host
```

The program must print `Hello, world!`, and the two canonical WIRS files must be
byte-identical. A developer must also be able to disassemble any released WIR
fixture and understand its types, storage, instructions, conditions, debug
records, and metadata using the B4 manual. Unsupported opcode bytes must appear
as the documented explicit error directive and must fail, visibly, if assembled.
