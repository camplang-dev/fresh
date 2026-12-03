# Runtime C API fixture

Copy `image.camp` and `image.campbuild.template` into scratch, rename the
template to `image.campbuild`, and build it to WIR with the fresh compiler. Compile `consumer.c`
against the generated `wstn-runtime.h` and static runtime archive, then run the
consumer with the image path as its only argument. The runtime archive must
include the provider closure. Use the host C toolchain's normal system-library
flags.

The consumer supplies a function pointer for `abs` with signature `i32(i32)`.
It checks missing and mismatched imports, repeated calls returning 37, the
version, cleanup, a one-byte limit, and failure of each allocation made by open.
Its allocator fills successful allocations with nonzero bytes.
