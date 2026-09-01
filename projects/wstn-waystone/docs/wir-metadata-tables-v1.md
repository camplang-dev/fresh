# WIR metadata tables version 1

`METADATA_TABLES` is a language-neutral physical table facility. Waystone owns
this encoding and generic structural behavior; producers own schema names,
versions, meanings, and semantic rules. It is not a relational database: there
is no query language, join engine, transaction, mutation, automatic reference
expansion, or producer-schema registry.

All integers are little-endian. Outer WIR offsets remain 64-bit; offsets inside
this section are unsigned 32-bit values relative to the section. Catalogs are
fixed-size and rows are fixed-stride. The 64-byte header contains, in order:
magic `MTB1`, major/minor, header size; set/table/column/index/string counts;
set/table/column/index/string-directory offsets; string-heap offset and size;
and a zero reserved word. Catalog sizes are set 48, table 64, column 48, index
48, and string directory 8 bytes.

Set descriptors contain ID, schema-name `STRING32`, schema major/minor, flags,
and first/count table ordinals. Table descriptors contain ID, owning set ID,
name, flags, key width (2 or 4), null-bitmap byte count, row count/stride,
column and index ranges, and row offset/byte size. Row IDs are implicit,
one-based ordinals; zero is reserved. A 16-bit table therefore has at most
65,535 rows and a 32-bit table at most 4,294,967,295 rows.

Column descriptors contain ID, table ID, name, physical type, WIR entity
domain, null-bit number (`0xFF` when non-nullable), flags, row offset, exact
physical width, and reference target set/table. The row begins with its fixed
null bitmap, followed by producer-chosen fixed offsets. Padding is zero.

Set flag bit 0 means a dependency consumer must recognize the producer schema;
bit 1 requires preservation by a semantic round trip; bits 2, 3, and 4 identify
debug, documentation-bearing, and complete-interface sets. Structural
verification remains schema-neutral. A dependency consumer separately supplies
the set IDs and schema versions it understands; an unknown required set fails,
while an optional preservable set remains valid and is copied byte-for-byte.

Physical encodings are `BOOL`, `I8/U8`, `I16/U16`, `I32/U32`, `I64/U64`,
`F32/F64`, `STRING32`, `BYTES`, `REF16/REF32`, and `WIR_REF32`. Integer and
floating values use their exact little-endian bit representations. Boolean is
one byte, 0 or 1. `STRING32` is a one-based ID into the direct string directory;
each entry is `(u32 heapOffset, u32 byteLength)` and selects non-NUL-terminated
UTF-8 bytes. `STRING16` value 13 is reserved and rejected in v1. Nullable values
use the table's leading bitmap; references may additionally use zero only when
their declared nullable contract permits it.

For example, bytes `01 00 2A 00 00 00` represent a row whose null bit zero is
set, followed by one padding byte and an `U32` value 42 at row offset 2. A
reader selects the row and columns directly from mapped or caller-owned bytes;
it does not rebuild tables or producer-language declarations.

`REF16` and `REF32` columns name a target metadata set and table and must match
that table's 16- or 32-bit key width. `WIR_REF32` instead names exactly one
standard WIR entity domain: type, function, global, import, or export. Other
column types must not carry either target form. The verifier distinguishes an
invalid domain declaration, a forbidden zero/null, and an out-of-range target.

Each 48-byte sorted-index descriptor contains index ID, table ID, name, flags,
key count (one through four), row-ID width, row-ID data offset/count, and four
key-column IDs. Its immutable data is a complete array of table row IDs in
lexicographic key order. Flags select uniqueness, nulls-first ordering, and the
producer's declaration that the leading key is a stable prehash. Prehashing
does not change equality: producers sort by `(hash, full key...)`, and lookup
compares every declared component so collisions remain distinct.

`WirMetadataIndexView.equalRange` performs lower- and upper-bound binary
searches directly over persisted row IDs. Telemetry reports physical key
comparisons and allocations; allocations are always zero. Equal nonunique keys
produce a contiguous range in index order, while a unique index rejects equal
adjacent keys during verification. No API performs joins or automatically
follows references.
