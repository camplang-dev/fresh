# Editor queries — `editor/01-queries/`

- [x] **editor-01-01-declarationsAndUses** — Symbol, definition, documentation, references, outline and workspace search answer for a function, a struct and its members in one file, and an unresolved name answers none.
- [x] **editor-01-02-incompleteSource** — Incomplete or broken source (syntax errors, an unknown type in a signature) still answers symbol, definition, references, outline and signature help for the code around the error, and the errors are reported.
- [x] **editor-01-03-overloadsAndMembers** — An enum value, a function, a generic class and its members resolve to their declarations in a source with no diagnostics, the outline nests members under their types, and signature help names the callable of a call.
- [x] **editor-01-04-twoFiles** — A use in one file resolves to a declaration, documentation and references in another file of the module or in a referenced library module (definition in the module's projection, with its URI and documentation), and a workspace search lists the other file's declaration.
- [x] **editor-01-05-localsAndParameters** — Symbol, definition and references answer for a parameter and a local, at their uses and at their own declarations, and the same name in another function is another local.
