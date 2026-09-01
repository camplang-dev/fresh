# Bounded WIR Writer

`WirWriter.writeTo` preflights the complete 64-bit layout, then writes one
atomic sink transaction. Producer order is canonical input order; padding is
zero. Repeating the same section descriptors and bytes therefore emits the
same image.

The writer borrows section payload segments and never constructs a second
complete image. Its declared stack-scratch bound is 512 bytes, including the
SHA-256 state, header, one directory entry, digest, and padding window. A sink may
write directly to a seekable destination, buffer a transaction, or spill its
uncommitted transaction to a temporary file. Publication is the sink's
`commit` operation; any writer or sink failure invokes `abort` and must leave
the destination's previously committed value unchanged.

Input payload storage and sink transaction storage are not writer scratch.
`WirWriterTelemetry` reports writer-owned peak scratch and spill bytes. The v1
writer itself does not spill because it streams borrowed segments; a spill sink
reports and owns temporary-storage policy at the artifact layer.
