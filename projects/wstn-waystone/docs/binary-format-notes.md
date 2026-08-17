# Waystone Binary Format Notes

Status: living notes for Segment 1.

These notes track the subset of the draft binary format implemented by the
current source tree. The authoritative design remains
`Waystone_IR_Specification_Draft_0.1.md`.

## Stage 1 Subset

Stage 1 defines shared constants and source vocabulary only. It does not yet
read or write `.wir` files.

Defined in `waystone-core`:

- draft format version `0.1`;
- eight-byte magic sequence `WSTN\r\n\x1a\n`;
- known header, section-directory, record-header, and instruction sizes;
- standard section kinds from spec Section 17.4;
- opcode allocation from spec Section 21 and Appendix A;
- fixed-width instruction packing helpers for `ABC`, `ABx`, `AsBx`, and `Ax`.

No content hash behavior is implemented yet.

## Stage 2 Subset

Stage 2 adds low-level in-memory reader and writer packages.

Implemented reader behavior:

- borrowed immutable `const byte[]` image views;
- header view over the draft 92-byte header;
- section-directory view over 40-byte entries;
- little-endian `u16`, `u32`, and `u64` decoding;
- basic header validation for magic, major version, header size, file size, and
  section-directory range;
- section payload range and alignment checks;
- variable-record cursor using 4-byte-aligned `RecordHeader` framing;
- code view that reads fixed 4-byte instructions.

Implemented writer behavior:

- low-level in-memory `WirWriter`;
- caller-supplied section order;
- deterministic little-endian header and section directory emission;
- exact-size owned `byte[]` output;
- zero module UUID and zero content hash;
- caller-provided section bytes copied into aligned payload positions.

Known deferrals:

- real content hash generation and verification;
- overlap detection between non-directory sections;
- unknown required/optional section policy, which belongs to the verifier;
- schema validation for specific variable-record kinds;
- filesystem IO, which belongs to CLI layers.

## Stage 3 Verifier Subset

Stage 3 adds target-independent structural verification over reader views.

Implemented verification:

- reader failure codes are converted into structured verifier diagnostics;
- unknown section kinds greater than the current standard section range are
  rejected;
- `CODE` byte size must be a multiple of the fixed 4-byte instruction size;
- `FUNCTIONS` records use the draft 60-byte fixed function record subset;
- function code ranges must fit inside the `CODE` section;
- opcodes must be defined and must not use reserved/future ranges without a
  feature declaration;
- branch targets are checked inside the containing function for `JMP`,
  `BR.ZERO`, `BR.NONZERO`, and short compare branches;
- implemented functions must end in a terminator;
- register operands are range-checked against the function register count.
- unknown required features in the `FEATURES` section are rejected;
- optional unknown sections are ignored only when their flags mark them as
  ignorable.

Known deferrals:

- full static type checking through `REG_TYPES`;
- descriptor table kind/range checks;
- import/export consistency;
- debug metadata verification.
