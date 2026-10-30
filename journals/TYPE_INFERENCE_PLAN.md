# Type inference — rulings and gap-closing plan

**Status: COMPLETED 2026-10-30.** Steps 1 to 10 are done, every bootstrap bug the plan found (BUG-416 to
BUG-448) is fixed, and beta matches the bootstrap on every row of the goldens in section 8. 7.8 records
the closing audit. The file stays in place at the owner's direction.

Status before completion: rulings recorded 2026-10-28 (section 6, with clarifications C1 to C5
in 6.1); sections 3 to 5 are the accepted rules. Steps 1 and 2 are done: bugs
BUG-416 to BUG-427 were filed and fixed, and the sweep rebuilt beta with the
fixed bootstrap on 2026-10-29. The sweep also found BUG-428 to BUG-431
(table 7.1), and later BUG-432 to BUG-437; all of BUG-416 to BUG-437 are fixed in
the bootstrap (release build of 2026-10-29 15:13), and the sweep workarounds that
they made redundant are reverted in beta. Steps 3 to 9 (literals and suffixes, the
implicit numeric table, target typing and constant folding, enum member target typing, best
common type with operator operand typing and the lifetime match, generic inference, `auto`) are
done: beta implements them and goldens 03-1-25 to 03-1-34, 03-3-03,
03-3-05, 04-1-39, 04-1-40, 04-1-41, 10-1-17, 10-1-18, 13-1-56 to 13-1-58 and 19-1-29 pass, equal to the bootstrap. The rulings of
2026-10-29 (6.2) added literal-shaped expressions and constant folding (3.3) and
bugs BUG-433 to BUG-435. Bootstrap bugs BUG-438 to BUG-443 (B23 to B28 in 7.1: found in the sweep and in steps 7 and 8) were
fixed on 2026-10-30; the rows and the one workaround that waited for them are in, checked against a Debug
build of the bootstrap at the BUG-443 fix until the Release build is rebuilt. BUG-444 to BUG-446 (B29 to B31:
found in step 9, `auto` over an array literal of only `null`, of only `default`, and over `[[]]`) were fixed on
2026-10-30, and their rows are in 03-1-31. The docs were updated last (step 10, done 2026-10-30: 7.7) and cover 3.3 in full.
**The bootstrap is always fixed first**: each beta step starts only once the
bootstrap bugs it lists are fixed, and every golden runs on the bootstrap first.

Scope: numeric literal typing, implicit numeric conversions, the best common
type (BCT) algorithm, generic type argument inference, `auto`, and target-typed
enum members. Lambdas stay deferred (21-1-xx) but must reuse BCT for their
inferred result once they land.

## 1. What the docs say today

| Topic | Where | Content |
|---|---|---|
| `auto` diagnostics | semantics 14, Local Type Inference | CAMP3202 at the initializer, or at `auto` with no initializer; parentheses do not make `null` inferable; void initializers and untargeted `{…}` are diagnosed; no `stackalloc` inference |
| Integer literal targets | semantics 14, Integer Literal Target Ranges | an integer literal must fit its target, suffixes included; nothing on the untargeted type of a literal or what a suffix means |
| Character literals | semantics 14, Character Literals | narrowest of `char`, `wchar`, `uchar`; a target may widen |
| Common type | semantics 04, Common Type Inference | one rule: untargeted `dependent const` with `const` joins to ordinary `const` |
| Implicit numeric conversions | none | semantics 03 lists conversion *levels* but has no numeric table |
| Generic inference | semantics 06, language 13 | only side rules (witness constructions fix arguments; callable newtypes infer through carrier slots); no algorithm |
| Enum members | language 11; semantics 14, Enum Comparisons | `FileKind kind = REGULAR;` and `describeFile(DIRECTORY)` work; qualify when no target is known; qualification breaks ties; comparisons are target-typed from either side |

## 2. Where the compilers stand

Probes are in `beta/tmp/p82/` (`auto*.txt`, `gen.txt`, `enum*.txt`,
`conv.txt`, `cbt/`). Bootstrap is the release build `dev/bin/campc`.

### 2.1 Literals

| Source | Bootstrap | Beta |
|---|---|---|
| `auto a = 2147483648;` | `int`, value `-2147483648` (truncated) | error |
| `auto a = 5000000000;` | `int`, value `705032704` (truncated) | `long` |
| `1 + 5000000000` | `int` arithmetic, truncated | `long` |
| `auto a = 5u;` / `5L` / `5UL` | `int` (suffix ignored) | parse error (ticket 4d5f) |
| `uint u = 4294967295u;` / `long l = 5000000000L;` | `uint` / `long` (suffix honoured with a target) | parse error |
| `auto a = 1.5f;` | `double` (suffix ignored) | parse error |
| `byte b = 'A';` | rejected | accepted |

### 2.2 Implicit numeric conversions (`T t = s;` for every pair)

Neither compiler follows the ruled table (3.2), and they disagree with each
other. Full matrix: `beta/tmp/p82/cases_conv/` (bootstrap `*.bs2.raw`, beta
`*.bt.raw`) over `sbyte byte short ushort int uint long ulong nint nuint float
double char wchar`. The table lists what each compiler accepts *beyond* the
ruled table, and what beta rejects that the ruled table allows:

| From | Bootstrap accepts, not ruled | Beta accepts, not ruled | Beta rejects, ruled |
|---|---|---|---|
| `sbyte` | `byte`, `ushort`, `uint`, `ulong`, `nuint`, `char`, `wchar` | `ushort`, `uint`, `ulong`, `nuint`, `wchar` | — |
| `byte` | `sbyte`, `char`, `wchar` | `wchar` | — |
| `short` | `ushort`, `uint`, `ulong`, `nuint`, `char`, `wchar` | `uint`, `ulong`, `nuint` | — |
| `ushort` | `short`, `char`, `wchar` | — | — |
| `int` | `uint`, `ulong`, `nuint` | `ulong`, `nuint` | — |
| `uint` | `int`, `nint` | `nint` | — |
| `long` / `ulong` | `ulong` / `long` | — | — |
| `nint` | `ulong`, `nuint` | — | `long` |
| `nuint` | `long`, `nint` | — | `ulong` |
| `float`, `double`, `char` | — | — | — |
| `wchar` | `short`, `char` | — | `ushort` |

Both accept every integer and character type to `float` and `double` (the
ruled table includes the character rows too, per C4 in 6.1).
Neither accepts `int` or wider to a character type. The bootstrap accepts every
conversion between integer types of at most 16 bits in either direction, and
between two integer types of equal width in either direction; beta accepts
signed to unsigned only where the target is wider.

### 2.3 Joins (conditional, array literal, generic arguments)

The bootstrap's joins depend on operand order, so there is no existing rule
to adopt:

| Expression | Bootstrap | Beta |
|---|---|---|
| `c ? 1 : 2.5`, `[1, 2.5]` | `double`, `double[]` | error |
| `c ? i : l` (int, long) | `long` | error (first arm wins) |
| `c ? u : 0` / `c ? 0 : u` (uint) | `int` / `uint` | error |
| `c ? u : i` / `c ? i : u` | `int` / `uint` | error |
| `[u, 2]` / `[2, u]` | `int[]` / `uint[]` | error |
| `c ? derived : base` (either order) | `Base*` | error |
| `c ? a : b` (sibling classes) | error | error |
| `c ? p : cp` (`int*`, `const int*`) | `const int*` | error |
| `two(l, i)` / `two(i, l)` | `long` / error at `l` | error / error |
| `two(l, 2)` / `two(2, l)` | `long` / error at `l` | unlocated error |
| `long r = c ? i : l;` | ok | "WIR emission failed" |
| `float[] f = [1, 2.5];` | ok | error |
| `[[1, 2], [3]]` (ruled `int*[]`) | `int*[]` (correct; `typenameof` prints `IntArray`) | `int[][]` (wrong) |

### 2.4 Generic inference

Both infer through `T`, `T*`, `T**`, `T[]`, `T*[]`, `T?`, `Box<T>*`, nested
instances, method- and class-owned parameters, partial explicit arguments, named
arguments and nested calls. Both reject inference from `null`, `default`, `{…}`,
the result type, a fixed array to `T[]`, a plain function to a callable
parameter, `Derived*` to `Base<T>*`, and an implementer to `Reader<T>*`.
Differences:

- beta has no conflict rule beyond exact equality (see 2.3);
- `const T*` with an `int*` argument: bootstrap infers `int`, beta fails;
- `const T[]` with a `string`: beta compiles it silently with no effect,
  bootstrap rejects;
- every beta inference failure is an unlocated "semantic analysis failed" at
  column 1 (`GENERIC_INFERENCE_FAILED` has no body diagnostic); bootstrap reports
  "type arguments … cannot be inferred" at the called name plus a conversion
  error at the argument;
- `tn(default)` infers a bogus `#TARGET` in the bootstrap.

### 2.5 `auto`

Matching: literals, operators, member chains, pointers, `new`, deref, casts,
`sizeof`/`length`, qualified enums, `foreach`/`for`/`out auto`, interpolation,
function references, and the rejections of `auto a;`, `= null`, `= default`,
`= {…}`, `new int[2][]` and the erased cast. Differences:

| Source | Bootstrap | Beta |
|---|---|---|
| `auto a = voidCall();` | error at the call | accepted silently |
| `auto a = (null);` | error at the initializer | error at `auto` |
| `auto a = c ? null : null;` / `auto a = [];` | error at the initializer / invalid C | "unsupported type for the lowering target", other positions |
| `catch auto e` | accepted | unlocated failure |
| `const auto x = 5;` | "Unknown type 'auto'" | accepted |
| failed operand (`$"x{n}"` with an int hole) | operand error plus "cannot be inferred" | operand error only |

