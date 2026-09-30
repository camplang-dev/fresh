# wstn-intrinsic-shim

A standalone native library that implements the logging symbols Waystone treats
as intrinsics, for native Camp consumers that cannot use Waystone's `LOG`
instruction. It has no golden-specific behavior. Its only dependency is the
standard library; it does not use Waystone runtime/core, compiler modules, or
native helper libraries.

## Symbols

The library exports 24 native symbols in the flat `Wstn` namespace. All return
`void`; the scalar parameter is named `value`.

| Native symbol | Parameter |
| --- | --- |
| `__intrinsic_log_bool` | `bool` |
| `__intrinsic_log_i8`, `_i16`, `_i32`, `_i64`, `_nint` | `sbyte`, `short`, `int`, `long`, `nint` |
| `__intrinsic_log_u8`, `_u16`, `_u32`, `_u64`, `_nuint` | `byte`, `ushort`, `uint`, `ulong`, `nuint` |
| `__intrinsic_log_hex_i8` ... `_hex_nint` | the signed types above |
| `__intrinsic_log_hex_u8` ... `_hex_nuint` | the unsigned types above |
| `__intrinsic_log_string` | `string` |
| `__intrinsic_log_utf8_array` | `const char* value, nuint length` |
| `__intrinsic_log_hex_array` | `const byte* value, nuint length` |

The two array symbols also serve callers that declare `const char[] value` or
`const byte[] value`, because Camp expands an array parameter into a pointer plus
length. Each symbol has one implementation.

## Output

Each call writes one block to standard output through `Console.write`, ending in
a single LF (an empty rendering is a blank line). Rendering follows Waystone's
default `LOG` behavior with a fixed input limit of 480 source bytes per call;
there is no configuration. See
[`../../docs/wir/specification-draft-0.2.md`](../../docs/wir/specification-draft-0.2.md)
sections 31.3.1 and 31.3.4-31.3.6 for the exact scalar, hex, text, and
byte-array rules.

The caller supplies readable memory. Null pointers and zero lengths are handled
as specified; no other pointer validation is performed.

## Consuming

A consumer that declares the symbols with its own `extern` declarations links the
built library with a native reference, so the declarations do not collide with
this module's exported Camp API:

```text
--reference path/to/wstn-intrinsic-shim.lib
```

Build the artifact with the ordinary bootstrap commands, which place it under
`bin/`:

```sh
campc build wstn-intrinsic-shim.campbuild                       # static library
campc build wstn-intrinsic-shim.campbuild --artifact only-shared  # shared library
```

Reference the static library for static linkage or the shared library (and make
it findable at run time) for shared linkage. A Camp `--project-reference` to this
module imports its exported API, so a consumer that also declares the same
symbols with `extern` reports a duplicate symbol; a consumer that calls the
`Wstn` functions through the API works with `:shared`. Bootstrap BUG-179 prevents
a `:static` consumer from calling these `__`-prefixed exports through the API.

## Verification

There are no permanent tests. Native static and shared consumer linkage and the
logging output are checked by a temporary Camp executable, run with static and
shared linkage on macOS, Windows, and WSL/Linux. The consumer declares every
symbol with its own `extern` (the array symbols in both pointer-plus-length and
array form) and compares stdout with text derived from the rendering contract.
The shim maintainer owns this check. Add permanent coverage only if the library
grows or someone asks for it.
