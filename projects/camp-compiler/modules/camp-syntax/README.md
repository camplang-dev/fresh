# Camp syntax

`camp-syntax` owns Camp lexical records and the compact, immutable,
full-fidelity syntax tree. It depends only on `camp-core`.

The lexer accepts a borrowed UTF-8 `const char[]` view and returns compact
32-bit span records. Token text remains in the caller's source view; callers
use each returned `TextSpan` to inspect it. A lexer result owns its token,
trivia, and diagnostic tables and is deleted with its normal Camp allocator.

The parser represents concrete grammar productions and meaningful list/part
productions as nodes. It intentionally omits alpha's object-model-only wrapper
classes around compilation-unit items, declarations, and declaration
statements; those wrappers do not carry source syntax. Tokens and leading
trivia remain available through the lexical document, and interpolated-string
segments retain exact spans plus parsed expression subtrees.

`reparse()` returns an independently owned snapshot and preserves tree-scoped
syntax IDs for unchanged subtrees outside the supplied edit span. The previous
snapshot remains immutable and queryable.

Run the module suite through the Camp test runner with
`campc test camp-syntax.campbuild` from this directory. The maintained suite is
made entirely of portable Camp `@test` declarations.
