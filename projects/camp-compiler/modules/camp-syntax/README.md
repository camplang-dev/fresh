# Camp syntax

`camp-syntax` owns Camp lexical records and, in later stages, the full-fidelity
syntax tree. It depends only on `camp-core`.

The lexer accepts a borrowed UTF-8 `const char[]` view and returns compact
32-bit span records. Token text remains in the caller's source view; callers
use each returned `TextSpan` to inspect it. A lexer result owns its token,
trivia, and diagnostic tables and is deleted with its normal Camp allocator.

Run the module suite through the Camp test runner with
`campc test camp-syntax.campbuild` from this directory. The maintained suite is
made entirely of portable Camp `@test` declarations.
