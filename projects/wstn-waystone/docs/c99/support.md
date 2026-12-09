# Waystone C99 Support Matrix

This matrix describes the currently supported hosted C99 profile. The profile
is intended to compile, interpret, and package zlib/libpng-class portable C
libraries while remaining explicit about implementation-defined behavior,
optional C99 features, and target-specific semantics.

## Status Legend

- `Implemented`: supported by the current source tree.
- `Partial`: supported for the existing prototype subset, but not complete
  enough for zlib/libpng-class C99.
- `Profile Decision`: optional or implementation-defined area that must be
  decided before the hosted profile is released.
- `Not Started`: known required area with no real implementation yet.

## Preprocessing And Source Management

| Area | Status | Notes |
| --- | --- | --- |
| Logical source files and source ranges | Partial | `compileC99SourcesToWir` accepts logical include names; full include/macro source mapping remains incomplete. |
| Comment skipping | Partial | Current parser skips comments and the preprocessor preserves strings/chars while processing directives and macro text. |
| line splicing | Implemented | Backslash-newline and CRLF splices are handled before directive processing. |
| logical line joining | Implemented | Physical lines are joined while parentheses are open so multiline macro invocations preprocess. |
| object-like macros | Implemented | Includes command-line `-D` definitions. |
| function-like macros | Partial | Basic substitution works; full C99 corner cases and arity diagnostics remain later hardening. |
| variadic macros | Partial | `__VA_ARGS__` substitution works for the supported subset. |
| stringification and token pasting | Partial | Basic `#param` and `##` support exists. Escaping/corner cases need later hardening. |
| `#include` search | Partial | Quoted and angle includes search logical source units and configured roots. Include cycles are depth-limited but not yet identity-deduplicated. |
| conditional directives | Partial | Supports `#if`, `#ifdef`, `#ifndef`, `#elif`, `#else`, `#endif`, `defined`, boolean/comparison/additive expressions, macro-valued expressions, and integer suffix stripping. |
| `#line`, `#error`, `#pragma` policy | Partial | `#line` is accepted as a no-op, `#error` is an error, unsupported pragmas are warnings. |
| trigraphs | Profile Decision | Not implemented; keep as an explicit profile decision. |

## Declarations, Types, And Linkage

| Area | Status | Notes |
| --- | --- | --- |
| basic `int`, `char`, `short`, `long` | Partial | Current semantic model is narrow and mostly lowers through existing primitive types. |
| signed/unsigned ranks and promotions | Partial | Needs complete conversion model. |
| `_Bool` | Not Started | Required for hosted C99. |
| `float`, `double`, `long double` | Partial | Decimal/hex literals, arithmetic, comparisons, conversions, locals, arrays, globals, and fields execute. Flat64 maps `long double` to `double`. |
| `void` | Partial | Void type exists and can appear in signatures; full object/function constraints continue in later semantic passes. |
| `const` | Partial | Accepted in declaration specifiers and pointer contexts; access semantics continue in later lvalue/object stages. |
| `volatile` | Partial | Needs access descriptors and interpreter behavior. |
| `restrict` | Partial | Accepted in declaration specifiers; no alias semantics yet. |
| typedef names | Partial | Growable typedef table with compatible redeclaration checks. |
| enum types/constants | Partial | A growable enum-constant table exists; richer constant-expression integration remains incomplete. |
| struct declarations | Partial | Simple complete and incomplete tagged structs lower to WIR aggregate types; anonymous aggregates and packed layout remain profile work. |
| union declarations | Partial | Simple complete and incomplete tagged unions lower to WIR union types and share storage at offset zero. |
| bit-fields | Partial | Flat64 prototype supports unsigned/signed integer fields by masking ordinary field storage; final serialized bit-field descriptors/storage-unit packing remain future layout work. |
| flexible array members | Partial | Recognized and diagnosed with a specific semantic diagnostic until the object-size model supports them. |
| storage classes | Partial | `extern`, `static`, `auto`, `register`, and `typedef` parse; external function definitions/imports are distinguished. |
| `inline` | Partial | Accepted as a function specifier; full inline linkage semantics are not implemented. |
| multi-translation-unit compile | Partial | Logical source units preprocess and compile together with duplicate-definition diagnostics. |
| function signatures | Partial | Format-0.6 `FUNCTION_SIGNATURES` records associate a function with its static type. Return type, variable parameter vector and count, calling convention and variadic state come from `FUNCTION_TYPES`; a defined signature supports up to 127 fixed parameters. |

## Expressions And Statements

