# Language server: design note for B9.9

Status: design note, written before the code. Each slice in section 8 is built and tested in order, one commit each. A
statement that depends on code not yet read is marked "check".

Owner decision 8 fixes the parity list and says `camp-lsp` is a protocol adapter: it holds no parser, binder, resolver,
index or lowering. B9.8 built the queries. The feature table in D8 maps each parity feature to its query.
This note covers what is left: the process, the protocol, the documents, the timing, the three features that are not
compiler queries, the tests and the install.

## 1. What exists today (read at beta `c10adb7d`)

- **Queries.** `CompilerService.analyzeProject(request, cancellation, previous)` returns a `ProjectAnalysis`
  (`camp-service`, `camp_service_analysis.camp`): `getDiagnostics`, `symbolAt`, `definitionAt`, `getSummary`,
  `copySymbolDisplay`, `getDocumentSymbol*`, `findReferences`, `findLocalReferences`, `findCallCandidates` with
  `copyCallableLabel` and `copyParameterLabel`, `findCompletions` with `copyCompletionLabel`, `findWorkspaceSymbols`,
  `getTestCount`/`getTest`, `copyDocumentUri` and `copyDocumentText` for a referenced module's virtual document, and
  `getCounters`. Positions are UTF-8 byte offsets; `SourceLineIndex` (camp-workspace) converts to line, column and
  UTF-16. A result carries the version of the document it answers.
- **Executable shape.** `campc` is a module (`modules/campc`: `--artifact exec`, one source file) over the library module
  `camp-cli`; the tests and the scenario harness call the library in process. `camp-lsp` follows it.
- **JSON.** `ext-json` has a view parser (`JsonView`, `elements`, `properties`) and a streaming `JsonWriter`. It needs no
  allocation to read.
- **Process I/O.** `std` has a blocking character `Console` and no thread, no readiness query and no raw byte stdio. The
  library's `std_io_posix.camp` shows the pattern for native calls (`@import("c")` externs), which the server may use
  for `read`, `write` and `poll`.
- **No server exists.** `camp-scenarios` has no `LSP` step yet (`TESTING.md` section 6 reserves it).

## 2. Decisions

**D1. Two modules, like `campc`.** `camp-lsp` (library: the whole server over an abstract byte channel and a clock, with its
unit tests) and `camp-lsp-main` (the executable named `camp-lsp`: the stdio channel, the clock, the trace file; no
logic). The scenario harness references the library, so a transcript runs in process with a fake clock and a recorded
channel. `tools/build-release.sh` installs the executable at `bin/camp-lsp` (`.ps1` twin included).

**D2. One thread, an explicit clock.** The server is a state machine: `handleMessage(bytes)` and `tick(nowMs)`, each
returning what to write. The executable loops: wait for input or for the next due time (`poll` with a timeout on
POSIX; on Windows `PeekNamedPipe` with a sleep until input, since a pipe handle is not waitable), read what is there, feed
it, call `tick`. No lock, no thread, no timer callback. Debounce and cancellation need only the clock.

**D3. Framing.** `Content-Length` headers over stdin and stdout, as the protocol says. A header that is malformed, a
length that is not a number or exceeds the limit (16 MB), or a body that is not JSON is answered with the protocol's
error (`-32700` parse error with id `null`, `-32600` invalid request) and the stream is resynchronized at the next
header; a closed stream ends the process with exit 1 (exit 0 after `shutdown` and `exit`).

**D4. Documents.** An open document is a full text, a version and a URI. `didOpen`, `didChange` (full and incremental
changes, applied in order) and `didClose` update it. The text is normalized as the compiler's `SourceText` is (CRLF kept
as the editor sent it; the compiler's line index handles both). A position is a line and a UTF-16 character; the server converts with
`SourceLineIndex` to a byte offset, and back for a range. A position past the end of a line clamps to the line end; past
the end of the file, to the end (the protocol's rule). A request names a version only through the document's current one;
a result for a version that is no longer current is dropped (D6).

**D5. Projects.** A document belongs to the nearest `.campbuild` above it whose sources list the file; none: it is
analyzed alone as a one-file project (an ad-hoc root, as `campc run FILE.camp` would). One `ProjectAnalysis` is kept per
project. Reanalysis consumes `previous` even on failure. The caller serializes queries with the rebuild and then
releases the consumed analysis. The new analysis reuses syntax trees for unchanged source and interface text and
binds the project's bodies again. The open documents override the disk for every project that lists them. A referenced
`.wir` is read once from the path its build names. The analysis uses the configuration the build file names and the host target's facts for
`campc run` (never a target of its own).

**D6. Timing, staleness and cancellation.**
- Diagnostics are published 500 ms after the last change of a project's documents (the bootstrap's value), for every open
  document of that project, and cleared on close. A change inside the window restarts it; `didSave` publishes at once.
