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

## Null pointers

In a debug run, an interpreted read, write, field access, copy, fill or atomic
through a pointer below address `0x10000` traps before it happens, with the
reason "the program read or wrote through a null pointer". That range holds a
null pointer and every field or element within 64 KB of one. It is an ordinary
comparison, so it works where such an address could be read, as in a browser.
A normal run doesn't make it: there the same access is a memory fault. Native
code isn't checked, so a null pointer passed to a native function faults in
that function.

## Memory faults

A host can guard the segments of a debug run with `setSegmentGuard`. A guard is
a function that runs a segment and returns false when a memory fault stopped
it. The host installs whatever catches the fault, a signal handler or an
exception filter, for the length of that call; Waystone installs nothing, and a
session without a guard ends the process as before. The guard asks the runtime
whether a fault is the program's: in an interpreted instruction that reads or
writes through a pointer, in the copy of a structure argument, or in native
code that the program called. It leaves the segment only then. Any other fault
is the interpreter's own and still ends the process.

The fault is a trap with its stack and variables readable, and continuing ends
the program. Its reason is "the program read or wrote at an address it can't
access", or "native code that the program called has crashed; the program can't
continue". What the faulting instruction or function had already written stays
written, and a library that faulted may still hold its own locks.

Some bad accesses don't fault, or aren't caught:

- Only an address that can't be accessed faults. A freed block that the
  allocator still holds is mapped, so writing to it goes unnoticed. On macOS
  that includes blocks of hundreds of megabytes.
- Only the thread that runs the program is guarded, its callbacks included. A
  fault on a thread that native code started isn't caught.

## The host's own memory

A host runs the program in its own process, so a wild write can reach what the host keeps: images, symbols, and the
interpreter's frames and registers. `RuntimeExecution.protectMemory(start, length)` names one range that holds such
data. In a debug run, an interpreted write, copy, fill or atomic that reaches into the range traps before it happens,
with the reason "the program tried to write into the debugger's memory", and the frames stay readable. Reads aren't checked, and
nor is native code. Nothing the program may write belongs in the range, so a host that keeps the range in an allocator
of its own has the program's stacks and static data taken from the heap, with
`RuntimeLinkRequest.useHeapForProgramMemory`, before it links.

## Debugging across modules

An execution created from a linked program (`WirRuntimeProgram.createExecution(index)`) debugs every module of the
program, not only the one it enters. A call through a module import (or an indirect call to a function another module
of the program owns) is a frame of the run, so the debugger stops in the provider, steps into and out of it, and reads
its frames, arguments, locals and values like any other. A module is named by its initialization index, the one
`copyInitializationModuleName` uses:

- `addSourceBreakpointInModule(index, file, line)` and `addInstructionBreakpointInModule(index, function, pc)` bind in
  one module. A source file is a `WirSourceFileId` of that module's image, so two modules may use the same number for
  different files. `WirRuntimeBreakpoint.module` names the module of a breakpoint; the breakpoints without a module
  argument bind in the module the execution enters.
- `WirRuntimeDebugResult.module` and `WirRuntimeCodeLocation.moduleIndex` name the module of the stopped frame and of
  each frame of a snapshot. `function` and `pc` are that module's, so they mean nothing without the index.
- `readFieldExtentInModule(index, field, ...)` reads a field of a module's own layout.
- `getProgramModuleCount()` and `getEntryModuleIndex()` describe the program.

A module without debug lines has no source mapping: its source breakpoints stay `PENDING`, and its frames report no
source span. Every frame stays valid for inspection. A call into a native import is opaque: it is not a frame, and
stepping over it is the only way past it. Replacement (`replaceModule`) stays single-module.

## Breakpoint resolution

Use `addSourceBreakpoint()`, `addInstructionBreakpoint()`, or
`addFunctionBreakpoint()`. The returned `WirRuntimeBreakpoint` reports one of:

- `BOUND` when the requested location is executable in the current module;
- `UNBOUND` when the source or function is known but the exact requested
  location is not executable;
- `PENDING` when a source file is absent and may appear after reload; or
- `LIMIT_REACHED` when there is no memory left for another breakpoint.

Source breakpoints are exact. Waystone does not silently move a breakpoint from
an inactive or unreachable line to a nearby active line. A producer that wants to know
whether a function or block the facts of the target leave out holds an instruction asks
`WirLoadedModule.isInstructionActive()`, which is also how coverage tells inactive code. Function breakpoints
bind to instruction zero. `findBreakpoint()` reads the current resolution, and
`removeBreakpoint()` removes it.

A debugger run reads its own copy of each module's code, and a breakpoint takes the place of the instruction there.
There is no limit on their number, and they cost nothing until one is reached.

`reloadDebugModule()` switches an idle or paused execution to another module
from the same runtime instance. Reload invalidates the current stop and
re-resolves retained breakpoints, so a pending breakpoint can become bound.

## Pause and native calls

`requestPause()` atomically publishes a cooperative request only while an
interpreter segment is running. `getPausePending()` reports whether that request
is waiting for a safe point. Waystone looks for the request with its other
execution checks, every `instructionCheckInterval` instructions (64 unless set),
then stops and reports `PAUSE_REQUEST`.

A host with one thread can't call `requestPause()` while a segment runs. After
`limitSlice(instructions)` the execution stops with `SLICE_END` each time about
that many instructions have run, and the host looks for its own requests there.
Other stops don't start the count again. `continueDebug()` from that stop goes
on, and finishes a step that the slice interrupted; `requestPause()` turns the
stop into a `PAUSE_REQUEST`.

Native imports are not suspension points. A pause requested during a native
call remains pending until the call returns; the runtime never claims that the
native function itself is paused. As with ordinary execution control, debugger
pauses are cooperative and are not a hostile-code isolation mechanism.

A native call that runs on would hold a command with it. After
`enableNativeCallbackDebugging()` and `limitSlice()`, a command also returns
`SLICE_END` once a native call has run for about 50 ms, with
`getNativeCallRunning()` true. Only the outermost call counts, so a native loop
that keeps calling back is one call that runs on. Nothing is paused then, and no
frames can be read. The host can set breakpoints and `requestPause()`, and goes
on with `continueDebug()`, which waits for the same command: a step finishes as a
step. Interpreted code runs only while a command waits, so a call that returns or
calls back in the meantime waits for the next one. The call can't be
interrupted. A host that has to end the session while it runs ends its process:
the program must not be released. A host without these two calls waits for the
native call, as above.

`camp-dap` does this. While native code runs on, or waits on a stopped callback,
it takes back its `supportsRestartRequest` capability, and `terminate` and
`disconnect` end its process.

Debugger commands are synchronous run segments. A `WirRuntimeHost` passed to
one segment is borrowed only for that segment; pass it again when a later
continue or step can invoke native imports. The exception is a command that
returns with a native call still running: its host stays borrowed until the
command that finds the call returned.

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
