# Editor Queries: Design Note for B9.8

Status: design note, written before the code. Each slice below is built and tested in order; a
statement here that depends on code not yet read is marked "check".

`camp-lsp` (B9.9) is a protocol adapter. Owner decision 8 says it holds no parser, binder, resolver,
index or lowering. Everything it shows an editor therefore comes from queries of the compiler service,
and B9.8 builds those queries.

## 1. What exists today

- `CompilerService.compile()` runs the project pipeline (`camp_service_compilation.camp`): build graph,
  parse, symbol index, expansion, declaration binding, body binding, lifetime analysis, lowering, emit.
  The `Compilation` it returns owns every syntax tree, the symbol index, the signatures and the bodies,
  but exposes only diagnostics, tests, metadata and the artifact. `CompilationOptions.metadataOnly` stops
  after declaration binding, so it has no body diagnostics.
- `Workspace.analyze()` analyzes one published document snapshot, with a bounded body-level cache
  (`camp-workspace`: `camp_incremental_semantics.camp`, `camp_analysis_cache.camp`). It does not see the
  other files of a project, so it cannot answer a query about a project.
- `camp-syntax` keeps a full-fidelity tree with token trivia (documentation comments are trivia) and a
  recovering parser, so an incomplete file still has a tree. `camp-symbols` indexes declarations.
  `camp-semantics` binds documentation to signatures (`camp_documentation_bind.camp`) and gives every bound
  expression its syntax node, location and cause symbol. `camp-metadata` carries declarations and their
  documentation rows inside a `.wir` and prints a declaration-only Camp source projection of it.
- Cancellation exists (`CancellationToken`); results already follow "all-or-nothing caller buffer or
  streamed sink", with stable codes.

There is no query by position, no reference search and no completion. B9.8 adds them.

## 2. Where the queries live

Decision: a new owning object, `ProjectAnalysis`, in `camp-service`, made by
`CompilerService.analyzeProject(request)`. It is the `compileBuildRequest` path with a new
`CompilationOptions.analysisOnly`: the pipeline runs through body binding and lifetime analysis and stops
before iterator layout, lowering and emit. It keeps what a compile throws away: the syntax trees, the
expanded symbol index, the signatures, the bound bodies and the documentation table. A project that fails
to bind some declaration still returns a `ProjectAnalysis` with its diagnostics and every query that the
surviving state can answer (the editor mostly shows broken code), where `compile()` returns no `Compilation`.

Why not extend `Workspace.analyze()`: it is one document, and every query below needs the project's symbols,
the references' declarations and the configuration. Why not put the queries on `Compilation`: a compile ends
in lowering, which the editor never needs and which rejects programs the editor must still answer about.

Every query is a method of `ProjectAnalysis`, takes a `QueryLimits` (maximum result count, maximum text
bytes, a `CancellationToken*`) and returns a result struct with a status, the `VersionStamp` of the queried
document, and either an owned result or a caller buffer, as the existing results do. `CANCELLED` returns no
partial result; a hit on a limit returns what fits and sets `truncated`.

Positions are UTF-8 byte offsets into the snapshot's normalized text, as everywhere in the compiler.
Line and column, and the UTF-16 conversion LSP needs, are pure functions of the `SourceText` and belong in
`camp-workspace` (`SourceText` line index), not in `camp-lsp`: see slice 1.

## 3. Query shapes

All results name locations as `SourceLocation` (document, span) and symbols as an opaque `QuerySymbol`
that is stable within one `ProjectAnalysis` (module, symbol id) and, across analyses, by the declaration key
of `camp-metadata` (the key `compareMetadata` already uses).

| Query | Input | Result | Built from |
|---|---|---|---|
| `nodeAt` | document, offset | the innermost syntax node, its kind, span and parent chain | `camp-syntax` tree |
| `symbolAt` | document, offset | `QuerySymbol` of the name there, or none; what the node is (declaration, use, member, type) | bound expression's cause symbol; for a declaration, the symbol index entry whose name token holds the offset |
| `hover` | document, offset | symbol, its Camp spelling (type or signature), kind, documentation | `symbolAt`; spelling from camp-metadata's printer for one declaration; documentation from the signature's bound documentation |
| `definition` | document, offset | the declaration's `SourceLocation`; for a `.wir` symbol, see section 4 | `symbolAt`; symbol's document and span |
| `references` | symbol, scope (project or workspace), include-declaration | locations | one pass over bound expressions (cause symbol equal) plus declaration name tokens; overload sets and generic instantiations resolve to the declaration |
| `documentSymbols` | document | tree of declarations (name, kind, span, name span, children) | symbol index and syntax node spans |
| `workspaceSymbols` | text, limits | declarations whose name contains the text, ranked (exact, prefix, substring) | symbol index of every project in the graph |
| `signatureHelp` | document, offset | callee candidates, the index of the active parameter, each parameter's text and documentation | syntax: enclosing call and the number of arguments before the offset; semantics: the call's overload set (`lookup` of the callee name or member) with the selected one first |
| `completion` | document, offset, trigger | candidates: kind, label, insert text, documentation | see below |
| `tests` | document or project | the existing `CompilationTest` descriptions, with runnable-signature problems | the existing discovery, run on a `testMode` analysis |

