# camp-dap

The Camp debug adapter as a library: the Debug Adapter Protocol over an abstract byte channel. The executable is the
small module `../camp-dap-main/`, which only moves bytes between the process's standard streams and the adapter.

The adapter holds no debugging logic. It builds the program through `camp-cli` (`openCampCliDebugProgram`, the same build
`campc run` and `campc test` do, with debugging on) and drives the `CompilationDebugSession` of `camp-service`: breakpoint
states, logical frames, bounded variable expansion and the read-only evaluator are the service's. What the adapter adds is
the mapping between protocol ids and the identities of the session.

## Shape

- `DapFrameReader` cuts a byte stream of `Content-Length` frames into message bodies; a message may arrive in any number
  of pieces, and a bad header or a body over 16 MB is reported on stderr and skipped.
- `DapServer` is a state machine: `feed(bytes)` handles every request the bytes complete, `drainOutput(writer)` hands over
  the framed responses and events queued for the client, `hasExited()` and `getExitCode()` end the process. It owns no
  thread, file or timer. A command that runs the program (`configurationDone`, `continue`, `next`, `stepIn`, `stepOut`,
  `restart`) answers first and then returns when the program next stops or ends, so a request that arrives meanwhile waits
  in the input.

## What it supports

`initialize` advertises `supportsConfigurationDoneRequest`, `supportsEvaluateForHovers`, `supportsRestartRequest` and
`supportsTerminateRequest`, and nothing else; everything not listed here answers an explicit error.

- `launch`: `project` (a `.campbuild` or `.camp` file, relative to `cwd` when given), `stopOnEntry`, `testFilter` (the
  exact ID of one test: the build is a test build and that test is the program), `backend` (`auto` or `waystone`; the
  program runs on Waystone), and `nativeTargets` (an array of `MODULE:host` selections for shared libraries in a WIR app).
  Program arguments, `noDebug` and `attach` are refused. The build happens in `launch`; its
  failure is the response's message. `configurationDone` starts the program.
- `setBreakpoints` by source path, replacing the file's list. A breakpoint is verified, moved to the next line with code
  (with a message), or unverified with the reason (a line outside any function, a file outside the build). Conditions, hit
  counts and log messages are refused per breakpoint; `setExceptionBreakpoints` accepts only an empty filter list.
- `threads` (one thread, id 1), `stackTrace` (logical frames, with source and line of the file on disk), `scopes` (one
  `Locals` scope per frame), `variables` (paged by `start` and `count`; a value with more children than the debugger lists
  ends with a `<truncated>` entry), `evaluate` (a pure expression over the stopped frame; assignments, calls and other
  effects fail without running).
- `continue`, `next`, `stepIn`, `stepOut`, `terminate`, `disconnect`, `restart` (builds the project again and rebinds the
  breakpoints; breakpoint ids stay the same).
- A session with native shared libraries executes on a worker thread. A library that requires the main thread may
  therefore fail during debugging. Breakpoints and steps can stop in WIR callbacks on the worker. The callback returns
  its actual result when resumed. Callbacks on threads started by the library run without debugger stops. If you terminate
  or disconnect with a callback paused while native code waits, the adapter sends `exited` and `terminated` and ends its
  process. Restart is unavailable at that stop.
- `camp/reload`: edit and continue. It builds the project again and asks the session to replace the code of the running
  program. The answer's `status` is `ok` (with `replacedFunctions`), `noChange`, `restartRequired` (with `issues`, and a
  console `output` event; the program keeps running its old code), `busy`, `invalid`, `limit` or `failed`; breakpoint
  states changed by the edit arrive as `breakpoint` events.
- `output` events carry the program's standard output (category `stdout`) and standard error (`stderr`), a trap's reason
  (`stderr`) and the adapter's console notes. The program runs inside the adapter's process: `camp-dap-main` moves the
  protocol to private copies of standard input and output first, so the program reads end-of-file from standard input,
  and hands the server a `DapProgramOutput` that returns what the program wrote since the last call. The server asks for
  it when a command ends, so the text arrives at a stop or at the end of the run, not while the program runs.
- A trap is a stop (`exception`, with `exceptionInfo`): frames and values stay readable until the next `continue` or
  step, which ends the run. A breakpoint in code the executing target leaves out is accepted and reported unverified with
  a message naming the target; `camp/inactiveLines` lists the lines of a file that this target does not compile.

## What it does not support, and why

- `pause`: the adapter reads one request at a time and runs a command to its next stop, so a request cannot arrive while
  the program runs; a pause would need a thread.
- `exceptionInfo`, `disassemble`: Waystone exposes no per-function instruction listing to the service.
- Conditional breakpoints, hit counts, log points and exception or function breakpoints.
- Program arguments and `attach`. Edit and continue (`camp/reload`) is refused for a project that references other modules; every other request works across the modules of the program, whose frames, breakpoints, steps and locals read through each module's own build.

## Ids

Frame and variable-reference ids carry the adapter's stop counter in their high bits, so an id issued before the program
ran again is refused with an explicit "stale" error instead of reading another stop. Breakpoint ids are the adapter's, not
the session's, and survive a restart.

## Tests

`tests/` drives the server in process with framed requests against small projects it writes under `tmp/`: the whole
session, breakpoints, stepping, structured values and paging, stale ids, a trap, one test selected by ID, restart,
compatible and incompatible reloads, the refusals, and any split of the input stream.
