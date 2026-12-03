# Runtime C API fixture

Copy `image.camp` and `image.campbuild.template` into scratch, rename the
template to `image.campbuild`, and build it to WIR with the fresh compiler. Compile `consumer.c`
against the generated `wstn-runtime.h` and static runtime archive, then run the
consumer with the image path as its only argument. The runtime archive must
include the provider closure. Use the host C toolchain's normal system-library
flags.

The consumer supplies function pointers for `abs` with signature `i32(i32)` and
`use_callback` with signature `i32(^i32(i32))`. It rejects a signature differing
only in the callback parameter type, then calls the matching host function,
which invokes the WIR callback and returns 14.
It also checks missing and mismatched imports, repeated calls returning 37,
persistent globals, independent handles, a division trap and last-error recovery,
the version, cleanup, a one-byte limit, and failure of each allocation made by open.
Its allocator fills successful allocations with nonzero bytes.