Completion is the query most likely to need more than what exists:

1. After `.` or `::`: the receiver expression is the node before the dot. A body with an incomplete member
   access is bound with that access replaced by a placeholder, and the type of the receiver is read from its
   bound expression; the candidates are that type's members (including extension members and, through
   interfaces, their members) visible from the position.
2. Elsewhere: the names visible in the lexical chain at the offset (locals declared before it in the body,
   parameters, the enclosing types and namespaces, `using` imports, the implicit `Std`), then keywords valid
   at that place of the grammar, then types.
3. Visibility and availability apply (`isVisibleFrom`, configuration), so a candidate the call would reject
   is not offered.

Check, before slice 6: whether the body binder can bind a statement that ends in a placeholder without
discarding the rest of the body. If it cannot, member completion binds only the statement and its enclosing
scope, and that is a limit to record in the slice.

## 4. Into a referenced `.wir`

A referenced `.wir` (or project reference) is already bound as a declaration-only projection (B9.5). A symbol
that lives there has no source in the consumer's workspace, so:

- `hover` documentation is read from the documentation rows of the file's metadata (`camp.api`), and the
  spelling from the same projection.
- `definition` goes to the declaration's recorded source location when the metadata has one and the file
  exists; otherwise to the camp-metadata `extern` source projection of the reference, as a virtual document
  with the URI `camp-metadata:/<module>/<file>.camp` that the query layer can serve by name for the editor
  to open read-only. The projection already prints `///` documentation lines above each declaration, so the
  virtual document carries it. Check: whether the metadata rows record a source path and span today (the
  `camp.wir-map` table is the candidate); if not, the projection is the only target in B9.8 and a WIR
  metadata addition would be an APPROVAL.
- `references` of such a symbol is a search of the workspace's own documents only.
- A reference is decoded once per fingerprint (path, size, build fingerprint) and kept by the service, not
  re-read per query or per edit.

## 5. Cheap re-analysis

A change to one file must re-parse that file only, re-bind the bodies that depend on what changed, and leave
every referenced `.wir`, unchanged project and unchanged file untouched.

- Parse: reuse the unchanged files' trees (the syntax tree already reuses unchanged nodes on a reparse).
- Projects: each project of the graph is one cache entry keyed by its build fingerprint (the B9.5 fingerprint
  that already decides "up to date"). Editing a file changes its project's key, which changes the key of
  the projects that reference it only if the edit changes that project's declaration fingerprint (the
  interface fingerprint; an edit inside a body leaves it equal, so consumers are reused).
- Bodies: inside the edited project, the incremental store's query identities (`camp-workspace`) decide
  which bodies are recomputed: a body is recomputed when its own text or a declaration it uses changed.
- Referenced `.wir` files: never re-analyzed; their decoded declarations are reused by fingerprint.

Measured, not argued: `ProjectAnalysis` reports counters (files parsed, projects analyzed, projects reused,
bodies recomputed, bodies reused, references decoded), the way `CompilerCacheStatistics` reports its totals.
The completion criterion is a test over a graph of an application, a library project and a `.wir` reference:
a body-only edit in the application gives one file parsed, one project analyzed, the library reused, zero
references decoded and only the edited body recomputed; an edit to a declaration of the library also
re-analyzes the application's bodies that call it.

## 6. Versions, snapshots and cancellation

- An analysis is built from immutable snapshots. Each query result carries the version of the document it
  answers; a caller that has a newer version drops the result (that is the "stale" handling B9.9 tests).
- A newer snapshot is a new `ProjectAnalysis` built by the cheap path of section 5; the old one stays valid
  until released, so a slow query finishes against the version it started on.
