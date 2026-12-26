<a id="conversions-casts"></a>

# 3. Conversions and casts

This section explains when a value can be used as another type and which conversions require an explicit cast.

See [Target typing][target-typing] for how the surrounding expression supplies a type. The [conversion tables](#conversion-reference-tables) list implicit numeric conversions and the source form required for each kind of conversion.

## Contents

- [3.1 Implicit conversions](#implicit-conversions)
- [3.2 Explicit conversions](#explicit-conversions)
- [3.3 Unsafe conversions](#unsafe-conversions)
- [3.4 Numeric conversions](#numeric-conversions)
- [3.5 Literal conversions](#literal-conversions)
- [3.6 Enum and newtype conversions](#enum-newtype-conversions)
- [3.7 Pointer conversions](#pointer-conversions)
- [3.8 Class and interface conversions](#class-interface-conversions)
  - [3.8.1 Obtaining an interface pointer](#obtaining-interface-pointer)
- [3.9 Callable conversions](#callable-conversions)
- [3.10 Expanded value conversions](#expanded-value-conversions)
- [3.11 Annotated storage conversions](#annotated-storage-conversions)
  - [3.11.1 Whole objects and their addresses](#converting-whole-storage)
- [3.12 Raw carriers](#raw-carriers)
- [3.13 Conversion through `void*` and `fn*`](#conversion-through-void-fn)
- [3.14 Lifetime and qualifier casts](#lifetime-qualifier-casts)
- [3.15 Target-dependent conversions](#target-dependent-conversions)
- [3.16 Conversion reference tables](#conversion-reference-tables)
  - [3.16.1 Implicit numeric conversions](#implicit-numeric-table)
  - [3.16.2 Choosing the required form](#conversion-actions)

<a id="implicit-conversions"></a>

## 3.1 Implicit conversions

An implicit conversion lets a destination accept a value of another type without a written cast. The same rules apply to initializers, assignments, selected parameters, returns and independently typed elements or conditional arms. The type and conversion required at a call must agree with the declaration across module boundaries. Start with identity after resolving aliases. Then check the value conversion and any restrictions on access, lifetime and target representation.

A conversion of a value does not automatically convert storage containing it. For a scalar [`in` parameter][value-in-out-parameters] of another type, the call supplies a temporary of the parameter type after conversion. It can forward the original storage directly when the types already match. An `out` argument must provide writable storage of the required type. There is no implicit conversion back on return.

```camp
newtype Count: int;

export int main()
{
    Count n = (Count)3;
    long wide = n;
    return (int)wide;
}
```

This returns `3`. The independently declared `long` lets Camp take the `int` value from `Count` and widen it. [Inference][best-common-type] would keep the nominal type.

<a id="explicit-conversions"></a>

## 3.2 Explicit conversions

Write the destination type in parentheses before the expression. A cast asks for a conversion to that type. It cannot turn an operation that has no conversion into a valid one.

**INVALID EXAMPLE:** An `int` variable cannot implicitly initialize a `byte`.

```camp
export int main()
{
    int x = 12;
    byte y = x;
    return y;
}
```

An `int` does not convert implicitly to `byte`. Writing `byte y = (byte)x;` makes the narrowing explicit and gives `12`. A cast can lose information. For example, converting `268` this way also gives `12`.

<a id="unsafe-conversions"></a>

## 3.3 Unsafe conversions

Write `unsafe` inside the cast before the type when a direct conversion overrides a protected restriction. The programmer takes responsibility for the assertion. The cast does not test the object or make inaccessible storage writable.

**INVALID EXAMPLE:** The cast removes `const` without `unsafe`.

```camp
export int main()
{
    int n = 3;
    const int* p = &n;
    int* q = (int*)p;
    return *q;
}
```

The storage belongs to a mutable local. Writing `int* q = (unsafe int*)p;` explicitly removes the restriction and this program returns `3`.

A conversion that requires an intermediate [raw carrier](#raw-carriers) still needs that step. A value that needs different components must be constructed in the required form. A forbidden conversion is an error even with `unsafe`. A warning about risk or a redundant `unsafe` marker is appropriate only for a conversion that is allowed.

<a id="numeric-conversions"></a>

## 3.4 Numeric conversions

Use the [numeric table](#conversion-reference-tables) for a typed numeric value. Ignore top-level `const` and `volatile` on the read. A change from signed to unsigned requires a cast. An unsigned integer converts implicitly to a strictly wider signed integer. For this table, natural integers rank between 32 and 64 bits on every target.

All integers convert implicitly to `float` and `double`, with possible loss of precision. `float` widens to `double`. Returning to `float` or converting a floating-point value to an integer requires a cast.

```camp
export int main()
{
    double d = -3.75;
    return 4 + (int)d;
}
```

This returns `1`. For this in-range value, conversion to `int` drops the fractional part toward zero, giving `-3`.

A character converts implicitly to an integer of at least 16 bits that covers its full [logical range][character-string-types]. Thus `wchar` converts to `ushort` but not `short`. An integer variable cannot implicitly supply a character. A fitting integer literal such as `65` can initialize a `char` directly. `char` widens to `wchar` or `uchar` and `wchar` to `uchar`. Crossing between native-code-page `achar` and any other character type requires a cast in either direction.

**INVALID EXAMPLE:** An integer cannot be cast to `bool`.

```camp
export int main()
{
    bool b = (bool)1;
    return b ? 1 : 0;
}
```

Use a comparison such as `bool b = 1 != 0;`. The program then returns `1`.

<a id="literal-conversions"></a>

## 3.5 Literal conversions

A *literal-shaped expression* is an unsuffixed numeric literal, a constant calculation made entirely from such literals and operators, or a conditional whose two arms are themselves literal-shaped. The Boolean condition can be computed at run time. Parentheses preserve this property. Named constants and suffixed literals do not have it.

A literal-shaped integer can supply any integer type that holds its exact result, and can also supply `float` or `double`. A literal-shaped floating-point expression can supply only `float` or `double` implicitly. Check the final constant value or every possible conditional arm recursively. An out-of-range value is an error at that expression. This applies to arguments, aggregate fields, array elements, compound assignments, operand matching and common type selection as well as ordinary assignment.

```camp
export int main()
{
    byte n = 5;
    return n;
}
```

This returns `5`. A sign on a literal is part of the range check, even through parentheses and nested signs. This admits the signed minimum, such as `-128` for `sbyte`, and preserves the supplied integral type. It does not relax the [checks on intermediate operations][constant-expressions]. Character literals have [their own fit rules][character-string-literals].

**INVALID EXAMPLE:** The `u` suffix gives `5u` a type that cannot implicitly convert to `byte`.

```camp
export int main()
{
    byte n = 5u;
    return n;
}
```

`5u` is a `uint`. It can initialize a `long` but cannot initialize this `byte`. Removing the suffix restores the preceding example. Likewise `5L` cannot implicitly supply `int` and `1.5d` cannot implicitly supply `float`.

<a id="enum-newtype-conversions"></a>

## 3.6 Enum and newtype conversions

An enum member already has its enum’s type. Conversion between an enum and an integer, or between distinct enums, requires an explicit cast. [Inferring the member name][enum-member-inference] does not convert an integer to an enum.

```camp
enum E: int { A, B }

export int main()
{
    E x = (E)1;
    return (int)x;
}
```

This returns `1`. The first cast gives the integer the type `E`. The second converts the enum value back to `int`.

A value newtype can give up its identity when a non-newtype destination has already been fixed. Apply the representation’s implicit conversions from there. A declaration, assignment, selected argument, return, targeted arm or element can fix that destination. An alias of the newtype keeps its identity.

**INVALID EXAMPLE:** An integer literal cannot acquire the `Count` identity implicitly.

```camp
newtype Count: int;

export int main()
{
    Count n = 3;
    return (int)n;
}
```

Use `Count n = (Count)3;`. The program then returns `3`. For an integer representation the ordinary explicit integer conversions apply in either direction, including width and constant checks. A literal used to acquire the newtype must fit its representation. To change between distinct newtypes, cast to the representation and then acquire the other identity explicitly.

A pointer-backed newtype unwraps through the implicit conversions of its pointer. An explicit cast directly into or out of that newtype requires the exact representation. Other pointer, integer and target restrictions still apply.

For `newtype N: int;`, a plain `N` can supply `int?`. Converting an existing `N?` to `int?` or an `int?` to `N?` requires an explicit cast in either direction. Apply the ordinary explicit cast to the payload, even when the value is absent. Copy the presence flag unchanged.

```camp
newtype N: int;
export int main()
{
    int? x = { 7, false };
    N? y = (N?)x;
    int? z = (int?)y;
    return z.specified ? 99 : z.value;
}
```

This returns `7`. Both casts preserve the stored payload and leave the flag clear. Converting a value does not reinterpret `N*`, `N[]` or an output slot as storage for `int`.

<a id="pointer-conversions"></a>

## 3.7 Pointer conversions

A pointer conversion must account for the pointee, the physical number of pointer levels, access qualifiers, lifetime and the target’s pointer domain. At equal depth, ordinary explicit casts can change one primitive or value-newtype pointer to another in that family, or one struct pointer to another struct pointer. Class and interface relationships have [separate rules](#class-interface-conversions).

Crossing unrelated data pointer families requires a [matching-depth intermediate pointer](#conversion-through-void-fn) unless a specific conversion applies. Changing depth requires at least `unsafe`, even through `void*`. A distributed pointer to multiple components cannot be collapsed into a single address this way.

A null address can be given a single-address pointer type. Before using `null` for a pointer to an expanded value, check [which pointers require `default`][default-values-null].

<a id="class-interface-conversions"></a>

## 3.8 Class and interface conversions

A derived class pointer converts implicitly to an exact base pointer when the target also permits the carrier conversion implicitly. Substitute actual arguments at every step through the bases. Deriving from `Box<int>` gives no conversion to `Box<uint>*`. Hidden capabilities do not change this rule.

```camp
class Base { }
class Derived: Base { }

export int main()
{
    Derived* p = null;
    Base* b = p;
    Derived* q = (unsafe Derived*)b;
    return q == null ? 7 : 0;
}
```

This returns `7`. The upcast is implicit. The reverse direction requires `unsafe`. The null address remains null.

Downcasts and side casts through a common class base require `unsafe`. Unrelated classes need a permitted raw intermediate. A shadow class keeps its visible base representation on upcast. Neither a downcast nor retrieving a compatible opaque pointer checks that a base object is a shadow instance.

<a id="obtaining-interface-pointer"></a>

### 3.8.1 Obtaining an interface pointer

A mutable class pointer can convert implicitly to an implemented interface pointer. Evaluate the source once. For a non-null pointer the selected `getInterface` accessor supplies the interface slot. A null pointer gives a null interface pointer without calling the accessor. This also holds for an explicit conversion.

Converting a fresh class allocation directly to an interface pointer requires an explicit interface cast. An interface pointer cannot release the allocated object. Keeping the owning class pointer in a local first allows the ordinary implicit conversion. The restriction also applies inside optional values, conditional arms and array initializers. Parentheses, `within` and casts to the concrete class pointer do not bypass it.

A mutable struct pointer or addressable mutable struct can supply an indirect interface value whose context points to the struct’s storage. Any temporary containing the table and context must live long enough. Const class or struct pointers, const struct locations and struct temporaries do not implicitly supply an interface pointer.

An interface pointer widens implicitly to an exact base interface when the carrier permits it. Narrowing and side casts cannot use that widening rule. A cast between unrelated interface pointer types is explicit and does not perform a runtime interface lookup. A class that does not implement the interface cannot supply an interface pointer by a direct cast, and a direct cast cannot recover a class pointer from an interface slot. Account for the extra indirection of an interface slot when using a raw intermediate. A table returned by `vtableof` is [evidence for a concrete receiver][typed-witnesses]. Reinterpreting an address cannot create the required instance slot or satisfy a witness’s receiver check.

<a id="callable-conversions"></a>

## 3.9 Callable conversions

A [callable conversion][callable-compatibility-ascription] must preserve the callable kind, compatible parameter and result slots, receiver, context, ownership, lifetime relationships, dependent constness, calling convention, target representation, error channel and completion protocol. A cast does not insert conversions for future arguments. A change that requires different components needs a new callable value.

A known function declaration can supply a matching delegate in an initializer, assignment, argument or return. Camp supplies the context-bearing entry point with a null context. A previously stored `fn` value cannot implicitly become a delegate this way.

A [callable newtype][callable-newtypes] converts implicitly to its compatible structural form. This preserves the components but drops access to members of the named type. A compatible structural value or unascribed function or method reference needs an explicit cast to acquire the name. An ascribed declaration already has it. A target-typed lambda can acquire it directly after signature and capture checks. To change identities, pass through the structural form and explicitly acquire the destination identity. Invocation itself needs no conversion.

<a id="expanded-value-conversions"></a>

## 3.10 Expanded value conversions

Convert the whole value under the rules for its form. A cast cannot silently change the number or meaning of components.

A plain payload can lift to a present optional. Between eligible optionals the payload conversion determines whether the conversion is implicit, explicit or unsafe. Convert the payload even when presence is clear and preserve the original flag. See [optional newtype casts](#enum-newtype-conversions).

```camp
export int main()
{
    int? x = 4;
    long? y = x;
    return (int)y.value;
}
```

This returns `4`. The payload widens to `long` and `y` stays present.

**INVALID EXAMPLE:** Casting a view cannot change its elements from `int` to `long`.

```camp
export int main()
{
    int[] a = { 2, 3 };
    long[] b = (long[])a;
    return 0;
}
```

Write `long[] b = { a[0], a[1] };` to create new storage and convert each element. Wrapping the views in optionals does not make the cast valid. [Opaque arrays][opaque-arrays] provide a distinct operation that preserves the pointer and count.

Converting `string`, `astring` or `wstring` to its matching read-only counted character view evaluates the source once. The elements must be read-only. For `string`, `const char[]` meets this requirement. `char[] const` protects only the view. After checking qualifiers, use the selected `getLength` only on the non-null path. Null gives a null element pointer and zero length. The same rule applies to a cast or an argument, where both components belong to a single argument. A direct call to the length accessor on a null receiver still traps.

<a id="annotated-storage-conversions"></a>

## 3.11 Annotated storage conversions

An annotation records a payload type and its storage representation. Use the following *conversion view* when checking conversions, initializers, receiver compatibility, overloads and callable slots. Keep the written type for declarations, metadata, symbols and generic identity. [Type names][type-value-inspection] have their own rule.

1. For a top-level integer carrier passed by value, use its payload. For an enum named `Color`, a `long<Color>` value selects the `Color` overload. Do not remove integer annotations inside a signature.
2. For `void<V>`, where `V` does not expand, use `V` recursively, including inside pointers, arrays and generic arguments. Preserve erased callable results at every depth. A conversion made possible by this rule does not make the original generic arguments identical.
3. Treat each remaining integer carrier as a distinct nominal value type over its storage integer. For instance, a pointer to `long<Color>` needs an explicit cast to `long*` or `Color*`. Adding pointee constness to the same carrier is implicit, subject to deeper qualification checks.

**INVALID EXAMPLE:** The value `300` exceeds the `byte` payload’s range.

```camp
export int main()
{
    int<byte> x = 300;
    byte y = x;
    return y;
}
```

`300` fits `int` but exceeds `byte`. Using `10` makes this program return `10`. An enum payload likewise supplies the context for enum member lookup.

<a id="converting-whole-storage"></a>

### 3.11.1 Whole objects and their addresses

For a non-expanding payload, pointers and views of the annotated and ordinary forms can convert implicitly in both directions with compatible qualifiers. Between disjoint types use the ordinary pointer family rules.

An expanding payload stays intact in `void<V>`. A read or write transfers one complete `V`. The explicit spelling `(void<V>)` is valid only when initializing `stackalloc` storage, supplying an `in void<V>` argument or writing into `void<V>` storage. It cannot create a free-standing value for `auto`.

A pointer to one such object can implicitly supply the separate component addresses of `V*`. They refer into the original object and preserve `const` and `volatile`. The reverse conversion is forbidden. Separate addresses need not belong to one object. Take the address of whole annotated storage to obtain a single pointer.

<a id="raw-carriers"></a>

## 3.12 Raw carriers

A *raw carrier* stores a value after some of its type information has been discarded. Converting to one and then recovering another type is called a *fence*. The programmer is responsible for the information lost at the first step, even if the second cast needs no `unsafe` marker.

| Carrier | Information retained |
|---|---|
| `void*` at the required depth | Data pointer domain, depth and protected qualifiers |
| `fn*` | Function pointer domain |
| `nint` or `nuint` | Signedness and target natural integer representation |
| `untyped` | Capacity to hold a raw scalar |

A data pointer converts explicitly to a natural integer. This erases pointee type, qualifiers, depth and lifetime. Explicit recovery takes the written destination facts.

```camp
export int main()
{
    int n = 5;
    nuint bits = (nuint)&n;
    int* p = (int*)bits;
    return *p;
}
```

On Windows x64 this returns `5` because `nuint` holds the address. The local is still alive when the recovered pointer is read.

For [annotated integer carriers][integer-carriers] with a data pointer payload, Camp requires support only for `nint` and `nuint`, subject to the [target’s width and pointer domain][type-argument-eligibility]. An implementation may reject a fixed-width carrier even if the pointer fits. Broader support is **not yet specified**. Natural integers are not a portable route for function pointers.

`untyped` can hold fitting scalar values, including Booleans, natural integers and raw or typed data and function pointers. Recover a representable scalar or pointer with an explicit cast. No further `unsafe` marker is needed solely for lost qualifiers, depth, lifetime, domain or signature. `untyped*` points at storage for that scalar and has no such erasing effect.

<a id="conversion-through-void-fn"></a>

## 3.13 Conversion through `void*` and `fn*`

A typed data pointer can supply `void*` while retaining restrictions on access. Recovery requires an explicit destination type.

```camp
export int main()
{
    int n = 6;
    void* data = &n;
    int* p = (int*)data;
    return *p;
}
```

This returns `6`. For a two-level data pointer use `void**` to keep the same depth. Erasing the pointee does not authorize changing the target domain, removing qualifiers or crossing into function pointers.

A raw `fn*` loses the result, parameters, nominal identity, calling convention and callable lifetimes. Recover a concrete signature before calling it.

```camp
int twice(int x) => 2 * x;

export int main()
{
    fn* raw = (fn*)twice;
    fn int(int) f = (fn int(int))raw;
    return f(3);
}
```

This returns `6`. The cast back asserts the signature of `twice`. A compatible context-free `fn` newtype can also supply `fn*` implicitly. Crossing function pointer domains needs target permission or a stronger raw carrier.

A plain result and a protected erased result, or an integer carrier parameter and its payload, can require a `fn*` fence between function pointers. Such a cast does not adapt the actual calling contract. A complete delegate cannot convert to `fn*`, a natural integer or `untyped`. If using its `.call` separately, retain or reconstruct the matching context. Single-use, asynchronous and iterator values also require their full components.

<a id="lifetime-qualifier-casts"></a>

## 3.14 Lifetime and qualifier casts

A [value copy][qualifier-copies] drops top-level `const` and `volatile`. A cast can qualify its result. A qualifier inside a pointer still protects the storage at that level. For example, `int[] const*` points to a protected view, so converting it to `int[]*` would give the caller a way to replace the view.

Adding `const` or `volatile` is implicit where the rest of the conversion permits it. Removing either through a typed pointer or recovery through `void*` or `fn*` requires [`unsafe`](#unsafe-conversions). A scalar erasure through a natural integer or `untyped` already discards the qualifiers.

Use `(scoped)`, `(unscoped(owner))` or `(escaped)` before a value to assert a [lifetime][explicit-lifetime-overrides]. Here `owner` identifies the lifetime anchor. A cast can combine this assertion with a type, as in `(escaped const char[])`. It changes the analysis of the value without extending the storage’s actual duration. The local itself takes its lifetime from the values stored in it. No local declaration, including loop, output and catch variables, can carry a lifetime annotation.

A direct change of lifetime contract between concrete callable types requires `unsafe`. A callable newtype stands for its callable type here, whether the cast leaves it or arrives at it. Such a contract can relate a hidden context, receiver, parameters and returned value. Passing a function pointer through `fn*` first erases that contract.

<a id="target-dependent-conversions"></a>

## 3.15 Target-dependent conversions

After checking type identity and structural relationships, apply access, lifetime and pointer-depth restrictions. Then apply the target’s policy for data pointers, function pointers or natural integers. The target can require an explicit cast, `unsafe` or a raw intermediate, or forbid the conversion. ABI slots must be compatible. A slot cannot insert a value conversion. A conversion rejected because of the selected target must be diagnosed as a target restriction.

For example, a target may allow a `_near` pointer value to convert implicitly to a `_far` pointer. That permission does not extend through arrays of pointers, callable parameters or invariant generic arguments. An optional converts its payload and preserves its flag.

For [configured types][conditional-type-function-aliases], check only pairs that can occur under the same conditions. Use the strictest requirement. If both choices follow the same flag, `short` or `long` converting to `int` or `long` requires just `short` to `int` and `long` to `long`. A literal or constant must fit every reachable destination, using the selected widths and specifiers.

If an integer’s signedness still varies, first narrow the configuration or convert to a fixed-width integer before division, remainder, right shift, ordered comparisons, `/=`, `%=`, `>>=`, implicit integer widening or conversion to floating point. Equality, addition, subtraction, multiplication, other bitwise operations and same-type stores remain available when each arm permits them.

<a id="conversion-reference-tables"></a>

## 3.16 Conversion reference tables

<a id="implicit-numeric-table"></a>

### 3.16.1 Implicit numeric conversions

Each row lists destinations other than the source type itself. Use this table for typed values, including operator operands and candidates for inference. Other numeric conversions require a cast. The [literal rules](#literal-conversions) apply separately. Never apply the table recursively to a pointer or an existing array’s elements.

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

<a id="conversion-actions"></a>

### 3.16.2 Choosing the required form

| Conversion | What the source must do |
|---|---|
| Implicit | Supply the value directly. |
| Explicit | Write the destination type in a cast. |
| Unsafe | Include `unsafe` in the cast. |
| Fence required | Erase through a permitted raw carrier, then recover the required type. |
| Reconstruction required | Build a new value with the required components. |
| Forbidden | Change the operation or the types. No cast authorizes it. |

<!-- references -->

[best-common-type]: 2-02-expressions-operators-inference.md#best-common-type
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[callable-newtypes]: 4-02-callables-lambdas-captures.md#callable-newtypes
[character-string-literals]: 2-02-expressions-operators-inference.md#character-string-literals
[character-string-types]: 2-01-types-values-storage.md#character-string-types
[conditional-type-function-aliases]: 1-03-configuration-availability.md#conditional-type-function-aliases
[constant-expressions]: 2-02-expressions-operators-inference.md#constant-expressions
[default-values-null]: 2-01-types-values-storage.md#default-values-null
[enum-member-inference]: 2-02-expressions-operators-inference.md#enum-member-inference
[explicit-lifetime-overrides]: 3-04-lifetimes-escaping-values.md#explicit-lifetime-overrides
[integer-carriers]: 4-01-generics-representations-capabilities.md#integer-carriers
[opaque-arrays]: 2-04-arrays-fixed-storage-slices.md#opaque-arrays
[qualifier-copies]: 3-03-constness-signature-compatibility.md#qualifier-copies
[target-typing]: 2-02-expressions-operators-inference.md#target-typing
[type-argument-eligibility]: 4-01-generics-representations-capabilities.md#type-argument-eligibility
[type-value-inspection]: 2-02-expressions-operators-inference.md#type-value-inspection
[typed-witnesses]: 3-08-interfaces-dynamic-dispatch.md#typed-witnesses
[value-in-out-parameters]: 3-01-functions-parameters-calls.md#value-in-out-parameters

<!-- /references -->
