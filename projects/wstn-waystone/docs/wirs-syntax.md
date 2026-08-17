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