### 2.6 Enum members

Beta resolves no unqualified member anywhere: 40 probes covering locals,
assignment, arguments, returns, both sides of comparisons, `switch` labels,
array literals, `{…}`, `?:`, defaults, `Kind?`, carriers, flags, named and
constructor arguments all give `UNRESOLVED_NAME`. The bootstrap accepts all of
them and uses the target to pick between enums that share a member name. Both
reject `auto x = SAME`, `(Kind)DEVICE` and `int == DEVICE`. Golden 03-3-05 is
a skip placeholder; no ticket tracks this.

## 3. Rules — literals and conversions

### 3.1 Numeric literal types

An integer literal's natural type, used wherever no target type applies (`auto`,
operands, best common type candidates, generic lower bounds):

| Suffix | Natural type |
|---|---|
| none | `int` if the value fits `int`, else `long`; above `long.MAX` is an error that suggests `ul` (Q1) |
| `u` | `uint` if the value fits `uint`, else `ulong`; above `ulong.MAX` is an error |
| `l` | `long`; above `long.MAX` is an error |
| `ul` | `ulong`; above `ulong.MAX` is an error |

Suffixes are case-insensitive, and `lu` is the same as `ul` (Q3). Hexadecimal
literals follow the same table as decimal ones, so `0xFFFFFFFF` is `long` (Q2).
Unary `-` on a literal checks the signed value as a whole, as today:
`-2147483648` is `int`, `-2147483649` is `long` and `-9223372036854775808` is
`long`. Negating a `u` or `ul` literal (`-5u`) is an error (Q6).

A floating literal (digits with a `.`) is `double`. Suffix `f` makes it `float`
and `d` makes it `double`, and both may follow decimal digits with no `.`
(`1f`, `2d`) (Q4). They never apply to hexadecimal literals, where `f` and `d`
are digits (`0x1f` is an integer).

Targets:

- An **unsuffixed** integer literal stays target-typed, as semantics 14 already
  says: it takes any integral target (and `float`/`double`) whose range holds the
  value. An unsuffixed floating literal takes a `float` or `double` target.
- A **suffixed** literal has a fixed type and converts only by the implicit
  table (3.2), so `long l = 5u;` is valid and `byte b = 5u;`, `int i = 5l;` and
  `float f = 1.5d;` are errors (Q5).
- Integer literal targets of character types (`char c = 65;`) are not changed
  by this plan.

### 3.2 Implicit numeric conversions (C#-based)

| From | Implicitly to |
|---|---|
| `sbyte` | `short`, `int`, `long`, `nint`, `float`, `double` |
| `byte` | `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `nint`, `nuint`, `float`, `double` |
| `short` | `int`, `long`, `nint`, `float`, `double` |
| `ushort` | `int`, `uint`, `long`, `ulong`, `nint`, `nuint`, `float`, `double` |
| `int` | `long`, `nint`, `float`, `double` |
| `uint` | `long`, `ulong`, `nuint`, `float`, `double` |
| `long`, `ulong` | `float`, `double` |
| `nint` | `long`, `float`, `double` |
| `nuint` | `ulong`, `float`, `double` |
| `float` | `double` |
| `double` | none |
| `char` | `wchar`, `uchar`, `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `nint`, `nuint`, `float`, `double` |
| `wchar` | `uchar`, `ushort`, `int`, `uint`, `long`, `ulong`, `nint`, `nuint`, `float`, `double` |
| `uchar` | `int`, `uint`, `long`, `ulong`, `nint`, `nuint`, `float`, `double` |
| `achar` | `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `nint`, `nuint`, `float`, `double` |

Principles:

- **Integers.** Signed to unsigned is never implicit, at any width (Q7). A sign
  change at the same width is never implicit. Unsigned to a strictly wider
  signed type is implicit.
- **Floating point.** Every integer converts to `float` and `double`, accepting
  precision loss as C# does (Q11).
- **`nint`/`nuint`.** Treated as at least 32 and at most 64 bits, so the table
  does not depend on the selected target (Q8). The upper bound is what makes
  `nint` to `long` safe.
- **Character types.** No integer converts implicitly to a character type
  (Q9). A character type converts to every wider character type. It converts
  to an integer type that holds its whole logical range (semantics 14: `char`
  `0..0x7F`, `wchar` `0..0xFFFF`, `uchar` `0..0x10FFFF`) and is at least 16
  bits wide. So `char` never converts to `byte` or `sbyte` (Q10), `wchar`
  converts to `ushort` but not `short`, and `uchar` converts to `int`. `achar`
  has the same integer rows as `char` and converts implicitly to no other
  character type, nor they to it (C1).
- **Everything else** needs a cast. Carriers convert in their conversion view,
  as semantics 03 already says.

### 3.3 Literal-shaped expressions and constant folding (rulings 2026-10-29)

Rulings R1 to R4 (6.2), 2026-10-29. The owner ruled R1 and R4. The rest was
proposed on the same day: the owner answered its open choices (R2, R3), asked
for it to be documented in full, and wants `2 + argumentCount + (hasWithin ? 1 : 0)`
to need no suffix. Step 10 must document all of this precisely; nothing here is
in the docs yet.

**Principle.** A target type or an operand type decides how a value is
*converted*, never which type an operation is *computed* in. Camp lowers to C,
and C computes every operation in its promoted type, so the emitted C must
compute what Camp means when written as it is.

**Literal-shaped expressions.** An expression is literal-shaped if it is:

- an unsuffixed integer or floating literal;
- a constant expression built only from unsuffixed literals and operators
  (`256 * 1024 * 1024`, `5 + 45`, `-(-3)`, `0.1 + 0.2`);
- a conditional whose two arms are both literal-shaped; the condition can be
  any `bool` expression (`f ? 1 : 50`, `f ? 1 : (5 + 45)`, `a ? 1 : (b ? 2 : 3)`);
- one of these in parentheses.

Suffixed literals and named constants are never literal-shaped (see below).

**Conversion.** A literal-shaped integer expression converts implicitly to any
integer type, and to `float` and `double`, that holds every value it can
produce. That is the folded value of a constant, or each arm of a conditional,
recursively. A literal-shaped floating expression converts only to `float` and
`double` (C5). This is the *expression conversion* that 4.1 step 3 and 4.2 use,
so it applies:

- to every target in 4.2: declaration, assignment and compound assignment,
  `return`, argument, initializer field and array element;
- to operator operands, through the best common type (4.1): with `uint k`,
  `k < (f ? 1 : 2)`, `k == (f ? 1 : 2)`, `k < 2 * 3` and `(f ? 2 : 3) * k` are
  `uint`, just as `k + 2` is.

With no target and no typed operand, the expression has its natural type. For a
constant that is the type it is folded in; for a conditional it is the best
common type of its arms.

**Folding.** A constant expression is folded in its natural types, as C computes
it: `int`, or `long` once an operand is `long` (an unsuffixed literal beyond
`int`, 3.1), and `double` for floating operands. These steps are errors at the
operation, even when the final target could hold the true result:

- overflow of the type a step is computed in (`uint u = 65536 * 65535;`,
  `int z = 2147483647 + 1;`, `uint mask = 1 << 31;`);
- a shift count that is not smaller than the left operand's width
  (`long y = 1 << 40;`).

Only the final value, or each conditional arm, is range-checked against the
target. Intermediate values may be negative: `uint x = 5 - 10 + 20;` is `15`.

**Named constants (R2).** `inline T NAME = value;` lowers to
`#define NAME ((T)value)`, with the value folded (the bootstrap emits
`#define PAGE ((int)4096)`). Its semantics follow that model: a use of `NAME` is
`(T)value`, an expression of the fixed type `T`, like a suffixed literal. So,
with `inline int PAGE = 4096;`:

- `nuint n = PAGE * 4;` and `byte b = PAGE / 32;` are errors (`int` to `nuint`,
  `int` to `byte`), while `long l = PAGE * 4;` is valid by 3.2;
- an expression with named constants is still a constant expression for
  folding, so `PAGE * 1048576` is an overflow error.

The constant's own initializer is a target like any other, so
`inline uint BUDGET = 256 * 1024 * 1024;` is valid.

**Floating (R3).** These follow the same rules, and C models them directly:

- `float w = 0.1 + 0.2;` and `float h = 0.5 * 3;` are computed in `double` and
  rounded once at the conversion. Lowered as written, C does the same.
- `float c = f ? 1.5 : 2.5;` converts each arm. In C the conditional is
  `double` and converts at the assignment, which gives the same value.
- An operand stays C-like. With `float a`, `a * 0.1` is `double` by 4.1 (both
  `float` and `double` survive, and `float` converts to `double`), as it is in C.
  So `float r = a * 0.1;` is an error; write `0.1f`.

**Lowering to C.** No arithmetic changes type, so C evaluates the emitted
expression to the value Camp computed. C's own conversion at the target keeps
that value, because every value has been range-checked. Lowering may emit the
expression as written; a cast at the conversion point is optional (to keep
`-Wconversion` quiet). The folding errors are exactly the cases where C would
have undefined behaviour.

**Not covered (by design).**

- Arithmetic that is not constant stays in its natural type, even when every
  operand is literal-shaped: `uint z = (f ? 1 : 5) + (g ? 10 : 20);` is `int`
  and an error. The type of an operation decides wrapping, sign, division and
  shift results, and C computes it in `int`. One suffix is enough:
  `(f ? 1u : 5) + (g ? 10 : 20)`, because the second operand then adapts to the
  first.
