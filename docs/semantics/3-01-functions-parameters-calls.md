<a id="functions-parameters-calls"></a>

# 1. Functions, parameters and calls

This section describes how to declare a function, pass arguments, select an overload and return a result.

See [Expression evaluation and side effects][expression-evaluation-side-effects] for the general rules governing argument expressions.

## Contents

- [1.1 Function declarations](#function-declarations)
- [1.2 Return types and return values](#return-types-return-values)
- [1.3 Parameter declarations](#parameter-declarations)
- [1.4 Value, `in` and `out` parameters](#value-in-out-parameters)
  - [1.4.1 Passing an input](#passing-inputs)
  - [1.4.2 Supplying a destination](#passing-outputs)
  - [1.4.3 When the address matters](#pointer-or-reference-parameter)
- [1.5 Passing views and optionals](#grouped-parameters)
- [1.6 Argument evaluation](#argument-evaluation)
- [1.7 Positional and named arguments](#positional-named-arguments)
  - [1.7.1 Combining arguments](#combining-arguments)
  - [1.7.2 Receivers, outputs and errors](#special-call-arguments)
  - [1.7.3 Which names are available?](#argument-name-source)
- [1.8 Defaults and compiler-supplied arguments](#default-arguments)
  - [1.8.1 Declared defaults](#declared-defaults)
  - [1.8.2 Allocator arguments](#allocator-arguments)
  - [1.8.3 Capability arguments](#capability-arguments)
- [1.9 Caller information and source capture](#caller-information-source-capture)
- [1.10 Output variable declarations](#output-variable-declarations)
- [1.11 Overload families](#overload-families)
  - [1.11.1 What the declarations must share](#overload-family-shape)
  - [1.11.2 Where a selector is allowed](#overload-declaration-limits)
- [1.12 Overload selectors](#overload-selectors)
  - [1.12.1 Choosing an entry](#independent-selector-types)
  - [1.12.2 Selecting by an output](#output-selectors)
- [1.13 Concrete overload names](#concrete-overload-names)
  - [1.13.1 How the suffix is formed](#selector-name-fragments)
- [1.14 Generic call inference](#generic-call-inference)
- [1.15 Call-site storage and temporary values](#call-site-storage-temporary-values)

<a id="function-declarations"></a>

## 1.1 Function declarations

A function declaration gives a result type, a name and a parenthesized list of parameters. An empty list takes no arguments. A definition supplies a block or uses `=>` followed by an expression and a semicolon. A call can precede the definition. An [external declaration][external-declarations] describes a function supplied elsewhere.

```camp
int pack(int high, int low = 2) => 10 * high + low;

export int main() => pack(low: 5, high: 3) + pack(1);
```

This returns `47`. The first call supplies both numbers by name. The second uses the default for `low`. The result expression works just like a return from a block.

[Visibility][file-module-public-visibility] determines which files can name the function. A [requirement][declaration-requirements] limits where it can be called. A [method][receivers-this] also has an owner or receiver.

<a id="return-types-return-values"></a>

## 1.2 Return types and return values

A function returning `void` produces no value. Otherwise every reachable normal exit must [return][return] a value convertible to the declared type. A function that [throws][throwing-an-error] need not produce a result on that path.

A call has one declared result even when the result has several [components][expanded-values]. Its type, [constness][return-values-output-parameters] and [lifetime][returned-values-output-parameters] apply to the whole value. They survive storage in a temporary, transfer through a completion callback and return through separate native slots.

An `out` parameter is a separate destination supplied by the caller. An erased result `void<T>` cannot be optional. A function can instead return a Boolean and supply a value through an output.

<a id="parameter-declarations"></a>

## 1.3 Parameter declarations

Declare the type before the name. Keep each parameter name distinct. A parameter’s position, mode, type and any default affect how callers supply it. A [top-level `const` or `volatile`][qualifier-declarations] is an error on a parameter or result. A parameter such as `const int* p` is valid because the qualifier applies to the integer.

In a [callable type][callable-types], an unnamed parameter gets `arg` followed by its zero-based position. Written names still count. A hidden context takes position zero in delegate, single-use, async and iterator protocol signatures, so their first anonymous argument starts at `arg1`. A generated name cannot conflict with a written name, context or expanded component. Diagnose the conflict at the declaration. Keep the parameter name in diagnostics even when its value has several native components.

Write ordinary parameters first, including any with defaults. Then come [`within`][allocation-contexts-within] and [generic capabilities][generics-representations-capabilities], in their declared order. When there is a [`thrown` parameter][error-channels-thrown], put `within` before it and all capabilities after it. With no error parameter, capabilities and `within` can appear in either order. A misplaced parameter is an error at the declaration. Generated result slots do not count.

An underscore-prefixed word before a comma, `)` or `=` can fill an open [type specifier][type-specifiers] position on an unnamed parameter. In `int* _targettype _value = null`, the explicit specifier leaves `_value` as the name.

<a id="value-in-out-parameters"></a>

## 1.4 Value, `in` and `out` parameters

A parameter’s mode tells the caller what the function needs. A value parameter gives the function its own copy. An `in` parameter lets it read a value by reference. An `out` parameter gives it a destination for a result.

<a id="passing-inputs"></a>

### 1.4.1 Passing an input

With a value parameter such as `Size size`, changing `size` changes only the function’s copy. With `in Size size`, the function can read the caller’s struct without requiring a separate copy. The caller writes an ordinary expression in either case.

```camp
struct Size { int width; int height; }

int area(in Size size) => size.width * size.height;

export int main()
{
    Size box = { 3, 4 };
    return area(box) + area({ 2, 5 });
}
```

This returns `22`. The first call can use the storage of `box`. The second needs [temporary storage](#call-site-storage-temporary-values) for the initializer. An argument that needs a conversion also uses a temporary of the parameter type. In an async function the reference can be read only [before the first suspension][suspension-lifetime-boundaries].

**INVALID EXAMPLE:** The assignment replaces the input `size`.

```camp
struct Size { int width; int height; }

void reset(in Size size) { size = default; }

export int main()
{
    Size box = { 3, 4 };
    reset(box);
    return box.width;
}
```

Direct assignment to an `in` parameter is an error even when the argument is a writable variable. To reset the caller’s variable, the declaration needs `out Size size` and the call needs `reset(out box)`. With those changes the program returns `0`.

An `in` parameter is `const` at its top level, as a local declared `const Size size` is: the function cannot write the parameter, its fields or its fixed arrays, while storage that a pointer or a view in it refers to [stays writable][constness-through-pointers-views].

**INVALID EXAMPLE:** The write changes a field of the input `size`.

```camp
struct Size { int width; int height; }

void widen(in Size size) { size.width++; }

export int main()
{
    Size box = { 3, 4 };
    widen(box);
    return box.width;
}
```

A write through a pointer field is valid, because that storage is not part of the input. This returns `5`.

```camp
struct Counter { int* total; }

void add(in Counter counter, int amount) { *counter.total = *counter.total + amount; }

export int main()
{
    int total = 2;
    Counter counter = { &total };
    add(counter, 3);
    return total;
}
```

**Rationale (non-normative)**

If the function could replace its input, the same assignment could change the caller’s variable in one call and only a temporary in another. The caller would have to know which conversions occurred to predict the effect.

<a id="passing-outputs"></a>

### 1.4.2 Supplying a destination

An `out` argument lets the function deliver a result to a local, field, element, dereference or forwarded output of the required type. The caller need not initialize a local before supplying it. The call can also [declare the local](#output-variable-declarations). The function must assign the output before reading it and on every path that returns normally. A path that throws can leave it unassigned.

This distinction is useful in generic code. A function can read either of two inputs and write the chosen value without knowing its size when the function is declared.

```camp
void choose<T>(bool left, in T a, in T b, out T result, sizeof(T))
{
    if (left) result = a;
    else result = b;
}

export int main()
{
    choose(false, 3, 8, out int n);
    return n;
}
```

This returns `8`. The caller supplies the two inputs as expressions and declares `n` where the result will go. Camp infers `int` and supplies its size.

For a [void-represented type parameter][representation-selection] `T`, a plain by-value `T` input is invalid even when its size is known. Both `in T` and `out T` require a [size capability](#capability-arguments) in the signature or retained by the receiver. A fixed integer representation follows the ordinary parameter rules.

Every output needs an argument, including a trailing output. Outputs cannot be collected by a declaration such as `auto (a, b)`.

**INVALID EXAMPLE:** The call omits the required output.

```camp
void f(out int n) { n = 3; }

export int main()
{
    f();
    return 0;
}
```

Writing `f(out _);` [discards][intentional-discard] the value. The call still executes.

<a id="pointer-or-reference-parameter"></a>

### 1.4.3 When the address matters

A pointer parameter passes an address as a value. A function receiving a mutable pointer can read an object’s existing value and update it. With `out`, the caller can supply uninitialized storage and rely on the function to assign it on every normal return.

A pointer also lets the caller pass `null` when the function allows it. An `in` or `out` parameter of type `Size` always gives the function storage for a `Size`. Neither side has to spell an address or a dereference.

```camp
struct Size { int width; int height; }

int area(const Size* size) => size == null ? 0 : size.width * size.height;

export int main()
{
    Size box = { 3, 4 };
    return area(&box) + area(null);
}
```

This returns `12`. Here `null` means there is no box. A pointer also allows access to a [non-copyable type][copyable-non-copyable-types] such as a class or fixed struct. An `in` parameter requires a copyable type even though the function receives a reference.

The mode applies to the parameter itself. For `in int* p` the input is a pointer. Assigning to `p` is invalid, but writing through `*p` is allowed when the [pointed-to storage][const-qualifier] is writable. With `const Size* size` above, the pointed-to struct is read-only through `size`.

<a id="grouped-parameters"></a>

## 1.5 Passing views and optionals

An array view is one argument. The function receives the view’s length along with access to its elements. Passing a slice gives the function the length of that slice. An optional is also one argument, whether it holds a value or is absent.

```camp
int total(int[] items, int? extra = default)
{
    return (int)items.length + (extra.specified ? extra.value : 0);
}

export int main()
{
    int[] values = { 2, 4, 6 };
    return total(extra: 5, items: values) + total(values);
}
```

This returns `11`. The first call supplies a three-element view and a present `5`. The second passes the same view and leaves `extra` absent. Neither call needs a separate length or presence argument.

A named argument uses the declared name, such as `items`. An initializer can supply the parts of a value together. The [native representation][expanded-parameters-results] introduces no additional parameters that a caller can name.

**INVALID:** `total(items_length: 3)` names no parameter of `total`.

<a id="argument-evaluation"></a>

## 1.6 Argument evaluation

Each supplied argument expression is evaluated once. A receiver, view or converted string that supplies several components still comes from one evaluation. The order in which ordinary argument expressions run is **unspecified**. Neither the order of parameter declarations nor the order of named arguments establishes a sequence of effects. Use separate statements when one operation needs the result of another.

A call in a skipped [conditional arm][conditional-expressions] has no argument effects. [Preparing a result][evaluation-order], [capturing arguments with `postpone`][postponed-context-lifetime] and [starting an awaited call][suspension-resumption] each require source order. [Property updates][property-assignment] also specify when to evaluate the receiver, indices and value.

<a id="positional-named-arguments"></a>

## 1.7 Positional and named arguments

A positional argument fills the next parameter in declaration order, starting with the first. A named argument `name: expression` fills the parameter with that exact name, wherever it appears. The same rules apply to functions, methods, constructors and calls through callable values.

```camp
int format(int a, int b = 2, int c) => 100 * a + 10 * b + c;

export int main() => format(1, c: 5) + format(c: 4, a: 1, b: 0);
```

This returns `229`. In the first call, naming `c` lets the caller omit `b` and use its default of `2`, giving `125`. In the second, each name identifies its parameter independently of the order in the call. These rules determine which value goes where. They do not determine [evaluation order](#argument-evaluation).

<a id="combining-arguments"></a>

### 1.7.1 Combining arguments

The positional arguments form an unbroken sequence at the start of the call. There is no empty argument spelling for skipping a parameter. After the first named argument or `catch`, only named arguments and `catch` may follow.

**INVALID EXAMPLE:** The positional argument `1` follows a named argument.

```camp
int format(int a, int b = 2, int c) => 100 * a + 10 * b + c;

export int main() => format(c: 5, 1);
```

Both `format(1, c: 5)` and `format(c: 5, a: 1)` give `125`.

**INVALID:** `format(1, 5)` supplies `a` and `b`, leaving `c` missing. To pass all three arguments positionally, write `format(1, 2, 5)`.

Each parameter can be supplied only once. An unknown name, a repeated name, an extra argument or an omitted required parameter is an error. A default permits omission. It does not prevent a positional argument from filling that position.

**INVALID EXAMPLE:** The positional argument already fills `high`.

```camp
int pack(int high, int low = 2) => 10 * high + low;

export int main() => pack(1, high: 3) + pack(1);
```

Changing the first call to `pack(low: 5, high: 3)` gives `47` for the program.

<a id="special-call-arguments"></a>

### 1.7.2 Receivers, outputs and errors

In a method call the expression before the dot supplies the receiver. The first positional argument inside the parentheses fills the first remaining ordinary parameter. A [range][range-aware-parameters] can fill two consecutive parameters. Neither can then be supplied again by name.

An output needs an `out` argument, by position or by name. In `read(result: out n)` the name before the colon selects the parameter and `out` marks the argument. The name in `out int n` declares the caller’s local. It does not select a parameter named `n`.

**INVALID:** `read(out result: n)` writes `out` before the name of the parameter.

An argument list can contain at most one [`catch` argument][catch-arguments], before or after named arguments. It selects the `thrown` parameter. Ordinary positional arguments skip that parameter, and naming it with `name: expression` is an error. Omitting `catch` follows the [error propagation rules][implicit-error-propagation].

<a id="argument-name-source"></a>

### 1.7.3 Which names are available?

A direct call uses the names in the declaration it calls. An interface or virtual call uses the declaration visible through the receiver’s static type. A [callable value][callable-types] uses the names in its type, which can differ from the names in the implementation.

```camp
int pack(int high, int low) => 10 * high + low;

export int main()
{
    fn int(int tens, int) f = pack;
    return f(arg1: 4, tens: 2);
}
```

This returns `24`. The first parameter of `f` is `tens` and the unnamed second parameter is [automatically named](#parameter-declarations) `arg1`. A call to `pack` itself uses `high` and `low`.

**INVALID:** `f(arg1: 4, high: 2)` uses a name that belongs to `pack` alone.

Names survive storage in fields, passing through callable parameters and inferred copies. They do not affect structural type identity. A hidden context cannot be supplied by the caller.

Through a [conditional alias][configuration-function-aliases], a named argument must identify the same position by the same name in every reachable alternative. A fully positional call can still work when only the names differ.

<a id="default-arguments"></a>

## 1.8 Defaults and compiler-supplied arguments

An omitted argument can take its value from a declared default or from the calling context. Camp first selects the callable and binds the written arguments. It then fills the remaining positions using that callable’s signature.

<a id="declared-defaults"></a>

### 1.8.1 Declared defaults

A parameter followed by `=` and a default expression can be omitted. An ordinary default must be a [constant expression][constant-expressions] compatible with the parameter’s type even when all calls supply the argument. [Caller information and source capture](#caller-information-source-capture) and [receiver-relative indices][index-aware-parameters] have special rules.

An ordinary parameter with a default may precede a required ordinary parameter. Positional arguments never skip a parameter. To omit the earlier argument, supply the later one [by name](#positional-named-arguments). This includes an [`out` argument](#special-call-arguments).

In an [overload declaration](#overload-family-shape), only parameters **after** the selector may have defaults. A [prepared buffer][prepared-result-declarations] cannot precede a required ordinary parameter. [Compiler-supplied parameters](#parameter-declarations) keep their own ordering rules.

```camp
inline int BASE = 3;

int read(int n = BASE * 2) => n;

export int main() => read();
```

This returns `6`. The name `BASE` resolves where `read` is declared. A caller can supply its own value for `n` without needing access to `BASE`.

An explicit `default` is an argument in its own right. It supplies the [default value of the type][default-values-null].

```camp
int read(int? n = 4) => n.specified ? n.value : 1;

export int main() => read() + read(default);
```

This returns `5`. The omitted argument supplies a present `4`. Explicit `default` supplies an absent optional, so the second call returns `1`.

Direct calls use the declaration reached by the call. Calls through an interface, a virtual base declaration or a [callable newtype][callable-newtypes] use the defaults on that contract. An implementation does not contribute a second set. An [override][overrides] can omit an inherited default or repeat it exactly. Structural callable types cannot declare defaults, even when nested inside a newtype. An unresolved conditional alias requires a common default with the same meaning in every reachable arm.

**Rationale (non-normative)**

Putting required parameters first usually makes a function easier to call. Callers can then leave off the remaining arguments without naming any parameters. When an existing parameter gains a default, keeping it in place preserves the meaning of existing positional calls.

<a id="allocator-arguments"></a>

### 1.8.2 Allocator arguments

An omitted `within` parameter receives the [active allocator][allocation-contexts-within]. An explicit argument overrides that choice for the call. It uses an ordinary position or the parameter’s declared name. The `within` keyword belongs to the declaration. It cannot prefix an argument.

<a id="capability-arguments"></a>

### 1.8.3 Capability arguments

A generic function can declare what it needs to know about a type. Each such capability is a parameter. The caller can omit it when Camp can supply the information for the actual type.

| Parameter | Name for a named argument | What the function receives |
|---|---|---|
| `sizeof(T)` | `sizeof_T` | The [size needed to copy or lay out a value][size-capabilities] of `T`. |
| `typenameof(T)` | `typenameof_T` | The [type name][type-name-capabilities] of `T`. |
| `vtableof(T: I)` | `vtableof_T_I` | An [interface witness][interface-witness-capabilities] for using `T` through `I`. |

```camp
void copy<T>(in T source, out T destination, sizeof(T))
{
    destination = source;
}

export int main()
{
    int n = 7;
    copy(n, out int first);
    copy(first, out int second, sizeof_T: sizeof(int));
    return second;
}
```

This returns `7`. In both calls `T` is `int`. The first call lets Camp supply `sizeof(int)`. The second supplies it explicitly using the name from `copy`’s declaration.

**INVALID:** `sizeof_T: sizeof(uint)` describes another type, even when the two sizes are equal. An ordinary byte count such as `sizeof_T: 4` also fails.

Allocator and capability parameters cannot declare defaults. A positional argument fills the next non-`thrown` position even if its kind would fit a later capability. A named argument selects exactly the named parameter. In a callable type with a concrete operand, the name uses that operand, for example `sizeof_int`.

After type substitution, each capability must describe the requested type and operation. A string cannot stand in for a type name, nor a raw pointer for a witness. A witness for a derived interface also satisfies a request for an interface it inherits. A signature can request at most one witness per type parameter. An instance method cannot replace a witness already retained for that parameter by its class.

A generic caller can [forward a capability or use one retained by the receiver][capability-forwarding-retention]. The caller can write the corresponding expression, pass an available capability by name or leave it implicit. For example, when `f<T, U>` calls `pair<U, T>`, the size of `pair`’s first type argument comes from `sizeof(U)` in `f`. If the caller lacks the required capability, the call is invalid even if the callee never uses it.

<a id="caller-information-source-capture"></a>

## 1.9 Caller information and source capture

A default can obtain information about the call that omitted the argument. These substitutions happen at the invocation, including calls through bound methods, interfaces and imported declarations. A wrapper must pass the captured information on explicitly if its caller’s location is needed.

```camp
uint where(uint line = caller(sourceline)) => line;

export int main() => (int)where();
```

This returns `3`, the line of the call. An explicit argument would take precedence.

| Default | Value supplied |
|---|---|
| `caller(sourceline)` | The one-based line on which the call begins, as a `uint`. |
| `caller(sourcefile)` | The caller’s mapped file name as a `string`. |
| `caller(functionname)` | The visible function or member name, including an overload suffix, `create` or `destroy`. |
| `caller(qualifiedname)` | The same name with its effective namespace and owner, using `::` for namespaces and `.` for members. |
| `caller(propertyname)` | The property name without the accessor prefix, inside a recognized getter or setter, including an indexed one. |
| `sourceof(n)` | The text of the argument bound to parameter `n`, or the empty string if omitted. |

The names are source names, even in generated adapters. Outside an accessor, a caller must supply the property-name argument explicitly. An unavailable default is an error at the call.

Use one listed selector for `caller` and one unqualified name of another parameter in the same signature for `sourceof`. Arbitrary expressions are errors. These forms are special only in defaults. Other uses of `caller` follow ordinary lookup.

Capture the original argument expression before rewriting property access, ranges, outputs or components. Remove comments, trim the ends and collapse runs of outside whitespace to a single space. Keep tokens distinct and preserve literals and escapes exactly. An omitted argument gives empty text even when it has its own default.

```camp
using Std;

void show(int n = 0, string text = sourceof(n))
{
    Console.writeLine(text);
}

export int main()
{
    show(2 + 3);
    show();
    return 0;
}
```

This prints `2 + 3` on the first line and an empty line on the second. The first argument evaluates to `5`, but `sourceof` captures the expression the caller wrote. The second call omits `n`.

File names are relative to the build file’s directory or, for loose files, the request’s working directory. With explicit mapping roots, use the longest containing root under host path comparison. A missing match or two distinct files mapping to the same relative name is an error. Absolute file names ignore the roots.

<a id="output-variable-declarations"></a>

## 1.10 Output variable declarations

An argument such as `out int n` declares a local at that point. `out auto n` takes the output parameter’s type. Likewise `catch auto fault` takes the error parameter’s type. A declaration gives a name scope. Reading its value also requires [definite assignment][conditional-output-assignment].

| Where an output is declared | Where the name remains in scope |
|---|---|
| Expression statement, initializer, return, labeled statement, `if` condition or `switch` selector | Through the enclosing block, including alternative branches. |
| `while` or `for` condition, `for` initializer expression or `foreach` collection | Through that loop, including the `for` iteration step. |
| `for` iteration expression or `do` condition | Only in that clause. |
| Unbraced body or expression-bodied member or lambda | Through the embedded statement with its alternatives, or through the expression. |
| Switch section | Through the switch. Entry through another label need not have assigned the local. |

A declaration cannot duplicate or shadow a name in scope, including a parameter. Separate loop scopes can reuse the name.

<a id="overload-families"></a>

## 1.11 Overload families

An overload family lets callers use one name for several functions or methods. Each declaration marks one parameter with `overload`. The type of the argument for that parameter, called the **selector**, determines which member of the family the call uses.

```camp
int score(int baseValue, overload int value, int scale = 1) => baseValue + value * scale;
int score(int baseValue, overload bool value) => value ? baseValue : 0;

export int main() => score(value: true, baseValue: 5) + score(2, 3, scale: 2);
```

This returns `13`. The first call supplies `value` by name. Its type selects `scoreBool`, which returns `5`. In the second call the second positional argument selects `scoreInt`, which accepts the extra `scale` argument and returns `8`.

<a id="overload-family-shape"></a>

### 1.11.1 What the declarations must share

The declarations under one name in the same scope and on the same owner or receiver must agree on whether they form an overload family. Mixing an ordinary declaration with overload entries is an error.

| Part of the signature | Rule across the family |
|---|---|
| Before the selector | Same parameter names, modes and resolved types in the same order. The same grouping of source arguments and the same attributes affecting calls, including [`@index`][index-aware-parameters] and [`@range`][range-aware-parameters]. No defaults. |
| Selector | Same name and position, counting from the first parameter supplied in the argument list. The receiver does not count. Each selector type must give a distinct [concrete name](#concrete-overload-names). No default. |
| After the selector | Parameters can differ in number, names, modes, types and defaults. The selected declaration determines what the caller must supply. |

The common part lets Camp locate the selector before it knows which declaration applies. For example, if one entry accepted a range where another expected a single index, the same written argument could fill two parameters in one entry and only one in the other.

**INVALID EXAMPLE:** The first parameter has a different name in the two declarations.

```camp
int score(int baseValue, overload int value, int scale = 1) => baseValue + value * scale;
int score(int start, overload bool value) => value ? start : 0;

export int main() => score(value: true, baseValue: 5) + score(2, 3, scale: 2);
```

Renaming `start` to `baseValue` throughout the second declaration restores the first example.

<a id="overload-declaration-limits"></a>

### 1.11.2 Where a selector is allowed

A selector can be the first ordinary parameter or follow a common sequence of required ordinary parameters. A default on the selector or any earlier parameter is an error at the declaration, even if every entry specifies the same default or every call supplies the argument. [Compiler-supplied parameters](#parameter-declarations) must follow the selector.

The selector cannot be `this`, a `thrown` parameter or a [prepared result parameter][prepared-result-declarations]. When the declaration includes `prep`, the selector must precede it. Constructors and destructors cannot form overload families.

The common parameters can be generic. Their structure must match after any enclosing type arguments have been substituted. A type parameter alone cannot be a selector because it supplies no concrete name. An [annotated erased type][annotated-storage-conversions] or carrier is also invalid as a selector, including under pointers or arrays.

An [override][override-compatibility], interface implementation or [callable ascription][callable-compatibility-ascription] must preserve the contract’s use of overloading, selector name and position, and the common parameters. Each concrete entry must also satisfy the usual signature rules for that contract.

<a id="overload-selectors"></a>

## 1.12 Overload selectors

If a name resolves to a single declaration, that declaration supplies the argument types directly. When several entries are visible, Camp finds the selector by parameter name or position. A named selector can appear before the arguments for earlier parameters. A preceding [range][range-aware-parameters] fills its start and count before Camp locates the selector. For an [overloaded setter][overloaded-accessors], the assigned value can supply the selector.

<a id="independent-selector-types"></a>

### 1.12.1 Choosing an entry

The selector argument needs a static type that can be determined independently of the candidate declarations. Camp uses that type to find the [concrete entry](#concrete-overload-names). The desired result type and the other arguments do not influence that choice. Camp does not rank candidates by the conversions each would need. For example, the literal `1` selects an `int` entry. If the choices are `byte` and `long`, an explicit cast such as `(byte)1` supplies the intended type.

**INVALID EXAMPLE:** `default` needs a target type, so it cannot choose between `int` and `bool`.

```camp
int score(int baseValue, overload int value) => baseValue + value;
int score(int baseValue, overload bool value) => value ? baseValue : 0;

export int main() => score(5, default);
```

Calling `scoreBool(5, default)` selects the entry first and returns `0`.

Bare `null`, an untargeted lambda and an initializer that needs a target type have the same problem. A list with an [independent element type][array-literals] can select an entry. An empty list or one with named elements cannot. An explicit cast can give an expression an independent type where the conversion is valid.

A newtype keeps its own identity. An annotated argument uses the payload type. A [configuration-dependent expression][configured-expression] whose type varies across the remaining alternatives needs narrowing before it can select an entry.

A primitive string first selects its own entry. If that entry is absent, Camp also looks for the corresponding constant character view.

```camp
int pick(overload const char[] text) => 3;
int pick(overload bool text) => 2;

export int main() => pick("hello");
```

This returns `3`. There is no `string` entry, so the text selects the `const char[]` entry. An [interpolated string][interpolated-string-syntax] uses its concrete text type, or `string` without a stronger target. It cannot select a callable parameter in place of a text parameter. An ambiguous selection is an error.

Once an entry is selected, [generic inference](#generic-call-inference), [dependent constness][dependent-constness-constof], argument conversions and defaults apply to that declaration. A missing selector, a missing entry or a call that fails its selected signature is an error. Camp does not try other entries to repair the call.

<a id="output-selectors"></a>

### 1.12.2 Selecting by an output

For `overload out` the caller supplies `out` and a destination whose type is already known. An existing variable, an explicit declaration or a typed discard provides that type.

```camp
void read(int key, overload out int value) { value = key; }
void read(int key, overload out bool value) { value = key != 0; }

export int main()
{
    read(7, out int n);
    read(0, out bool flag);
    return flag ? 0 : n;
}
```

This returns `7`. The first destination selects `readInt` and the second selects `readBool`. The type of `key` is the same in both calls.

**INVALID:** `read(7, out auto n)` needs the selected declaration to infer `n`. Likewise, `out _` supplies no type with which to choose an entry.

<a id="concrete-overload-names"></a>

## 1.13 Concrete overload names

Each entry has a callable name made from the shared name and the selector’s [type fragment](#selector-name-fragments). A call using that name goes straight to the declaration. This lets the caller supply a target-dependent expression or take a reference to one entry.

```camp
int score(int baseValue, overload int value) => baseValue + value;
int score(int baseValue, overload bool value) => value ? baseValue : 0;

export int main()
{
    fn int(int, int) add = scoreInt;
    return add(2, 3) + scoreBool(7, default);
}
```

This returns `5`. The reference to `scoreInt` supplies the function stored in `add`. The call to `scoreBool` gives `default` the target type `bool`.

**INVALID:** In `fn int(int, int) add = score;` the name `score` denotes a family. Even an explicit function type cannot turn a choice between entries into a [function reference][function-method-references]. The reference needs a concrete name or a wrapper.

<a id="selector-name-fragments"></a>

### 1.13.1 How the suffix is formed

Only the selector type contributes to the suffix. Changing the result type, moving the selector past a common key or adding a trailing parameter cannot distinguish two entries.

| Selector type | Contribution |
|---|---|
| Primitive | The primitive’s name fragment, for example `Int`, `UInt`, `NUInt`, `Bool` or `AString`. |
| Alias or newtype | An alias uses its target. A newtype contributes its own name, as do other named types. |
| Pointer, optional or qualified type | The underlying fragment. Indirection, optionality and qualifiers add no distinguishing text. |
| Array view | The element fragment followed by `Array` for each array level. |
| Callable | The callable kind. Its individual parameter and result types do not distinguish entries. |

```camp
int read(overload int* p) => *p;
int read(overload int[] p) => p[0];

export int main()
{
    int n = 7;
    int[] data = { 2, 3 };
    return readInt(&n) + readIntArray(data);
}
```

This returns `9`. The pointer contributes `Int` and the view contributes `IntArray`.

**INVALID EXAMPLE:** Both declarations produce `pickInt`.

```camp
int pick(overload int x) => 1;
int pick(overload int* x) => 2;

export int main() => 0;
```

Giving the second function its own name, for example `int pickPointer(int* x) => 2;`, removes the conflict. Changing a [native symbol][explicit-symbol-names] cannot resolve a duplicate callable name.

Member access keeps the owner or receiver. An [overloaded property][overloaded-accessors] takes its concrete property name from the concrete accessor, so `setValueBool` gives `ValueBool`. Interface and virtual calls select the concrete entry before dispatch.

<a id="generic-call-inference"></a>

## 1.14 Generic call inference

Explicit leading type arguments and owner arguments from the receiver stay fixed. A [top-level qualifier][qualifier-declarations] on an explicit type argument is an error. Inference drops top-level `const` and `volatile` from a value but preserves inner qualifications. For a parameter `in T`, an `int* const` argument gives `T` the type `int*`, while a `const int*` argument gives it `const int*`.

Infer the remaining type arguments from the supplied arguments. A repeated top-level type parameter in value or `in` positions uses the [best common type][best-common-type] of the inputs. A typed output fixes the required storage type first. A discard alone supplies no bound.

```camp
int count<T>(in T a, in T b, sizeof(T)) => (int)sizeof(T);

export int main()
{
    long x = 5;
    return count(2, x);
}
```

This returns `8`. The literal fits the other argument’s `long` type. Camp supplies the matching size.

Nested occurrences such as `T*` require matching structure. The first structural match fixes the bound. Remove qualifiers supplied by the parameter pattern before matching. Both `int*` and `const int*` can supply `int` for `T` in `const T*`. A later conflicting argument fails at that argument.

Callable parameters, a derived type matched to a constructed base and a type matched to an implemented interface do not supply bounds. Check pointer lifetimes as well as types. A missing or inconsistent inferred type is an error at the called name. Check conversions to the substituted parameters at the arguments. See [generic inference][generic-inference] for the complete rules.

<a id="call-site-storage-temporary-values"></a>

## 1.15 Call-site storage and temporary values

A temporary for an input reference holds the converted value. This matters when a narrow integer supplies a wider input, or `null` supplies a pointer type inferred elsewhere.

```camp
struct Point { int x; int y; }
int total(in Point p) => p.x + p.y;

export int main() => total({ 2, 5 });
```

This returns `7`. The initializer creates a temporary `Point` for the call. An initializer can likewise supply storage for a pointer to constant data. A mutable pointer argument needs writable storage, for example the address of a local.

An [erased reference][erased-storage-void-v] uses existing single-object storage directly. When separate components must be packed, capture each output destination once before the call. Copy the temporary’s output components back immediately on return, before continuing the expression. The callee cannot assume that packed storage aliases the original. Keep packed input storage read-only and respect the [lifetime of temporaries][storage-duration-value-lifetime].

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[annotated-storage-conversions]: 2-03-conversions-casts.md#annotated-storage-conversions
[array-literals]: 2-04-arrays-fixed-storage-slices.md#array-literals
[best-common-type]: 2-02-expressions-operators-inference.md#best-common-type
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[callable-newtypes]: 4-02-callables-lambdas-captures.md#callable-newtypes
[callable-types]: 4-02-callables-lambdas-captures.md#callable-types
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[catch-arguments]: 3-07-errors-cleanup.md#catch-arguments
[conditional-expressions]: 2-02-expressions-operators-inference.md#conditional-expressions
[conditional-output-assignment]: 2-05-statements-control-flow.md#conditional-output-assignment
[configuration-function-aliases]: 1-03-configuration-availability.md#configuration-function-aliases
[configured-expression]: 1-03-configuration-availability.md#configured-expression
[const-qualifier]: 3-03-constness-signature-compatibility.md#const-qualifier
[constant-expressions]: 2-02-expressions-operators-inference.md#constant-expressions
[constness-through-pointers-views]: 3-03-constness-signature-compatibility.md#constness-through-pointers-views
[copyable-non-copyable-types]: 2-01-types-values-storage.md#copyable-non-copyable-types
[declaration-requirements]: 1-03-configuration-availability.md#declaration-requirements
[default-values-null]: 2-01-types-values-storage.md#default-values-null
[dependent-constness-constof]: 3-03-constness-signature-compatibility.md#dependent-constness-constof
[erased-storage-void-v]: 4-01-generics-representations-capabilities.md#erased-storage-void-v
[error-channels-thrown]: 3-07-errors-cleanup.md#error-channels-thrown
[evaluation-order]: 4-03-prepared-results-string-interpolation.md#evaluation-order
[expanded-parameters-results]: 5-03-native-interoperability.md#expanded-parameters-results
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[expression-evaluation-side-effects]: 2-02-expressions-operators-inference.md#expression-evaluation-side-effects
[external-declarations]: 5-03-native-interoperability.md#external-declarations
[file-module-public-visibility]: 1-02-names-namespaces-visibility.md#file-module-public-visibility
[function-method-references]: 4-02-callables-lambdas-captures.md#function-method-references
[generic-inference]: 4-01-generics-representations-capabilities.md#generic-inference
[generics-representations-capabilities]: 4-01-generics-representations-capabilities.md#generics-representations-capabilities
[implicit-error-propagation]: 3-07-errors-cleanup.md#implicit-error-propagation
[index-aware-parameters]: 3-02-members-methods-properties.md#index-aware-parameters
[intentional-discard]: 2-05-statements-control-flow.md#intentional-discard
[interface-witness-capabilities]: 4-01-generics-representations-capabilities.md#interface-witness-capabilities
[interpolated-string-syntax]: 4-03-prepared-results-string-interpolation.md#interpolated-string-syntax
[overloaded-accessors]: 3-02-members-methods-properties.md#overloaded-accessors
[override-compatibility]: 3-03-constness-signature-compatibility.md#override-compatibility
[overrides]: 3-05-structs-classes-inheritance.md#overrides
[postponed-context-lifetime]: 4-02-callables-lambdas-captures.md#postponed-context-lifetime
[prepared-result-declarations]: 4-03-prepared-results-string-interpolation.md#prepared-result-declarations
[property-assignment]: 3-02-members-methods-properties.md#property-assignment
[qualifier-declarations]: 3-03-constness-signature-compatibility.md#qualifier-declarations
[range-aware-parameters]: 3-02-members-methods-properties.md#range-aware-parameters
[receivers-this]: 3-02-members-methods-properties.md#receivers-this
[representation-selection]: 4-01-generics-representations-capabilities.md#representation-selection
[return]: 2-05-statements-control-flow.md#return
[return-values-output-parameters]: 3-03-constness-signature-compatibility.md#return-values-output-parameters
[returned-values-output-parameters]: 3-04-lifetimes-escaping-values.md#returned-values-output-parameters
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[storage-duration-value-lifetime]: 3-04-lifetimes-escaping-values.md#storage-duration-value-lifetime
[suspension-lifetime-boundaries]: 3-04-lifetimes-escaping-values.md#suspension-lifetime-boundaries
[suspension-resumption]: 4-05-asynchronous-functions.md#suspension-resumption
[throwing-an-error]: 3-07-errors-cleanup.md#throwing-an-error
[type-name-capabilities]: 4-01-generics-representations-capabilities.md#type-name-capabilities
[type-specifiers]: 5-03-native-interoperability.md#type-specifiers

<!-- /references -->
