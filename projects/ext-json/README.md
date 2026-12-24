# Ext JSON

This sponsored Ext package provides compact JSON parsing and writing through
the flat `Ext` namespace. It is a single module with its source in `src/` and
tests in `tests/`. Use `initJsonWriter(out writer, output, format)` to construct a writer across a
module boundary; a fixed struct cannot be returned or copied by value.

`JsonWriter` supports up to 260 nested containers. String values and property
names written through its escaping methods encode quotation marks, reverse
solidi, and control characters (`0x00`-`0x1F`) as valid JSON escapes, using
`\b`, `\t`, `\n`, `\f`, `\r`, or uppercase `\u00XX`.

## Package

`package.ini` and `package.campbuild` build the library and pack the project files: `campc package package.campbuild`. The package
`ext-json` at version `0.16.0` is `ext-json_0.16.0.zip`, with project files and `bin/wir/ext-json.wir`. Consumers name it with `--use ext-json@0.16`
after `campc restore`, or use the project directly with `--project-reference`; `tools/smoke-ext-packages.sh` checks that both give the
same result. The project was imported from the sponsored package repository (`design/provenance/imports.md`).

