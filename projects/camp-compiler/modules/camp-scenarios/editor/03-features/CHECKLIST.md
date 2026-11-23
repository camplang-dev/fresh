# Language-server features — `editor/03-features/`

- [x] **editor-03-01-navigation** — Hover, definition, references (with and without the declaration, a local's own), document symbols as a tree and workspace symbols answer from the analysis of the editor's text; whitespace and an unopened document are `null`; a request cancelled in the same read is `-32800` and one a later change made stale is `-32801`.
- [x] **editor-03-02-referencedModule** — A call into a referenced compiled module hovers with that module's documentation, defines to its declaration-only projection under a `camp-metadata:` URI, and `camp/virtualDocument` serves the projection's text; an unknown virtual document is `null`.
- [x] **editor-03-03-signaturesAndCompletion** — Signature help names the callable of the call under the cursor with its documentation and the active parameter, and is `null` outside a call; completion after a dot lists the receiver's members and completion of a name is filtered by what is typed.
