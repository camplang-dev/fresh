# Ext JSON

This sponsored Ext package provides compact JSON parsing and writing through
the flat `Ext` namespace. It is a single module with its source in `src/` and
tests in `tests/`. Use `createJsonWriter()` when a writer value is needed
across a module boundary; it accepts the same output and formatting arguments
as `JsonWriter`.