| Area | Status | Notes |
| --- | --- | --- |
| integer literals | Partial | Decimal, hex, character constants, and common integer suffixes are accepted in the current scalar range. |
| string literals | Partial | Current rodata emission is narrow; concatenation/escapes need preprocessing/token work. |
| character constants | Partial | Ordinary character constants and selected escapes are tokenized as integer constants. |
| arithmetic operators | Partial | Integer precedence stack covers multiplicative through comma expression for the supported scalar subset. |
| usual arithmetic conversions | Partial | Integer rank/signedness result typing exists for the supported lowering subset. |
| casts | Partial | Arithmetic and pointer casts are accepted as flat64 reinterpret/metadata conversions for scalar lowering. |
| address-of/dereference | Partial | Globals, arrays, lazily-addressed locals, function addresses, and scalar pointer dereference work. |
| pointer arithmetic/comparison | Partial | Flat64 pointer addition/subtraction scale by pointee size; runtime traps invalid indirect loads/stores. |
| array indexing | Partial | Local/global array indexing uses element-size scaling for supported scalar element types. |
| member access `.` and `->` | Partial | Scalar member expressions and assignments work; array fields, union storage, and pointer member reads are covered. Deep lvalue chains still need broader lvalue lowering. |
| assignment/compound assignment | Partial | Scalar variables, indexed elements, indirect pointer stores, and expression assignments exist. |
| conditional expression | Partial | Current scalar/pointer truthiness subset exists. |
| comma expression | Partial | Scalar comma expressions lower left-to-right for the supported expression subset. |
| `sizeof` | Partial | Current `sizeof(type)` subset exists. |
| `if`, loops, `break`, `continue` | Partial | Common scalar lowering exists; dynamic-scope cleanup is emitted for jump paths leaving active VLA scopes. |
| `switch`, `case`, `default` | Partial | Integer selectors lower to grouped WIR switch records with duplicate-case diagnostics. |
| `goto` and labels | Partial | Forward labels and jumps out of nested blocks work; jumps into deeper scopes are rejected. |
| VLA and dynamic stack storage | Partial | Local VLA creation, indexing, nested cleanup, and invalid dynamic-bound traps exist for the scalar subset. |
| `alloca` extension | Partial | `__builtin_alloca` lowers to the same dynamic object machinery as VLAs. |

## 64-Bit Integer Operands

Expression temporaries are typed `int`, and the runtime reads an integer register at the width of its
declared type for shifts right, compares, divides and remainders. These operators therefore run in
`long long`-typed scratch registers (`C99_WIDE_LEFT_REGISTER`, `C99_WIDE_RIGHT_REGISTER`,
`C99_WIDE_RESULT_REGISTER`) when an operand is `long`, `unsigned long` or `long long`. Narrower operands
widen into the scratch register with `SEXT` or `ZEXT`, and a 64-bit unsigned operand selects the unsigned
opcode. The scratch registers are `long long` because `long` is 32 bits on a Windows host; the tests of this section use `long long` for the same reason. The paths covered, all through `emitC99WideOperation`:

| Path | Status | Notes |
| --- | --- | --- |
| `>>`, `>>=` | Implemented | The left operand decides signedness. `<<` keeps all 64 bits without help. |
| `<`, `<=`, `>`, `>=` | Implemented | Unsigned when a 64-bit operand is unsigned. |
| `==`, `!=` | Implemented | |
| `/`, `%`, `/=`, `%=` | Implemented | Unsigned when a 64-bit operand is unsigned. |
| `!` | Implemented | A 64-bit operand is compared with zero at 64 bits. |
| `+`, `-`, `*`, `&`, `|`, `^`, `~`, unary `-` | Implemented | These keep all 64 bits already. |
| `if`, `while`, `?:`, `&&`, `||` | Implemented | They test the whole register. |

Unsupported, because the frontend does not model them:

- Integer literals are always typed `int`. A suffix (`L`, `LL`, `U`) or a value above 32 bits does not
  change the type, so a 64-bit literal operand of a compare, divide or remainder is read at 32 bits.
  Assign it to a `long` variable first.
- A global is loaded as an `int` whatever its declared type.
- Integer casts emit no extension or truncation, so `(long)i` keeps whatever bits the temporary holds.
- Integer-to-floating conversion reads its operand at the temporary's width: `(double)longValue` loses
  the high word.
- Pointer subtraction divides by the element size at the temporary's width.
- Operators on operands narrower than `long` use the signed opcodes for unsigned operands as well:
  `unsigned int` compares, divides, remainders and shifts right as a signed value, so a value with
  the top bit set gives a wrong result. Only the 64-bit path above chooses unsigned opcodes.

## Runtime, Calls, And Libraries

