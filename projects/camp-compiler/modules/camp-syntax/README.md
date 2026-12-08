# Camp syntax

`camp-syntax` owns Camp lexical records and the compact, immutable,
full-fidelity syntax tree. It depends on `camp-core` and, for its CST JSON
projector, a static reference to `ext-json`.

`camp-syntax` no longer owns any module-local `tokens`/`cst` factorytest
fixtures; its `tests/assets/` fixtures were already migrated away before
BETA-013 (its last `SYN`-prefixed fixtures were removed alongside new
camp-testsuite entries in the same pre-BETA-013 commit), leaving the
directory empty. Its former `camp-test-support` build inclusion and
discovery-based runner sat unused until BETA-013's 20M confirmed no
fixture or other consumer needed them and retired both. See
`standards/factorytest-golden-testing.md` for the shared
discovery/comparison contract those fixtures once used, and for how to
reinstate a module-local `tokens`/`cst` lane if a future need arises.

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

Finalized snapshots retain using-declaration node indices in the order of a full
node scan. `getUsingDeclarationCount` and `getUsingDeclaration` enumerate those
candidates without inspecting unrelated expressions. Names, aliases and namespace
targets are still resolved by each consumer. A failed index allocation retains
the scan fallback, and reparsing builds an independent index for the new snapshot.

## Canonical requirements

`ConditionalAvailabilityTable.canonicalize()` gives a requirement its one canonical form (BUG-638 rule 9): constants and double negations
fold, `^` expands, the formula becomes a set of clauses with tautological, duplicate, covered and unit-implied clauses removed, and
`format()` prints it with literals ordered by flag name (a flag before its negation) and clauses by length, then sequence. Use the
canonical form only when it has fewer literals than the folded original; otherwise the original is printed flattened, with its literals
ordered. More than 32 flags, 48 clauses or 12 levels of nesting keep the flattened original. `canonicalRequirementText()` runs the whole
chain on the text of a requirement and returns nothing for a requirement that is `true` (`camp_conditional_canonical.camp`).
The proof pipeline keeps working on the raw text; the canonical text is only what a module publishes.

## CST JSON projector

`camp_syntax_json.camp` is the one canonical CST JSON projector, used by both
the golden test harness and `campc parse --result-format json`
(`--syntax-detail minimal|verbose`, default `verbose`). It writes a single
recursive, source-ordered node/token hierarchy through `ext-json` behind a
`CharWriter` boundary; the caller chooses compact or indented formatting.

Its public surface (`writeSyntaxTreeJson`, `SyntaxJsonDetail`) is declared
`public`, not `export`, even though most of this module's other declarations
are `export`ed as part of camp-syntax's genuine external ABI surface. Two
reasons:

- At the time this projector was written, the bootstrap compiler could not
  correctly export a declaration whose signature uses a type owned by a
  separately referenced project (`dev` BUG-171); the projector's `JsonFormat`
  parameter is exactly such a type. BUG-171 is now fixed upstream, so a future
  phase could revisit an `export`ed projector with a re-exported
  `SyntaxJsonFormat` name if a genuine external consumer needs it; `public`
  visibility has no such restriction either way, since it never crosses the
  native ABI boundary — every current consumer (camp-cli, the golden harness)
  is statically linked into the same final artifact.
- The projector is infrastructure for `campc parse` and the golden harness,
  not a new piece of camp-syntax's advertised third-party embedding surface.

`writeSyntaxTokenText` is also artifact-internal `public`. The old syntax
goldens and the service's syntax projection call this one formatter, so token
escaping and trivia ordering cannot drift between them.

## Golden fixtures

Run the module suite through the Camp test runner with
`campc test camp-syntax.campbuild` from this directory. The maintained suite is
made entirely of portable Camp `@test` declarations.
