# Runtime C API fixture

Copy `image.camp` and `image.campbuild.template` into scratch, rename the
template to `image.campbuild`, and build it to WIR with the fresh compiler. Compile `consumer.c`
against the generated `wstn-runtime.h` and static runtime archive, then run the
consumer with the image path as its only argument. The consumer defines
`WSTN_RUNTIME_STATIC` before including the matching header. The runtime archive must
include the provider closure. Use the host C toolchain's normal system-library
flags.

The consumer supplies function pointers for `abs` with signature `i32(i32)` and
`use_callback` with signature `i32(^i32(i32))`. It rejects a signature differing
only in the callback parameter type, then calls the matching host function,
which invokes the WIR callback and returns 14.
On x86 it instead checks diagnostic 31, no host callback invocation, and a
usable handle afterward. Native x86 callback trampolines are separate work.
It also checks missing and mismatched imports, repeated calls returning 37,
persistent globals, independent handles, a division trap and last-error recovery,
the version, cleanup, a one-byte limit, and failure of each allocation made by open.
Its allocator fills successful allocations with nonzero bytes.

`package-consumer.c` crosses the generated shared-library ABI, which a Camp
`@test` cannot exercise as a C caller. For B10N.10 qualification, copy the image
and compile it as above. Run `waystone package-lib -o package.c image.wir`, then
copy that WIR as `peer.wir` and generate `peer.c`. Build both shared libraries
with the matching static runtime and keep its symbols private (see the
[package command contract](../../../../../docs/commands/cli.md)). Compile the
consumer against both import libraries and generated headers, then run it with
both shared libraries on the loader path. The two headers must coexist; the
consumer uses each package's own handle operations. It checks imports, repeated
calls, globals, independent handles, synchronous callbacks and callback traps,
unchanged results on failure, last error and recovery.
On x86, ordinary and trapping callback cases check rejection with diagnostic 31
before the host function is called, preserving caller result storage.
The runtime maintainer owns this external test; revisit it when the host-scenario
runner can compile and invoke an external C consumer.

Assemble `package-main.wirs` with `waystone assemble`, package it with
`waystone package-exe`, and compile its generated C against the same runtime.
Running it with one extra argument prints `packaged` followed by a newline and
exits 2, exercising the adapter's `printf` import and `argc`/`argv` entry shape.

Run the same consumer matrix against a Debug runtime closure and Debug C
consumers: MSVC `/Od /Zi /MDd` with `/DEBUG` when linking, or GCC `-O0 -g`.
For native-debugger qualification, break on `__wstn_runtime_open` by its generated
C name. The first call has null options; the next call has a typed
`WstnRuntimeOptions` whose `importCount` is 2 and whose first import is `abs`.
With cdb, step past the function prologue before inspecting parameters. With
gdb, the function breakpoint already stops after the prologue. Continue after
the inspection and require the consumer to finish successfully.
