# camp-lsp

The Camp language server as a library: the whole protocol over an abstract byte channel and a clock. The executable is
the small module `../camp-lsp-main/`, which only moves bytes between the process's standard streams and the server.
`camp-scenarios` links this library and replays transcripts in process (`LSP FILE`, group `editor/02-protocol`).

The design, the decisions and the order of work are in `beta/journals/LSP_DESIGN.md`. In short: the server is a thin
protocol adapter over the queries of `camp-service` (`ProjectAnalysis`); it parses, binds, resolves, indexes and
lowers nothing.

## Shape

- `LspFrameReader` cuts a byte stream of `Content-Length` frames into message bodies. A message may arrive in any number
  of pieces; a bad header block or a body over 16 MB is reported once and the reader resynchronizes at the next header.
- `LspServer` is a state machine: `feed(bytes, nowMs)` handles every message the bytes complete, `drainOutput(writer)`
  hands over the framed messages queued for the client, `hasExited()` and `getExitCode()` end the process. It owns no
  thread, file or timer; the host supplies the clock.
- The server answers `-32700` for a body that is not JSON, `-32600` for a malformed frame or message, `-32601` for an
  unknown request, `-32002` for a request before `initialize`; an unknown notification is ignored.

- `LspWorkspace` holds the open documents (text as the editor holds it, edited by UTF-16 incremental changes) and the
  projects they belong to. A document belongs to the nearest build file above it, by directory and then by name, whose
  sources list it; a document no build file lists gets an empty diagnostic list.
- The analysis is the command line's (`analyzeCampCliProject` in `camp-cli`, which loads the build model and references
  from disk and overlays the open documents' text), so the diagnostics are the ones `campc build` reports; a test
  compares the two. Each project is analyzed 500 ms after its last change (an open or a save at once); the host calls
  `tick(nowMs)` and asks `getNextDueMs` when to call again.

## Capabilities

`initialize` advertises only what is built. At this point: the lifecycle (`initialize`, `initialized`, `shutdown`,
`exit`) and text synchronization (`didOpen`, incremental `didChange`, `didSave`, `didClose`) with pushed
`textDocument/publishDiagnostics`; and, as requests, `textDocument/hover`, `definition`, `references`,
`documentSymbol` (a tree), `workspace/symbol` (at most 1,000), `signatureHelp` (triggers `(` and `,`) and `completion`
(triggers `.` and `:`; at most 500 items, `isIncomplete` when cut), `codeLens` (a `Run Current Test` lens, command `camp.test.run` with the file and the test's qualified name, on each
runnable unskipped `@test`), the command `camp.test.importResults` and the custom request `camp/virtualDocument`
(`{"uri": "camp-metadata:/NAME/NAME.camp"}` answers `{"text": ...}`: the declaration-only projection of a referenced
module that a definition returned; any other URI answers `null`).

A project with a source that names `TEST_MODULE` is analyzed as a test build, so its tests are diagnosed, queried and
listed; a test whose signature the runner cannot call is a warning. `workspace/executeCommand` `camp.test.importResults`
takes the path of the file a `campc test --test-result-format json` run wrote (or `null` to forget them) and publishes
one error per failed test at its `sourcefile` and `sourceline` (source `camp-test`); a change to that file drops them.
The server watches no file.

Requests wait until every message already received has been handled: a `$/cancelRequest` among them answers the
request `-32800` unrun, and a change that follows a request in the same read answers it `-32801`. A request first
brings its project's analysis up to date, so it never answers from older text.

## Known gaps

Symbol kinds are coarse: a field reports as a method or function (the query does not tell them apart yet), and a
completion member is always a function.

An ad-hoc one-file project (no build file) is not analyzed yet. References are brought up to date on every analysis.
Open documents of a referenced project do not reschedule the projects that consume it.

## Tests

```sh
tools/run-tests.sh module camp-lsp         # framing and server unit tests
tools/run-tests.sh scenario editor/02      # the protocol transcripts
```
