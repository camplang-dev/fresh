# Built-in target matrix

The statically linked `wstn.builtin` extension declares Waystone's built-in
target set. It is represented as one
`TargetExtensionRegistration` and passes through the same copied declaration,
validation, aggregation, and freezing path as a loaded extension. Only native
image loading and ABI transport are bypassed.

## Fact vocabulary

The shared facts are exactly:

- `OS_WINDOWS`, `OS_LINUX`, and `OS_MACOSX`
- `SYSABI_DARWIN`, `SYSABI_MUSL`, `SYSABI_GLIBC`, and `SYSABI_WASI`
- `ARCH_X16`, `ARCH_X86`, `ARCH_X64`, and `ARCH_ARM64`
- `HAS_INT64` and `HAS_ATOMIC`

Windows targets also recognize configurable `UNICODE`. It is marked as a
target-recognized fact rather than a shared fact. The built-in vocabulary does
not infer pointer width, floating-point support, filesystem facilities, or an
MSIL architecture. An integer remains a representable opaque 64-bit value when
`HAS_INT64` is false; that fact reports native arithmetic capability.

## Targets and support

| Target | True identity facts | Binding | Interpretation | AOT |
|---|---|---|---|---|
| `windows-x16` | `OS_WINDOWS`, `ARCH_X16` | available | unavailable | unavailable |
| `windows-x86` | `OS_WINDOWS`, `ARCH_X86`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `windows-x64` | `OS_WINDOWS`, `ARCH_X64`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `linux-x86-glibc` | `OS_LINUX`, `SYSABI_GLIBC`, `ARCH_X86`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `linux-x86-musl` | `OS_LINUX`, `SYSABI_MUSL`, `ARCH_X86`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `linux-x64-glibc` | `OS_LINUX`, `SYSABI_GLIBC`, `ARCH_X64`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `linux-x64-musl` | `OS_LINUX`, `SYSABI_MUSL`, `ARCH_X64`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `macos-x64` | `OS_MACOSX`, `SYSABI_DARWIN`, `ARCH_X64`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `macos-arm64` | `OS_MACOSX`, `SYSABI_DARWIN`, `ARCH_ARM64`, `HAS_INT64`, `HAS_ATOMIC` | available | available | available |
| `wasi` | `SYSABI_WASI`, `HAS_INT64` | available | available | available |

Support states describe the product contract independently of the compiler
host. The runtime interprets only the host target: the Interpretation column
says a target can be interpreted when it is the machine the interpreter runs on,
and asking the runtime to interpret any other target is a diagnostic. Target
descriptors for other targets remain available to binding, materialization, and
AOT. Keeping Windows X16 visible but explicitly unavailable for execution and
AOT allows its type and call specifications to exercise compiler binding.

## Variants and validation

Every Windows target has a `charset` dimension with `ansi` and `unicode`. For
Windows X86 and X64 `unicode` is the default, as in the bootstrap; `--variant ansi`
selects ANSI. Windows X16 keeps `ansi` as its default, since Win16 has no wide
character API. The Unicode choice controls `UNICODE`, and a C build under it passes
`/DUNICODE /D_UNICODE` to MSVC. Windows
X16 additionally has a `memory` dimension containing `tiny`, `small`,
`medium`, `compact`, `large`, and `huge`; `medium` is the default.

Registration rejects more than one true `OS_*`, `SYSABI_*`, or `ARCH_*` fact on
one target. Darwin requires macOS, glibc and musl require Linux, and WASI cannot
be paired with an `OS_*` fact. Variant selection rejects unknown target/value
pairs and duplicate choices for one dimension with stable catalog statuses.
