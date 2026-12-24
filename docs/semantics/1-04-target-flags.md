<a id="target-flags"></a>

# 4. Target flags and target-dependent behavior

This section explains which target flags to test for an operating system, architecture, system ABI, capability or character set. It lists their values for each built-in target.

For a lookup by platform, see the [target flag reference table](#target-flag-reference-table).

## Contents

- [4.1 Target selection and target facts](#target-selection-target-facts)
- [4.2 Operating system flags](#operating-system-flags)
- [4.3 Architecture flags](#architecture-flags)
- [4.4 System ABI flags](#system-abi-flags)
- [4.5 Platform capabilities](#platform-capabilities)
  - [4.5.1 64-bit integer arithmetic](#target-int64-arithmetic)
  - [4.5.2 Atomic operations](#target-atomic-support)
  - [4.5.3 Operations without a flag](#target-capability-limits)
- [4.6 Character set variants](#character-set-variants)
- [4.7 Relationships between flags](#relationships-between-flags)
- [4.8 Target flag reference table](#target-flag-reference-table)
- [4.9 Additional implementation-provided flags](#additional-implementation-provided-flags)
  - [4.9.1 Distinguishing library flags](#target-library-flags)

<a id="target-selection-target-facts"></a>

## 4.1 Target selection and target facts

A *target* describes the environment a program is built for. A *target fact* is a Boolean flag that describes one property of that environment. The facts describe the selected target even when the compiler runs on a different machine.

Use `configured` to query a fact and `requires` to restrict a declaration to targets that satisfy a condition. A target owns its flags, including flags inherited from a base target or set by a variant. A module cannot redeclare them or choose their values. For example, a module cannot enable atomic operations by setting `HAS_ATOMIC` to `true`.

The built-in targets share thirteen flags for operating systems, architectures, system ABIs and capabilities. A shared flag is available to query even on targets where its value is `false`. A fourteenth flag, `UNICODE`, belongs to the Windows character set variants. The [reference table](#target-flag-reference-table) lists the values for each target.

Target selection also determines [sizes and alignment][target-dependent-sizes-alignment], the available [native specifiers][specifier-aliases-defaults], permitted conversions and how Camp declarations are represented in native code. A flag describes only the property it names.

<a id="operating-system-flags"></a>

## 4.2 Operating system flags

The three operating system flags are `OS_WINDOWS` for Windows, `OS_LINUX` for Linux and `OS_MACOSX` for macOS. A target can have all three flags off.

```camp
export int main()
{
    if (configured(OS_WINDOWS))
        return 1;
    if (configured(OS_LINUX))
        return 2;
    if (configured(OS_MACOSX))
        return 3;
    return 0;
}
```

The program returns `1` on Windows, `2` on Linux and `3` on macOS. It returns `0` on WASI. Testing for the absence of Windows alone would leave all three other cases possible.

All Windows targets share `OS_WINDOWS`. A declaration that needs a particular Windows architecture can require both flags, as in `requires (OS_WINDOWS && ARCH_X64)`.

<a id="architecture-flags"></a>

## 4.3 Architecture flags

An architecture flag identifies the processor family and execution mode the target uses.

| Flag | Architecture |
|---|---|
| `ARCH_X16` | 16-bit x86 |
| `ARCH_X86` | 32-bit x86 |
| `ARCH_X64` | 64-bit x86 |
| `ARCH_ARM64` | 64-bit Arm |

In particular, `ARCH_X86` excludes both 16-bit and 64-bit x86. If the question is how much space a value occupies, query the type itself.

```camp
export int main() => (int)sizeof(nuint);
```

This returns the size in bytes of the target’s unsigned [natural integer][natural-integers]. It returns `4` on 32-bit x86 and `8` on x64 and Arm64. Pointer sizes can also depend on the type specifier. For example, on 16-bit Windows a `_near` data pointer occupies two bytes and a `_far` data pointer occupies four.

**INVALID EXAMPLE:** The built-in targets declare no `ARCH_WASM32` flag.

```camp
export int main() => configured(ARCH_WASM32) ? 1 : 0;
```

The built-in targets declare no `ARCH_WASM32` flag. An unknown flag is an error even on a target where the programmer expects the query to be false. To test for the WASI interface, use `configured(SYSABI_WASI)`. This tests the interface alone and says nothing about the architecture.

<a id="system-abi-flags"></a>

## 4.4 System ABI flags

A system ABI flag identifies a family of native declarations and imports that follow a particular application binary interface. For example, two Linux targets can use the same processor and supply different C libraries.

| Flag | Interface family |
|---|---|
| `SYSABI_DARWIN` | Darwin system interfaces on macOS |
| `SYSABI_GLIBC` | GNU C Library on Linux |
| `SYSABI_MUSL` | musl C library on Linux |
| `SYSABI_WASI` | WebAssembly System Interface |

When a declaration works with several families, state the alternatives it supports. For example, suppose a function is available on Darwin, glibc and musl.

```camp
requires (SYSABI_DARWIN || SYSABI_GLIBC || SYSABI_MUSL)
int unixValue() => 5;

export int main()
{
    if (configured(SYSABI_GLIBC))
        return unixValue();
    return 0;
}
```

The call selects just the glibc case. That narrower condition is sufficient because it proves one of the alternatives. The program returns `5` on a glibc target and `0` elsewhere.

Windows has no true flag in this group. A declaration for a Windows API can use `OS_WINDOWS` and any further requirements of that API.

**Rationale (non-normative).** A single flag for POSIX support would tell a programmer too little about a native declaration. For example, Darwin and glibc both provide file status information through `stat`, but their records place fields in different orders. Naming the supported ABI families lets a binding select the layout it needs.

<a id="platform-capabilities"></a>

## 4.5 Platform capabilities

A capability flag answers whether the target provides a particular operation. Two targets with the same natural integer size can have different capabilities.

<a id="target-int64-arithmetic"></a>

### 4.5.1 64-bit integer arithmetic

`HAS_INT64` reports support for 64-bit integer arithmetic. It can be true on a 32-bit target. Conversely, a target without this capability can still store, copy and compare opaque 64-bit values for equality. Those operations preserve the bits without requiring arithmetic. An arithmetic operation that needs the missing capability is an error for that target.

<a id="target-atomic-support"></a>

### 4.5.2 Atomic operations

`HAS_ATOMIC` reports support for [atomic exchange and compare-exchange][atomic-operations]. The standard library requires it for both operations. A separate load and store cannot provide the same guarantee.

This example uses the standard library.

```camp
export int main()
{
    if (configured(HAS_ATOMIC))
    {
        nint value = 3;
        return (int)atomicExchange(&value, 7);
    }
    return 0;
}
```

On a target with atomic support, the exchange stores `7` and returns the previous value, `3`. On WASI the program returns `0` without attempting the exchange. WASI has `HAS_INT64`, so testing that flag in place of `HAS_ATOMIC` would let the call through on a target that lacks the operation.

<a id="target-capability-limits"></a>

### 4.5.3 Operations without a flag

The two capability flags do not describe every operation a target can perform. For example, neither establishes support for [dynamic stack allocation][dynamic-stack-allocation-stackalloc]. If a selected operation requires dynamic stack allocation and the target lacks it, the implementation must diagnose the use.

<a id="character-set-variants"></a>

## 4.6 Character set variants

A *variant* selects one of a target’s alternatives. A variant can change the native ABI. Its name does not automatically become a configuration flag.

Windows has a character set choice. The `unicode` variant enables `UNICODE` and the `ansi` variant leaves it false. The default is `unicode` on Windows x86 and x64 and `ansi` on Windows X16. The other built-in targets have no Windows character set choice and do not enable `UNICODE`.

A [conditional alias][conditional-type-function-aliases] can use this choice to match a native API.

```camp
alias Unit = configured(UNICODE): wchar, achar;

export int main() => (int)sizeof(Unit);
```

On Windows x86 and x64 the program returns `2` with the Unicode variant and `1` with the ANSI variant. The alias selects between the existing [character types][character-string-types]. The choice does not change the width of `wchar` or `achar` itself.

Use `UNICODE` in Camp source. The companion spelling `_UNICODE` used by native C code is not a second standard Camp flag.

Windows X16 also has a memory model choice. Its alternatives are `tiny`, `small`, `medium`, `compact`, `large` and `huge`, with `medium` as the default. The memory model and character set are separate choices.

<a id="relationships-between-flags"></a>

## 4.7 Relationships between flags

A built-in target can identify at most one operating system, one architecture and one system ABI. Any of these groups can have all its flags off. The built-in combinations also pair Darwin with macOS and both glibc and musl with Linux. WASI has no operating system flag.

For a call to a guarded function, Camp checks whether the [proof context][combining-requirements] implies the function’s requirement. A pattern in the target table supplies no extra proof. The following examples use [explicit mode][requirement-modes].

**INVALID EXAMPLE:** The Linux guard permits musl, but `glibcValue` requires glibc.

```camp
requires (SYSABI_GLIBC)
int glibcValue() => 5;

export int main() => configured(OS_LINUX) ? glibcValue() : 0;
```

A Linux target can use musl. The guard therefore fails to establish the requirement on `glibcValue`. Replacing the query with `configured(SYSABI_GLIBC)` makes the call valid.

**INVALID EXAMPLE:** The glibc guard does not establish the required `OS_LINUX` flag.

```camp
requires (OS_LINUX)
int onLinux() => 3;

export int main() => configured(SYSABI_GLIBC) ? onLinux() : 0;
```

Every built-in glibc target is a Linux target. Even so, the flag `SYSABI_GLIBC` alone does not prove `OS_LINUX` in Camp source. If the call needs both facts, write both.

```camp
requires (OS_LINUX)
int onLinux() => 3;

export int main() => configured(OS_LINUX && SYSABI_GLIBC) ? onLinux() : 0;
```

The conjunction establishes the function’s requirement. The program returns `3` on Linux with glibc and `0` otherwise.

<a id="target-flag-reference-table"></a>

## 4.8 Target flag reference table

Each row describes one built-in target. In the OS, architecture and system ABI columns, the named flag is true and all other flags in that group are false. A dash means that every flag in the group is false. The last column gives the default value before any [character set selection](#character-set-variants).

| Target | OS | Architecture | System ABI | `HAS_INT64` | `HAS_ATOMIC` | `UNICODE` |
|---|---|---|---|---|---|---|
| `windows-x16` | `OS_WINDOWS` | `ARCH_X16` | — | `false` | `false` | `false` |
| `windows-x86` | `OS_WINDOWS` | `ARCH_X86` | — | `true` | `true` | `true` |
| `windows-x64` | `OS_WINDOWS` | `ARCH_X64` | — | `true` | `true` | `true` |
| `linux-x86-glibc` | `OS_LINUX` | `ARCH_X86` | `SYSABI_GLIBC` | `true` | `true` | `false` |
| `linux-x86-musl` | `OS_LINUX` | `ARCH_X86` | `SYSABI_MUSL` | `true` | `true` | `false` |
| `linux-x64-glibc` | `OS_LINUX` | `ARCH_X64` | `SYSABI_GLIBC` | `true` | `true` | `false` |
| `linux-x64-musl` | `OS_LINUX` | `ARCH_X64` | `SYSABI_MUSL` | `true` | `true` | `false` |
| `macos-x64` | `OS_MACOSX` | `ARCH_X64` | `SYSABI_DARWIN` | `true` | `true` | `false` |
| `macos-arm64` | `OS_MACOSX` | `ARCH_ARM64` | `SYSABI_DARWIN` | `true` | `true` | `false` |
| `wasi` | — | — | `SYSABI_WASI` | `true` | `false` | `false` |

The `windows-x16` entry supports checking declarations and their representations only. The table includes it so that code can account for its widths and capabilities.

<a id="additional-implementation-provided-flags"></a>

## 4.9 Additional implementation-provided flags

An implementation can provide additional target flags. A program can refer to one only where it is declared. An undeclared name in a [configuration expression][configuration-expressions] is an error. This includes a name in an operand that the selected configuration would skip.

The [reference table](#target-flag-reference-table) covers all built-in target flags. For example, `OS_WIN64`, `OS_WASI` and `SUBSYSTEM_POSIX` are unknown unless separately declared. Use the operating system and architecture flags together for Windows x64, and use `SYSABI_WASI` for WASI.

A target description can also record details such as the native compiler, C language version or Objective-C support. These settings alone introduce no Camp configuration flags or source syntax.

<a id="target-library-flags"></a>

### 4.9.1 Distinguishing library flags

A flag that varies by platform can belong to a library. The standard library declares the following flags with a default of `false`.

| Library flag | What it selects |
|---|---|
| `STD_FILE` | File support |
| `STD_TIMER` | Timer support |
| `STD_PLATFORM_HOOKS` | Library implementations that use native platform hooks |

The library supplies its own selections under the ordinary [module flag rules][flag-declarations-values]. A declaration that needs both a library facility and a particular implementation family must establish both requirements.

This program references the standard library and uses explicit mode.

**INVALID EXAMPLE:** The Windows guard does not establish `STD_FILE`.

```camp
requires (STD_FILE && OS_WINDOWS)
int fileValue() => 4;

export int main() => configured(OS_WINDOWS) ? fileValue() : 0;
```

The Windows guard leaves `STD_FILE` unproven, even on a configuration where the library enables it. The corrected call checks both flags.

```camp
requires (STD_FILE && OS_WINDOWS)
int fileValue() => 4;

export int main() => configured(STD_FILE && OS_WINDOWS) ? fileValue() : 0;
```

The program returns `4` when Windows and file support are both selected. In other configurations it returns `0`.

<!-- references -->

[atomic-operations]: 5-03-native-interoperability.md#atomic-operations
[character-string-types]: 2-01-types-values-storage.md#character-string-types
[combining-requirements]: 1-03-configuration-availability.md#combining-requirements
[conditional-type-function-aliases]: 1-03-configuration-availability.md#conditional-type-function-aliases
[configuration-expressions]: 1-03-configuration-availability.md#configuration-expressions
[dynamic-stack-allocation-stackalloc]: 3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc
[flag-declarations-values]: 1-03-configuration-availability.md#flag-declarations-values
[natural-integers]: 2-01-types-values-storage.md#natural-integers
[requirement-modes]: 1-03-configuration-availability.md#requirement-modes
[specifier-aliases-defaults]: 5-03-native-interoperability.md#specifier-aliases-defaults
[target-dependent-sizes-alignment]: 5-03-native-interoperability.md#target-dependent-sizes-alignment

<!-- /references -->