- `1 << n` with a non-constant `n` is `int`, so `uint m = 1 << (uint)n;` is an
  error, and `1u << n` is the required form (owner ruling R4). `auto m = 1 << n`
  is `int` and `auto m = 1u << n` is `uint`.
- A suffixed literal keeps its fixed type: `byte b = f ? 1u : 33u;` is an error
  (`uint` to `byte`). Write `f ? 1 : 33`.

| Code | Result |
|---|---|
| `uint x = 256 * 1024 * 1024;`, `nuint b = 64 * 1024;`, `ulong c = 1 << 20;` | valid |
| `uint x = f ? 1 : 50;`, `uint x = f ? 1 : (5 + 45);`, `byte b = f ? 1 : 33;` | valid |
| `byte b = f ? 1 : 300;` / `uint x = f ? -1 : 2;` | error at `300` / at `-1` |
| `uint u = 65536 * 65535;`, `uint mask = 1 << 31;` / `long y = 1 << 40;` | error at the operator: overflows `int` / shift count too large for `int` |
| `float w = 0.1 + 0.2;`, `float h = 0.5 * 3;`, `double m = f ? 1 : (0.5 + 1);` | valid; constants computed in `double` |
| `k < (f ? 1 : 2)`, `k == (f ? 1 : 2)`, `(f ? 2 : 3) * k` (`uint k`) | `uint` |
| `2 + argumentCount + (hasWithin ? 1 : 0)` (`uint argumentCount`) | `uint`, with no suffix; needs BUG-429 fixed (the bootstrap already accepts `argumentCount + 2 + (hasWithin ? 1 : 0)`) |
| `uint z = (f ? 1 : 5) + (g ? 10 : 20);` | error: `int` |
| `uint m = 1 << (uint)n;`, `byte b = f ? 1u : 33u;` | error |
| `nuint n = PAGE * 4;` (`inline int PAGE`) | error: `int` to `nuint` |

## 4. Rules — best common type

### 4.1 Algorithm

Input: an ordered list of expressions — the arms of a conditional, the elements
of an array literal, or the lower bounds collected for one type parameter (4.3).

1. Bind each expression without a target. These are **target-only** and give no
   candidate: `null`, `default`, `{…}`, `[]`, an unqualified enum member, and
   (later) a lambda.
2. The **candidates** are the distinct natural types of the other expressions.
   Literals give their natural type (3.1). Camp has no nested arrays: an array
   literal nested in an array literal is a pointer to C-style storage of its
   own elements, so it gives `E*`, where `E` is its elements' best common type.
3. A candidate **survives** if *every* expression in the list, target-only ones
   included, converts implicitly to it. This is expression conversion, so
   an unsuffixed literal, or any literal-shaped expression (3.3), converts to
   any candidate whose range holds every value it can produce, `null`
   to any pointer (never to an optional: language 04 reserves `default` for the
   empty optional), `default` to any candidate, and an unqualified member to
   its enum.
4. The result is the survivor to which every other survivor converts implicitly.
   It is an error if there is no survivor.

Diagnostics (Q14):

- **No survivor.** Report at the first expression, in source order, that does
  not convert to the widest candidate, naming both types. The widest candidate
  is the one to which the most other candidates convert; a tie goes to the
  earlier one. For example, `[1, 2L, true]` reports at `true` (`bool`, `long`),
  and `c ? u : i` reports at `i` (`int`, `uint`).
- **No candidates at all.** For example `c ? null : null` and `[]`: the
  construct has no type. Under `auto` this is CAMP3202 at the initializer
  (5.1). In generic inference it is the located pair from 4.3.

Consequences:

- The result does not depend on operand order.
- The result is always one of the candidate types. Sibling classes do not
  join to their base, `int` and `uint` have no common type, and `c ? null : null`
  has none.
- `int*` with `const int*` gives `const int*`, because only that survives. The
  semantics 04 rule stays as a refinement: a `dependent const` candidate is
  replaced by ordinary `const` before algorithm step 3 when no target supplies the
  dependency.
- `Derived*` with `Base*` gives `Base*`; `int` with `null` has no survivor;
  `int*` with `null` gives `int*`; `int?` with `null` has no survivor, while
  `int?` with `default` gives `int?` and `int` with `default` gives `int`.
- Lifetimes (ruling L): once a common pointer type is found, the lifetime
  annotations of every candidate must match it exactly. A `scoped` candidate
  never joins an `escaped` one; the source adds an explicit lifetime cast
  (`(escaped)p`, `(scoped)q`) to make them agree. The same holds for the exact
  and lower bounds of generic inference (4.3).

| Expression | Result |
|---|---|
| `[1, 2L]`, `c ? i : l` | `long[]`, `long` |
| `[1, 2.5]`, `c ? 1 : 2.5` | `double[]`, `double` |
| `[u, 2]`, `[2, u]`, `c ? u : 0` | `uint[]`, `uint[]`, `uint` |
| `[b, 300]`, `[b, 1]` (byte `b`) | `int[]` (300 does not fit `byte`), `int[]` (`byte` converts to `int`) |
| `c ? u : i`, `[i, u]` | error |
| `[[1, 2], [3]]` | `int*[]` (Q20) |
| `[[1, 2], [3L]]` | error: `int*` and `long*` have no common type |
| `c ? scopedP : escapedP` | error: lifetimes differ (ruling L) |
| `c ? Kind.A : B` | `Kind` |
| `c ? A : B` (unqualified, no target) | error: qualify one arm |

### 4.2 Targets come first

When a target type exists (declaration, assignment, `return`, an argument whose
parameter type is known, an element of a targeted array), each arm or element
converts to the target on its own and the best common type is never computed.
Golden 10-1-15 already rules this for arms. So `long r = c ? i : l;`,
`float[] f = [1, 2.5];`, `Kind k = c ? A : B;` and `Kind[] ks = [A, B];` are
valid. The best common type applies only where nothing supplies a target:
`auto`, operator operands, receivers, and generic lower bounds.

### 4.3 Generic type argument inference

1. Explicit type arguments fix their parameters (leading ones when partial).
2. Match each parameter type against its argument:
   - a top-level `T` in an input slot (`in T`, a by-value `T` of an
     integer-represented `T`) adds the argument *expression* as a **lower bound**;
   - `T` nested anywhere else (`T*`, `T[]`, `T?`, `Box<T>*`, `T**`) or in an
     `out T` slot adds an **exact bound** taken from the argument's type.
     Qualifiers the conversion is allowed to add are stripped first, so `int*`
     against `const T*` and `int[]` against `const T[]` give `T = int`;
   - callable parameters give no bound. Nor does matching a class against the
     base construction it derives from (`Derived*` against `Base<T>*`), or
     against an interface it implements (`Reader<T>*`) (Q15). Top-level lower
     bounds still join a derived class with its base (`two(derived, base)`
     below). Callable newtypes keep the semantics 06 carrier-slot rule.
3. Fix each parameter. If it has exact bounds, they must all be identical, and
   that type must also be a survivor of its lower bounds (each lower bound
   converts to it). Otherwise, if it has lower bounds, it is their best common
   type. With no bounds at all it cannot be inferred.
4. Substitute, then check applicability as today (every argument converts).
   Overload resolution sees an inference failure as "not applicable".

| Call (`two<T>(in T a, in T b)`) | `T` |
|---|---|
| `two(l, i)`, `two(i, l)`, `two(2, l)` | `long` |
| `two(u, 2)` | `uint` |
| `two(i, u)` | error |
| `two(p, cp)` | `const int*` |
| `two(derived, base)` | `Base*` |
| `two(p, null)` | `int*` |
| `two(null, null)`, `tn(default)` | error |
| `tn(c ? 1 : 2L)` | `long` |

Diagnostics: report "type arguments for 'f<T>' cannot be inferred" at the
called name, plus an error at the first argument that blocks inference, naming
the conflicting types (Q14). This is the bootstrap's located pair.

## 5. Rules — `auto` and enum members

### 5.1 `auto`

`auto` takes the natural type (3.1, 4.1) of its initializer. The existing
semantics 14 rules stay. Additions:

- A void initializer is CAMP3202 at the initializer (docs already require it;
  beta misses it).
- `(null)`, `c ? null : null` and `[]` report CAMP3202 at the initializer,
  never "unsupported type".
- `catch auto e` binds `e` to the error type (Q19).
- `auto` takes no modifiers (Q18): `const auto x = 5;` is an error, and so is
  any other modifier on `auto`. A const local is written by casting the
  initializer to the const type. Beta accepts `const auto` today; the bootstrap
  rejects it as "Unknown type 'auto'".
- A failed operand keeps only its own diagnostic; no extra inference error
  follows it (semantics 14 already says this; the bootstrap cascades).

### 5.2 Enum members