- A request (hover, definition, references, symbols, signature help, completion, CodeLens) runs against the analysis of
  the document's current version. When a change has arrived and the analysis is not yet rebuilt, the request first
  rebuilds it (the analysis is cheap: B9.8 counters); it never answers from an older text.
- `$/cancelRequest` and a newer request for the same document are honoured between messages: the loop drains all input that is
  already waiting before it runs any queued request, so a cancelled request is dropped unrun and answered with `-32800`
  (RequestCancelled); a request whose document changed after it was read is answered with `-32801` (ContentModified).
  A running analysis polls its `CancellationToken`, which the next read of input can set.
- `shutdown` answers `null` and then refuses everything but `exit`; a request before `initialize` is answered with `-32002`.

**D7. Capabilities advertise only what is built.** `initialize` answers: incremental text sync, `hoverProvider`,
`definitionProvider`, `referencesProvider`, `documentSymbolProvider`, `workspaceSymbolProvider`, `signatureHelpProvider`
(triggers `(` and `,`), `completionProvider` (triggers `.` and `:`), `codeLensProvider`. Never rename, formatting or semantic
tokens (B10F), nor debug and cover (B10D). A request for anything else is `-32601`.

**D8. Features** (owner decision 8), each a thin conversion over one query:

| Feature | Query | Conversion |
|---|---|---|
| Diagnostics | `getDiagnostics` | severity, code, range (UTF-16), message; related location when the query has one |
| Hover | `symbolAt`, `copySymbolDisplay`, `getSummary` | one Markdown block: the spelling in a `camp` fence, then the documentation |
| Definition | `definitionAt`, `copyDocumentUri` | a `Location`; a referenced module's virtual document has the URI `camp-metadata:/NAME/NAME.camp`, served on `workspace/...`-free request by the server as read-only text through a custom request `camp/virtualDocument` (the bootstrap offers none, so an editor that cannot open the URI shows no target; recorded in the editor notes) |
| References | `findReferences`, `findLocalReferences` | locations; `includeDeclaration` from the request |
| Document symbols | `getDocumentSymbol*` | a tree (`DocumentSymbol`) |
| Workspace symbols | `findWorkspaceSymbols` | `SymbolInformation`, at most 1,000 |
| Signature help | `findCallCandidates`, `copyCallableLabel`, `copyParameterLabel` | signatures, active signature and parameter |
| Completion | `findCompletions`, `copyCompletionLabel`, `getSummary` | items with kind, label, insert text, documentation; `isIncomplete` true when the query was limited |
| Run CodeLens | `getTest` of a `testMode` analysis | one lens `Run Current Test` (`camp.test.run`, argument: path and test name) on each runnable `@test`; the debug and cover lenses are B10D |
| Runner diagnostics | `getTest` (`runnable`, `skipped`) | a warning on a test whose signature the runner cannot run, in the same publish as the compile diagnostics, never an error |
| Trace logs | server | D10 |
| Imported test-result diagnostics | the result file of a `campc test` run | D9 |

**D9. Imported test-result diagnostics** (open question Q-1). The bootstrap's server reads a test run's results and shows
failures as diagnostics at the failing assertion. Beta's `campc test` already prints results as `text`, `json` or both
(`--test-result-format`, `camp_cli_parse.camp`), the bootstrap's option. Recommendation: the server watches no file. A client
sends `workspace/executeCommand` `camp.test.importResults` with the path of a file that holds the JSON a `campc test
--test-result-format json` run printed, and the server publishes one diagnostic per failed test at its location (merged with
the compile diagnostics of the document) until the document changes or the command is repeated with `null`. Check in slice 5:
that the JSON names a source location for a failure; if it does not, the location is the test's own declaration.

**D10. Trace logs.** As the bootstrap's: a fresh newline-delimited JSON file `camp-lsp-<time>-<pid>.jsonl` per process in
`CAMP_LSP_TRACE_DIR`, else the platform's local application data folder under `Camp/lsp-traces/`; `CAMP_LSP_TRACE=0` turns it
off. Events: document notifications, debounce schedule, fire and cancel, analysis start and duration with the B9.8 counters,
each query with its duration and result count, each publish. The file is the only thing the server writes besides the
protocol stream; a transcript test sets the directory to its scratch folder and compares the event names, not the times.

## 3. What the server never does

It parses, binds, resolves, indexes and lowers nothing; it calls the service. It keeps no state about a document beyond text,
version and the analysis of its project. It writes nothing to stdout but protocol messages (a stray `print` would break the
client); diagnostics of the server itself go to the trace and to `window/logMessage`.

## 4. Errors the server owns

A malformed message (D3), an unknown method (`-32601`), invalid params (`-32602`, naming the field), a request before
`initialize` (`-32002`), after `shutdown` (`-32600`), a cancelled one (`-32800`), a stale one (`-32801`), and an analysis that
failed to allocate (`-32603`, with the status). A notification of an unknown method is ignored, as the protocol says.
`$/` notifications the server does not know are ignored.

## 5. Install and editor setup

