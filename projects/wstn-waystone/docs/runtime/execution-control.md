# Bounded interpreter execution

`WirRuntimeOptions` controls one interpreter call. Its limits are intended for
compiler requests, editor actions, and other cooperative embedding scenarios.
They bound work observed by the interpreter; they are not a sandbox or a
security boundary for hostile WIR or native code.

| Option | Zero value | Effect when set |
|---|---|---|
| `maxCallDepth` | selects the normal call-depth default | limits active interpreter frames, subject to the build's absolute frame limit |
| `maxInstructions` | no instruction limit | stops before the next instruction would exceed the limit |
| `instructionCheckInterval` | 64 instructions | bounds cancellation and deadline polling latency in interpreted instructions |
| `cancellation` | no cancellation request | polls a shared `WirRuntimeCancellation` at safe points |
| `deadlineProbe` | no deadline | calls the embedder's fast, non-blocking expiry probe at safe points |

## Terminal results

Every call returns `WirRuntimeResult`. `stopReason` distinguishes normal
completion, cancellation, deadline expiry, instruction/frame limits,
explicit traps and other ordinary interpreter traps, and `BUSY` when another
segment owns the loaded module's single mutable interpreter context. There is no
allocation limit and no memory-error trap: a memory fault ends the process. Only
a debug session traps a [null pointer access](debugging.md) before it faults,
and only one whose host guards it [traps a fault](debugging.md#memory-faults). A
stopped result also retains its instruction
count, active frame depth, and function/instruction
location in `trap`; callers can inspect those fields without re-running the
module.

`WirExecution.call()` retains a copy of its most recent result. Use
`getHasLastResult()` and `getLastResult()` for that copy. A cancellation request
made after a call has completed cannot change the retained result.

## Cancellation and deadline polling

`WirRuntimeCancellation.cancel()` is thread-safe and idempotent: concurrent
callers race to make one request, and exactly one receives `true`. Cancellation
is observed at the next interpreter polling point, within the selected
instruction-check interval after the request becomes visible.

`WirRuntimeDeadlineProbe` lets an embedder use its own monotonic clock or host
scheduler when one is available. The runtime deliberately does not select a
wall-clock source on the embedder's behalf. A probe must not block, allocate, or
call back into the active runtime.

Safe points occur before interpreter instructions. A cancellation or deadline
that arrives during a native import is observed only after that native call
returns and the interpreter reaches its next polling point. Waystone neither
suspends arbitrary native code nor intercepts the process authority held by a
native import.
