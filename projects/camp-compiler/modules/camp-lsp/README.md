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

## Capabilities

`initialize` advertises only what is built. At this point: none beyond the lifecycle (`initialize`, `initialized`,
`shutdown`, `exit`).

## Tests

```sh
tools/run-tests.sh module camp-lsp         # framing and server unit tests
tools/run-tests.sh scenario editor/02      # the protocol transcripts
```
