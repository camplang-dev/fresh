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
