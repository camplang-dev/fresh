# Debugging interpreted WIR

`WirExecution` can retain interpreter frames across synchronous debugger
commands. Add breakpoints, call `startDebug()`, then use `continueDebug()`,
`stepIn()`, `stepOver()`, or `stepOut()` while the execution is paused.

Each command returns `WirRuntimeDebugResult`. When `getPaused()` is true, the
result describes the exact function, instruction, source file, line, column,
and frame depth before that instruction executes. `generation` names the module
generation of the code the stopped frame runs: a compatible replacement made
while the execution is paused does not move a frame that already entered its
function. `stopReason` distinguishes
breakpoints, explicit pause requests, each step operation, normal return,
resource-control stops, cancellation, and traps.

## Traps leave a stop

A program that traps while a debugger runs it does not end at once. The command
returns a paused result with stop reason `TRAP`: its lease is valid, `function`,
`pc`, `line` and `column` name the trapping instruction, `runtime.trap` carries
the trap, and every frame the trap unwound through is retained. A pause snapshot
reads those frames, scopes and values like any other stop, and the thread reports
its trap. The next continue or step command ends the program: it returns the
terminal result with stop reason `TRAP`, releases the frames and expires the
stop, so every view from it then answers `STALE_STOP`. Closing the execution
instead releases the frames the same way. A cancellation, a deadline and the
instruction and frame limits are not traps in this sense and end the run at once.

## Breakpoint resolution

Use `addSourceBreakpoint()`, `addInstructionBreakpoint()`, or
`addFunctionBreakpoint()`. The returned `WirRuntimeBreakpoint` reports one of:

- `BOUND` when the requested location is executable in the current module;
- `UNBOUND` when the source or function is known but the exact requested
  location is not executable;
- `PENDING` when a source file is absent and may appear after reload; or
- `LIMIT_REACHED` when the execution already retains 64 breakpoints.

Source breakpoints are exact. Waystone does not silently move a breakpoint from
an inactive or unreachable line to a nearby active line. A producer that wants to know
whether a function or block the facts of the target leave out holds an instruction asks
`WirLoadedModule.isInstructionActive()`, which is also how coverage tells inactive code. Function breakpoints
bind to instruction zero. `findBreakpoint()` reads the current resolution, and
`removeBreakpoint()` removes it.

`reloadDebugModule()` switches an idle or paused execution to another module
from the same runtime instance. Reload invalidates the current stop and
re-resolves retained breakpoints, so a pending breakpoint can become bound.

## Pause and native calls

`requestPause()` atomically publishes a cooperative request only while an
interpreter segment is running. `getPausePending()` reports whether that request
is waiting for a safe point. Waystone stops before the next interpreted
instruction and reports `PAUSE_REQUEST`.

Native imports are not suspension points. A pause requested during a native
call remains pending until the call returns; the runtime never claims that the
native function itself is paused. As with ordinary execution control, debugger
pauses are cooperative and are not a hostile-code isolation mechanism.

Debugger commands are synchronous run segments. A `WirRuntimeHost` passed to
one segment is borrowed only for that segment; pass it again when a later
continue or step can invoke native imports.

## Stop-scoped views

A paused result carries a `WirRuntimeStopLease`. Borrowed thread and value views
created by `thread()` and `value()` carry the same stop identity. Validate them
with `validateStopLease()`, `validateThread()`, or `validateValue()` before use.

Continue, stepping, reload, completion, and close invalidate the lease and all
views derived from it. Use `WirRuntimeRetainedView` only when the execution
storage itself must outlive the `WirExecution` facade; retaining storage does
not extend a stop lease.

## Physical inspection API

Call `execution.createPauseSnapshot()` only while a debugger execution is
paused. The caller-owned snapshot retains the execution storage but not its
stop: continuing, stepping, reloading, completing, or closing changes the stop
and every frame, scope, value, and raw-memory operation then returns
`STALE_STOP`. Detached `WirRuntimeValueSummary` values remain ordinary copied
data and never expose a pointer or a live view.

`WirRuntimePauseSnapshot` is the language-neutral physical boundary. It pages
threads, frames, physical scopes, and values into caller buffers. Frame records
carry the exact WIR instruction, immutable function version, and portable source
span. Scope kinds distinguish arguments, registers, locals, globals, and
runtime objects without inventing producer-language names or logical frames.

All thread, frame, scope, value, and raw-memory views carry the execution and
stop identity. Operations using them return `STALE_STOP` after resume, reload,
completion, or close. `WirRuntimeValueSummary` is deliberately different: it is
an ordinary copied observation containing no pointer or live view and remains
readable after resume.

Value expansion is controlled by `WirRuntimeInspectionOptions`. Depth,
element, byte, and cycle-reference limits produce explicit fields in
`WirRuntimeInspectionTruncation`; paging or a short caller buffer is never used
as a silent truncation signal. Raw memory defaults to `DENY` and can be read
only through an authorized `WirRuntimeMemoryView` and the snapshot's bounded
`copyRawBytes()` operation. Pointer values are host addresses. The debugger and
evaluator read memory only through the operating system's safe-read call
(`mach_vm_read_overwrite`, `process_vm_readv`, or `ReadProcessMemory`), so an
unreadable address is reported as unreadable and never crashes the session.
Unreadable memory is reported three ways:

- a value whose storage cannot be read has availability `UNREADABLE` (and kind
  `UNAVAILABLE`) and no children, and `readRawMemory()` returns `UNREADABLE`;
- `copyRawBytes()` copies the readable prefix of the requested range and
  returns status `UNREADABLE` with `count` set to the bytes delivered;
- an element child of a bytes value whose byte cannot be read has availability
  `UNREADABLE`.

The session stays usable after any of these: other values, other stops and
`continueDebug()` are unaffected. `LOG` is not a debugger read: its rendering
reads the memory a pointer names the way native formatting code would, so an
unreadable address given to `LOG` faults the process like any other interpreted
access.

A producer-language debugger that knows a pointer's pointee type reads the pointee through
`snapshot.inspectMemory(address, byteSize, options)`, which creates the same bounded, stop-scoped inspection a value view
gives, over the host range `[address, address + byteSize)`. It rejects a null address or an empty extent with
`INVALID_ARGUMENT`; an unmapped range is reported by `copyRawBytes()` as `UNREADABLE`, never as a fault. Cycle detection
over pointers belongs to the producer, which knows which addresses it has already entered.
`snapshot.readFieldExtent(field, out offset, out size)` reports where a field of the loaded module sits as the module was
bound at startup (`INVALID_ID` for a field the module does not hold), so a debugger lays out an aggregate without
computing a layout of its own.

The debugger lists and stops only the thread that started the run. Interpreted
code that a native thread runs through a callback (see `native-ffi.md`) is not
listed, and a breakpoint in it does not stop.

Producer-language debuggers may lower a bound expression to a WIR evaluation
image and pass stop-scoped inputs through `WirRuntimeEvaluationProgram`. V1 has
one mode, `READ_ONLY_V1`. Validation rejects calls, writes, atomics, allocation,
native imports, lifetime-changing operations, and unsupported instructions
before execution and returns structured diagnostics. Consequently, no v1
inspection or evaluation operation calls user or native code. Any future mode
that permits side effects requires a new explicit policy rather than changing
the meaning of v1.
