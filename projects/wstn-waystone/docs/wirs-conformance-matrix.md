# WIRS conformance matrix

This is the B4.10 accounting ledger for released WIR reader/writer constructs.
Each row names the canonical WIRS representation and its executable test.

| WIR surface | WIRS form | Test coverage |
|---|---|---|
| Header and every standard/compatible section | `wir-image`, `section` | `wirsLosslessRoundTripsExecutableMetadataAndUnknownBytes` |
| Primitive, pointer, array, struct, union, fields | semantic declarations | `semanticWirsPreservesReleasedTypeForms` |
| Literals and constant expressions | `EQU` | `semanticWirsRoundTripsReleasedConstantExpressions` |
| RODATA, globals, locals, initializers | `RODATA`, `GLOBAL`, `LOCAL` | semantic data/storage tests |
| Function signatures and register vectors | `PROC`, `REGISTERS`, `ENDP` | `semanticWirsPreservesMultipleTypedFunctions` |
| Native imports and exports | `library`, `extern`, `export` | import/export and Hello World tests |
| Callsites and switches | `CALLSITE`, `SWITCHCASE` | `semanticWirsPreservesCallsiteAndSwitchDescriptors` |
| Every released opcode | compact or `INST` | `semanticWirsRoundTripsEveryReleasedOpcode` |
| Unsupported opcode word | non-assemblable `error unsupported-opcode bytes` | `semanticWirsReportsUnsupportedOpcodeDirective` |
| Predicates and conditions | lossless `section` | condition-domain and target-agnostic tests |
| Debug files, lines, scopes, locations | lossless `section` | debug-source-and-variable test |
| Metadata sets/tables/columns/rows/indexes/strings | `metadata` block | metadata-only/compatible test |
| Portable imports, profiles, extensions, materializations | lossless `section` | target-agnostic package test |

The canonical corpus invariant is `WIR1 -> WIRS1 -> WIR2 -> WIRS2`, with
byte-identical WIRS and byte-identical WIR when the writer owns canonical
ordering. Each listed test either asserts those bytes directly or is included
in the B4.10 documentation corpus lane.