- Every loop over bodies, symbols or tokens polls the token at a bounded stride. Building a `ProjectAnalysis`
  polls it between phases, as `compile()` does.
- Results are bounded by `QueryLimits`; defaults: 200 references, 100 completion items, 4 KB of documentation
  per item, 1,000 workspace symbols. Set from the language server's needs; changeable per call.

## 7. Order of work

1. `SourceText` line index and UTF-8/UTF-16 position conversion; `nodeAt`. Tests: multi-byte and CRLF text.
2. `analysisOnly` and `ProjectAnalysis` (diagnostics only, with the counters); a test that its diagnostics equal
   the compile diagnostics for the same project, so the CLI and the server will agree.
3. `symbolAt`, `hover`, `definition`, `documentSymbols`.
4. `references` and `workspaceSymbols`.
5. `.wir` references: hover documentation, definition into the projection; the decode cache.
6. `signatureHelp`, then `completion` (member, then lexical, then keywords).
7. `tests` over an analysis; the measured one-file edit test.

Each query is tested against: a clean snapshot, an edited snapshot, incomplete source (a missing `)`, an unfinished
member access, an unclosed block), a configuration that excludes the declaration, a `.wir` reference and a
cancelled token. Per owner rule on language features, these are service tests in `camp-service`, not goldens.

## 7a. Built so far, and limits found while building

- Slice 1 (`d149c93b`): `SourceLineIndex`, `syntaxNodeAt`.
- Slice 2 (`df424a10`): `CompilationOptions.analysisOnly`, `CompilerService.analyzeProject`, `ProjectAnalysis`. Slice 2b (done): `analysisOnly`
  keeps the compilation past syntax errors (the recovering parser leaves a tree) and past signature binding failures (a failed
  declaration stays in the signature set, partly bound). The whole-set signature validations, so declaration documentation, do
  not run on a set with a failure, so documentation queries are empty until the failure is fixed. A duplicate declaration
  and the other symbol-index diagnostics still yield no analysis, only diagnostics (a later slice if an editor needs it).
- Slice 3a (`1ab3c298`), 3b (`1d3a2c98`: summary documentation, document symbols), 4 (`097acde4`: references, workspace symbols): `symbolAt` and `definitionAt` for declared symbols (types, functions, members, fields), by bound expression
  and by declaration name. Slice 3c (`aba767dd`) adds locals and parameters: the body analysis keeps a `SemanticLocalDescriptor`
  (body, name, type, declaration span, parameter ordinal) for every local, and a bound expression that names a local carries its
  `localDeclaration` span (an enclosing expression can carry its receiver's, so `symbolAt` takes a local only when the offset is on the
  name and no declaration is named). `QuerySymbol` has kinds `LOCAL` and `PARAMETER` and a `local` ordinal in place of a symbol id;
  `findLocalReferences` lists a local's uses. No lexical lookup was added to the service. `findReferences` is bounded at 1,000 names. `QuerySymbol.kind` is a service-owned enum, because `SymbolKind` is not exported across modules.

Slice 5 (done): a referenced module's declarations are queryable like local ones: `symbolAt`/`definitionAt` set `external`,
`getSummary` reads the `///` documentation of the module's projection, and `isExternalDocument`, `copyDocumentText` and
`copyDocumentUri` serve the projection as a read-only virtual document `camp-metadata:/NAME/NAME.camp` (NAME is the module name).
No WIR metadata addition was needed: the projection already prints the documentation and declarations. `references` of an
external symbol searches this project's own bodies only. The editor golden harness builds an optional `lib/` folder of the
golden as a referenced module (`editor-01-04`). Not done in this slice: the decode-once cache of a `.wir` (slice 7's counters
measure decoding; today the caller of `analyzeProject` supplies the already-decoded projection).

Slice 6a (done): signature help. `findCallCandidates(document, offset)` finds the enclosing call lexically (a backward scan to the
open parenthesis, counting the commas of its own level, so an unfinished call works; a parenthesis in a string or comment can
mislead it) and lists the callables of that name, the compiler's selected one first, then those with room for the argument,
then the rest; `copyCallableLabel`, `copyParameterLabel` and `getParameterCount` spell them. Candidates are matched by name, not
by lexical scope or visibility (an overload set and the same name in two scopes both appear). Not done: the member-call receiver
type narrows nothing yet, and a candidate's parameter documentation is not offered (only the summary).

