# Waystone Public API Notes

Status: living notes for Segment 1.

All Waystone Camp source uses namespace `Wstn`. Package boundaries are expressed
through build files and source layout, not through namespace nesting. Public type
and method names must be chosen with their final exported Camp/native symbol
shape in mind.

## Stage 1 Decisions

1. Packages use hyphenated folder names such as `waystone-core`.
2. Source namespace is always `Wstn`.
3. Components are distinguished through type and function prefixes, such as
   `WirWriter`, `WirInstruction`, or `WirTypeId`.
4. Use `public` only for declarations needed downstream.
5. Use `internal` only for declarations shared across files inside a package.
6. Use no visibility modifier for file-local implementation details.
7. Do not create header-style source files. Group code by natural ownership and
   let Camp visibility generate the public interface.

## Initial `waystone-core` Surface

The first public surface is intentionally small:

- `WirOpcode`
- `WirInstruction`
- core ID newtypes such as `WirTypeId` and `WirFunctionId`
- `WirSectionKind`
- format constants needed by binary reader/writer packages
- diagnostic severity and code enums

This surface can grow during Segment 1 when a downstream package requires it.

## Stage 2 Reader/Writer Surface

Reader-facing public names:

- `WirImageView`
- `WirHeaderView`
- `WirSectionView`
- `WirRecordView`
- `WirRecordCursor`
- `WirCodeView`
- `WirReadResult`
- `readWirImage`

Writer-facing public names:

- `WirWriter`
- `WirSectionData`

The reader API is borrowed and in-memory. It does not own image bytes and does
not perform target binding. The writer API is low level and allows caller-chosen
section order, though tests and examples should use canonical section order.

Avoid generic `getValue`/`setValue` method names unless property accessor syntax
is intentionally part of the API. Current helpers use names such as `raw`,
`sectionAt`, `findSection`, `instructionAt`, and `succeeded`.

## Stage 3 Verifier Surface

Verifier public names:

- `WirVerifier`
- `WirVerifyResult`
- `WirDiagnostic`
- `WirDiagnosticList`
- `WirDiagnosticLocation`
- `WirLocationKind`
- `verifyWirImage`

Diagnostics are structured first. Formatting helpers are intentionally deferred
until the structured model has had more use. `WirDiagnosticList` currently uses
a small fixed-capacity backing store; this is sufficient for Segment 1 fixtures
and can grow into an allocated list later without changing the diagnostic field
shape.

## Stage 4 WIRS Surface

WIRS public names:

- `WirsParser`
- `WirsParseResult`
- `WirsAssembler`
- `WirsAssembleResult`
- `WirsDisassembler`
- `WirsDisassembleOptions`
- `WirsLabelStyle`
- `WirsSourceFile`

The WIRS library API is in-memory. The assembler accepts borrowed source text
and returns owned `.wir` bytes on success. The disassembler reads from
`WirImageView` and returns owned source text. Filesystem IO and command-line
argument parsing remain deferred to a CLI layer.
