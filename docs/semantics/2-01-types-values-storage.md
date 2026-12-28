<a id="types-values-storage"></a>

# 1. Types, values and storage

This section explains how Camp distinguishes types, which values a program can copy and how pointers, array views and optionals refer to storage.

See [Conversions and casts][conversions-casts] for conversions between types.

## Contents

- [1.1 Types and type identity](#types-type-identity)
- [1.2 Primitive types](#primitive-types)
- [1.3 Integer and floating-point types](#integer-floating-point-types)
- [1.4 Natural integers](#natural-integers)
- [1.5 Character and string types](#character-string-types)
- [1.6 Values and storage locations](#values-storage-locations)
- [1.7 Variables and fields](#variables-fields)
- [1.8 Pointers and indirection](#pointers-indirection)
- [1.9 Expanded values](#expanded-values)
- [1.10 Optional values](#optional-values)
- [1.11 Default values and `null`](#default-values-null)
- [1.12 Copyable and non-copyable types](#copyable-non-copyable-types)
- [1.13 Type aliases](#type-aliases)
- [1.14 Enumerations](#enumerations)
- [1.15 Value newtypes](#value-newtypes)

<a id="types-type-identity"></a>

## 1.1 Types and type identity

A type determines which values an expression can produce and which operations accept those values. An `int*` points to an integer, an `int[]` describes a sequence of integers and an `int?` records whether an integer was supplied. The order matters. An `int*?` is an optional pointer. An `int?*` points to the parts of an optional integer.

Read these forms from the type outward. A `*` adds a pointer level, `[]` forms a counted view and `?` adds presence. Parentheses can make the intended grouping explicit. For example, `(int* _near)[]` holds near pointers, while `int[] _near` applies the [target specifier][type-specifiers] to the view’s pointer and count.

Two separately declared structs, classes, interfaces, enumerations or newtypes have distinct identities even if their contents or native representations match. An [alias](#type-aliases) preserves the identity of the type it names. For constructed types, compare the constructor and its arguments after resolving aliases. For example, replacing `int` with an alias of `int` in `int[]` leaves the same view type.

Type identity is a different question from whether an expression can be [converted][implicit-conversions] to the type a particular operation needs.

<a id="primitive-types"></a>

## 1.2 Primitive types

Camp provides the numeric and text types below, `bool` for the values `true` and `false`, and `void` for the absence of a result. A call to a `void` function can have side effects, but supplies no value to assign. `bool` is separate from the numeric types. A condition needs a Boolean expression.

Camp also provides [raw carriers][raw-carriers] for values whose type information has been deliberately removed. For example, `untyped` can hold a scalar that fits the carrier. A [function pointer][function-pointers] with a concrete `fn` signature records how to call its target. The raw `fn*` omits that signature.

The meaning of `void` depends on its surroundings. A `void*` holds a data address, a [`void[]` view][opaque-arrays] has a count but no known element size, and [`void<V>`][erased-storage-void-v] describes storage for one complete value, where `V` is the type of that value.

<a id="integer-floating-point-types"></a>

## 1.3 Integer and floating-point types

| Width in bits | Signed integer | Unsigned integer | Floating point |
|---|---|---|---|
| 8 | `sbyte` | `byte` | |
| 16 | `short` | `ushort` | |
| 32 | `int` | `uint` | `float` |
| 64 | `long` | `ulong` | `double` |

For a width of *w* bits, an unsigned integer holds 0 through 2<sup>w</sup> − 1. A signed integer holds −2<sup>w−1</sup> through 2<sup>w−1</sup> − 1. `float` and `double` have single and double precision respectively. Converting an integer to a floating-point type can lose precision.

```camp
export int main()
{
    return (int)(sizeof(byte) + sizeof(short) + sizeof(int) + sizeof(long));
}
```

This returns `15`. The four integer sizes in bytes are `1`, `2`, `4` and `8`. The destination of an expression does not widen its intermediate calculations. See [arithmetic operators][arithmetic-operators].

<a id="natural-integers"></a>

## 1.4 Natural integers

`nint` is signed and `nuint` is unsigned. Their width depends on the target. Array lengths and the result of `sizeof` use `nuint`. A natural integer keeps its own type identity even on a target where it has the same width as a fixed-width integer.

A data pointer can pass through a natural integer by [explicit conversion][raw-carriers]. That operation loses the type and access restrictions associated with the address. A function pointer has a separate raw form, `fn*`. See [target-dependent conversions][target-dependent-conversions] for the limits of these representations.

<a id="character-string-types"></a>

## 1.5 Character and string types

A character value holds a code. A string designates a zero-terminated sequence of code units. A [counted view][array-views] carries its length separately.

| Character type | Logical range | Corresponding string |
|---|---|---|
| `char` | `0` through `0x7F` | `string`, UTF-8 bytes |
| `achar` | `0` through `0x7F` | `astring`, narrow units |
| `wchar` | `0` through `0xFFFF` | `wstring`, UTF-16 units |
| `uchar` | `0` through `0x10FFFF` | No corresponding primitive string |

A primitive string holds a pointer. It can be null. An empty terminated string has an address pointing at a zero unit. The two cases both yield a view of length zero, but the address distinguishes them.

The range of a single [character literal][character-string-literals] and the units stored in a string answer different questions. A non-ASCII scalar can occupy several UTF-8 bytes or two UTF-16 units. A UTF-16 string can also hold an unpaired surrogate. A surrogate by itself is never a valid scalar.

All four character types expose `MIN` and `MAX`, overloaded `min` and `max`, UTF-8 formatting through `toString()`, and `hashcode()`, `hashEquals()` and `HASH_POLICY`.

<a id="values-storage-locations"></a>

## 1.6 Values and storage locations

A storage location is somewhere a value can be kept. Reading the location supplies its current value. Assigning to a writable location replaces that value. An expression such as `a.left + 1` computes a value without designating a location you can write to.

```camp
struct Pair { int left; int right; }

export int main()
{
    Pair a = { 3, 4 };
    Pair b = a;
    b.left = 8;
    return a.left + b.right;
}
```

This returns `7`. Initializing `b` copies the two field values. Writing `b.left` leaves `a.left` equal to `3`. If a field holds a pointer, copying the field copies the address. Both copies can still refer to the same object.

<a id="variables-fields"></a>

## 1.7 Variables and fields

A global variable has storage independent of any call. A global or static initializer must satisfy the [constant expression rules][constant-expressions]. A local variable has storage for its declared or [inferred type][local-type-inference-auto]. A declaration without an initializer does not by itself make an ordinary local safe to read. See [definite assignment][definite-assignment].

An instance field belongs to a particular object or struct value. A static field belongs to the type and is shared across its instances. The receiver and the field declaration determine whether a field can be written. See [mutable and constant storage][mutable-constant-storage]. A [property][property-access] can have the same spelling at the point of use but perform a call on a read or write.

<a id="pointers-indirection"></a>

## 1.8 Pointers and indirection

For an addressable integer `n`, `&n` produces an `int*`. Dereferencing that pointer with `*` designates the original storage. The storage must still be alive and the pointer must permit the requested access.

```camp
export int main()
{
    int n = 4;
    int* p = &n;
    *p = 9;
    return n;
}
```

This returns `9`. The assignment through `p` writes `n`. Reassigning `p` itself would change which address it holds. [Qualifier placement][qualifier-placement] distinguishes a pointer that must keep its address (`int* const`) from one through which the integer is read-only (`const int*`).

Taking the address of an [expanded value](#expanded-values) gives a pointer to each component. Applying another pointer level repeats the rule. The components need not be adjacent.

```camp
export int main()
{
    int[] items = { 3, 5 };
    int[]* p = &items;
    (*p)[1] = 7;
    return items[1];
}
```

This returns `7`. The `int[]*` carries the addresses of the view’s element pointer and length. Dereferencing it recovers the view. By contrast, `items.elements` is an `int*` pointing at the first element. A call that adds element constness to the view pointer preserves both component addresses and the number of pointer levels.

<a id="expanded-values"></a>

## 1.9 Expanded values

An *expanded value* is one Camp value that can travel in several parts when passed to or returned from a function. Camp defines which types expand and how to access their parts.

| Form | Components in order |
|---|---|
| Array view | `.elements`, `.length` |
| Optional | The components of `.value`, then `.specified` |
| Delegate shape, including single-use, asynchronous and iterator forms | `.call`, `.context` |

For example, an optional array has three components. A struct with three fields does not gain this behavior by matching the layout. Storing the whole value as `void<V>` gives it a single storage identity.

An expanded binding reserves the names of its components wherever its own name is reserved. This applies to locals, including their nested blocks, and to globals, static fields, instance fields, parameters and [result destinations][native-result-order]. For example, an `int[]?` field named `items` needs `items`, `items_length` and `items_specified`. Another field in that layout cannot take either extra name. A field in an unrelated type can.

Use `items.length` and `items.specified` in Camp. The [native component names][native-component-names] do not introduce extra variables to read or arguments to supply. A scalar `items` needs neither suffix, so it leaves both names free.

<a id="optional-values"></a>

## 1.10 Optional values

An optional records a payload in `.value` and a Boolean presence flag in `.specified`. A plain payload supplied where an optional is expected sets the flag, even when the payload is a struct or has its type’s default value. Copying or returning an existing optional preserves its flag.

In `const int?` the [qualifier][qualifier-placement] applies to the payload. A variable of this type can receive a new optional, but a write to its `.value` is an error.

```camp
export int main()
{
    int? missing = default;
    int? zero = 0;
    return !missing.specified && zero.specified ? 7 : 0;
}
```

This returns `7`. Both payloads are zero. Only `zero` is present.

An optional array forwards `.elements`, `.length`, indexing and slicing to its payload. An optional delegate forwards `.call`, `.context` and invocation. Test `.specified` when the operation depends on presence. The flag can be clear even when the payload holds a value other than its default.

```camp
export int main()
{
    int? n = { .value = 4, .specified = false };
    return n.specified ? 0 : n.value;
}
```

This returns `4`. The initializer sets the two components independently. On a writable optional, assigning to one component leaves the other unchanged. In positional form the value comes first, so `{ 4, false }` gives the same result. To ask whether a value was supplied, test the flag. [Equality][expanded-equality] tests both the flag and the payload, even when the flag is clear.

The payload can be a copyable, non-erased value that does not expand, an array view or a delegate shape. It is an error to use another optional, a type parameter of any representation, `void<V>` or an [annotated integer carrier][integer-carriers] directly as the payload. These restrictions apply wherever the type is written. A view of generic or erased elements can itself be optional. A complete optional can be a generic argument or occupy one erased storage object.

**Rationale (non-normative)**

Why exclude a type parameter even when a particular argument would work? An argument can itself be optional. Allowing the generic body to add another level would introduce nested optionals by substitution. A generic lookup can return `bool` and supply the value through an `out` parameter. An input can use a separate presence flag or a nullable pointer.

<a id="default-values-null"></a>

## 1.11 Default values and `null`

`default` takes its type from context. It supplies zero for numbers, `false` for a Boolean and a null address for an ordinary pointer. For an expanded value it defaults each component. A default view has a null element pointer and length zero. A default optional has a default payload and a clear flag.

`null` supplies a null pointer. A single-address pointer, including one to a complete erased object, can take `null`. A pointer distributed over several components requires `default` to clear all of them. An explicit cast of `null` to such a pointer is also an error.

It is an error to initialize, assign, pass or return `null` as an optional, array view or delegate, or to compare one of those values with `null`. Where [equality][expanded-equality] is defined, compare with `default` to test all components. Comparing `.elements` or `.call` with `null` tests just that pointer.

**INVALID EXAMPLE:** `null` cannot initialize an optional pointer.

```camp
export int main()
{
    int*? item = null;
    return 0;
}
```

Use `int*? item = default;` for absence. To supply a present pointer whose address happens to be null, give the pointer its own type first.

```camp
export int main()
{
    int* p = null;
    int*? item = p;
    return item.specified && item.value == null ? 8 : 0;
}
```

This returns `8`. The pointer supplies the payload and sets the flag.

<a id="copyable-non-copyable-types"></a>

## 1.12 Copyable and non-copyable types

A copyable value can initialize another location by value. For a view the copy shares the underlying elements. For a delegate the copy carries the same call target and context. Copying does not extend the lifetime of the referenced storage or grant extra uses of a [single-use callable][single-use-callables].

Classes, fixed structs and fixed arrays require storage of their own. They cannot be copied by ordinary value assignment. Use a pointer to refer to such an object, including as an optional payload. A pointer can itself be copied. [Fixed array initialization][array-initialization] has special rules for writing directly into the destination.

Resolve aliases before testing copyability. Every reachable configuration must meet the requirements of the operation, including a generic [size capability][size-capabilities] that requires a copyable type. Explicit native representations have their own [passing rules][storage-representation].

<a id="type-aliases"></a>

## 1.13 Type aliases

`alias` gives an existing type another name. The two names are interchangeable for type identity, including in signatures and when selecting operations.

```camp
alias Count = int;

export int main()
{
    Count n = 5;
    int value = n;
    return value;
}
```

This returns `5`. The assignment to `value` needs no conversion. Two overloads cannot be distinguished by replacing `int` with `Count`.

For ordinary operations involving [conditional aliases][conditional-type-function-aliases], resolve both types under the **same** configuration. If every reachable configuration gives the same type on both sides, the types agree. Equivalent conditions can select matching types even when written differently. Independent conditions can expose mismatches. If only one arm is possible, use that type throughout the enclosing type, including inside a pointer or view. For overrides, interface implementations and callable ascriptions the [signature rule][signature-compatibility] requires the same configured alias, even if two aliases select identical types.

<a id="enumerations"></a>

## 1.14 Enumerations

An `enum` declares a distinct type with named integer values. The underlying type defaults to `uint`. An explicit underlying type can be a signed or unsigned fixed-width or natural integer. The first member defaults to zero. Each subsequent member without an initializer adds one to the previous value. Explicit values must be integer constants and all values must fit the underlying type.

```camp
enum Stage: byte { Start, Run = 4, Stop }

export int main()
{
    Stage s = Stop;
    return (int)s;
}
```

This returns `5`. `Start` is zero, `Run` resets the sequence to `4` and `Stop` follows it. The declared type of `s` lets Camp [infer which enumeration][enum-member-inference] supplies `Stop`. Its type remains `Stage` until the cast.

An alias used for the underlying type must resolve to one permitted type for the build. A choice that still varies by target is an error. Range checks and the native representation follow the resolved type. Only the whole enum can carry a configuration condition. Individual members cannot change the numbering or switch coverage from one build to another. An exported enum retains its underlying type, members and computed values. A member’s explicit [symbol override][explicit-symbol-names] replaces its entire native name without changing which enum owns it.

<a id="value-newtypes"></a>

## 1.15 Value newtypes

A `newtype` gives a representation a distinct identity. Write the name first, followed by the representation after the colon. A value newtype can use an integer, floating-point, character or pointer representation. Member and extension lookup, overload selection and inference use the declared type. Two newtypes over the same representation are distinct.

Equality and inequality accept the same newtype on both sides, ignoring top-level value qualifiers. Either side can be `default` when the other supplies the type.

**INVALID EXAMPLE:** `Count` does not inherit addition from `int`.

```camp
newtype Count: int;

export int main()
{
    Count n = (Count)3;
    return n + 1;
}
```

The `+` is an error. Replacing the last statement with `return (int)n + 1;` gives `4`. Cast the result back if another `Count` is required.

The same restriction applies to ordering, numeric unary operators, bitwise operations, shifts, increment, decrement and compound assignments. It applies to either operand and to updates through properties. A pointer to a newtype follows pointer rules. See [enum and newtype conversions][enum-newtype-conversions] for assignments and [callable newtypes][callable-newtypes] for named signatures.

<!-- references -->

[arithmetic-operators]: 2-02-expressions-operators-inference.md#arithmetic-operators
[array-initialization]: 2-04-arrays-fixed-storage-slices.md#array-initialization
[array-views]: 2-04-arrays-fixed-storage-slices.md#array-views
[callable-newtypes]: 4-02-callables-lambdas-captures.md#callable-newtypes
[character-string-literals]: 2-02-expressions-operators-inference.md#character-string-literals
[conditional-type-function-aliases]: 1-03-configuration-availability.md#conditional-type-function-aliases
[constant-expressions]: 2-02-expressions-operators-inference.md#constant-expressions
[conversions-casts]: 2-03-conversions-casts.md#conversions-casts
[definite-assignment]: 2-05-statements-control-flow.md#definite-assignment
[enum-member-inference]: 2-02-expressions-operators-inference.md#enum-member-inference
[enum-newtype-conversions]: 2-03-conversions-casts.md#enum-newtype-conversions
[erased-storage-void-v]: 4-01-generics-representations-capabilities.md#erased-storage-void-v
[expanded-equality]: 2-02-expressions-operators-inference.md#expanded-equality
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[function-pointers]: 4-02-callables-lambdas-captures.md#function-pointers
[implicit-conversions]: 2-03-conversions-casts.md#implicit-conversions
[integer-carriers]: 4-01-generics-representations-capabilities.md#integer-carriers
[local-type-inference-auto]: 2-02-expressions-operators-inference.md#local-type-inference-auto
[mutable-constant-storage]: 3-03-constness-signature-compatibility.md#mutable-constant-storage
[native-component-names]: 5-03-native-interoperability.md#native-component-names
[native-result-order]: 5-03-native-interoperability.md#native-result-order
[opaque-arrays]: 2-04-arrays-fixed-storage-slices.md#opaque-arrays
[property-access]: 3-02-members-methods-properties.md#property-access
[qualifier-placement]: 3-03-constness-signature-compatibility.md#qualifier-placement
[raw-carriers]: 2-03-conversions-casts.md#raw-carriers
[signature-compatibility]: 3-03-constness-signature-compatibility.md#signature-compatibility
[single-use-callables]: 4-02-callables-lambdas-captures.md#single-use-callables
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[storage-representation]: 5-03-native-interoperability.md#storage-representation
[target-dependent-conversions]: 2-03-conversions-casts.md#target-dependent-conversions
[type-specifiers]: 5-03-native-interoperability.md#type-specifiers

<!-- /references -->