Slice 6b (done): completion. `findCompletions(document, offset)` returns `QueryCompletion` items (kind, symbol or local, keyword
ordinal); `copyCompletionLabel` spells one. After a dot the receiver is the bound expression that ends at the dot (so it must
bind: the unfinished access itself need not), its type is unwrapped through pointer, optional and generic instance, and the
members of that type and its base classes that are authored and visible from the document are offered; a type's own name
offers its static members and enum values. Elsewhere: the locals and parameters declared before the offset in the innermost
callable, the members of the enclosing type, the names declared outside any type (this project's, then other modules'), and
keywords (statement words inside a body, declaration words outside). All are filtered by the name typed so far and a label is
not offered twice. Limits: no extension members, no interface members through a class that implements them, a keyword is not
checked against the grammar position, imports are not consulted (every visible top-level name is offered), and the candidate
documentation is read with `getSummary` by the caller.

Slice 7 (done, with hover): `copySymbolDisplay` spells a symbol for hover (a callable's signature, a field, local or parameter as
`Type name`, a type as its kind and name); the summary comes from `getSummary`. `getTestCount`/`getTest` of an analysis built with
`testMode` are the test discovery (name, source line, runnable, skipped), unit test `serviceAnalyzeProjectDiscoversTests`.
Cheap re-analysis: `analyzeProject(request, cancellation, previous)` takes the syntax tree of every source and of every
referenced module's interface whose text is unchanged from `previous` instead of parsing it, and consumes `previous` (it is
empty afterwards, so a caller serializes queries and drops the old analysis). `ProjectAnalysis.getCounters()` reports
sources and interface texts parsed and reused and bodies bound. The measured test `serviceAnalyzeProjectReusesUnchangedTrees`
(an app of two sources and a referenced library module): a cold analysis parses 2 sources and 1 interface; a body-only edit of
one source parses 1 source, reuses the other source and the interface; a change of the library's declarations parses 1 interface
and no source. A referenced module is never analyzed, only its interface text is read, and a project built apart is unchanged
by an edit of the app. Not done: a bound body is not reused, so every body of the edited project is bound again
(`bodiesBound` counts them): re-analysis is per file and per project, not per body. The incremental body store of
`camp-workspace` is the way to reduce that, and it needs the whole project's symbols, so it is a separate piece of work.

## 8. Not in B9.8

Rename, formatting and semantic tokens (B10F); the debug and cover CodeLens and coverage decorations (B10D);
the LSP protocol, debouncing, trace logs, the run CodeLens and imported test-result diagnostics (B9.9, which read
`campc test` result files and call `tests` for the runner diagnostics).

## 9. Parity map (owner decision 8) to tested queries

| Parity feature | Query of `ProjectAnalysis` | Tested by |
|---|---|---|
| Diagnostics | `getDiagnostics` | `serviceAnalyzeProject*` (equal to the compile's), editor-01-02 (errors reported on incomplete source) |
| Hover text | `symbolAt` + `copySymbolDisplay` | editor-01-01, -03, -04 (external), -05 |
| Hover documentation | `getSummary` | editor-01-01, -04 (from a referenced module's projection) |
| Go to definition | `definitionAt`, `copyDocumentUri`/`copyDocumentText` for a referenced module | editor-01-01 to -05 |
| References | `findReferences`, `findLocalReferences` | editor-01-01, -04, -05, `serviceProjectAnalysisReferences` (limits, cancellation) |
| Document and workspace symbols | `getDocumentSymbol*`, `findWorkspaceSymbols` | editor-01-01, -03, -04 |
| Signature help | `findCallCandidates`, `copyCallableLabel`, `copyParameterLabel` | editor-01-02 (unfinished call), -03 |
| Completion | `findCompletions`, `copyCompletionLabel` | editor-01-02 (unfinished member access), -03, -05 |
| Run CodeLens on `@test`, runner diagnostics for invalid test signatures | `getTestCount`, `getTest` of a test-mode analysis | `serviceAnalyzeProjectDiscoversTests` |
| Imported test-result diagnostics, trace logs | not compiler queries: B9.9 (`campc test` result files, `CAMP_LSP_TRACE`) | B9.9 |

Edited snapshots are tested by `serviceAnalyzeProjectReusesUnchangedTrees` (a body-only edit, a library change); incomplete source
by editor-01-02; a `.wir` reference by editor-01-04; cancellation by the references test and the analysis-level token. A
configuration that excludes a declaration is not queried by a golden yet.