`tools/build-release.sh` (and `.ps1`) build `camp-lsp-main` with the bootstrap, like `campc`, install it at `bin/camp-lsp`,
and run the smoke below. `camp-lsp/README.md` carries the editor notes (VS Code, Sublime LSP, Micro), modeled on the
bootstrap's `dev/src/camp-lsp/README.md` with the path changed to `beta/bin/camp-lsp`; a client set up for the bootstrap's
server needs only that path.

## 6. Tests (`TESTING.md` section 6)

- **Transcript goldens.** A new scenario step `LSP FILE` feeds a request file (one JSON message per line, expanded to
  `Content-Length` frames by the harness) to the server in process with a fake clock, and compares its responses with the
  expected file. Request ids, paths and times are normalized; `FAKE_CLOCK +N` lines advance the clock so the debounce is
  tested without waiting. Group `editor/02-protocol` covers: initialize and capabilities, shutdown and exit, an unknown method,
  a malformed frame, a request before initialize, open/change/close, incremental changes with Unicode (an emoji and an accented
  letter before the position), CRLF text, a stale version, cancellation, debounce (one publish for three changes),
  clearing on close. Group `editor/03-features` covers each feature of D8 with a positive, a negative (nothing under the
  cursor, an unknown symbol) and a stale transcript. **Expand `editor/01-queries` before adding a group:** each feature's
  positive case reuses a folder of 01 (its sources) and only adds the protocol file.
- **Agreement.** A transcript opens the files of an `editor/01` golden that has errors and compares its diagnostics with
  `campc build` for the same project (same messages and positions): the completion criterion.
- **Unit tests** (`camp-lsp`): framing (split reads, partial header, large body), UTF-16 conversion, change application, the
  clock, the JSON writer of each result.
- **Smoke** (`tools/smoke-lsp.sh`, `.ps1`): the installed `bin/camp-lsp` over real pipes: initialize, open, hover, shutdown,
  exit 0. It is the one test that needs the process.
- **PC-1 to PC-4** pass: no module of the server names a target, a path or a pointer width in an image.

## 7. Not in B9.9

Rename, formatting, semantic tokens (B10F). Debug and cover CodeLens, coverage decorations (B10D). Multi-root workspaces and
packages (B10P.5, done: see the camp-lsp README, "Projects, packages and watched files"). Reuse of a bound body (ticket 01de, after B9). The hands-on editor pass is the owner's, at the B9.10 gate.

## 8. Order of work (one commit each, ticket per slice only if a defect is found)

1. Modules `camp-lsp` and `camp-lsp-main`; framing and JSON-RPC envelope; `initialize`, `initialized`, `shutdown`, `exit`; the
   error replies of section 4; the `LSP` scenario step and `editor/02-protocol` with those transcripts; build scripts and README.
2. Documents: open, change (incremental, UTF-16), close; project discovery; `ProjectAnalysis` per project; the debounced
   diagnostics with the fake clock; the agreement test. Built as written, with these changes: the disk loading is
   `camp-cli`'s (`analyzeCampCliProject`, over a new `CompilerService.analyzeCompilation`), because the service takes
   closed document sets and reads no files; the analysis uses no target facts, as `campc build` does, so the
   diagnostics agree with the command line. Not built yet: an ad-hoc one-file project (no build file), rescheduling
   the consumers of a referenced project when its documents change, diagnostics of build files. Staleness and
   cancellation move to slice 3, the first slice with requests.
3. Navigation: hover, definition (and the virtual document request), references, document symbols, workspace symbols.
4. Signature help and completion.
5. CodeLens, runner diagnostics, imported test results (D9).
6. Trace logs; the stdio executable, `poll` loop and the smoke; install scripts; editor notes; `Beta-Stage: B9.9`. Done: the
   trace records `message`, `analysis`, `publish`, `cancel`, `stale` and `query` lines (`ms`, `event`, `subject`, `count`);
   debounce scheduling and per-event durations are not recorded yet, because the library has no clock of its own beyond the
   host's `nowMs` (a duration would need the host to time the calls). `tools/smoke-lsp.sh` runs the installed server over
   pipes.

## 9. Open questions

- **Q-1 (imported test-result diagnostics).** What the bootstrap reads is not documented outside its source. Recommended: D9.
  If the owner wants file watching instead, it is a later addition.
- **Q-2 (the virtual document request).** The bootstrap has no such request. Recommended: `camp/virtualDocument` (text of
  a `camp-metadata:` URI) as a custom request, documented in the editor notes; a definition into a referenced module
  otherwise has no openable target.
- **Q-3 (Windows stdin).** `PeekNamedPipe` polling is the plan; a console handle (a terminal) is not a pipe, so the server
  accepts only pipes on Windows. Checked at B9.10 on the Windows build: the Windows source (`camp_lsp_main_windows.camp`),
  `tools/smoke-lsp.ps1` and the `.ps1` install step are written and unrun.
