# Ext JSON

This sponsored Ext package provides compact JSON parsing and writing through
the flat `Ext` namespace. It is a single module with its source in `src/` and
tests in `tests/`. Use `initJsonWriter(out writer, output, format)` to construct a writer across a
module boundary; a fixed struct cannot be returned or copied by value.

`JsonWriter` supports up to 260 nested containers. String values and property
names written through its escaping methods encode quotation marks, reverse
solidi, and control characters (`0x00`-`0x1F`) as valid JSON escapes, using
`\b`, `\t`, `\n`, `\f`, `\r`, or uppercase `\u00XX`.
