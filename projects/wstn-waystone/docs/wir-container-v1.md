# WIR Container v1 Contract

WIR v1 retains the eight-byte `WSTN` magic, little-endian encoding, a 92-byte
header, and 40-byte section-directory entries. Entity identifiers are unsigned
32-bit values; zero is reserved wherever an entity domain permits a null ID.
Container offsets and lengths are unsigned 64-bit values. Readers on hosts that
cannot address a declared range must return a resource-limit status before
forming a native pointer.

The writer emits sections in ascending section-kind order unless an explicitly
documented producer order is part of the semantic section contract. Padding is
zero and all hashes cover the exact emitted byte range. A reader accepts the
current major version and equal-or-lower known minor versions. An unknown
required feature or required section rejects the image; an unknown optional
section is retained only when a preservation-capable reader is requested.

`METADATA_TABLES` is section kind 27 and requires the `METADATA_TABLES` feature.
It is a language-neutral container facility. Its schema and table identifiers
are 32-bit values, and its table references are explicitly 16- or 32-bit.

| Case | Reader result |
|---|---|
| current version, valid directory/checksum | accept |
| unknown optional section | accept/ignore or preserve by reader profile |
| unknown required section/feature | reject |
| offset or size outside image | reject before access |
| addressable range exceeds host profile | resource limit |
| null reserved entity ID where non-null required | reject |
