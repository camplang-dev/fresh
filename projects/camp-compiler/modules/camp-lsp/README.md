# camp-lsp

The Camp language server as a library: the whole protocol over an abstract byte channel and a clock. The executable is
the small module `../camp-lsp-main/`, which only moves bytes between the process's standard streams and the server.
The library's own test graph replays the protocol, feature and package transcripts under `editor/`.
It uses the shared scenario script runner for setup steps. The request files keep their existing IDs.

`LSP FILE` feeds a request file to a fresh server and records messages as `->` and `<-`.
JSON lines are framed as messages. `RAW TEXT` sends literal bytes with `\r`, `\n` and `\\` escapes.
A `BATCH` and `END` pair delivers multiple messages in one read. `CLOCK +N` advances the test clock by N
milliseconds and processes work due at that time. The transcript uses `${ROOT}` for the scenario directory.

The design, the decisions and the order of work are in `design/LSP_DESIGN.md`. In short: the server is a thin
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
  compares the two. Where both report an error, the message and the position are the same; the server may report more
  than a stopped build: a project with a syntax error in one file still gets its semantic errors, where `campc build` stops after
  the syntax errors. Each project is analyzed 500 ms after its last change (an open or a save at once); the host calls
  `tick(nowMs)` and asks `getNextDueMs` when to call again.

## Capabilities

