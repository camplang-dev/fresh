# Hosted C99 qualification corpus

Owner: Waystone C99 frontend and runtime

Removal trigger: retire this note when the hosted C99 profile is qualified by
portable automated corpus tests that own their dependency pins and workload
definitions.

Third-party source archives stay in ignored cache or scratch storage. Corpus
acquisition verifies these pins before unpacking or testing:

| Library | Version | SHA-256 | Source |
|---|---|---|---|
| zlib | 1.3.2 | `d7a0654783a4da529d1bb793b7ad9c3318020af77667bcae35f95d0e42a792f3` | `https://zlib.net/zlib-1.3.2.tar.xz` |
| libpng | 1.6.58 | `28eb403f51f0f7405249132cecfe82ea5c0ef97f1b32c5a65828814ae0d34775` | `https://downloads.sourceforge.net/project/libpng/libpng16/1.6.58/libpng-1.6.58.tar.xz` |

The minimum zlib workload covers `adler32`, `crc32`, a memory-buffer
compression round trip, core `deflate`/`inflate` lifecycle, and packaged-library
calls through checksum and compression exports.

The minimum libpng workload covers signature inspection, an in-memory tiny-PNG
read, an in-memory write or transform round trip, a `setjmp`/`longjmp` error
path, a custom callback, and packaged-library calls using a WIR-produced zlib
dependency.
