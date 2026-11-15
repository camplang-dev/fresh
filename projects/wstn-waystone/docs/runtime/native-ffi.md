# Runtime native FFI

`wstn-runtime` executes native imports through the selected immutable
`TargetContext`. The runtime derives the physical argument and result shapes
from the bound WIR function signature, translates WIR addresses to temporary
host pointers, and sends a typed `TargetFfiInvokeRequest` to the target that
owns library lookup, calling-convention selection, and invocation.
When a portable native import retains a symbolic call-spec, the runtime
reselects that rule in the current target context and invokes
`TargetContext.invokeFfi(rule, ...)`. The concrete runtime plan key remains a
full-width target-owned `uint`; it is never packed into portable WIR. That keeps
the extension provider selected by the rule authoritative instead of silently
using the selected target's default ABI path.

This is direct native execution, not a sandbox. A library function called by
interpreted WIR runs in the Waystone host process with that process's full
authority. It can access the file system, console, network, environment,
devices, process state, and any other service available to the host. Runtime
bounds checks protect WIR virtual addresses handled by the interpreter; they do
not constrain native code or turn resource limits into a security boundary.

## V1 bridge shapes

The built-in target extension provides deliberately small, prebuilt ABI
thunks. Its exercised shapes cover:

- 32-bit and 64-bit integer arguments and results;
- 64-bit floating-point arguments and results;
- pointers into live WIR runtime objects, including interior pointers;
- an eight-byte aggregate returned as two C integers; and
- a synchronous `int(const void*, const void*)` callback used by `qsort`.

The target tests use `llabs`, `fabs`, `memchr`, `div`, and `qsort` from the host
C runtime. Logical library names `c` and `m` are resolved by the built-in target
to the platform C runtime. Target extensions can implement other signatures and
library policies without adding those policies to the interpreter.

The `qsort` thunk is the v1 callback descriptor. The interpreter recognizes
that exact imported signature and entrypoint, installs a native trampoline only
for the duration of the call, converts callback pointers back to WIR virtual
addresses, and resumes the named interpreted function. Nested callback bridges
and simultaneous callback imports are not supported in v1 and fail as native
invocation errors. Ordinary native calls that do not callback are unaffected.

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
| No thunk supports the bound shape | `UNSUPPORTED_NATIVE_SIGNATURE` |
| Invocation or interpreted callback fails | `NATIVE_INVOCATION_FAILED` |

A function value passed to a native pointer parameter, other than the `qsort`
comparator, traps the call with `UNSUPPORTED_NATIVE_SIGNATURE` before native
code runs, and the runtime result names the native entrypoint. A function value
is recognized as a pointer argument that is a function number of the image and
that no earlier native call returned as a handle.

Native pointers are borrowed only for the duration of the call. A native
pointer result is accepted as a WIR address only when it points into a currently
live runtime object; an unrelated host pointer becomes null. Long-lived native
ownership and arbitrary callback signatures are outside the v1 bridge.

### Opaque native handles (provisional)

A pointer value below 2^32 passes through a native call unchanged, as an opaque
native handle, in both directions. The runtime's emulated address space places
every runtime object at or above 2^32, so a value below that bound can never
name runtime memory. The rule exists for native APIs that return small
handle-like pointers, such as a Windows console `HANDLE`, which the program
hands back to the native library without dereferencing.

Limits of the rule:

- The runtime never converts a handle into memory it can read. A program that
  dereferences one, or passes it where the native call writes through it, gets
  whatever the host does with that value.
- A native pointer result at or above 2^32 that is not inside a live runtime
  object still becomes null. A host allocation (for example the result of
  `getenv` on a 64-bit host) is therefore lost, while a small handle survives.
  The asymmetry is deliberate for now: results that name native memory need a
  separate design, tracked as a Waystone FFI follow-up (BETA-019 queue Q-20,
  stage B8.8).
- The rule is provisional until that design settles.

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