An unqualified identifier that ordinary lookup does not resolve is looked up as
a member of the target's enum when the target type is an enum, an optional
or carrier of an enum, or the element type of an enum array (Q17). The
target is any target from 4.2, both sides of `==`/`!=`, a `switch` label
(the subject's type), a default argument, a named or constructor argument, and
the arms and elements of targeted conditionals and array literals. During
overload resolution each candidate's parameter type is the target, so a member
that names a value in one candidate's enum only selects that candidate, and one
present in several is ambiguous. In an untargeted conditional or array literal,
an enum candidate acts as the target for the unqualified members beside it
(4.1 step 3), so `c ? Kind.A : B` works. Without any target or enum candidate
there is no lookup: `auto x = A`, `(Kind)A`, `int == A` and untargeted
`c ? A : B` are errors that ask for qualification. The bootstrap prefers the
enum member over a same-named local, parameter or function; that is bug B11.

## 6. Owner rulings (2026-10-28)

Every recommendation below was accepted except Q18 and Q20, whose rulings
replace the recommendation. The owner also added ruling L (lifetimes).

| # | Question | Ruling |
|---|---|---|
| Q1 | An unsuffixed literal above `long.MAX`: error, or `ulong` as in C#? | error that suggests `ul` |
| Q2 | Hexadecimal literals: same table, so `0xFFFFFFFF` is `long`? (C#: `uint`) | same table as decimal |
| Q3 | Suffix spelling: case, and `lu` as well as `ul`? | case-insensitive; accept both orders |
| Q4 | `f`/`d` on digits without a `.` (`1f`, `2d`)? | allowed on decimal digits; never on hexadecimal |
| Q5 | Does a suffix fix the type against a target (`byte b = 5u;` an error)? | yes |
| Q6 | `-5u`: an error, or `long` as in C#? | error |
| Q7 | Signed to unsigned never implicit; unsigned to strictly wider signed implicit? | yes (C#) |
| Q8 | `nint`/`nuint` width for conversion rules: assume at least 32 bits (as both compilers do for `int` to `nint` today), or treat them as target-defined and explicit? | at least 32 bits |
| Q9 | Character types: the 3.2 rows; no integer converts implicitly to a character type | yes |
| Q10 | `byte b = 'A';` | error (bootstrap already rejects) |
| Q11 | Integer to `float`/`double` implicit despite precision loss | yes (C#) |
| Q12 | The best common type uses expression conversion (literals adapt) for arrays and conditionals alike; C# uses type conversion for arrays, so `new[] {1u, 2}` fails there | expression conversion everywhere |
| Q13 | Accept that 3.2 tightens existing code: the bootstrap today allows same-width and signed-to-unsigned conversions, so beta and std sources may need casts | yes; step 2 sweeps for them |
| Q14 | No-common-type diagnostic: one error at the construct naming the two types, or one at the first expression that does not convert? Wording? | at the first expression that does not convert to the widest candidate, naming both types |
| Q15 | Inference through derived-to-base and interface implementation: keep out of scope? | yes, keep rejecting with a located diagnostic |
| Q16 | Nested positions give exact bounds (no inference through pointer covariance) | yes |
| Q17 | When ordinary lookup finds a local or global named like an enum member, which wins? | ordinary lookup (the bootstrap does the opposite: B11) |
| Q18 | `const auto x = 5;` valid? | **invalid**: `auto` takes no modifiers; for a const value, cast the initializer to the const type |
| Q19 | `catch auto e` valid? | yes (bootstrap accepts) |
| Q20 | Type of `[[1, 2], [3]]`? | **`int*[]`**: Camp has no nested arrays; an array literal nested in an array literal is a pointer to C-style `int` storage |
| L | Lifetimes in a pointer common type | once a common pointer type is found, the lifetime annotations of every candidate must match exactly; `scoped` and `escaped` never mix, and an explicit lifetime cast is the workaround |

### 6.1 Clarifications (C1 to C5 accepted 2026-10-28)

| # | Point | Ruling |
|---|---|---|
| C1 | `achar` is missing from the 3.2 table. Its logical range equals `char`'s (`0..0x7F`), but it is a different encoding | same integer rows as `char`; no implicit conversion between `achar` and the other character types |
| C2 | `nint` to `long` (in the accepted table) also needs `nint` to be at most 64 bits; Q8 only said at least 32 | at most 64 bits, as 3.2 now states |
| C3 | The Q14 "widest candidate" needed a definition when candidates are unrelated (`int`, `uint`) | the one most other candidates convert to; ties go to the earlier one (4.1) |
| C4 | Both compilers accept `char`, `wchar` and `achar` to `float` and `double`; the 3.2 rows for the character types omitted them (C# allows them) | accepted: the `char`, `wchar`, `uchar` and `achar` rows of 3.2 include `float` and `double` |
| C5 | The bootstrap accepts a floating literal for an integer target (`int h = 1.5;` holds `1`). 3.1 says an unsuffixed floating literal takes only a `float` or `double` target | accepted: reject it; filed as BUG-427 |

### 6.2 Rulings (2026-10-29)

| # | Point | Ruling |
|---|---|---|
| R1 | Should `uint x = 256 * 1024 * 1024;` need a cast? | no: numeric literals are target-typed, and an `int` or `long` natural type applies only where no target is known (`auto`, a generic); a literal or constant literal expression for a known storage type needs no cast. The conditional and operand cases, the folding rules and the exclusions in 3.3 were proposed the same day; the owner answered their open choices (R2, R3) and asked for them to be documented |
| R2 | Named `inline` constants | they lower to `#define`, and their semantics derive from that model: a use is `(T)value` with fixed type `T` (3.3) |
| R3 | Floating literal-shaped expressions | the same rules, as long as they model straightforwardly in C (3.3) |
| R4 | `1 << (uint)n` assigned to `uint` | correct to reject: it is `int`; `1u << n` is the right requirement; `auto` takes `int` or `uint` from the suffix |
| R5 | Configuration flags outside `requires` and `configured(...)` | never visible as names; a flag named like an enum member must not hide it (BUG-433) |
| R6 | `(unscoped(this))p` stored in a field, rejected since the BUG-425 fix | left as it is for now; dropping the cast is enough (owner may revisit) |

## 7. Steps

Each step is a ticket (created through tix with the owner's approval, tagged
`beta`, `camp`). Approving this plan approves the golden list in section 8.
Bugs are filed one at a time in `dev/tests/OutstandingBugs.md`. The docs are
updated last, so each bug cites the owner ruling in section 6 of this file as
its rule. The bug fixer does not edit the docs for these bugs; step 10 does
that once for the whole plan.

| Step | Work | Depends on |
|---|---|---|
| 1 | Owner rulings on section 6; revise sections 3 to 5 (done 2026-10-28) | — |
| 2 | Bootstrap: file the bugs in 7.1 (done). Sweep (done 2026-10-29): beta rebuilt with the fixed bootstrap; the casts, literal suffixes and renames it needed are in the beta sources; std needed none from beta | 1 |
| 3 | Beta: literal types and suffixes (3.1); absorbs ticket 4d5f (done 2026-10-29: goldens 03-1-25 to 03-1-27) | 2 (B1, B2, B3, B12) |
| 4 | Beta: implicit numeric table (3.2) (done 2026-10-29: goldens 10-1-17 and 10-1-18). Beta follows the ruled table for all 256 pairs; the table is the one `semanticPrimitiveConvertsImplicitly` function, and arithmetic operand typing keeps its old width rule until step 7. A range expression and a `^n` are `nuint` values whatever integer their bounds are, so the language converts them and the table does not apply; property resolution gains the integer-adaptation retry that calls have | 2 (B4, B21, B22, sweep) |
| 5 | Beta: expected-type plumbing in the body binder, so a target reaches conditional arms, array elements and initializer lists (4.2). This is the structural change behind steps 6 and 7; ticket 5fd2 recorded its absence. Also literal-shaped expressions for targets, constant folding in natural types with its overflow and shift errors, and named constants as `(T)value` (3.3) (done 2026-10-29: goldens 03-1-28 and 04-1-39). See 7.2 for how it is built | 3, 4, 2 (B19, B20) |
| 6 | Beta: enum member target typing (5.2) (done 2026-10-29: goldens 03-3-03 and 03-3-05; 7.3 says what it built and what the bootstrap leaves out) | 5, 2 (B11) |
| 7 | Beta: best common type for untargeted conditionals and array literals (4.1), operator operands in either order, literal-shaped operands (3.3), nested literals as `E*`, the lifetime match (done 2026-10-29: goldens 03-1-29, 03-1-30, 04-1-40, 04-1-41 and the operand rows of 03-1-32 and 03-1-33; 7.4 says what it built and what is left out) | 5, 2 (B5, B10, B14, B15, B19) |
| 8 | Beta: generic inference with bounds and the best common type, located diagnostics, `const T*`, the silent `string` to `const T[]` acceptance (4.3) (done 2026-10-30: goldens 13-1-56 to 13-1-58; 7.5 says what it built and where it follows the bootstrap rather than the wording of 4.3) | 7, 2 (B6, B9) |
| 9 | Beta: `auto` diagnostics, `catch auto`, and rejecting modifiers on `auto` (5.1) (done 2026-10-30: goldens 03-1-31 and 19-1-29; 7.6 says what it built and what the bootstrap leaves out) | 7, 2 (B7) |
| 10 | Docs (dev), last: semantics 03 adds "Implicit Numeric Conversions" (3.2); semantics 14 adds "Numeric Literal Types" (3.1, folding in Integer Literal Target Ranges), "Best Common Type" (4.1, 4.2), adds "Constant Expressions and Literal-Shaped Expressions" (3.3: the principle that a target never changes the type an operation is computed in, the definition, conversion to targets and operands, folding in natural types, the overflow and shift errors, named constants as `(T)value`, floating, the exclusions, and the 3.3 table); extends Local Type Inference (5.1) and generalises Enum Comparisons into "Enum Member Target Typing" (5.2); semantics 04 Common Type Inference points at Best Common Type and keeps the `dependent const` refinement; semantics 06 adds "Type Argument Inference" (4.3); semantics 12 states that emitted C arithmetic is as written, with the conversion at the target (3.3); language 04 and 18 gain the suffix table, and 18 the literal-shaped rule with `1u << n` and `uint mask = 1u << 31`; language 11 describes an inline constant as `(T)value` with an example of what does and does not convert (3.3, R2); language 11 and 13 get short examples | 2 to 9 (done 2026-10-30: 7.7) |

Every step from 3 to 9 also re-runs the existing goldens it can affect
(03-1-01, 03-1-02, 03-1-09, 03-1-17, 10-1-01, 10-1-02, 10-1-15, 13-1-01) and
its new goldens. Runs stay targeted; ask before a full sweep.

### 7.1 Bootstrap bugs (step 2)

Each row is filed as its own `OutstandingBugs.md` entry; the BUG number is
filled in when it is filed. Wording follows the owner rulings in section 6.

| # | Bug | Rule | Filed as |
|---|---|---|---|
| B1 | An unsuffixed integer literal beyond `int` truncates under `auto` and in untargeted arithmetic (`2147483648`, `5000000000`, `0xFFFFFFFF`, `1 + 5000000000`, even `9223372036854775808`) | 3.1 | BUG-416 |
| B2 | Integer and floating suffixes are ignored when no target applies (`auto a = 5u;`, `5L`, `5UL`, `1.5f`) | 3.1 | BUG-417 |
| B3 | The `d` suffix, and `f` or `d` after digits with no `.` (`2.5d`, `1f`, `2d`), reach the C compiler unrecognised | 3.1 | BUG-418 |
| B4 | The implicit numeric table is too permissive: signed to unsigned and unsigned to signed at any width (`int` to `uint`, `ulong`, `nuint`; `sbyte`/`short` to wider unsigned types; `byte` to `sbyte`; `uint` to `int`; `ushort` to `short`), `uint` to `nint`, `nint` to `nuint`, `wchar` to `short`/`char`, and `sbyte`/`byte`/`short`/`ushort` to `char`/`wchar` | 3.2 | BUG-419 |
| B5 | Untargeted conditional and array-literal joins depend on operand order and can change a value silently (`c ? u : 0` is `int`, `c ? 0 : u` is `uint`; `[u, 2]` and `[2, u]`) | 4.1 | BUG-420 |
| B6 | Generic inference: the first argument fixes `T` (`two(i, l)` and `two(2, l)` rejected, `two(l, i)` accepted) | 4.3 | BUG-421 |
| B7 | `auto a = [];` emits invalid C instead of reporting that the initializer supplies no type | 5.1 | BUG-422 |
| B8 | `int? o = null;` is accepted and emits invalid C; `null` has no conversion to an optional | language 04 | BUG-423 |
| B9 | `tn(default)` infers a bogus `#TARGET` type instead of failing inference | 4.3 | BUG-424 |
| B10 | A conditional, array literal or generic inference accepts pointer candidates with different lifetimes (`scoped` with `escaped`) | ruling L | BUG-425 |
| B11 | An enum member named by the target type wins over a same-named local, parameter or function | Q17 | BUG-426 |
| B12 | A floating literal is accepted for an integer target and truncated (`int h = 1.5;`, `take(6.5)`, `return 2.75;`) | 3.1, C5 | BUG-427 |
| B13 | Found by the sweep: a static field is visible by its bare name outside its type, so it hides a target-typed enum member (`case INVALID` met `TimeSpan.INVALID`) | Q17 | BUG-428 |
| B14 | Found by the sweep: an unsuffixed literal on the left of arithmetic with a `uint` operand is typed `int` (`4 + u`) while `u + 4` is `uint`; the value changes sign silently | 4.1 | BUG-429 |
| B15 | Found by the sweep: a `byte`, `ushort` or `short` left operand with a `uint` right operand is typed `int` (`b * u`), `short` with `uint` is accepted | 4.1 | BUG-430 |
| B16 | Found by the sweep, outside the inference rules: `out default` is accepted as an argument and emits invalid C; the documented discard is `_` | language 06 | BUG-431 |
| B17 | Found in step 3: a malformed numeric suffix (`5uu`, `1.5u`, `5lul`, `1.5l`, `1.5fd`) is accepted or reaches the C compiler | 3.1 | BUG-432 |
| B18 | A built-in configuration flag name (`X64`, `MACOS`, `POSIX`) hides a same-named target enum member, so `return X64;` is rejected; the beta source qualifies it | 6 | BUG-433 |
| B19 | A literal-shaped expression (3.3) does not take its target or operand type: constant expressions for a `uint`, `nuint` or `ulong` target (`256 * 1024 * 1024`), a constant arm (`f ? 1 : (5 + 45)`), comparisons (`k < (f ? 1 : 2)`, `k < 2 * 3`), a literal-shaped left operand (`(f ? 2 : 3) * k`), floating constants (`float w = 0.1 + 0.2;`). Revised from its first filing with owner permission | 3.3, R1 | BUG-434 |
| B20 | Overflow in an integer constant expression is not diagnosed and emits C undefined behaviour (`65536 * 65536`, `2147483647 + 1`, `1 << 40`, `PAGE * 1048576`) | 3.3 | BUG-435 |
| B21 | Found in step 4: a `uchar` does not convert implicitly to `int` or `nint`, as if it were an unsigned 32-bit integer; its range `0..0x10FFFF` fits both | 3.2 | BUG-436 |
| B22 | Found in step 4: `achar` converts implicitly to and from `char`, `wchar` and `uchar` (`char` to `achar`, and `achar` to `char`, `wchar`, `uchar`) | 3.2, C1 | BUG-437 |
| B23 | Found while reverting the sweep: an unsigned operand that is `const` and narrower than the other operand has no common type (`u + bytes[i]` with `const byte[] bytes`), while the unqualified `byte` gives `uint`; the signed case is accepted. Beta carries a cast in `readSourceUtf16` (`camp_source_providers.camp`) until it is fixed; remove it then | 4.1 | BUG-438 |
| B24 | Found in step 7: a conditional that mixes a payload and an optional, or an optional and `default`, is always specified (`int? e = c ? i : o;`, `auto a = c ? o : default;`) | 4.1 | BUG-439 |
| B25 | Found in step 8: the arguments of a generic call are not converted to the inferred common type; the second is converted to the first's type and the first is passed as it is (`second(i, l)` reads garbage, `two(b, 300)` passes 44) | 4.3 | BUG-440 |
| B26 | Found in step 8, outside the inference rules: `return c ? a : b;` of two `in T` parameters emits invalid C | 4.3 | BUG-441 |
| B27 | Found in step 8: `null` first beside a pointer for one generic parameter (`two(null, p)`) emits an undeclared `_NULL` type | 4.3 | BUG-442 |
| B28 | Found in step 8: a generic parameter that only `null` supplies (`one(null)`, `two(null, null)`, `pair(1, null)`) is inferred as `#NULL` and fails in the native compiler; plan 4.3 says it fails inference | 4.3 | BUG-443 |
| B29 | Found in step 9: an `auto` local initialized with an array literal of only `null` (`[null]`, `[null, null]`, `[null, default]`, `c ? [null] : [null]`) emits invalid C (`_NULL`) instead of reporting that the initializer supplies no type | 5.1 | BUG-444 |
| B30 | Found in step 9: an `auto` local initialized with an array literal of only `default` (`[default]`, `[default, default]`) is accepted with the internal type `#TARGET[]` | 5.1 | BUG-445 |
| B31 | Found in step 9: `auto a = [[]];` stops code generation with "C emission does not yet support expression node ArrayExpression" instead of reporting that the initializer supplies no type | 5.1 | BUG-446 |
| B32 | Found in step 10: an unqualified enum member beside a qualified one in an untargeted conditional or array literal (`auto k = c ? Kind.A : B;`, `[Kind.A, B]`) is reported as an unresolved name | 5.2, 4.1 | BUG-447 |
| B33 | Found in step 10: a generic argument in an `out` slot does not take part in inferring the parameter it shares with an `in` argument (`exchange(small, out wide)` is `int`) | 4.3 | BUG-448 |

Sweep notes, 2026-10-29. The sources needed these kinds of change, none of
them a beta compiler change: casts on `int` constant expressions assigned to
`uint`, `nuint` or `ulong` (`(nuint)(1024 * 1024)`); `u` suffixes for shifts and
conditionals feeding `uint` (`1u << n`, `c ? 1u : 0u`); literal-last operand
order where BUG-429 or BUG-430 applies; renamed inner locals that shadowed an
outer local or parameter (the BUG-415 rule); qualified enum members where
BUG-428 hides them; `out _` for `out default` (BUG-431); and dropping a
`(unscoped(this))` cast on an escaped-class pointer stored in a field, which the
BUG-425 fix now rejects. The owner answered the two questions it raised (R5, R6).
The legacy Waystone modules
(`wstn-wirs`, `wstn-c99`, `wstn-aot` and the tools that reference them) already
failed on lifetime errors before these fixes and were left alone.

Sweep follow-ups, done 2026-10-29 once BUG-428 to BUG-437 were fixed and beta built
with that bootstrap: the redundant casts on constant expressions (`CAMP_CLI_DEFAULT_BUDGET`,
`MIB`, the lexer and parser limits, `INCREMENTAL_MIB`, the `smallDirect` family, the
`(nuint)(24 + n)` offsets, `size` in `wstn_target_catalog.camp`, the
`(uint)(64 * WIR_CONDITION_RECORD_SIZE)` products), the literal-first operand orders,
`exactOnly ? 1 : 2`, and the qualified enum members hidden by BUG-428 or BUG-433
(`INVALID`, `ZERO`, `X64`) are back to their plain forms. Kept on purpose: `1u << n` (R4),
the `? 0u : 1u` sums in `camp_metadata_semantic_validate.camp` (run-time arithmetic, 3.3),
the `(nuint)(...)` around the run-time call in `std_path.camp`, `out _` (the documented
discard), the renamed shadowing locals (BUG-415), the dropped `unscoped(this)` casts
(BUG-425), and new casts that BUG-429 to BUG-430 now make necessary: `1u << index` in
`availabilityEvaluateFormula`, `~2047u` and `~255u` masks in
`camp_metadata_semantic_validate.camp`.

Known gaps found in step 4, not fixed by it. An `int` variable passed as the
index of a property indexer (`s.Item[i]` with `@index nuint`) or as a bound of
a `@range` property argument (`box.Slice[a..b]`) is accepted by beta; the
bootstrap rejects both ("Argument cannot convert", and "Cannot compare 'int'
and 'nuint'" at the bound). Beta accepted both before step 4 too. A literal is
accepted by both. Calls (`s.getItem(i)`, `row.slice(a..b)`) report at the same
position in both compilers.

Probed and *not* bugs, 2026-10-28: `[[1, 2], [3]]` is already `int*[]` in the
bootstrap (`typenameof` prints `IntArray` for it; length and indexing are
right); an `auto` local holding a bound method reference calls correctly (the
garbage value in an early probe came from an uninitialised field); `const auto`
is rejected as "Unknown type 'auto'"; and the extra errors after a failed
`auto` initializer are ordinary cascades.

### 7.2 What step 5 built

- **Folding.** `camp_constant_fold.camp` folds a constant expression from the syntax tree
  in its natural type: unsuffixed literals (`int`, or `long` beyond `int`), signs and `~`,
  parentheses, binary operators by precedence, casts to `int`, `uint`, `long` and `ulong`,
  and named constants (typed `T`, as `(T)value`). `uint` and `ulong` wrap, as C does;
  `int` and `long` overflow, a shift count outside the left operand's width, and
  `INT_MIN / -1` are errors at the operator, once per operation (an operation that failed
  gives no value, so nothing follows from it). A division or remainder by zero is not
  folded and not reported, as in the bootstrap. A character, a narrow cast and a floating
  value are not folded.
- **Literal-shaped.** Only a value built from unsuffixed literals counts; it converts to an
  integer type that holds its value and to `float` and `double`, and a value outside the
  type is `INTEGER_CONSTANT_OUT_OF_RANGE`, at the operator that ends the evaluation. A
  floating one converts to `float` and `double` only. Lowering emits the expression as
  written and converts the value at the target.
- **Position.** A conversion that fails for a binary expression is reported at its last
  operator in precedence order (the bootstrap's position), a parenthesized one at the
  parenthesis, a conditional at the failing arm.
- **Targets.** A conditional converts each arm to a numeric target and has that type
  (parentheses around it are transparent); an array literal assigned to an array is
  checked element by element, as it is in a declaration; an array literal for `T*[]`
  converts each nested literal to `T*` as the storage of its elements (lowered like a string
  literal). The old rule that all literals of an array agree now applies only to an array
  literal that no target reached (`auto`), until step 7 replaces it.
- **Found, not fixed.** `1 + 2u` is `int` in beta (arithmetic operand typing is step 7's);
  `auto a = [1, 2.5]` is an error in beta and `double[]` in the bootstrap (step 7); a
  conditional followed by `, next` in an argument list, array literal or brace initializer
  reads `, next` as part of its false arm in both compilers, so it needs parentheses; where a
  bool operand is rejected beta reports a conversion error beside the operator error, the
  bootstrap one error.

### 7.3 What step 6 built

- **One lookup, in the expression binder.** `camp_enum_target.camp`: when `describeSemanticExpression`
  binds a bare name that ordinary lookup (locals, fields, declarations) does not resolve, it
  looks the name up in the enum its context asks for. Because the answer is part of the bound
  expression, the validators, the executable binder and the parents of the name all see an
  enum value (`referencedSymbol` the member, `type` the enum, `constant`) and nothing else needed
  to change. Ordinary lookup comes first, so a local or parameter with the member's name keeps it.
- **The context** is read from the syntax around the name (`expressionNodeTarget`): a declaration
  type (not `auto`), the left side of an assignment, the result type of `return` and of an
  expression body, the element type of a targeted array literal, the field of a brace
  initializer item (positional or designated), the parameter an argument fills (named or
  positional, a callee or a constructor), the subject of a `switch`, the other operand of
  a comparison, the target of a bitwise expression (`READ | WRITE`), and through parentheses,
  `finally`, conditional arms and a sign or `~`. The target may be the enum, an optional of it or a
  carrier of it (`semanticTargetEnum`).
- **No recursion.** The type of a neighbouring operand is read with the lookup off (`targetLookupOff`
  on a copy of the body), so two names that wait for each other end the search. An argument is
  tried against each enum that has the member (`trialSyntax`, `trialType` on a copy of the
  body): the call is bound with the name given that enum, and the member belongs to the enum
  whose parameter the selected callee exposes.
- **Default arguments and variable initializers.** A default argument that names an enum member
  (plain or qualified) lowers to the member's constant, and a top-level variable initializer may
  name one (`Kind current = DEVICE;`). A static field of a type may not, in either compiler.
- **Enum candidate beside an unqualified member.** The bootstrap rejected `auto k = c ? Kind.A : B;`
  (4.1 step 3) until BUG-447 was fixed; beta accepts it since 7.8.
  Camp has no overloading by parameter type (`Duplicate symbol name`), so the "ambiguous
  overloads" row of the 03-3-03 plan cannot exist. Where the bootstrap and beta report a
  generic call whose argument is an unresolved name (`tn(DEVICE)`), the position differs; that
  is step 8.

### 7.4 What step 7 built

- **One best common type, in the expression binder.** `camp_common_type.camp`
  (`expressionBestCommonType`) mirrors the bootstrap's `BestExpressionType`: `null`, `default`, a brace
  list and an empty `[]` offer no candidate; the candidates are the distinct natural types of the
  other expressions; a candidate survives when every expression converts to it implicitly (or is a
  literal-shaped integer whose values fit); the result is the first survivor that every survivor
  converts to. `describeSemanticExpression` uses it for `ARRAY_EXPRESSION` and
  `CONDITIONAL_EXPRESSION`, so `auto`, arguments and every untargeted use see one type. A nested
  array literal inside an array literal is `E*`. An operand that is already an error leaves the
  join silently untyped.
- **Targets still come first.** Nodes validated against a target are recorded
  (`bodyMarkTargetedArray`); an `auto` initializer is never recorded (`bodyInAutoInitializer`).
  `validateSemanticUntargetedArrays` reports `NO_COMMON_TYPE` for the rest, at the operand the
  bootstrap names: the first expression the widest candidate does not accept, widest meaning the
  bootstrap's `NumericRank` (non-numbers lowest, a tie to the earlier). This differs from the wording
  of Q14 but is what the bootstrap reports, and the position is what the goldens check.
- **Operator operands.** `camp_binary_type.camp` (`semanticBinaryPairType`) types a numeric pair as
  the bootstrap's `UsualArithmeticConversion`: left to right, then right to left, each followed by
  promotion, then both promoted; no conversion is `NO_COMMON_TYPE` at the operator. Shifts keep the
  promoted left type; comparisons do not promote. A literal-shaped integer operand takes the other
  operand's integer type when its value fits (`1 + 2u` is `uint`, `-1 + 2u` has no common type);
  characters do not adapt, and a conditional of literal arms counts by the minimum and maximum of
  its arms (`SemanticFoldedValue.alternative`). The binder, the validator and the lowering share
  the one function, and the binary tree is walked precedence-climbing so the fold of a
  subexpression is known at its parent. Folding works without a body (`SemanticFoldScope`).
- **Lifetimes (ruling L).** `lifetimeCheckCommonPointers` requires the pointer arms or elements of
  an untargeted join to share one of `SCOPED`, `UNSCOPED`, `ESCAPED`, skipping `NONE`, `UNKNOWN`,
  `null` and `default`, and reports `LIFETIME_COMMON_MISMATCH` at the first that differs.
- **Lowering.** Conditional arms convert to the result type when it is numeric or a pointer; a
  `default` arm takes the result type as its context.
- **Left out.**
  - The enum candidate in an untargeted join (`c ? Kind.A : B`): done once BUG-447 was fixed (7.8).
  - `auto` diagnostics for `[]`, `[null]`, `c ? null : null`, `c ? default : default` (step 9, done: 7.6).
  - Beta accepts `null` beside an optional (`c ? oi : null`, `[oi, null]`) where the bootstrap
    rejects it; `[[b, d], [d]]` (`Base**` with `Derived**`) is accepted by the bootstrap and
    rejected by beta.
  - Bootstrap emission bugs the goldens avoid: a conditional that mixes a payload and an optional
    emits `specified = true` on the false path (BUG-439, fixed: 03-1-29 has the rows), a struct `default` arm, arrays of
    optionals, `[null, null]` and `[[1, 2], []]`.

### 7.5 What step 8 built

- **The bootstrap's algorithm, not the wording of 4.3.** The bootstrap infers in two passes, and beta
  does the same. A generic parameter that two or more arguments supply at the top level (`in T a,
  in T b`, not `out`, not named by an explicit type argument) is the best common type of those
  arguments (4.1: `semanticCommonArgumentType`, sharing `semanticCommonSurvivor` and
  `semanticCommonWidest` with the conditional and array code). A literal-shaped argument adapts, as
  it does in a conditional, because the call keeps the folded value of each argument
  (`SemanticArgumentFolds`, carried through the named-argument arrangement). Every other position,
  nested or alone, is matched structurally and the first argument that supplies a parameter fixes
  it. A later argument that disagrees is not an inference error: it fails the conversion to the
  substituted parameter and is reported at that argument. So `exact(p, lp)` with `T*` is an error at
  `lp`, and `two(i, u)` is an error at the name only.
- **Where 4.3 and the bootstrap differ.** 4.3 describes exact bounds joined with lower bounds, and
  an `out T` exact bound. The bootstrap has neither: `mixo(i, out l)` for `(in T a, out T b)` gives
  `T` as `int` and accepts, where 4.3 would give `long`. An `out` argument is checked the other
  way (the parameter's value converts to the argument: `receive(l, out i)` is an error at `i`). Beta
  follows the bootstrap; no golden depends on the difference. `T?` cannot be a parameter at all
  (the bootstrap rejects an optional payload as a type parameter), so no row covers it.
- **Qualifiers.** A parameter qualifier the argument lacks is dropped before matching, so `int*`
  and `int[]` give `T` as `int` for `const T*` and `const T[]`.
- **Located diagnostics.** `validateSemanticGenericInference` runs the same inference leniently over
  a named generic call that did not resolve (`evaluateSemanticOverloadCandidate` with a
  `SemanticGenericDiagnosis`), and `validateSemanticGenericArgument` reports from it:
  `GENERIC_INFERENCE_FAILED` at the called name when a parameter has no type or its arguments have
  no common type, and an argument conversion error at each argument that does not convert to its
  parameter, leaving out the arguments of a parameter whose arguments have no common type. A
  parameter nothing supplies (`default`, a brace list, `[]`, a `string` for `const T[]`, a derived
  class for `Base<T>*`, an implementer for `Reader<T>*`) gives the name error, and the argument
  error too where the argument has a type.
- **Lifetimes.** `lifetimeCheckGenericArguments` applies ruling L to the pointer arguments of one
  top-level parameter: the first that differs is `LIFETIME_COMMON_MISMATCH`.
- **Left out.** Method, constructor and receiver generic calls take the new inference but still fail
  without a located diagnostic when it fails; the located pair is for named calls. `T?` and the
  null-to-optional rule (`two(oi, null)`, step 7's gap) are not done. The rows for the values a call
  receives (the arguments converted to the inferred type, BUG-440), for `two(null, p)` (BUG-442) and
  for `one(null)`, `two(null, null)` and `pair(1, null)` (BUG-443) are in 13-1-56 and 13-1-58 now that
  those bugs are fixed: beta accepts the first and reports the others at the name, as 4.3 says.

### 7.6 What step 9 built

- **`auto` with nothing to take.** `bodyExpressionSuppliesNoType` extends the target-only test of 4.1
  (`expressionIsTargetOnly`) to a whole initializer: `null`, `default`, a brace list, `[]`, and a
  conditional or array literal whose operands all supply none, through any number of parentheses.
  Such an initializer is `AUTO_TYPE_NOT_INFERRED` at the initializer, never "unsupported type" and
  never an unlocated failure; a missing initializer is still reported at `auto`. A void initializer
  is reported the same way, at the call suffix for a call (the bootstrap reports at the `(`) and at
  the start of anything else, and the local keeps the type `void`, so a later use is reported as a
  void value is, as the bootstrap does.
- **Modifiers.** `bodyReportAutoModifier` reports `AUTO_MODIFIER` (`SEMANTIC_AUTO_MODIFIER`) at the
  `auto` token when `const`, `fixed` or `stackalloc` precedes it in the declaration, on a local and
  on a `foreach` variable. The inference error is not added to it. A lifetime annotation before
  `auto` (`scoped auto p = &v;`) keeps its own diagnostic (12-1-34), and `in auto` and `inline auto`
  are rejected by the parser in both compilers, at different places for `inline`.
- **`catch auto`.** `inferSemanticOutAutoLocal` gives `catch auto name` the type of the callee's
  error slot (`bodyFirstThrownParameter`). The inference of `out auto`, `catch auto` and `foreach`
  variables now runs while the locals are collected (it used to run after all of them), so the
  declarations that follow are checked against the inferred type: `give(out auto v); int n = v;` with a
  `Fault` is reported, which the bootstrap does and beta did not, and `auto b = v;` takes the type of
  `v`. `bindSemanticArgumentTargets` binds every declaration target of a call before the call is
  described, so a call that declares two of them still resolves.
- **Where beta differs from the bootstrap, left out.**
  - Cascades. The bootstrap reports a second and third error after `const auto x = 5;` (the
    initializer, and every use) as it does for any unknown type (`Foo x = 5;`); beta reports the type
    once. No golden uses such a row. The same holds for `out const auto` and `catch const auto`.
  - A qualifier before an unresolved type outside a local (`void f(const auto a)`, a field, a result
    type, a global) is reported by beta at the qualifier and by the bootstrap at the type name. This is
    the case for any unknown type (`const Foo a`), so it is not specific to `auto`.
  - `(auto)i` and `sizeof(auto)` are accepted or fail without a location in beta and are reported by the
    bootstrap at `auto`.
  - Arrays of only `null` or of only `default` and `[[]]` under `auto` are reported at the initializer,
    by both compilers now that BUG-444 to BUG-446 are fixed; 03-1-31 has `[null]`, `[null, null]`,
    `[default]`, `[[]]` and `[[null]]`. Writing them found a beta bug: the element lookups of an array
    literal searched for the list as a descendant, and a one-element literal has the same span as its
    list, so `[[]]` found the enclosing list and recursed until the stack ended. The lookups
    (`expressionCommonOperand`, the pointer-array check and the array lowering) take the literal's own
    list now. `return a.length;` over an `int` result is reported by beta at the expression and by the
    bootstrap at `length`; that difference is older than this plan and no golden has it.

### 7.7 What step 10 did

- **Semantics.** 03 has the implicit numeric table and its principles (3.2). 14 is reorganised into Local
  Type Inference (5.1, with the bootstrap fixers' array rules kept), Numeric Literal Types (3.1, with the
  old Integer Literal Target Ranges folded in), Constant Expressions And Literal-Shaped Expressions
  (3.3 in full), Numeric Operand Types, Best Common Type (4.1 and 4.2) and Enum Member Target Typing
  (5.2, replacing Enum Comparisons). 04 Common Type Inference points at Best Common Type and keeps the
  `dependent const` step. 06 has Type Argument Inference (4.3). 12 has Numeric Expression Emission and
  the `#define NAME ((T)value)` form. The semantics index lists the new sections.
- **Language guide.** 04 gains Numeric Literals And Conversions (suffix table, the conversion rules), 18
  gains the `auto` rules, Literal Expressions And Constants (`1u << n`, `uint mask = 1u << 31`) and Mixed
  Types In Conditionals And Array Literals, 11 gains the inline constant as `(T)value` and the lookup
  order for enum members, 13 gains Inferring Type Arguments. Every example was compiled with the
  bootstrap and with beta, with the same result.
- **LLM guide and skill.** `camp-llm-coding-guide.md` has a compact Numeric Literals, Conversions, And
  `auto` list, an inference paragraph under Generics and four anti-pattern rows. The `camp-coding` skill
  (`.agents/skills/camp-coding/SKILL.md`, outside both repositories) has the same list, the generics
  paragraph and the matching rows of its deviations table.
- **Where the docs follow the bootstrap and the plan differs.** 4.3 describes exact bounds joined with
  lower bounds and an `out T` exact bound; the docs stated the plan's rule while the bootstrap differed
  (`exchange(small, out wide)` was `int`, BUG-448, now fixed and implemented in beta: 7.8).
  The bootstrap ranks the widest candidate by `NumericRank` where the plan's C3 counts how many
  candidates convert to it; the docs state C3, and no row of any golden tells them apart.
- **Found.** BUG-448 above, and `auto kind = ready ? Kind.A : B;` and `[Kind.A, B]` were rejected by the
  bootstrap although 5.2 and 4.1 step 3 accept them: BUG-447. Both are fixed in the bootstrap and done in
  beta (7.8).

### 7.8 Closing audit (2026-10-30)

BUG-411, BUG-447 and BUG-448 were fixed in the bootstrap after step 10 (Debug build of 2026-10-30 11:03).

- **BUG-447, enum candidate in an untargeted join.** `expressionNodeTarget` asks, when no target reaches a
  conditional or an array literal, for an enum operand beside the name: `expressionIndependentEnum` reads
  each other arm or element with name lookup off, through parentheses and nested conditionals, so the
  order of the operands does not matter and ordinary declarations still win. Rows: 03-3-05 (`joined`) and
  03-3-03 (`besideEnum`: a name the enum lacks, a name of another enum, a local that shadows the member).
  The rows of 03-1-30 and 04-1-41 that were errors only for this reason are gone. Not supported by the
  bootstrap, so not by beta: an enum operand beside an unqualified member of a *nested* array literal
  (`[[Kind.A], [B]]`) and a generic argument (`two(Kind.A, B)`).
- **BUG-448, `out T` exact bound.** `semanticInferCommonParameters` takes the first typed `out T` argument
  as the exact type of `T` before any best common type is formed (an `out _` discard and `default` supply
  none); the `in` arguments then have to convert to it. An `out T` slot needs storage of exactly that
  type (`semanticOutputStorageAccepts`), checked at the `out` argument, including for an explicit type
  argument. Represented parameters (`T: long`) and carrier storage keep their own rules.
  Rows: 13-1-56 (the types and the values a call receives) and 13-1-58 (the errors; the old
  `receive(l, out i)` row now reports at `l`, as the bootstrap does).
- **Found while writing the rows.** The bootstrap ranks an enum above every number when it picks the widest
  candidate of a list with no common type, so `c ? k : i`, `c ? i : k` and `[i, k]` are reported at the
  number; beta had ranked an enum lowest. Fixed in `expressionCommonTypeRank`; rows in 03-1-30.
- **Not part of this plan.** Beta does not yet report access to a field of a non-shadow base through a
  shadow class (BUG-411, fixed in the bootstrap): it needs a diagnostic and a new group 18 error golden,
  which is waiting for the owner's go-ahead. Beta's lowering cannot pass a by-value function parameter as
  an `out` argument (`void run(int p) { set(out p); }` fails with "Unsupported operation for the current
  lowering target"; the bootstrap accepts it); the new goldens use locals.
- **Accepted differences, unchanged.** The bootstrap's `NumericRank` against C3's count of convertible
  candidates, the cascades after `const auto x = 5;`, and `return g.length;` at a different column; no
  golden has a row for them.
- **Docs.** The fixers updated semantics 06 and 14. The language guide (11 and 13), the LLM guide and the
  `camp-coding` skill state the `out T` rule and the one-qualified-operand enum join.
- **Checked.** Goldens of groups 03, 04, 05, 08, 09, 11, 12, 13, 14, 17, 18 and 19 pass on macOS. Groups
  01, 02, 06, 07, 10, 15, 16 and 20 to 24 are left for the Windows and Linux sweep.

## 8. Golden coverage

Proposed IDs are the next free or reusable ones; names are provisional.

| ID | Kind | Covers | Step |
|---|---|---|---|
| 03-1-25-literalNaturalTypes | O | `auto` of unsuffixed `int`/`long` boundaries (±2^31, 2^32, `-9223372036854775808`, hexadecimal `0xFFFFFFFF`), `u` (both results), `l`, `ul`, `lu`, upper-case spellings, `f`, `d`, `1f`, `2d`, `0x1f` as an integer, by `typenameof` | 3 |
| 03-1-26-literalSuffixTargets | O | `long l = 5u`, `ulong u = 5u`, `double d = 1.5f`, `float f = 1.5`, `ulong` from a large `u` literal | 3 |
| 03-1-27-literalSuffixRejections | E | above `long.MAX` (unsuffixed and `l`), above `ulong.MAX` (`u` and `ul`), `byte b = 5u`, `int i = 5l`, `float f = 1.5d`, `-5u`, floating literals for integer targets (`int h = 1.5;`, argument, return). Malformed or misplaced suffixes (`5uu`, `1.5u`, `5lul`) are in 03-1-34, a file of their own because a parse-time suffix error suppresses every semantic error in its file; `byte b = 'A'` belongs to 10-1-18 (step 4), because the table decides it | 3 |
| 10-1-17-implicitNumericConversions | O | every allowed pair in 3.2, values preserved, as a count of kept values per source type. Added 2026-10-29, equal on both compilers, `uchar` to `int` and `nint` included now that BUG-436 is fixed | 4 |
| 10-1-18-implicitNumericRejections | E | every rejected pair: narrowing, sign changes, `double` to `float`, integer to character, `char` to `byte`, `wchar` to `short`, and the `achar` pairs with `char`, `wchar` and `uchar`. Added 2026-10-29: 151 declarations, same positions on both compilers | 4 |
| 03-1-28-conditionalTargetTyping | O | `long r = c ? i : l`, `float f = c ? 1 : 2.5`, arm conversion for arguments and returns. Added 2026-10-29, equal on both compilers: 28 values through a declaration, assignment, compound assignment, result, argument, struct field and array element | 5 |
| 04-1-39-arrayLiteralTargetTyping | O | `float[] f = [1, 2.5]`, `long[]` from mixed literals, a targeted `int*[]` of nested literals. Added 2026-10-29, equal on both compilers: 11 values | 5 |
| 03-1-32-literalShapedTargets | O | done 2026-10-29: the valid rows of the 3.3 table for every target kind, `inline uint` from a product, folded `double` constants rounded once to `float`; the operand rows (`1 + 2u`, `2u + 1`, comparisons, widths) were added in step 7 | 5, 7 |
| 03-1-34-literalSuffixMalformed | E | done 2026-10-29: `5uu`, `1.5u`, `5lul`, `1.5l`, `1.5fd`, `5uf`, `5lll` and upper and mixed case, each at the literal; a valid suffix beside them is not reported | 3 |
| 03-1-33-constantFoldingRejections | E | done 2026-10-29 (the `1 + 2u` rows were added in step 7): the error rows of 3.3 (arm out of range, overflow, oversized shift, run-time sum of literal conditionals, suffixed arms for `byte`, `int` named constant to `nuint`) at their positions | 5, 7 |
| 03-3-05-targetTypedEnumLookup | O | done 2026-10-29: every context in 5.2 that the bootstrap supports (declaration, assignment, compound assignment, result, argument, constructor argument, default argument, top-level variable initializer, array element, brace initializer item, conditional arm, switch label, optional, flags, both sides of a comparison), ties broken by the target, and a local or parameter named like a member; the enum candidate in an untargeted `?:` or array literal was added 2026-10-30 (BUG-447 fixed): `joined`, in either order, nested, with a call result | 6 |
| 03-3-03-enumTargetRejections | E | done 2026-10-29 (reuses the free ID): no target (`auto`, a cast, an `int` target, `int ==`, an untargeted `?:` or array literal, a name two enums share), a member the target enum lacks, a member of another enum; 25 lines and columns, equal to the bootstrap. Added 2026-10-30 (BUG-447 fixed): beside an enum operand, a name it lacks, a name of another enum, and a local that shadows the member | 6 |
| 03-1-29-conditionalCommonType | O | done 2026-10-29: the 4.1 table, both operand orders, pointers, `null` arms, optionals, `dependent const`, lifetime casts that make arms agree. Added 2026-10-30 (BUG-439 fixed): an integer or `default` beside an optional, specified only when the arm taken was | 7 |
| 03-1-30-conditionalNoCommonType | E | done 2026-10-29: `c ? u : i`, sibling classes, `c ? null : null`, `c ? 1 : true`, unqualified enum arms, `scoped` with `escaped` arms, at the positions 4.1 defines. 2026-10-30: the unqualified-member rows are replaced by the enum-with-number and two-enum rows (the enum is the widest candidate) | 7 |
| 04-1-40-arrayLiteralCommonType | O | done 2026-10-29: `[1, 2L]`, `[1, 2.5]`, `[u, 2]` and `[2, u]`, `[b, 300]`, `[[1, 2], [3]]` as `int*[]`, pointers, lifetime casts that make candidates agree | 7 |
| 04-1-41-arrayLiteralNoCommonType | E | done 2026-10-29: `[]`, `[null]`, `[1, true]`, `[1, 2L, true]`, `[i, u]`, `[[1, 2], [3L]]`, sibling classes, mixed `scoped` and `escaped` elements | 7 |
| 13-1-56-inferenceCommonType | O | done 2026-10-30: the 4.3 table in both orders (`long`, `uint`, `int` for `byte` with `300`, floating, `Base*`, `const int*` joins), literal arguments, conditional and `1 + 2u` arguments, three arguments, `null` beside a pointer, separate parameters, partial explicit arguments, named arguments and `out T`. Added 2026-10-30 (BUG-440, BUG-442 fixed): the values a call receives (14 results, each argument converted to the inferred type) and `two(null, p)`. Added 2026-10-30 (BUG-448 fixed): `out T` as an exact bound (`exchange`, `leading`, `both`, `third`, `copy`), 12 types and 4 values | 8 |
| 13-1-57-inferenceThroughQualifiers | O | done 2026-10-30: `const T*` from `int*` and `const int*`, `const T[]` from `int[]`, `T[]`, `T**`, `T*[]`, `Pair<T>*`, a second argument for `const T*`, `in T` beside `const T*`; `T?` is not allowed by the bootstrap | 8 |
| 13-1-58-inferenceConflicts | E | done 2026-10-30: 33 diagnostics equal to the bootstrap: `two(i, u)` and the other sign, width and kind pairs, siblings, a conditional argument, exact-bound conflicts (`int*` with `long*` in both orders, `mix`), an `out` argument, `default`, a brace list, `[]`, a `string` for `const T[]`, `Derived*` for `Gen<T>*`, an implementer for `Reader<T>*`, `scoped` with `escaped`, explicit arguments, and (BUG-443 fixed) `one(null)`, `two(null, null)` and `pair(1, null)` at the name | 8 |
| 03-1-31-autoInitializerRejections | E | done 2026-10-30: 27 diagnostics at the bootstrap's positions: void calls (function, method, conditional arms), `null`, `(null)`, `default`, `(default)`, conditionals of `null` and `default`, a brace list, `[]`, `([])`, `c ? [] : []`, no initializer; `const`, `fixed` and `stackalloc` before `auto` and `const` on a `foreach` variable; no inference error after a failed operand. `const auto x = 5;` and the `[null]` family are not in it (7.6) | 9 |
| 19-1-29-catchAutoBinding | O | done 2026-10-30: `catch auto e` binds the error type (`Fault` and `int`), in an initializer, a statement and a loop, and the local is used as that type | 9 |
