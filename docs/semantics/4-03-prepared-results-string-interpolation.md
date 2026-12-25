<a id="prepared-results-string-interpolation"></a>

# 3. Prepared results and string interpolation

This section describes how callers provide storage for prepared results and how string interpolation uses that storage to build text.

See [Character and string literals][character-string-literals] for ordinary string syntax.

## Contents

- [3.1 Prepared result declarations](#prepared-result-declarations)
- [3.2 The buffer and required length](#buffer-required-length)
- [3.3 Full and transformed calls](#full-transformed-calls)
- [3.4 Measuring a prepared result](#measuring-prepared-result)
- [3.5 Evaluation order](#evaluation-order)
  - [3.5.1 Errors during preparation](#prepared-call-errors)
- [3.6 Temporary prepared storage](#temporary-prepared-storage)
- [3.7 Allocated prepared results](#allocated-prepared-results)
- [3.8 Prepared calls through callable values](#prepared-calls-through-callable-values)
- [3.9 Interpolated string syntax](#interpolated-string-syntax)
- [3.10 Constant interpolation](#constant-interpolation)
- [3.11 Runtime interpolation](#runtime-interpolation)
- [3.12 Formatting with `toString`](#formatting-tostring)
- [3.13 Result types and destinations](#result-types-destinations)
- [3.14 Evaluation and lifetime of interpolated values](#evaluation-lifetime-interpolated-values)

<a id="prepared-result-declarations"></a>

## 3.1 Prepared result declarations

A *prepared result* lets the caller choose where an array is written. The same declaration can write into an existing buffer, report how much space it needs or produce an array for the caller.

```camp
prep char[] render()
{
    if (buffer.length > 0) buffer[0] = 'X';
    return 1;
}
export int main()
{
    nuint needed = render(buffer: default);
    char[] text = render();
    return needed == 1 && text.length == 1 && text[0] == 'X' ? 0 : 1;
}
```

This returns `0`. The body uses `buffer` and returns the required length. The first call supplies an empty buffer and obtains `1`. The second omits the buffer and obtains a one-character array containing `X`.

Writing `prep` in the result position declares a scalar length result and introduces `prep char[] buffer = default` for this example. The parameter follows ordinary inputs and precedes any [compiler-supplied slots][parameter-declarations], including the allocator, error and capabilities. A conflicting `buffer` name is an error. A function, method, `fn`, delegate or callable newtype can use this spelling. Declare the parameter explicitly to give it another name or position.

A declaration must meet all of these conditions.

- At most one parameter is `prep`. It is a mutable array of [copyable elements][copyable-non-copyable-types]. The scalar result matches its length type exactly, including target specifiers.
- That parameter cannot also be `in`, `out`, `thrown`, `overload`, `within` or a capability. An [overload selector][overload-selectors] must precede it.
- Each following slot must have a default or be supplied by the ordinary call rules. A required ordinary argument or required output cannot follow the buffer.
- The callable must support the scalar result and repeated invocation. A `once` cannot promise preparation. Constructors, async operations and generators cannot use preparation to change their result protocols.

**INVALID EXAMPLE:** The required argument `symbol` follows the prepared buffer.

```camp
nuint mark(prep char[] buffer, char symbol)
{
    if (buffer.length > 0) buffer[0] = symbol;
    return 1;
}
```

Giving the option a default makes it possible to supply it by name while omitting the buffer.

```camp
nuint mark(prep char[] buffer, char symbol = 'A')
{
    if (buffer.length > 0) buffer[0] = symbol;
    return 1;
}

export int main()
{
    auto text = mark(symbol: 'B');
    return text[0];
}
```

This returns `66`, the code for `B`. The buffer itself needs no default for omission to work.

In a parameter list, `prep` acts as a modifier before a complete type and parameter name, or an unnamed array type followed by a parameter delimiter. In a two-word parameter such as `prep value`, it can instead name a type. Capitalization makes no difference. There is no expression prefix for requesting preparation.

<a id="buffer-required-length"></a>

## 3.2 The buffer and required length

The function returns the number of **elements** in the complete result, however much space the caller offers. For text, the count excludes the terminating null. A zero that belongs to the data still counts. The same rule applies to other element types. Count only the data the caller should receive.

```camp
nuint render(prep char[] buffer = default)
{
    if (buffer.length > 0) buffer[0] = 'O';
    if (buffer.length > 1) buffer[1] = 'K';
    return 2;
}
export int main()
{
    fixed char[1] storage = default;
    nuint needed = render(storage);
    char[] result = render();
    return needed == 2 && storage[0] == 'O' && result.length == 2 && result[1] == 'K' ? 0 : 1;
}
```

This returns `0`. The one-element destination gets `O`. The scalar result is still `2`. The array obtained by omitting the buffer contains `OK`.

| Available capacity | Required behavior |
|---|---|
| Zero, including a default view | Report the full required length without writing |
| Less than required | Write exactly the prefix that fits |
| At least the required length | Write exactly the complete logical result |

The size and contents must remain stable between measurement and writing. Never write beyond the offered view. A failure determined by the receiver and inputs must occur during measurement. Changing the length, changing the data or delaying such a failure until the write violates the contract. The compiler checks the declaration’s shape. The author of the function is responsible for these behavioral guarantees.

<a id="full-transformed-calls"></a>

## 3.3 Full and transformed calls

A *full call* supplies the buffer, by position or by name. It invokes the declared operation once and returns the scalar length. Even an explicit `default` supplies the buffer. The call performs no implicit measurement or allocation.

A *transformed call* omits the buffer. It produces a mutable array of the substituted buffer type. A declared buffer default stays in the signature but omission always selects preparation. In [the first example](#prepared-result-declarations), `render(buffer: default)` and `render()` therefore have different types.

Determine the call form in this order.

1. Bind the receiver and select the declaration. Resolve any overload from its independent selector.
2. Map every written argument against the full signature, including named arguments, outputs, `catch` and explicit allocator or capability arguments. Resolve type arguments and dependent access.
3. Check whether the buffer was supplied. Every other omission must be satisfied by ordinary call rules.
4. Apply any conversion required by the surrounding expression to the resulting scalar or array. The requested result cannot select an overload or change the call form.

[`auto`][local-type-inference-auto] preserves the transformed array type. Assignment, passing, returning, casting or using the call in a conditional follows the existing conversion rules. A conversion to terminated text must account for its terminator. There is no direct conversion from a transformed view to fixed array storage. Pass a writable view of the fixed storage to a full call instead.

<a id="measuring-prepared-result"></a>

## 3.4 Measuring a prepared result

With `render` from [The buffer and required length](#buffer-required-length), both expressions below obtain the amount of space needed.

```camp
export int main()
{
    nuint direct = render(default);
    nuint length = render().length;
    return direct == 2 && length == 2 ? 0 : 1;
}
```

This returns `0`. `render(default)` is one sizing call. `render().length` reads the length of an array result. When no elements are observable, the implementation may obtain that length from measurement alone and omit allocation and writing.

Only the explicit full call guarantees one ordinary invocation. A prepared function cannot depend on a particular number or order of protocol calls across uses. The [evaluation of the caller’s expressions](#evaluation-order) is still guaranteed.

<a id="evaluation-order"></a>

## 3.5 Evaluation order

A transformed call can execute the function body twice. Expressions that supply the call are evaluated once.

```camp
int calls;
int value() { calls++; return 7; }

prep int[] repeat(int n)
{
    if (buffer.length > 0) buffer[0] = n;
    if (buffer.length > 1) buffer[1] = n;
    return 2;
}

export int main()
{
    auto a = repeat(value());
    return calls == 1 && a[0] == 7 && a[1] == 7 ? 0 : 1;
}
```

This returns `0`. `value()` increments `calls` once. Both passes use the saved `7`, and the resulting array contains two copies of it.

1. Evaluate the callable and receiver, then the written arguments in source order. [Ordinary calls][argument-evaluation] leave the order of argument evaluation unspecified. Save the selected entry, context, default values, substitutions, capabilities, allocation context and error handling.
2. Invoke that entry with a default buffer to obtain the required length.
3. Check the length, any extra terminator required by a conversion and multiplication by the element size in the target’s size domain. Overflow must fail before allocation or writing. An allocation failure must precede writing. These checks use the ordinary failure mechanisms.
4. Provide mutable storage of the required size. Invoke the same entry with that storage, reusing the saved inputs. The second scalar result must agree with the first. The expression produces the array, then any target conversion applies.

A generic buffer follows the [ordinary array rules][arrays-erased-values]. Element access and copying need the appropriate size evidence. Naming and dispatch need their own capabilities. Acquire each once for both passes. Preparation supplies only the buffer. It cannot invent a required output, an allocator or missing evidence.

<a id="prepared-call-errors"></a>

### 3.5.1 Errors during preparation

Use the same error channel on both calls. Introduce a `catch` declaration once. Evaluate a destination with side effects once before sizing. If the caller omits `catch`, the usual [propagation rules][implicit-error-propagation] apply.

```camp
int writes;

prep char[] render(bool fail, thrown int)
{
    if (fail) throw 7;
    if (buffer.length > 0)
    {
        writes++;
        buffer[0] = 'a';
    }
    return 1;
}

export int main()
{
    auto text = render(true, catch auto fault);
    return fault == 7 && writes == 0 ? 0 : 1;
}
```

This returns `0`. Sizing reports `7`. No allocation or write follows that failure. The caller checks `fault` before using any result. A function that violates the preparation contract cannot rely on special recovery for storage it has already received.

<a id="temporary-prepared-storage"></a>

## 3.6 Temporary prepared storage

A transformed call without an allocation modifier produces scoped storage. It can supply a same-activation local or argument while the backing stays valid. Copies of the view, preserving casts, conditional selections and captures keep that lifetime. A use that requires the backing to outlive the activation is an error. A context that cannot supply the required temporaries cannot use this transformation.

The parenthesized `(stackalloc)` modifier requests [dynamic stack storage][dynamic-stack-allocation-stackalloc] explicitly. It applies to the transformed call between measurement and writing. Repeated allocations can accumulate until the activation ends.

An implicit dynamic allocation is an error if **any** path can return to the site without an intervening suspension. When every such path suspends, this restriction does not apply. A suspension still ends the life of the previous backing. An explicit choice of stack or heap storage, or a full call reusing a buffer, makes the allocation decision visible.

<a id="allocated-prepared-results"></a>

## 3.7 Allocated prepared results

`(new)` immediately before a transformed call selects allocated storage using the active [allocation context][allocation-contexts-within]. The ordinary policy for a missing allocator applies. Selection, dispatch, intrinsic array type and conversions are unchanged. The result carries the usual ownership and [deletion][destruction-delete] obligations.

Use `render` from [The buffer and required length](#buffer-required-length) in both examples.

**INVALID EXAMPLE:** The operand of `(new)` includes `.length`, which would discard the owning array.

```camp
export int main()
{
    nuint length = (new) render().length;
    return (int)length;
}
```

Capture the result first and arrange cleanup on that value.

```camp
export int main()
{
    auto text = (new) render() finally delete;
    return (int)text.length;
}
```

This returns `2`. The owner stays available until the [registered cleanup][finally-statements-blocks] releases it.

The parenthesized modifier has unary precedence. Its operand includes following member access, indexing, slicing and method calls. Only a direct transformed call is eligible. A full call returns a number and cannot be allocated this way. Ordinary whitespace and comments between tokens are allowed. Diagnose an invalid allocation operand at the modifier or offending operation.

<a id="prepared-calls-through-callable-values"></a>

## 3.8 Prepared calls through callable values

The declaration visible at the call determines whether preparation is available. A reference keeps the scalar result, buffer position, `prep` marker and any applicable defaults. The caller does not receive an extra array-returning overload.

Using the same two-character `render`, a function pointer can expose both ways of calling it.

```camp
export int main()
{
    fn nuint(prep char[]) writer = render;
    char[] text = writer();
    return text.length == 2 && text[0] == 'O' && writer(default) == 2 ? 0 : 1;
}
```

This returns `0`. The pointer’s signature promises preparation. `writer()` produces the array and `writer(default)` returns the count.

This rule applies to direct functions, static and instance methods, extensions, generic witnesses, callable newtypes, imports, interface methods and virtual calls. A hidden delegate context does not shift the source position. Both passes preserve the same receiver, table or witness and dispatch slot. At the [native boundary][expanded-parameters-results] the function takes the ordinary mutable array components and returns the scalar length.

A [callable conversion][callable-compatibility-ascription] may drop the guarantee. Through an ordinary array signature, callers must supply the array even if the implementation offers preparation. Adding the guarantee to an ordinary signature requires an explicit unsafe conversion. Interface implementations, overrides and ascriptions must preserve a promised slot.

A prepared getter or setter cannot be used as a [property][property-access] or indexer. Diagnose the attempted access at the use and identify the method that needs an explicit call. A getter’s normal receiver convention still applies when called directly.

**INVALID EXAMPLE:** `getText` takes a prepared buffer, so `m.Text` cannot invoke it as a property.

```camp
struct Message
{
    prep char[] getText()
    {
        if (buffer.length > 0) buffer[0] = 'A';
        return 1;
    }
}

export int main()
{
    Message m = default;
    char[] text = m.Text;
    return text[0];
}
```

Changing the initializer to `m.getText()` makes the call explicit. The program then returns `65`, the code for `A`.

**Rationale (non-normative)**

Field-like syntax would hide a measurement, a possible allocation and another invocation behind a member read. An explicit call also gives the reader a place to look for the buffer choice.

<a id="interpolated-string-syntax"></a>

## 3.9 Interpolated string syntax

An interpolated string starts with an adjacent dollar sign and double quote, `$"`. It ends at the unescaped closing quote of the outer string. Literal segments use the [ordinary string escapes][character-string-literals]. A pair of braces encloses one expression, called a *hole*. In literal text, `{{` produces one opening brace and `}}` produces one closing brace.

```camp
export int main()
{
    char c = 'x';
    const char[] text = $"{{{c}}}";
    return text.length == 3 && text[0] == '{' && text[2] == '}' ? 0 : 1;
}
```

This returns `0`. The outer pairs contribute literal braces and the middle hole contributes `x`. The result is `{x}`.

The expression uses ordinary Camp tokens, comments and nesting. Braces and quotes in nested literals, initializers or lambda bodies follow their own syntax. Only the matching closing brace ends the hole. A comma or colon must belong to the expression. There is no special alignment or format suffix.

An empty or comment-only hole, an unmatched closing brace, an unterminated hole or string and a physical line ending before the outer closing quote are errors. Report a malformed segment or hole at its location in the original file. Names inside nested holes use that file’s imports, namespace and visibility.

<a id="constant-interpolation"></a>

## 3.10 Constant interpolation

An interpolation is constant text when every hole is a compile-time string-like or character constant. This includes accessible [inline constants][inline-constants] and an interpolation with no holes.

```camp
inline string HELLO = "Hello";
inline string GREETING = $"{HELLO}, Camp!";

export int main()
{
    const char[] text = GREETING;
    return text.length == 12 && text[7] == 'C' && text[11] == '!' ? 0 : 1;
}
```

This returns `0`. The inline declaration folds to `Hello, Camp!`. A constant number, enumeration, newtype or aggregate does not by itself qualify. Constant evaluation cannot call a user formatter.

Under `auto` the folded expression has the type of the equivalent string literal. A constant interpolation can initialize the same [character and string types][character-string-types] as that literal, including `astring` and `wstring` when the text is representable. A mutable target still needs writable storage. Folding keeps the [fixed-destination truncation rule](#result-types-destinations), even for text with no holes.

<a id="runtime-interpolation"></a>

## 3.11 Runtime interpolation

When a hole needs runtime evaluation, the interpolation produces UTF-8 text immediately. The [destination](#result-types-destinations) determines how that text is stored. It can request a null-terminated `string`, a counted view of `char` elements or a fixed `char` array. A surrounding overload sees the resulting concrete type.

```camp
export int main()
{
    char c = '!';
    const char[] text = $"é{c}";
    return text.length == 3 && text[2] == '!' ? 0 : 1;
}
```

This returns `0`. The character `é` takes two UTF-8 bytes and the exclamation mark takes one. The view contains three `char` elements.

**INVALID EXAMPLE:** The runtime hole requires UTF-8 output. A `wstring` destination would require UTF-16.

```camp
export int main()
{
    char c = 'b';
    wstring text = $"a{c}";
    return 0;
}
```

Changing `wstring` to `string` makes this valid. An `astring` destination is also invalid for a runtime hole. Only [constant interpolation](#constant-interpolation) uses the destination choices of an ordinary literal.

A hole supplies direct text, a character or a value that can be [formatted](#formatting-tostring). Its input type does not select the result encoding.

With an integer formatter available, the following example uses a counted view.

```camp
export int main()
{
    int value = 42;
    const char[] text = $"n={value}";
    return text.length == 4 && text[0] == 'n' && text[2] == '4' && text[3] == '2' ? 0 : 1;
}
```

This returns `0`. The four code units spell `n=42`. The length excludes any terminator. [Text addition][text-addition] with `+` or `+=` is an error. Numeric addition inside an expression keeps its ordinary meaning.

**History (non-normative)**

An earlier design composed a formatter delegate and deferred writing the text. That left a string-looking expression holding code and captured inputs, with lifetimes that mattered at a later call. Eager interpolation gives the expression a text value at the point where it appears. Preview code expecting a delegate lost that implicit conversion. Prepared formatters can still write directly into the final destination.

<a id="formatting-tostring"></a>

## 3.12 Formatting with `toString`

Supported strings, character views, fixed character storage and individual characters contribute text directly. For another value, a bare hole requires ordinary instance lookup to find exactly one eligible prepared `toString`. [Extension methods][extension-methods], inherited methods, virtual dispatch and interface methods participate.

**INVALID EXAMPLE:** In the absence of any extension formatter, `Box` supplies no way to format the bare hole.

```camp
struct Box { int value; }
export int main()
{
    Box box = { .value = 1 };
    const char[] text = $"{box}";
    return 0;
}
```

The following definition makes the same hole valid.

```camp
struct Box { int value; }
nuint toString(in Box this, prep char[] buffer = default)
{
    if (buffer.length > 0) buffer[0] = '1';
    return 1;
}
export int main()
{
    Box box = { .value = 1 };
    const char[] text = $"{box}";
    return text.length == 1 && text[0] == '1' ? 0 : 1;
}
```

This returns `0`. The extension supplies one character, `1`. After binding its receiver, an eligible formatter has exactly one mutable `prep char[]`, returns that array’s exact length type and has no `thrown` channel. The receiver and inputs must remain usable for both passes. Missing, ambiguous or incompatible formatting is an error at the hole or the offending declaration.

A bare hole can omit defaulted options. Supply required choices with an explicit call.

```camp
struct Digit { char value; }

nuint toString(in Digit this, bool brackets = false, prep char[] buffer = default)
{
    if (!brackets)
    {
        if (buffer.length > 0) buffer[0] = this.value;
        return 1;
    }
    if (buffer.length > 0) buffer[0] = '[';
    if (buffer.length > 1) buffer[1] = this.value;
    if (buffer.length > 2) buffer[2] = ']';
    return 3;
}

export int main()
{
    Digit d = { '7' };
    const char[] text = $"{d}{d.toString(true)}";
    return text.length == 4 && text[0] == '7' && text[3] == ']' ? 0 : 1;
}
```

This returns `0`. The bare hole uses the default and the second requests brackets. Together they produce `7[7]`. An explicit prepared call can use any method name. A bare value and an explicit call without options write identically when they select the same formatter.

`toString` is a lookup convention. An ordinary method returning text works when called explicitly. The name alone or a matching delegate shape cannot make a bare value formattable. Explicitly supplying the prepared buffer makes a [full call](#full-transformed-calls). Its scalar length must itself be formattable if used as a hole.

The [buffer contract](#buffer-required-length) applies to each formatter. Count the UTF-8 code units in the complete text, write the fitting prefix and add no null terminator. A formatter returning zero contributes no text. Its eligibility is still checked.

<a id="result-types-destinations"></a>

## 3.13 Result types and destinations

For [runtime interpolation](#runtime-interpolation), the destination determines whether the caller receives a terminator, a length or a fixed amount of storage.

| Destination | Storage and length |
|---|---|
| No stronger target, `auto` or an unresolved generic target | `string` |
| `string` | Text followed by one zero code unit |
| `char[]` or `const char[]` | A view with the full logical count |
| Fixed `char` array initializer | Write directly into the fixed capacity |

Other runtime targets, including a formatter delegate, are errors. With a fixed destination, zero the storage and copy the prefix that fits. Spare elements remain zero. The last element is always zero, so `N` elements hold at most `N - 1` code units of text.

```camp
export int main()
{
    char c = 'b';
    fixed char[4] text = $"a{c}";
    return text[1] == 'b' && text[2] == 0 && text[3] == 0 ? 0 : 1;
}
```

This returns `0`. The first two elements hold `a` and `b`. The remaining two stay zero.

Using interpolation opts into truncation, **even without holes**.

```camp
export int main()
{
    fixed char[2] text = $"abcd";
    return text[0] == 'a' && text[1] == 0 ? 0 : 1;
}
```

This returns `0`. The two elements hold `a` and the final zero. The same rule applies when the literal prefix already fills the destination before a runtime hole.

```camp
export int main()
{
    char end = 'z';
    fixed char[2] text = $"abcd{end}";
    return text[0] == 'a' && text[1] == 0 ? 0 : 1;
}
```

This also returns `0`. The capacity limits writing. Camp still evaluates the hole and checks the complete length.

**INVALID EXAMPLE:** The plain string literal contains four code units and the destination has room for one before its final zero.

```camp
export int main()
{
    fixed char[2] text = "abcd";
    return 0;
}
```

A [plain literal][fixed-arrays] must fit. The first truncating example above adds the `$` to select interpolation deliberately.

<a id="evaluation-lifetime-interpolated-values"></a>

## 3.14 Evaluation and lifetime of interpolated values

Evaluate dynamic inputs once, left to right. Save direct text, receivers and explicit arguments, including all components of expanded values. Handle any error from evaluating an input immediately, before later holes, measurement, allocation or writing. A throwing input expression follows the ordinary [error rules][errors-cleanup]. The formatter itself cannot throw.

```camp
int trace;
struct Box { char value; }
Box makeBox(int index)
{
    trace = trace * 10 + index;
    return { .value = index == 1 ? 'A' : 'B' };
}
nuint toString(in Box this, prep char[] buffer = default)
{
    if (buffer.length > 0) buffer[0] = this.value;
    return 1;
}
export int main()
{
    const char[] text = $"{makeBox(1)}-{makeBox(2)}";
    return trace == 12 && text.length == 3 && text[0] == 'A' && text[2] == 'B' ? 0 : 1;
}
```

This returns `0`. The two receiver expressions run once each, leaving `trace` at `12`. The final view contains `A-B`. Measuring and writing do not call `makeBox` again.

1. Add the lengths of literal segments, constant holes, captured text and measured contributions in `nuint`. Check each addition, including an extra terminator for `string`. Check the full length even when a fixed destination will truncate it.
2. Reject a known unrepresentable total. Runtime overflow causes bounds failure before allocation or writing. It adds no thrown channel.
3. Obtain the destination. Copy the segments in order and call each prepared formatter with its slice of the final buffer, limited to the remaining capacity. An explicit prepared hole needs no intermediate prepared array. Add the terminator for `string`.

Runtime storage is scoped unless an allocation choice or existing destination says otherwise. Use `stackalloc` directly on the interpolation for explicit activation storage.

```camp
export int main()
{
    char c = 'x';
    char[] text = stackalloc $"a{c}";
    return text[1];
}
```

This returns `120`, the code for `x`. The [repeated allocation rule](#temporary-prepared-storage) also applies to implicit dynamic interpolation storage. Writing into a fixed destination requires no such allocation.

Use `new` directly on an interpolation to request allocation through the active allocator. Even constant text uses that allocator. A fixed destination rejects `new`.

```camp
export int main()
{
    char[] text = within (default) new $"abc";
    text[0] = 'x';
    int result = text[0];
    delete text.elements;
    return result;
}
```

This returns `120`. The allocated view is writable and its owner releases the elements. The same [lifetime rules][suspension-lifetime-boundaries] apply in generators and async bodies. A copy of a scoped view cannot keep its backing alive across a suspension.

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[argument-evaluation]: 3-01-functions-parameters-calls.md#argument-evaluation
[arrays-erased-values]: 2-04-arrays-fixed-storage-slices.md#arrays-erased-values
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[character-string-literals]: 2-02-expressions-operators-inference.md#character-string-literals
[character-string-types]: 2-01-types-values-storage.md#character-string-types
[copyable-non-copyable-types]: 2-01-types-values-storage.md#copyable-non-copyable-types
[destruction-delete]: 3-06-construction-allocation-destruction.md#destruction-delete
[dynamic-stack-allocation-stackalloc]: 3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc
[errors-cleanup]: 3-07-errors-cleanup.md#errors-cleanup
[expanded-parameters-results]: 5-03-native-interoperability.md#expanded-parameters-results
[extension-methods]: 3-02-members-methods-properties.md#extension-methods
[finally-statements-blocks]: 3-07-errors-cleanup.md#finally-statements-blocks
[fixed-arrays]: 2-04-arrays-fixed-storage-slices.md#fixed-arrays
[implicit-error-propagation]: 3-07-errors-cleanup.md#implicit-error-propagation
[inline-constants]: 2-02-expressions-operators-inference.md#inline-constants
[local-type-inference-auto]: 2-02-expressions-operators-inference.md#local-type-inference-auto
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[parameter-declarations]: 3-01-functions-parameters-calls.md#parameter-declarations
[property-access]: 3-02-members-methods-properties.md#property-access
[suspension-lifetime-boundaries]: 3-04-lifetimes-escaping-values.md#suspension-lifetime-boundaries
[text-addition]: 2-02-expressions-operators-inference.md#text-addition

<!-- /references -->
