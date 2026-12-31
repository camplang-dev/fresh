# Runtime native FFI

`wstn-runtime` executes WIR as the host machine would. A WIR object pointer is a
host address: the interpreter places frames, `ALLOCA` areas, globals, and
read-only data in host memory, and heap memory comes from whatever allocator
the program calls. Interpreted code and native code share one address space and
one kind of pointer. Nothing translates a pointer when a native call is made.

`wstn-runtime` executes native imports through the selected immutable
`TargetContext`. The runtime derives the physical argument and result shapes
from the bound WIR function signature and sends a typed `TargetFfiInvokeRequest`
to the target that owns library lookup, calling-convention selection, and
invocation. When a portable native import names a call specification, the
runtime selects that rule in the current target context and invokes
`TargetContext.invokeFfi(rule, ...)`. The concrete runtime plan key remains a
full-width target-owned `uint`; it is never packed into portable WIR. That keeps
the extension provider selected by the rule authoritative instead of silently
using the selected target's default ABI path.

## Not a sandbox

The interpreter is neither a sandbox nor a virtual machine. It performs no
memory checks that native code would not perform and offers no safety features.
Out-of-bounds access, use after free, and null dereference behave as they do in
native code, and a memory fault ends the process. A producing compiler that
wants checks emits them in its WIR.

An explicit `TRAP` instruction is still reported as a trap result. A memory
fault is converted into a trap only in a debug session whose host asks for it,
as below.

A debug session has one check that a normal run doesn't make. An interpreted
access through a pointer below address `0x10000`, which is a null pointer or a
field or element reached from one, traps before it happens and leaves the
program's frames readable. See [Debugging](debugging.md).

A debug session whose host guards it also turns a memory
fault into a trap: one in an interpreted instruction that reads or writes through
a pointer, or in native code that the program calls. The program can't run on
after either. See [Memory faults](debugging.md#memory-faults).

A library function called by interpreted WIR runs in the Waystone host process
with that process's full authority. It can access the file system, console,
network, environment, devices, process state, and any other service available to
the host. Untrusted execution requires an external process or operating-system
boundary.

## Heap memory

Waystone has no heap-allocation instruction. A program obtains heap memory from
imports: the C library's `malloc` and `free`, an operating-system call, or
whatever the language's standard library uses. Under interpretation an import
binds to the native function, or to an interpreter service where binding to the
native function cannot work.

The runtime serves these C-library names itself:

- `setjmp` and `longjmp`, because they unwind interpreter frames rather than
  native frames; and
- the `printf` family, which reads host memory, because native calls take no
  variadic arguments.

Every other C-library import, including `malloc`, `calloc`, `realloc`, `free`,
the `mem*` and `str*` functions, and `abs`, binds to the native library.

## Native calls

Native calls pass values unchanged in both directions, for SysV x64 (macOS and
Linux) and Win64 (Windows). The supported shapes are:

- integer and pointer arguments and results of any width;
- floating-point arguments and results;
- structures passed and returned by value, classified by the target's calling
  convention (SysV x64 eightbytes in integer or SSE registers, or in memory and
  through a hidden result pointer when larger than 16 bytes; Win64 structures
  of 1, 2, 4, or 8 bytes in a register and all others by reference, with the
  caller reserving shadow space); and
- any parameter count the convention can carry.

Call stubs are generated at run time, one interface per calling convention, so
another convention such as arm64 can be added behind the same interface. Variadic
calls are not supported. A pointer returned by a native call, such as the
address from `__error`, `__errno_location`, or `getenv`, is read and written
directly.

Logical library names `c` and `m` are resolved by the built-in target to the
platform C runtime. Target extensions can implement other signatures and
library policies without adding those policies to the interpreter.

## Callbacks

A WIR function value passed to native code is a native-callable address. One
function has one address, so two conversions of the same function compare equal
and native code may store the address and call it later, from the calling thread
or from a thread of its own. A native function pointer called from WIR goes
through a call stub for its signature. A function pointer therefore works
whichever side it came from.

Trampolines that make interpreted functions callable are generated at run time
in memory that is writable and executable. The interpreter is not intended for
release or production use.

The trampoline implementation supports x64 and x86 cdecl callbacks. On x86,
arguments arrive in 4-byte stack slots, integer results use EDX:EAX, and floating
results use the x87 return register. Distinct x86 stdcall native invocations are
not supported by the current FFI convention model. A host without a supported
trampoline rejects an interpreted function with `UNSUPPORTED_NATIVE_SIGNATURE`
(31) before native invocation and remains usable afterward.

## Threads

Interpreted code may run on native threads it did not start, under a global
interpreter lock:

- each host thread that runs interpreted code has its own execution state;
- one thread interprets at a time;
- the lock is released around every native call, including sleeps, and at a fixed
  instruction interval; and
- a native thread that enters through a trampoline acquires the lock.

The modules of a linked program share one lock, so a thread that waits in one
module's native code holds up none of the others.

Threads receive the lock in the order they asked for it, so a thread that keeps
releasing and asking again cannot starve the others. A thread that native code
started is forgotten, and its storage released, when its last callback returns.
A trap in a callback on such a thread ends that callback with a zero result and
ends the run of the thread that started it with the same trap.

A run that ends does not wait for a native thread that is still inside
interpreted code, and such a thread goes on when the host runs the program again.
The program ends when its host releases it, whether it returned, trapped or was
stopped. Then:

- a thread inside interpreted code, or in a native call made from it, never
  continues: it sleeps from the point where it next needs the lock until the
  process exits;
- a callback that arrives later returns zero and runs no interpreted code; and
- if a thread was inside, the storage and native libraries that its native call
  may use stay until the process exits.

A debugger holds the lock while the program is paused, so the program's other
threads stop with it.

Parallel interpretation and full multithreading are not provided.

## Validation and failures

Type-spec qualifier and conversion rules are resolved by the target context
before a native invocation is attempted. Binding rejects unsupported WIR
signature shapes and unsupported calling conventions. Runtime invocation then
reports these stable and distinguishable diagnostics:

| Condition | Diagnostic |
| --- | --- |
| Library cannot be opened | `NATIVE_LIBRARY_NOT_FOUND` |
| Entrypoint cannot be resolved | `NATIVE_SYMBOL_NOT_FOUND` |
| More than one active unqualified provider exports the entrypoint | `NATIVE_PROVIDER_AMBIGUOUS` |
| Calling convention is unavailable | `UNSUPPORTED_CALLING_CONVENTION` |
| No call stub supports the bound shape | `UNSUPPORTED_NATIVE_SIGNATURE` |
| Invocation or interpreted callback fails | `NATIVE_INVOCATION_FAILED` |

## Host target only

The runtime interprets only the host target. Asking it to run an image for
another target, such as the AVR or flat64 targets or another operating system's
data model, is a diagnostic. Target descriptors for other targets remain
available to verification, materialization, C99, and AOT.

## Host setup

Callers that want target-owned native invocation create and retain a
`TargetContext`, then place its pointer in `WirRuntimeHost.targetContext`.
For interpreter provider routing they additionally retain one
`TargetNativeImportSession` in `WirRuntimeHost.nativeImportSession`; it owns
the selected library handles and cached bindings for the complete execution
session. An explicit `@import("name")` resolves only that provider; without one,
the session probes active providers and rejects ambiguity. Provider paths and
handles are host authority, never portable WIR or AOT-link metadata.
`WirNativeImportResolver` remains available for application-defined services
and for older hosts; it is consulted when no target context is supplied. The
target context must outlive the synchronous runtime call.