| Area | Status | Notes |
| --- | --- | --- |
| direct scalar WIR calls | Implemented | C99 now emits callsite descriptors for direct calls; runtime still accepts legacy descriptor-less direct calls. |
| native scalar imports | Partial | Current `cdecl` resolver supports scalar/pointer/floating argument payloads through typed callsites. The runtime resolves logical library `c` to VM services first, then falls back to the host resolver. |
| native variadic import records | Partial | Variadic flags are preserved and selected printf-style string/integer/floating resolver shapes execute; true host ABI variadic thunks remain packaging/runtime bridge work. |
| function pointers | Partial | Function decay/address, simple local function-pointer declarators, storage, comparison, and indirect calls are implemented. A function named in a static aggregate initializer is a typed function-address step of a real global, placed by the field and element it initializes (typedef'd function-pointer fields; a field declared inline as `int (*fn)(int)` is not accepted). Function-pointer arrays/tables need broader declarator/initializer coverage. |
| aggregate arguments/results | Implemented | Current flat64 aggregate by-value parameters are copied into callee-owned storage; aggregate returns can be copied by callers. |
| VM varargs and `va_list` | Partial | `va_start`, sequential `va_arg`, `va_copy`, and `va_end` execute for the current C99 lowering over contiguous VM argument registers. |
| floating point execution | Implemented | Runtime supports `FADD`/`FSUB`/`FMUL`/`FDIV`/`FNEG`, FP comparisons, integer/float conversions, width-aware memory loads/stores, and native FP argument/result payloads through the resolver API. |
| heap allocation | Partial | VM services implement `malloc`, `calloc`, `realloc`, and `free` over runtime heap objects. Freed-object access traps; allocator reuse/free lists remain later hardening. |
| memory/string functions | Partial | VM services implement `memcpy`, `memmove`, `memset`, `memcmp`, `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, and `strchr` for the flat64 runtime. |
| formatted output | Partial | VM `printf`/`fprintf`/`snprintf` support `%d`, `%i`, `%u`, `%s`, `%c`, `%f`, `%%`, and simple flags/width/length skipping. File-backed stdio remains future work. |
| `errno` | Partial | Header overlay declares `errno` as a normal program global for the current single-image hosted profile. TLS/imported host `errno` is not modeled yet. |
| `assert` | Partial | Header overlay intentionally configures `assert(expr)` as a no-op for corpus builds, equivalent to an always-`NDEBUG` hosted profile. |
| `setjmp`/`longjmp` | Partial | Runtime services record jump buffers and unwind interpreter frames. C-level tests use plain `int env[8]`; `jmp_buf` typedef-array decay remains a frontend declarator gap. |
| checked pointer/object diagnostics | Partial | Current bounds, rodata, dynamic lifetime-end, and heap free checks exist; complete pointer provenance remains later work. |

## Packaging And ABI Boundary

| Area | Status | Notes |
| --- | --- | --- |
| generated interpreted executable stub source | Implemented | Generated-C bootstrap embeds WIR and a compact interpreter runtime, supports `int main(void)` and `int main(int argc, char **argv)`, and emits a manifest sidecar. |
| generated shared-library stub source | Partial | Generated-C bootstrap supports scalar integer, pointer/string, and floating exports, emits a header and manifest, and rejects aggregate exports pending stable package ABI classification. |
| final shared-library build orchestration | Partial | `waystone-package-native` can build generated-C bootstrap artifacts with a C compiler; direct assembly/object packaging remains future work. |
| generated headers | Implemented | Shared-library packages emit matching C headers with exports and last-error access. |
| export catalog validation | Partial | Conservative catalog validates parameter counts, scalar classes, float opt-in, calling convention, and unsupported aggregate shapes. |
| callbacks into interpreted WIR | Partial | Descriptor/catalog direction exists; broad signature support is not complete. |
| WIR-to-WIR dependency binding | Not Started | Needed for libpng using WIR-produced zlib. |
| AOT compilation | Not Planned | Outside the current hosted C99 profile. |

## Diagnostics

| Area | Status | Notes |
| --- | --- | --- |
| stable diagnostic codes | Partial | Generic C99 syntax/semantic codes remain the stored codes; the formatter classifies preprocessing, syntax, declaration/type, semantic, lowering, unsupported-profile, and internal failures. |
| source range | Partial | Diagnostics render source ranges with caret context. Full source-manager remapping for macro-expanded/include text remains future work. |
| include stack | Partial | Include failures render logical including source notes and strip local directory prefixes from displayed names. A full include stack object is still future work. |
| macro expansion notes | Partial | Function-like macro definition/invocation diagnostics render expansion notes; full expansion stack tracking remains future work. |
| expected/actual details | Implemented | Structured expected/actual/note fields are rendered by the public formatter. |
| parser recovery | Partial | Statement-level recovery can report multiple independent errors in one function body. Declaration-level recovery remains conservative. |
| semantic recovery | Partial | Poison-type infrastructure is still future work, but current recovery prevents common cascades and preserves the first useful error. |
| CLI diagnostic rendering | Implemented | `waystone-c99 compile` renders caret-style diagnostics and stable exit codes. |
