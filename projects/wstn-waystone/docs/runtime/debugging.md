# Debugging interpreted WIR

`WirExecution` can retain interpreter frames across synchronous debugger
commands. Add breakpoints, call `startDebug()`, then use `continueDebug()`,
`stepIn()`, `stepOver()`, or `stepOut()` while the execution is paused.

Each command returns `WirRuntimeDebugResult`. When `getPaused()` is true, the
result describes the exact function, instruction, source file, line, column,
and frame depth before that instruction executes. `stopReason` distinguishes
breakpoints, explicit pause requests, each step operation, normal return,
resource-control stops, cancellation, and traps.

## Breakpoint resolution

Use `addSourceBreakpoint()`, `addInstructionBreakpoint()`, or
`addFunctionBreakpoint()`. The returned `WirRuntimeBreakpoint` reports one of:

- `BOUND` when the requested location is executable in the current module;
- `UNBOUND` when the source or function is known but the exact requested
  location is not executable;
- `PENDING` when a source file is absent and may appear after reload; or
- `LIMIT_REACHED` when the execution already retains 64 breakpoints.

Source breakpoints are exact. Waystone does not silently move a breakpoint from
an inactive or unreachable line to a nearby active line. Function breakpoints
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
