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
- descriptor-heavy metadata;
- preserving user-authored label names;
- command-line assembly/disassembly frontend.
