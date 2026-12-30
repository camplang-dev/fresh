<a id="expressions-operators-inference"></a>

# 2. Expressions, operators and type inference

This section explains how operators group and evaluate their operands, how literals and constants acquire types, and how Camp infers a type when none is written.

For the types of numeric values, see [Integer and floating-point types][integer-floating-point-types].

## Contents

- [2.1 Expression evaluation and side effects](#expression-evaluation-side-effects)
- [2.2 Operator precedence and associativity](#operator-precedence-associativity)
- [2.3 Numeric literals](#numeric-literals)
- [2.4 Character and string literals](#character-string-literals)
  - [2.4.1 Strings and escape sequences](#literal-encoding)
- [2.5 Constant expressions](#constant-expressions)
- [2.6 Inline constants](#inline-constants)
  - [2.6.1 Reserved ABI names](#inline-constant-reservations)
- [2.7 Arithmetic operators](#arithmetic-operators)
  - [2.7.1 Choosing the calculation type](#numeric-operand-types)
  - [2.7.2 Text operands](#text-addition)
- [2.8 Bitwise and shift operators](#bitwise-shift-operators)
- [2.9 Equality and comparison](#equality-comparison)
  - [2.9.1 Equality of expanded values](#expanded-equality)
  - [2.9.2 Equality of integer carriers](#carrier-equality)
- [2.10 Logical operators](#logical-operators)
- [2.11 Conditional expressions](#conditional-expressions)
- [2.12 Assignment and compound assignment](#assignment-compound-assignment)
- [2.13 Increment and decrement](#increment-decrement)
- [2.14 Target typing](#target-typing)
- [2.15 Local type inference with `auto`](#local-type-inference-auto)
- [2.16 Best common type](#best-common-type)
- [2.17 Enum member inference](#enum-member-inference)
- [2.18 Type and value inspection](#type-value-inspection)
  - [2.18.1 Requesting a type name in generic code](#requesting-type-name)

<a id="expression-evaluation-side-effects"></a>

## 2.1 Expression evaluation and side effects

An expression can compute a value, designate storage, perform an action or combine these effects. Grouping determines which values an operator uses. To determine which effects occur, also check whether the operator can skip an operand. The [logical operators](#logical-operators) and the [conditional operator](#conditional-expressions) make that choice at run time.

Using several parts of one [expanded value][expanded-values] does not repeat the expression that produced it. Initializing a local from a call takes all components from one invocation. Accessing just `.length` or `.elements` of an ordinary array result still uses the call’s complete result contract. [Measuring a prepared result][measuring-prepared-result] has a separate rule.

In a chain of calls, indices and member accesses, each step acts on the preceding result. An index can select a struct whose field is then assigned, and a call can return the view to be indexed. The last step must support the requested read, write or call.

A field access evaluates its receiver once. When the field is in existing storage, assignment updates that storage, even when the receiver is computed or the right side returns several components. The same rule keeps the parts of a pointer obtained through erased storage tied to one evaluation and one object, including in arguments, returns and aggregate initializers.

```camp
struct Box { int[] values; }

scoped(box) Box* select(Box* box, int* calls)
{
    (*calls)++;
    return box;
}

export int main()
{
    Box box = default;
    int calls = 0;
    int[] a = { 3, 5 };
    select(&box, &calls).values = a;
    return 10 * calls + (int)box.values.length;
}
```

This returns `12`. The call to `select` increments `calls` once. Both the element pointer and the length are written to the original `box`. The [lifetime annotation][lifetime-anchors] on the result ties the returned pointer to the argument.

<a id="operator-precedence-associativity"></a>

## 2.2 Operator precedence and associativity

The following list runs from tightest to loosest binding. Parentheses group an expression before the surrounding operators apply.

1. Member access, calls, indexing, postfix `++` and `--`
2. Prefix `++` and `--`, unary `+` and `-`, `!`, `~`, address `&`, indirection `*` and casts
3. `*`, `/`, `%`
4. `+`, `-`
5. `<<`, `>>`
6. `<`, `<=`, `>`, `>=`
7. `==`, `!=`
8. `&`
9. `^`
10. `|`
11. `&&`
12. `||`
13. `? :`
14. `=` and compound assignments

Postfix operations and binary operators at the same level group from the left. Prefixes apply from the inside out. Assignments and nested conditional expressions group from the right. For example, `x = y = 3` assigns `3` to `y` and then to `x`. A [range][ranges-slicing] separates its two bounds with `..`. Each bound can itself be an expression.

```camp
export int main()
{
    return 2 + 3 * 4;
}
```

This returns `14`. Multiplication groups with `3` and `4` before addition.

<a id="numeric-literals"></a>

## 2.3 Numeric literals

A literal’s *natural type* is the type it supplies when no context selects another type. Use decimal digits, `0x` for hexadecimal or `0b` for binary. The integer rules are the same in each base.

| Spelling | Natural type |
|---|---|
| Integer without a suffix | `int` if it fits, otherwise `long` |
| Integer with `u` | `uint` if it fits, otherwise `ulong` |
| Integer with `l` | `long` |
| Integer with `ul` or `lu` | `ulong` |
| Decimal fraction or exponent without a suffix | `double` |
| Decimal digits with `f` or `d`, with or without a decimal point | `float` or `double` respectively |

Write digits without separators. A decimal floating literal has a decimal point, an exponent or a floating suffix. A decimal point must have a digit on each side. An exponent follows the digits or fraction: write `e` or `E`, an optional `+` or `-`, and at least one decimal digit. Leading zeros in the exponent are allowed. For example, `1e5` and `1.5E-7` have type `double`; `1e5f` has type `float`.

Suffixes ignore case. In hexadecimal, `e`, `f` and `d` are digits; hexadecimal exponents are not supported. Thus `0x1e5` and `0x1f` are integers, `0x1e+5` adds 5 to the integer `0x1e`, `1f` is a `float`, `0xFFFFFFFF` is a `long` and `0xFFFFFFFFu` is a `uint`. Repeated or mixed suffixes such as `uu`, `uf` and `fd`, and integer suffixes on floating literals, are errors at the literal.

A floating literal rounds to the nearest value of its type. A magnitude too large for that type is an error, including when the literal has no exponent. A magnitude that rounds below the smallest nonzero value becomes zero.

```camp
export int main()
{
    auto n = 0xFFFFFFFF;
    return (int)(n >> 32);
}
```

This returns `0`. The unsuffixed hexadecimal value needs `long`, so shifting it right by 32 places is valid. Adding `u` to the literal would instead give `n` the type `uint`.

Include the sign when checking a signed minimum. Negating an unsigned literal is an error. A value beyond the last permitted type is an error. Use `ul` for an untargeted positive integer above the signed `long` range that fits `ulong`.

An unsuffixed literal takes the type of its [destination][literal-conversions] when there is one. `float f = 1.04;` needs no `f`, `double d = 1.05;` is just as valid, and `auto d = 1.04;` infers `double`. When a decimal literal must work for both `float` and `double` alternatives of a configured alias, round it once at the lower precision. The `double` alternative widens that value exactly.

<a id="character-string-literals"></a>

## 2.4 Character and string literals

A single-quoted character literal must decode to exactly one Unicode scalar. Empty literals, more than one scalar and lone surrogates are errors. With no target, an ASCII scalar gives `char`, other scalars through `U+FFFF` give `wchar` and higher scalars give `uchar`. A wider character target is allowed. `achar` and `char` accept only ASCII, and a `wchar` literal cannot hold a supplementary scalar.

```camp
export int main()
{
    return (int)'\u0041';
}
```

This returns `65`. The four hexadecimal digits name the scalar for `A`.

**INVALID EXAMPLE:** The scalar `é` is outside the ASCII range of `char`.

```camp
export int main()
{
    char c = 'é';
    return (int)c;
}
```

Changing `char` to `wchar` makes the program return `233`. The value is the Unicode scalar, independent of its byte sequence in the source file.

<a id="literal-encoding"></a>

### 2.4.1 Strings and escape sequences

An ordinary double-quoted literal has type `string` in the absence of a target. A destination can select `astring` or `wstring`, a pointer to the corresponding constant units or a read-only counted view. The literal does not give writable access to its storage. A compatible [fixed array][array-inline-initialization] has its own storage for a copy. For `astring`, each non-ASCII UTF-16 unit in a literal becomes `?`.

```camp
export int main()
{
    string s = "a\0b";
    const char[] text = "a\0b";
    const char[] converted = s;
    return (int)(text.length * 10 + converted.length);
}
```

This returns `31`. The literal supplies three units to `text`, including the embedded zero and the following `b`. Converting the terminated string `s` finds its first zero after one unit.

Double-quoted strings, characters and literal text in [interpolated strings][interpolated-string-syntax] share these escapes.

- `\'`, `\"`, `\\` and `\0` denote a single quote, double quote, backslash and zero.
- `\a`, `\b`, `\e`, `\f`, `\n`, `\r`, `\t` and `\v` denote alert, backspace, escape (`U+001B`), form feed, newline, carriage return, tab and vertical tab.
- `\x` consumes one to four hexadecimal digits, `\u` exactly four and `\U` exactly eight. Later digits belong to the following text. `\U` must name a scalar. In a string, `\x` and `\u` can denote UTF-16 code units, including surrogate units.

Unknown escapes, octal escapes such as `\1` and malformed hexadecimal escapes are errors in the source text. String length and fixed copies use the decoded [units][character-string-types].

<a id="constant-expressions"></a>

## 2.5 Constant expressions

A constant expression can be computed from literals, enum members, other constants, constant casts and unary, binary and conditional operations. Ordinary function calls and reads of variables do not qualify. Global and static field initializers require constant expressions. Reading a `const` global or static field still reads storage. Its address can be an address constant.

Compute each step in the type of that operation. A signed constant overflow is an error at that step, even if a later step or conversion would bring the result back into range. Unsigned arithmetic wraps at its type’s width. Division by zero is an error in every constant, floating-point ones included. At run time `1.0 / 0.0` gives infinity. For example, `5 - 10 + 20` passes through `-5` and can supply the final value `15` to a `uint` destination.

**INVALID EXAMPLE:** The product overflows `int` before conversion to `long`.

```camp
export int main()
{
    long n = 65536 * 65536;
    return (int)(n >> 32);
}
```

Both factors are `int`. Their product exceeds the range of `int`. Writing `65536L * 65536` widens the multiplication itself and the program returns `1`.

Floating-point folding uses the same rounding as evaluation at run time. Two unsuffixed decimal fractions added together use `double` before conversion to `float`. A conditional with a `float` target converts each arm separately.

Constant parts of larger expressions can be evaluated independently, respecting short-circuiting and branch selection. This applies in function bodies, default arguments, attributes and exported declarations. Preserve the type and value, including implicit enum values. Keep any remaining [configuration or target dependence][configuration-dependent-constants] until the relevant choice is known. Constant checks must hold on every applicable target.

<a id="inline-constants"></a>

## 2.6 Inline constants

An `inline` constant declares a typed compile-time value at file scope or as a static member. Its initializer must be constant and convertible to the declared type. Cyclic dependencies are errors. Eligible forms include scalar and enum constants, scalar and pointer newtypes, null pointers, function pointers and constant text. Views, optionals and delegates cannot be inline constants. A local `inline` declaration is an error.

```camp
inline int ROW_WIDTH = 4;

export int main() => ROW_WIDTH * 3;
```

This returns `12`. Every use of `ROW_WIDTH` supplies an `int`. You cannot assign to it, update it or take its address as a variable. Copying the value into an ordinary variable leaves the copy writable.

**INVALID EXAMPLE:** The named `int` constant cannot implicitly narrow to `byte`.

```camp
inline int ROW_WIDTH = 4;

export int main()
{
    byte n = ROW_WIDTH;
    return n;
}
```

The initializer would require an implicit `int` to `byte` conversion. Writing `byte n = (byte)ROW_WIDTH;` makes the conversion explicit and the program returns `4`.

<a id="inline-constant-reservations"></a>

### 2.6.1 Reserved ABI names

The [ABI name][namespace-abi-names] of an inline constant or enum member is reserved. Reusing that name for a parameter, lambda parameter, local variable or instance field is an error at the conflicting declaration. The diagnostic identifies the conflicting constant or enum member. A narrower scope does not avoid the collision.

The reservation follows the emitted name, including any [`@symbol` override][explicit-symbol-names]. It covers generated names for static inline fields and the names of public constants and enum members imported from other modules. An enum member remains scoped to its enum in Camp source. It conflicts with an inline constant if both emit the same symbol.

**INVALID EXAMPLE:** The parameter uses the ABI name of `Grid::ROW_WIDTH`.

```camp
namespace Grid
{
    public inline int ROW_WIDTH = 4;
}

int twice(int Grid_ROW_WIDTH) => 2 * Grid_ROW_WIDTH;

export int main() => twice(Grid::ROW_WIDTH);
```

Renaming the parameter and its use to `width` makes the program return `8`. The constant keeps its original name.

**Rationale (non-normative)**

Why reserve a name inside an unrelated function? A native header can expose the constant as a macro. Macro substitution can reach a parameter or field even where the Camp name is out of scope. The `UPPER_SNAKE_CASE` convention for inline constants is strongly recommended because it makes these collisions less likely. Camp accepts other spellings.

<a id="arithmetic-operators"></a>

## 2.7 Arithmetic operators

Unary `+` and `-` take the promoted numeric value and preserve or reverse its sign. Binary `+`, `-`, `*` and `/` add, subtract, multiply and divide. Integer division truncates toward zero. `%` gives the integer remainder, with the dividend’s sign when nonzero. Narrow signed integers keep their sign when promoted. No arithmetic operator, compound assignment, `++` or `--` accepts a pointer operand. Write `&pointer[index]` to reach another element.

```camp
export int main()
{
    return 20 / 3 + 20 % 3;
}
```

This returns `8`, the quotient `6` plus the remainder `2`.

<a id="numeric-operand-types"></a>

### 2.7.1 Choosing the calculation type

1. Ignore top-level `const` and `volatile` on numeric reads. A [literal-shaped integer][literal-conversions] on either side adapts to the other integer type if every possible value fits. Character types do not receive this adaptation.
2. If one operand type converts implicitly to the other, use the receiving type and apply integer promotion. Promotion takes `sbyte`, `byte`, `short`, `ushort` and the character types to `int`.
3. If neither type accepts the other, promote both operands and try again. If neither promoted type accepts the other, the operation is an error.

This order lets `byte` or `ushort` combine with `uint` as `uint`. A `short` and a `uint` have no common operand type. `1 + 2u` uses `uint`. A negative operand such as `-1` cannot take that unsigned type. A `float` variable multiplied by `0.1` produces `double`. Use `0.1f` to keep the calculation in `float`.

The destination does not change the calculation. Adding two runtime conditionals with `int` arms produces an `int` even if all their arms are small unsuffixed integers. The sum cannot implicitly initialize a `uint`.

<a id="text-addition"></a>

### 2.7.2 Text operands

**INVALID EXAMPLE:** The `+` operator cannot concatenate strings.

```camp
export int main()
{
    string s = "ab" + "cd";
    return 0;
}
```

A single literal `"abcd"` makes this valid. Use [interpolation][prepared-results-string-interpolation] to compose text with values.

<a id="bitwise-shift-operators"></a>

## 2.8 Bitwise and shift operators

`~` complements bits. `&`, `|` and `^` compute bitwise AND, OR and exclusive OR using the [common operand type](#numeric-operand-types). `<<` and `>>` shift left and right. These operations require integral operands. Integer and character types are integral. A `bool` is not integral. A right shift of a signed integer propagates its sign, while an unsigned right shift fills with zeros. For a bitwise combination of members of the same enum, the enum supplies the type.

```camp
enum Flags { A = 1, B = 2 }

export int main()
{
    Flags f = A | B;
    return (int)f;
}
```

This returns `3`. The `Flags` destination supplies the names `A` and `B`. The result retains its enum type until the final cast.

The promoted **left** operand alone determines a shift’s width and result type. The right operand supplies the count, even when that count is a variable of a wider or unsigned type.

```camp
export int main()
{
    uint mask = 1u << 3;
    return (int)(mask | 2u);
}
```

This returns `10`. Shifting `1u` by three places produces `8u`. The OR sets the bit worth `2`.

**INVALID EXAMPLE:** A 32-bit `int` cannot be shifted by a constant count of `40`.

```camp
export int main()
{
    long n = 1 << 40;
    return (int)(n >> 40);
}
```

The first shift is an error because `40` exceeds the range of counts for a 32-bit `int`. Writing `1L << 40` makes the left operand a `long` and the program returns `1`.

A constant shift count must be nonnegative and less than the promoted left width. A constant signed left shift is also an error if the left operand is negative or the result is unrepresentable.

<a id="equality-comparison"></a>

## 2.9 Equality and comparison

`==` and `!=` test equality and inequality. `<`, `<=`, `>` and `>=` test ordering. Each produces a `bool`. Numeric comparisons use implicit compatibility and the same fitting integer expressions as arithmetic, without the extra integer promotion step. A configured type must support the comparison in every reachable arm.

Pointer equality compares addresses. For pointers into the same allocation, ordering follows the addresses of the elements. A [value newtype][value-newtypes] requires its own identity on both sides, allowing contextual `default` on either side. Two untyped defaults supply no type.

**INVALID EXAMPLE:** Struct values do not support `==`.

```camp
struct Point { int x; }

export int main()
{
    Point a = { 3 };
    Point b = a;
    return a == b ? 7 : 0;
}
```

Compare the fields that matter. Replacing `a == b` with `a.x == b.x` gives `7`.

<a id="expanded-equality"></a>

### 2.9.1 Equality of expanded values

Two compatible [expanded values][expanded-values] are equal when **every corresponding component is equal**. They are unequal when at least one component differs. Each component must support equality. Apply the same rule recursively if a component itself expands.

- [Array views][array-equality] compare their element pointers and lengths.
- [Optionals][optional-values] compare their payloads and presence flags. A present zero differs from an absent zero. Two absent optionals with different payloads also differ.
- [Delegate-shaped values][delegates] compare their call targets and context pointers. Two delegates that call the same function with different contexts are unequal.

A comparison with `default` uses the default value of each component. Storing that value in a variable first does not change the result. An optional struct cannot be compared with `default` because its payload does not support equality.

```camp
export int main()
{
    int? x = { .value = 4, .specified = false };
    return x == default ? 7 : 3;
}
```

This returns `3`. The flag matches the default flag, but the payload `4` differs from zero. To test only for absence, use `!x.specified`.

<a id="carrier-equality"></a>

### 2.9.2 Equality of integer carriers

When comparing compatible [integer carriers][integer-carriers] as carriers, compare all stored bits, including initialized spare bits, before applying any payload view. Equal bit patterns for a floating-point NaN therefore compare equal, and the two signed zeros differ. Comparing the extracted floating-point values uses floating-point equality instead.

<a id="logical-operators"></a>

## 2.10 Logical operators

`!` reverses a Boolean value. `&&` evaluates its right operand only if the left is true. `||` evaluates its right operand only if the left is false. Both start with the left operand and require Boolean operands.

```camp
bool hit(int* n)
{
    (*n)++;
    return true;
}

export int main()
{
    int n = 0;
    bool a = false && hit(&n);
    bool b = true || hit(&n);
    return n;
}
```

This returns `0`. Neither expression needs the call to determine its result. The same distinction decides whether an [output variable has been assigned][definite-assignment].

<a id="conditional-expressions"></a>

## 2.11 Conditional expressions

In `condition ? first : second` the condition must be Boolean. It runs once. Only `first` runs when the condition is true and only `second` runs when it is false. Both arms must type-check.

```camp
export int main()
{
    int n = 0;
    int x = n == 0 ? ++n : --n;
    return x + n;
}
```

This returns `2`. The selected arm increments `n` and supplies `1` to `x`. The decrement never runs.

With a target, convert each arm to it independently. Otherwise find the [best common type](#best-common-type). An expanded result gets every component from the selected arm, preserving restrictions on access through it. For an optional result a plain payload sets presence, an existing optional carries its flag and `default` clears it. This also holds for an inferred optional result.

<a id="assignment-compound-assignment"></a>

## 2.12 Assignment and compound assignment

`=` converts the right side to the destination type and writes the result. The target must designate writable storage or a [settable property][property-assignment]. For a field of a target-selected struct, the field must be writable and the assignment valid in every reachable arm. A field holding a pointer to constant data can itself be writable.

```camp
export int main()
{
    int x = 0;
    int y = 0;
    x = y = 3;
    return x + y;
}
```

This returns `6`. The inner assignment stores `3` in `y` and supplies that value to the outer assignment.

A compound assignment reads the target, applies the operation and writes back to the same target. Its receiver and indices are evaluated once. `+=`, `-=`, `*=`, `/=` and `%=` require the corresponding arithmetic operation. `&=`, `|=`, `^=`, `<<=` and `>>=` require integral operands even for indexed properties. A Boolean accepts ordinary Boolean assignment but none of those updates.

```camp
export int main()
{
    int[] a = { 1, 2, 3 };
    int i = 0;
    a[i++] += 3;
    return a[0] + i;
}
```

This returns `5`. The update selects element zero once, adds three to its old value and advances `i` to one.

<a id="increment-decrement"></a>

## 2.13 Increment and decrement

Prefix `++` or `--` writes the value increased or decreased by one and yields the new value. Postfix uses the same update but yields the old value.

```camp
export int main()
{
    int n = 2;
    int before = n++;
    return before * 10 + n;
}
```

This returns `23`. `before` receives `2` and `n` becomes `3`.

All four forms require a writable numeric target. A constant, a field reached through a constant receiver or a dereferenced pointer to constant data fails the write check. Booleans, pointers, aggregates, views, optionals, callables and newtypes fail the numeric check. Apply both checks to properties too. An indexed target is evaluated once.

<a id="target-typing"></a>

## 2.14 Target typing

A declaration, assignment, return, parameter, aggregate field or array element can tell an expression which type it needs. This is *target typing*. A target can give meaning to `default`, resolve a member, select an initializer or type each arm of a conditional. It does not change an arithmetic operator’s intermediate type.

```camp
export int main()
{
    int n = 2;
    byte b = n == 2 ? 255 : 0;
    return b;
}
```

This returns `255`. Each arm fits the `byte` destination.

**INVALID:** Changing only the second arm to `256` makes the initializer invalid, even though this execution would select the first arm.

In `within (context) expression` the target applies only to the wrapped expression. Analyze the allocator context independently. An allocator selector does not have to return the result type of the allocation.

An operator operand, a receiver, an `auto` initializer or evidence for an inferred generic argument can need its own type before the surrounding operation can proceed. Use the expression’s natural type or [best common type](#best-common-type) in those cases.

<a id="local-type-inference-auto"></a>

## 2.15 Local type inference with `auto`

`auto` infers a type from the initializer and keeps it for the local’s lifetime. A value copy drops [top-level `const` and `volatile`][qualifier-copies]. For example, copying an `int* const` gives a new `int*` that can be redirected. Copying a `const int*` keeps the pointed-to integer read-only. A numeric literal contributes its natural type. A conditional or positional list uses its best common type. A typed pointer expression can supply a type even when its value is null.

```camp
export int main()
{
    auto x = { 1, 2L, 3 };
    long[] y = x;
    return (int)y[1];
}
```

The elements supply `int` and `long`. The inferred view is `long[]`, so `y` can take it directly. This returns `2`.

**INVALID EXAMPLE:** `default` supplies no type for `auto`.

```camp
export int main()
{
    auto n = default;
    return n;
}
```

Writing `int n = default;` supplies that target and gives `0`. Parentheses alone change nothing. Bare `null`, an empty list, a list containing only untyped values and a conditional with only untyped arms fail for the same reason, even when nested. A typed sibling can supply the missing context.

A missing initializer or any modifier on `auto`, including `const`, `fixed` and `stackalloc`, is an error at `auto`. This modifier rule also applies to a `foreach` variable. Local declarations cannot carry lifetime annotations. Report an untyped initializer at the initializer and a `void` result at the call or conditional. If the expression itself failed, avoid an additional inference error. `await` and `postpone` have their own result types.

A read from annotated storage infers the payload, including a stored optional. Annotations inside pointers and arrays remain. Inference cannot declare a named `stackalloc` local or take its type from a bare erased storage cast. A [generator call][iterator-factories] infers the concrete state struct or escaped class pointer. A supported configured type remains configured. In `out auto` and `catch auto` declarations the corresponding callee slot supplies the type.

<a id="best-common-type"></a>

## 2.16 Best common type

When several expressions must agree without a destination, consider them together. This applies to conditional arms, positional list elements and the top-level evidence for one [generic parameter][generic-inference]. Operand order cannot change the resulting type.

1. Collect the distinct natural types the operands supply. Untyped `null` and `default`, empty, named and wholly target-dependent lists, unresolved enum members and lambdas needing a target contribute no candidate. A nested positional list contributes a pointer to its own common element type.
2. Keep a candidate only if **every expression** can convert implicitly to it. Recheck target-dependent operands against that candidate, including nested lists. Check the full range of literal-shaped operands. `null` needs a compatible pointer, `default` takes the candidate type and an unqualified enum member needs its enum.
3. Choose the survivor that accepts every other survivor implicitly. With no candidates the construct remains untyped. With candidates but no common type the combination is an error.

A `byte` variable and `1` give `int`. A base pointer and a derived pointer can give the base pointer. Two siblings cannot introduce a third candidate for their base. A newtype contributes only its own identity. Do not unwrap it to satisfy another candidate, even if an independently declared destination would allow that conversion.

Widen dependent constness to ordinary `const` for this choice. Mutable and constant pointers can then agree on constant access. Pointer lifetime annotations must match, including during generic inference. Distinct scoped sources can agree, but mixing scoped and escaped pointers requires an explicit choice.

**INVALID EXAMPLE:** Neither `int` nor `uint` accepts both arms of the conditional.

```camp
export int main()
{
    int a = 1;
    uint b = 2;
    auto x = a < 0 ? a : b;
    return (int)x;
}
```

Neither variable converts implicitly to the other’s type. Replacing `auto` with `long` checks the two arms independently and gives `2`.

For a failed ordinary combination, diagnose the first operand that does not convert to the candidate accepting the most other candidates. Break ties in source order and identify both types. Avoid repeating the diagnostic for an earlier operand error. [Generic calls][generic-call-inference] report failure for the parameter group.

<a id="enum-member-inference"></a>

## 2.17 Enum member inference

If ordinary lookup fails, an enum target can supply the missing member name. A visible declaration wins even if it cannot convert to the target. Qualify the member to choose it explicitly. Configuration flags and unrelated static fields do not hide members.

```camp
enum Color { Red, Green }

export int main()
{
    Color c = Green;
    return c == Green ? 1 : 0;
}
```

This returns `1`. The declaration supplies `Color` for the first `Green`. The type of `c` supplies it for the comparison. Either side can provide this context.

**INVALID:** Changing the declaration to `auto c = Green;` leaves the first `Green` unresolved. Use `Color.Green` or keep the explicit type.

The same lookup applies to an optional enum, an enum in an integer carrier and enum array elements. Assignments, returns, expression bodies, argument and parameter defaults, constructor parameters, aggregate fields and switch labels can all supply the type. It passes through parentheses, unary signs and targeted conditional arms. Equality and bitwise combinations can take it from the other operand.

In an untargeted conditional or list, check independently typed siblings first, in either order. If every member is unqualified there is no evidence. An integer comparison or an explicit cast around an unresolved name does not supply the missing enum context.

<a id="type-value-inspection"></a>

## 2.18 Type and value inspection

`sizeof` takes a type and gives its size in bytes as a `nuint`. For a generic parameter, [size evidence][size-capabilities] also governs which copies the function can perform. A size in bytes alone cannot establish that permission. To inspect a value, use its type’s operations, such as [`.specified` for presence][optional-values] or [`.length` for an element count][elements-length].

`typenameof` takes a type and returns its Camp name as a `string`. Use a type name, alias, qualified or composed type or a type parameter with the required [name capability][type-name-capabilities]. Variables, fields, methods, enum members and component accesses are errors. The operand is never evaluated as a value. A static class is a container and cannot be an operand of `sizeof`, `typenameof` or `vtableof`.

```camp
using Std;

export int main()
{
    Console.writeLine(typenameof(int));
    Console.writeLine(typenameof(void<int>*));
    Console.writeLine(typenameof(int<int>));
    Console.writeLine(typenameof(void<int[]>));
    return 0;
}
```

This prints `Int` three times, then `IntArray`. A pointer adds no suffix and an array adds `Array`. For an annotated type the name comes from the payload, with the surrounding type forms applied. A native `@symbol` override does not change the result. Equal names do not prove identical types or authorize an annotated [overload selector][overload-selectors] or receiver.

Narrow a [still-configured type][configuration-bound-operations] before asking its name, even inside another type. `typenameof(classtype)` is reserved for a [receiver-relative default][receiver-relative-types]. For an interface implementation, `vtableof` requests [dispatch evidence][interface-witness-capabilities] for the type and interface together.

<a id="requesting-type-name"></a>

### 2.18.1 Requesting a type name in generic code

A generic function can request the name of its type argument by declaring `typenameof(T)` as a [capability parameter][type-name-capabilities]. Here `T` is the type parameter. In the parameter list, `typenameof(T)` asks the caller to supply the name. In the body, the same spelling reads the supplied string.

```camp
using Std;

string typeName<T>(typenameof(T)) => typenameof(T);

export int main()
{
    Console.writeLine(typeName<int>());
    Console.writeLine(typeName<int[]>());
    return 0;
}
```

This prints `Int` and then `IntArray`. Each call specifies a type argument. Camp supplies the corresponding name without a written string argument.

**INVALID:** Removing the capability parameter from `typeName` leaves the body without a name for `T`. An erased parameter alone cannot supply that information.

The capability covers exactly the type requested. Asking for `typenameof(T)` gives no separate capability for `typenameof(T[])`, `typenameof(T*)` or `typenameof(const T)`. In the second call above, `T` itself is `int[]`.

A generic caller can [forward a matching capability][capability-forwarding-retention]. A generic class can request the name in its constructor and retain it for its methods. Those methods can then use `typenameof(T)` without requesting it again.

<!-- references -->

[array-equality]: 2-04-arrays-fixed-storage-slices.md#array-equality
[array-inline-initialization]: 2-04-arrays-fixed-storage-slices.md#array-inline-initialization
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[character-string-types]: 2-01-types-values-storage.md#character-string-types
[configuration-bound-operations]: 1-03-configuration-availability.md#configuration-bound-operations
[configuration-dependent-constants]: 1-03-configuration-availability.md#configuration-dependent-constants
[definite-assignment]: 2-05-statements-control-flow.md#definite-assignment
[delegates]: 4-02-callables-lambdas-captures.md#delegates
[elements-length]: 2-04-arrays-fixed-storage-slices.md#elements-length
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[generic-call-inference]: 3-01-functions-parameters-calls.md#generic-call-inference
[generic-inference]: 4-01-generics-representations-capabilities.md#generic-inference
[integer-carriers]: 4-01-generics-representations-capabilities.md#integer-carriers
[integer-floating-point-types]: 2-01-types-values-storage.md#integer-floating-point-types
[interface-witness-capabilities]: 4-01-generics-representations-capabilities.md#interface-witness-capabilities
[interpolated-string-syntax]: 4-03-prepared-results-string-interpolation.md#interpolated-string-syntax
[iterator-factories]: 4-04-iterators-generators.md#iterator-factories
[lifetime-anchors]: 3-04-lifetimes-escaping-values.md#lifetime-anchors
[literal-conversions]: 2-03-conversions-casts.md#literal-conversions
[measuring-prepared-result]: 4-03-prepared-results-string-interpolation.md#measuring-prepared-result
[namespace-abi-names]: 1-02-names-namespaces-visibility.md#namespace-abi-names
[optional-values]: 2-01-types-values-storage.md#optional-values
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[prepared-results-string-interpolation]: 4-03-prepared-results-string-interpolation.md#prepared-results-string-interpolation
[property-assignment]: 3-02-members-methods-properties.md#property-assignment
[qualifier-copies]: 3-03-constness-signature-compatibility.md#qualifier-copies
[ranges-slicing]: 2-04-arrays-fixed-storage-slices.md#ranges-slicing
[receiver-relative-types]: 3-05-structs-classes-inheritance.md#receiver-relative-types
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[type-name-capabilities]: 4-01-generics-representations-capabilities.md#type-name-capabilities
[value-newtypes]: 2-01-types-values-storage.md#value-newtypes

<!-- /references -->