`initialize` advertises only what is built. At this point: the lifecycle (`initialize`, `initialized`, `shutdown`,
`exit`) and text synchronization (`didOpen`, incremental `didChange`, `didSave`, `didClose`) with pushed
`textDocument/publishDiagnostics`; and, as requests, `textDocument/hover`, `definition`, `references`,
`documentSymbol` (a tree), `workspace/symbol` (at most 1,000), `signatureHelp` (triggers `(` and `,`) and `completion`
(triggers `.` and `:`; at most 500 items, `isIncomplete` when cut), `codeLens` (three lenses on each
runnable unskipped `@test`: `Run Current Test` (`camp.test.run`), `Debug Current Test` (`camp.test.debug`) and `Cover Current
Test` (`camp.test.cover`), each with the one argument object the bootstrap's server gives, `{project, cwd, filter,
sourcefile, sourceline}`: the build file of the project, its folder, the test's qualified name, which is the exact ID of
`--filter` and of the debug launch's `testFilter`, and where the test is declared; the editor runs `campc test`, starts
`camp-dap` or runs `campc cover` with them, and the server starts nothing), the command `camp.test.importResults` and the custom request `camp/virtualDocument`
(`{"uri": "camp-metadata:/NAME/NAME.camp"}` answers `{"text": ...}`: the declaration-only projection of a referenced
module that a definition returned; any other URI answers `null`).

A project with a source that names `TEST_MODULE` is analyzed as a test build, so its tests are diagnosed, queried and
listed; a test whose signature the runner cannot call is a warning. `workspace/executeCommand` `camp.test.importResults`
takes the path of the file a `campc test --test-result-format json` run wrote (or `null` to forget them) and publishes
one error per failed test at its `sourcefile` and `sourceline` (source `camp-test`); a change to that file drops them.
With no argument (or an empty list) the command imports the default results file of the project of each open document:
`NAME.camp-test-results.json` in the folder of `bin/` beside the build file whose name ends in `_TEST`, which is where a
plain `campc test` writes it (an editor can run the command without a file chooser). When a project has no such file the
command does nothing and the trace's `import` event has count 0; a project with several test folders imports the first the
system lists, so name the file to choose one, and a run that used `--test-output-dir` is imported by naming its file.
The server itself watches no file; it asks the client to (next paragraph).

### Projects, packages and watched files (B10P.5)

Every open document belongs to the project of the nearest build file above it that lists it, so documents of several folders
(several workspace roots, or one root holding several projects) are several projects, each analyzed alone. A client that
declares `workspace.didChangeWatchedFiles.dynamicRegistration` is asked, after `initialized`, to watch `**/*.campbuild`,
`**/packages.ini`, `**/packages/**` and `**/*.wir`, and the server applies `workspace/didChangeWatchedFiles`. A changed file
schedules (after the usual debounce, one analysis for a burst) exactly the projects whose last analysis read it: their build
files and sources, a referenced `.wir`, an installed package's image, a source under a referenced project; plus every project
whose own lock (`packages.ini` beside the build file) or package folder (`packages/`) it is, so a restore the user runs after
an analysis that could not find the package is noticed. A build file that appears or disappears gives the open documents their
projects again. Unrelated projects keep their analysis. The server never restores, installs, writes a lock or a package: a package
that is not installed is the analysis's error, and the restore is the user's `campc restore`. Hover, definition and completion
into a package dependency give the same answers, byte for byte, as for the same library referenced as a project (the declaration
is the referenced module's projection, `camp-metadata:/NAME/...`), as the scenarios `editor/04-packages` check (watched files, and
package against project-reference navigation).

Requests wait until every message already received has been handled: a `$/cancelRequest` among them answers the
request `-32800` unrun, and a change that follows a request in the same read answers it `-32801`. A request first
brings its project's analysis up to date, so it never answers from older text.

## Running it

`tools/build-release.sh` installs the executable as `bin/camp-lsp` (`bin\camp-lsp.exe` on Windows); `tools/build-debug.sh
camp-lsp-main` builds the Debug one under `projects/camp-compiler/bin/`. `tools/smoke-lsp.sh [PATH]` (`.ps1` on Windows)
starts it over real pipes, opens a document with an error, checks the diagnostics and a hover, shuts it down and checks exit
code 0. The server speaks LSP over standard input and output only. On Windows only pipes work (an editor starts the server
through pipes; a console handle does not).

Every process writes a trace file, one JSON line per event (message, analysis, log, publish, cancel, stale, query), to the
platform's local application data folder under `Camp/lsp-traces/` (`CAMP_LSP_TRACE_DIR` names another folder,
`CAMP_LSP_TRACE=0` turns it off); see `../camp-lsp-main/README.md`.

## Editor setup

In each example `/path/to/camplang/beta` is your checkout, and the server is its `bin/camp-lsp` (`bin\camp-lsp.exe` on Windows).
Stop or restart the server after installing a new one: `LSP: Restart Servers` in Sublime, or quit the editor. A server is
chosen per `.campbuild`; a document no build file lists gets no diagnostics.

### VS Code

Use the Camp extension in `dev/extras/vscode-camp` (`npm install` and `npm run package` there, then `code --install-extension
vscode-camp-0.0.1.vsix --force`) and set `camp.server.path` to `/path/to/camplang/beta/bin/camp-lsp`. The extension runs
`campc` from beside the server, so its Build, Run and Test commands use the same release. Its Debug and Cover commands start `camp-dap` (found beside the server) and `campc cover` (the B10D.5 client change in
`dev/extras/vscode-camp`). The extension serves the read-only `camp-metadata:` documents that a definition into the standard
library or a `.wir` reference opens (it sends `camp/virtualDocument`), and lists `Camp: Import Test Results` in the palette:
run `campc test --test-result-format json` on the project, then run that command with no argument (see the command above).
Any other generic LSP client extension also works for the queries: start `/path/to/camplang/beta/bin/camp-lsp` over stdio with
no arguments, language id `camp` for the `.camp` extension, and `CAMP_LSP_TRACE_DIR` in its environment if the traces should go
to the extension's storage folder; it shows nothing for a `camp-metadata:` definition unless it serves that scheme too.

### Sublime Text

Install the `LSP` package (Package Control: Install Package), then `Preferences: LSP Settings`:

```json
{
  "clients": {
    "camp-lsp": {
      "enabled": true,
      "command": ["/path/to/camplang/beta/bin/camp-lsp"],
      "selector": "source.camp"
    }
  }
}
```

Sublime's `LSP` package has no hook for the `camp-metadata:` scheme: a definition into the standard library or a `.wir`
reference shows nothing there. To import test results, bind the package's `lsp_execute` command to a key (`{ "keys": ["ctrl+alt+t"],
"command": "lsp_execute", "args": { "session_name": "camp-lsp", "command_name": "camp.test.importResults" } }`) and run it with
no argument after `campc test --test-result-format json`.

On Windows the command is `["C:\\Code\\camplang\\beta\\bin\\camp-lsp.exe"]`. Syntax highlighting for `.camp` is a separate
`Camp.sublime-syntax` in Sublime's `Packages/User` folder; the beta ships none yet.

### Micro

Install the `lsp` plugin (`micro -plugin install lsp`) and add to `~/.config/micro/settings.json`:

```json
{
  "lsp.server": "camp=/path/to/camplang/beta/bin/camp-lsp"
}
```

Keep other servers in the same comma-separated string (`"go=gopls,camp=/path/to/camplang/beta/bin/camp-lsp"`), or set the
`MICRO_LSP` environment variable, which overrides the setting. Micro needs a `camp` filetype for `.camp` files.

### The virtual document request

A definition into a referenced module answers a `camp-metadata:/NAME/NAME.camp` URI that is not a file. A client that wants
to open it sends the custom request `camp/virtualDocument` with `{"uri": "camp-metadata:/NAME/NAME.camp"}` and shows the
`{"text": ...}` it gets back as a read-only document. A client without that request shows nothing for such a definition.

## Known gaps

Symbol kinds are coarse: a field reports as a field, but a function reports as a method or function, and a completion member
that is neither a field nor a property is always a function. Completion offers a property (a getter or setter such as `getLength`
declares `Length`) by its name; hover and definition know a property only as its accessors.

An ad-hoc one-file project (no build file) is not analyzed yet. References are brought up to date on every analysis.
Open documents of a referenced project do not reschedule the projects that consume it. A source under a referenced project's directory that its build file does not list also reschedules the consumer.

## Tests

```sh
tools/run-tests.sh module camp-lsp         # framing and server unit tests
tools/run-tests.sh scenario editor/02      # the protocol transcripts
```
