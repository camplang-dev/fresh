# camp-lsp-main

The `camp-lsp` executable: the language server of `../camp-lsp/` over the process's standard input and output. It holds no
logic of its own; the protocol, the documents and the queries are in the library. Build it with
`tools/build-debug.sh camp-lsp-main`; `tools/build-release.sh` installs the Release build as `bin/camp-lsp` (`bin\camp-lsp.exe`
on Windows) after `tools/smoke-lsp.sh` has driven it over real pipes.

## Shape

- `camp_lsp_main.camp`: `main` and its loop. It waits for input until the server's next due time, reads what is there,
  gives it to `feed` (or `tick` when the wait timed out), writes what the server queued, and appends the server's trace
  events to the trace file. It ends when standard input ends, or with the server's exit code once the client sent `exit`.
- `camp_lsp_main_posix.camp`: macOS and Linux, `poll`, `read` and `write` on the standard descriptors.
- `camp_lsp_main_windows.camp`: Windows, where a pipe handle is not waitable: `PeekNamedPipe` and a 10 ms sleep until
  input is there, then `ReadFile`. Only pipes are supported; a console handle (a terminal) is not a pipe.
- `camp_lsp_main_trace.camp`: the trace file, `camp-lsp-<time>-<pid>.jsonl`.

The two platform files have distinct function names and `main.camp` picks one with `configured(...)`, because `requires` is
an annotation, not a fence: both files are always compiled. Each call of a platform's function also sits under its own `configured(...)` guard, because the Windows bootstrap
does not prove a requirement after an early `return`.

## Trace logs

Each process writes one newline-delimited JSON trace file, a line per event: `{"ms":<unix ms>,"event":"message","subject":
"textDocument/didOpen","count":0}`. Events are `message` (every message received, `subject` is its method), `analysis` (a
project was analyzed, `count` is the number of projects), `log` (what the analysis said besides diagnostics, such as a standard library
image that was not found; `subject` is the text), `publish` (diagnostics were published, `subject` is the document,
`count` the version), `cancel` and `stale` (a request answered `-32800` or `-32801`) and `query` (a request was answered).
By default the file is in the platform's local application data folder under `Camp/lsp-traces/` (macOS:
`~/Library/Application Support/Camp/lsp-traces`, Linux: `$XDG_DATA_HOME` or `~/.local/share`, Windows:
`%LOCALAPPDATA%\Camp\lsp-traces`). `CAMP_LSP_TRACE_DIR` names another folder; `CAMP_LSP_TRACE=0` writes nothing. The server
writes nothing else besides the protocol on standard output.
