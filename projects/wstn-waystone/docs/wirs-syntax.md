# Waystone WIRS Syntax Notes

Status: placeholder for Segment 1 Stage 4.

`.wirs` is the human-readable Waystone assembly/disassembly format. The first
implemented syntax will be deliberately narrow and will grow with the verifier,
binder, and runtime.

## Incremental Syntax Policy

- Canonical instruction mnemonics should mirror the draft spec.
- Camp-safe source/API names may use underscores, but `.wirs` text should prefer
  the spec spelling where practical, such as `LOAD.K` and `BR.ZERO`.
- The first syntax should support labels, simple function declarations, primitive
  register type annotations, integer literals, and the Segment 1 instruction
  subset.
- Metadata-heavy constructs may use directives once their binary records exist.
- Canonical disassembly may generate deterministic labels instead of preserving
  user-authored label names.

## Stage 4 Implemented Subset

The first syntax is MASM-leaning, line-oriented, and intentionally narrow.
S-expression-like records are out of scope.

Supported function shape:

```text
function main registers 3 params 0
entry:
    LDI16 r0, 0x7
    MOV r1, r0
    ADD.S r2, r0, r1
    BR.ZERO r2, done
    JMP done
done:
    RET.VOID
end
```

Supported syntax:

- `;` line comments;
- blank lines;
- one function per source file;
- `function <name> registers <n> params <n>`;
- labels using `name:`;
- decimal and `0x` hexadecimal signed immediates for `LDI16`;
- registers as `r0` through `r255`;
- deterministic disassembler labels `L0`, `L1`, etc.

Supported instructions:

- `NOP`
- `RET.VOID`
- `LDI16 rA, imm`
- `MOV rA, rB`
- `ADD.S rA, rB, rC`
- `JMP label`
- `BR.ZERO rA, label`
- `BR.NONZERO rA, label`

Known deferrals:

- multiple functions;
- type declarations and register type sections;
- constants beyond `LDI16`;
- preserving user-authored label names;
- source-form reconstruction of producer-language declarations.

## Lossless container form

Setting `WirsDisassembleOptions.lossless` selects the canonical container form.
It begins with `wir-image 0.1 flags <u32>`. Every non-metadata section is a
single deterministic record:

```text
section <kind> flags <flags> entries <count> entry-size <size> alignment <alignment> hex <payload>
```

Section kind is the stable numeric `WirSectionKind` value. The payload is
lowercase hexadecimal; an empty payload has no characters after `hex`. This
spells every standard section, descriptor, opcode, debug record, and extension
payload released through B2 without guessing at producer-language meaning.

Metadata is not emitted as one opaque section payload. It is bracketed by
`metadata begin ...` and `metadata end`, with separate records for:

- `metadata-header`;
- `metadata-set <id>`;
- `metadata-table <id> owner <set-id>`;
- `metadata-column <id> owner <table-id> type <physical-type>` followed by its
  target set/table, making metadata and WIR references explicit;
- `metadata-string` and `metadata-string-bytes`;
- `metadata-row <table-id> owner <row-id>`;
- `metadata-index` and `metadata-index-rows`;
- `metadata-extra` for nonzero producer extension bytes outside known records.

Every record carries its section-relative offset and exact record bytes. The
assembler initializes omitted padding to zero and applies records in source
order. This representation makes generic structure visible while preserving
unknown-schema records and extension bytes exactly. `metadata-extra` is the
approved B2 attachment escape hatch for producer extension bytes; it is not the
normal representation for tables or rows.

Canonical lossless disassembly orders sections as stored and metadata records
as header, sets, tables/rows, columns, indexes, strings, then extension bytes.
Hex is lowercase and numeric fields are decimal. Repeated canonical
disassembly is byte-identical. Assembly accepts at most 64 sections in B2 and
reports `EMITTER_CAPACITY_EXCEEDED`/source diagnostics when a bounded facility
cannot represent the input.

`WirsAssembler.assembleFile` accepts a source ID, display name, and text.
Failures report the source ID, line, column, directive category, and expected
form through `WirsDiagnosticDetail`; the caller maps the source ID back to the
display name. This keeps diagnostics usable without retaining or copying file
names into every result.
