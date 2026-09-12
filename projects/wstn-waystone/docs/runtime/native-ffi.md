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

Native pointers are borrowed only for the duration of the call. A native
pointer result is accepted as a WIR address only when it points into a currently
live runtime object; an unrelated host pointer becomes null. Long-lived native
ownership and arbitrary callback signatures are outside the v1 bridge.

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
