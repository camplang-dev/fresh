# Static runtime C API (version 1)

The generated `wstn-runtime.h` and static runtime archive are a matching pair.
`__WSTN_RUNTIME_ABI_VERSION` and `__wstn_runtime_abi_version()` identify their
version. The runtime can also be built from its generated C tree and provider
closure.

Include the generated header for the matching link kind. On Windows a shared
library's header imports its exports; a static archive's header has no import
decoration. The runtime linked into a packaged shared library remains private
to it.

`__wstn_runtime_open(image, size, options, &runtime)` copies and verifies the WIR
image, binds it for the host, and returns a handle. `options` may be null. Its
allocation and release callbacks must be supplied together; with neither, the
runtime uses the process allocator. The callback context and function addresses
must stay valid until `__wstn_runtime_close`. A nonzero memory limit bounds bytes
requested from that allocator, including the runtime's bookkeeping and alignment
slack. Failed opens release their allocations and return no handle. Use one handle
from one thread at a time; closing a null handle does nothing.

`__wstn_runtime_open_trusted` has the same parameters and ownership rules. It
skips content hashing and WIR verification for an image the caller trusts.
Container bounds, host compatibility and import binding are still checked.
The existing `__wstn_runtime_open` always verifies; the options layout and ABI
version remain unchanged.

A host import entry supplies a NUL-terminated entry name, a function pointer and a
NUL-terminated canonical signature, as specified by
[native-library-v1](../targets/native-library-v1.md#signatures). Open checks the
active image imports against the table before it returns a handle. Missing names,
mismatched signatures, non-default C calling conventions, custom call specifications
and unrenderable signatures or signatures containing `?` fail open. Callback
parameters carry their static function signature, for example
`c_int(^c_int(c_int))`; a callback's non-default convention is included, as in
`c_int(^stdcall:c_int(c_int))`. A host import itself still requires the default C
convention. A callback parameter may carry another convention, which the host
must honor when calling it. The host must
keep each supplied function address valid for the handle's lifetime. Cast the
function pointer to the field's `void (*)(void)` type for storage; the runtime
does not call it through that type. The table and its strings are borrowed only
for the duration of open. Struct and union names are checked as names; host
and image layout agreement is the embedder's responsibility.

`__wstn_runtime_find_export(runtime, name, &id)` finds an exported function by its
WIR export name (for example, `member:entry` for a global Camp function). A caller
that already knows an image's function ID may also invoke a non-exported function;
the API is not an access-control boundary.
`__wstn_runtime_invoke(runtime, id, args, count, &result)` invokes a defined function
by its image ID with up to eight 64-bit interpreter value carriers and checks the
argument count. Integer values and pointer-sized addresses occupy one carrier;
floating values use their raw bits. Aggregate and pointer arguments follow the
interpreter's WIR calling representation. A successful call writes its result
and resets the handle's last error. `__wstn_runtime_last_error(runtime)` returns the
last call's error; `__wstn_runtime_close(runtime)` releases the handle and image.

Callbacks are synchronous during `__wstn_runtime_invoke`; retaining one beyond
that invoke is outside the v1 contract. A callback trap fails the enclosing
invoke and sets the same handle's last error. There is no separate callback
trap policy.

Interpreted callbacks use native trampolines on x64 and x86 cdecl hosts.
A host without a supported trampoline returns `UNSUPPORTED_NATIVE_SIGNATURE`
(31) before calling the host function. The handle remains usable after that
failure. Distinct x86 stdcall native invocations remain unsupported.

The functions return zero on success. Negative `WstnRuntimeError` values identify
API, loading and binding failures. Positive values are Waystone diagnostic codes
for runtime traps, including the named values in the generated header. An open
failure has no handle on which to retain an error; inspect its return value.

| Result | Value | Meaning |
|---|---:|---|
| `__WSTN_RUNTIME_OK` | 0 | Completed successfully. |
| `__WSTN_RUNTIME_INVALID_ARGUMENT` | -1 | A required pointer, argument count or import table is invalid. |
| `__WSTN_RUNTIME_ALLOCATION_FAILED` | -2 | The allocator refused a request or the memory limit was reached. |
| `__WSTN_RUNTIME_INVALID_IMAGE` | -3 | The image could not be read, verified or bound for the host. |
| `__WSTN_RUNTIME_IMPORT_NOT_FOUND` | -4 | An active native import has no host table entry. An image that imports a native library's data symbol as a global is refused with this code too: the import table holds functions only. |
| `__WSTN_RUNTIME_FUNCTION_NOT_FOUND` | -5 | The requested export name or function ID was not found. |
| `__WSTN_RUNTIME_EXECUTION_STOPPED` | -6 | Execution stopped without a runtime trap. |
| `__WSTN_RUNTIME_SIGNATURE_MISMATCH` | -7 | An import's signature differs from the supplied text. |
| `__WSTN_RUNTIME_CALLING_CONVENTION` | -8 | An import requests a non-default convention or call specification, or the image uses a specification that the host target doesn't have. |
| `__WSTN_RUNTIME_UNCHECKABLE_SIGNATURE` | -9 | An import's signature cannot be rendered or contains `?`. |

Positive results are the `WirDiagnosticCode` numbers in
[the WIR diagnostic definitions](../../modules/wstn-core/src/wir_diagnostics.camp).
The generated header names the runtime trap codes, including divide-by-zero,
bounds, invalid indirect call, frame and allocation limits, and native invocation
failures. The call returns the exact code; it does not map all traps to one value.

Build the generated runtime closure and the C consumer with debug information
when debugging the embedding code: MSVC `/Od /Zi /MDd` with `/DEBUG` at link time,
or GCC `-O0 -g`. Keep the same CRT selection for the archive and consumer.
Native debuggers can break on generated C names such as `__wstn_runtime_open`
and inspect typed parameters and fields such as `options.importCount`. Add the
runtime module's source directory to the debugger's source search path for the
generated `#line` mappings, which a tree has when it is built with debug
information. The v1 C API does not expose the interpreted WIR
debugger's breakpoint, stepping or inspection operations.
