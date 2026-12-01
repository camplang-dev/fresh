# wstn-c99

The Waystone C99 frontend: a preprocessor (`wir_c99_preprocess.camp`) and a
single-pass compiler from preprocessed C text to a WIR image (`wir_c99.camp`).
It has no syntax tree and no second pass.

## Status: frozen

By owner ruling (BETA-022, H11, Q-04), this frontend is frozen at the subset
below. It is not grown into a tree-and-second-pass compiler. Changes are limited
to fixing a defect that a user listed below hits. A construct outside the subset
is unsupported even where the compiler happens to accept it, and
`../../docs/c99/support.md` stays the matrix of what exists today, not a promise.
Its "64-Bit Integer Operands" section lists the 64-bit sites that stay unsupported.

## Who uses it

| User | How |
| --- | --- |
| `wstn-c99-cli` (`waystone-c99`, built by `tools/build-deliverables.sh`) | `compile` and `preprocess` over one input file with `-o`, `-I`, `-D`, `-U` and `--export`. |
| `tools/profile-waystone.sh` | Compiles a small integer checksum program (`while`, `+=`, `^`, `*`, `++`, one call) and runs it through verify, run, AOT assembly and executable packaging. |
| `wstn-aot` tests | Compile tiny snippets: direct calls, local arrays, `extern` scalar and variadic prototypes (`native_add`, `native_sum(int, ...)`), `!!x`, `if` with unary minus. |
| [Qualification](../../docs/c99/qualification-corpus.md) | The zlib 1.3.2 and libpng 1.6.58 workloads. Nothing in the tree compiles them automatically; `tools/fetch-corpus.sh` only fetches and pins them. |
| The module's own tests (`tests/wir_c99_tests.camp`) | The constructs listed below, one test each. |
| Header overlay (`../../include/waystone-c99/`) | Shim headers for `assert`, `errno`, `float`, `limits`, `setjmp`, `stdarg`, `stdbool`, `stddef`, `stdint`, `stdio`, `stdlib`, `string` and `time`. They are plain C that this frontend must keep compiling. |

The generated-C stubs that `waystone-package-native` builds are produced by
Waystone from WIR. They are not input to this frontend.

## Supported subset

**Preprocessing.** Backslash-newline and CRLF splices; logical line joining
while parentheses are open; comments skipped and never expanded inside; object-like,
function-like and variadic (`__VA_ARGS__`) macros; `#param` and `##`; `-D` and
`-U`; quoted and angle `#include` over logical sources and `-I` roots (depth
limited); `#if`, `#ifdef`, `#ifndef`, `#elif`, `#else`, `#endif`, `defined`,
boolean, comparison and additive expressions, integer suffix stripping; `#line`
accepted as a no-op; `#error` is an error; unknown `#pragma` is a warning.

**Types and declarations.** `char`, `short`, `int`, `long`, signed and unsigned
forms, `float`, `double`, `long double` (as `double` on flat64), `void`;
`const`, `volatile`, `restrict` accepted; `typedef`; `enum` constants (duplicates
with equal values accepted); tagged and anonymous `struct` and `union` (complete
or incomplete, nested, repeated anonymous unions, fixed array fields);
bit-fields by masking; `extern`, `static`, `auto`, `register`, `inline`;
function-pointer typedefs and fields; compatible redeclarations of functions,
typedefs, aggregates and `extern` globals (an unsized `extern` array merges with
its sized definition); several declarators per declaration; multiple translation
units with duplicate-definition diagnostics. Diagnosed, not supported:
`_Bool`, `_Complex` and flexible array members.

**Initializers.** Scalar and aggregate initializers, sparse designated
initializers, global arrays, a global string-pointer array, a global aggregate
holding the address of another global, local `static const` integer and string
arrays.

**Expressions and statements.** The full integer operator set and compound
assignments, casts (arithmetic and pointer, including qualified pointers and
pointer-integer casts on flat64), `sizeof` of a type or an expression, `_Alignof`,
the comma expression, the conditional expression, address-of and dereference,
pointer arithmetic and comparison, array indexing, `.` and `->` member access
including chained, indexed and parenthesized forms with assignment, increment and
decrement; `if`, `while`, `do`, `for`, `break`, `continue`, `switch` with
`case` and `default`, forward `goto` out of nested blocks, variable-length arrays
and `__builtin_alloca`.

**Functions and calls.** Direct calls, extern prototype imports (plain and
variadic), calls through function pointers (`(*p)(...)`, `(*(s->f))(...)`,
`(*(table[i].f))(...)`), function decay and address-of, aggregate arguments and
results by value, VM variadic functions through `va_start`, `va_arg`, `va_copy`
and `va_end`, requested `--export` names, `setjmp` and `longjmp`.

**Runtime services the compiled code may rely on** (provided by the VM, not this
module): `malloc`, `calloc`, `realloc`, `free`, `memcpy`, `memmove`, `memset`,
`memcmp`, `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strchr`, `abs`,
`printf`, `fprintf` and `snprintf` (`%d %i %u %s %c %f %%` with simple flags and
widths), `errno` as an ordinary global and `assert` as a no-op.

## Not in the subset

Trigraphs, `_Bool`, `_Complex`, flexible array members, packed layout,
file-backed stdio, `jmp_buf` typedef-array decay in the frontend (the overlay
declares it as `int[8]`), `goto` into a deeper scope, and any construct the
support matrix marks `Not Started`.

## Function pointers in static initializers

A function named in a static aggregate initializer is written as its function ID
into rodata (`parseC99RodataFieldInitializer`), not as a relocatable function
address. The interpreter runs such images, a native target cannot relocate them.
No test in this module compiles one. It is in the subset: zlib's `deflate.c`
selects its routine through a statically initialized `configuration_table` of
function pointers (from the pinned 1.3.2 source; nothing in this tree compiles
it), so the qualification workload needs it. Tix e967 tracks the fix.
