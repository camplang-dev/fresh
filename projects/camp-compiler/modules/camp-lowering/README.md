# camp-lowering

`camp-lowering` owns the immutable, portable lowering model between resolved
Camp semantics and portable Waystone IR.  It records per-body control flow,
values, locals, operands, cleanup and exception regions, and source/semantic
provenance without introducing Camp-addressable declarations.  The module is
target-agnostic and does not own WIR emission or materialization.

The mutable transaction builder is an internal same-module seam.  It validates
a completed body before publishing an immutable fragment, so a failed lowering
request cannot expose a partial fragment.  `copyCanonicalLoweringSnapshot()` is
a deliberately test-only, little-endian structural serializer; it is not a
product format.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`,
`camp-target`, and `camp-semantics`.

## B7.2 scalar slice

The first executable lowering slice carries an explicit portable scalar
representation on every scalar local, value, and callable result. It currently
accepts only `void`, `bool`, and signed 32-bit Camp `int`; other primitives and
all non-scalar semantic types fail with `UNSUPPORTED_OPERATION` before fragment
publication. This boundary prevents a later WIR bridge from silently treating
an arbitrary semantic type as a host `int`.
