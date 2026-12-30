+++
nav_title = "18. Expressions Reference"
+++

# Expressions, Statements, And Operators Reference

This is the practical lookup chapter for Camp's executable surface. It gathers
the syntax you reach for while writing code: expressions, operators, calls,
construction, cleanup, conditions, loops, `foreach`, `try`, `catch`, `finally`,
`await`, `postpone`, and the smaller forms that are easy to forget until you
need them.

This chapter is not a second tour of the language. Earlier chapters explain why
the features exist. Here, the goal is quick recall. These are independent
snippets. Read short statements as lines inside a function, with the
variables they use already in scope. Start with [Everyday Types](04-everyday-types-values-text-arrays-and-optionals.md)
for values, [Functions](06-functions-methods-and-callables.md) for calls
or [Errors and Cleanup](09-errors-cleanup-and-ownership-flow.md) for error flow.

## Expression Typing And Target Typing

Every expression has a static type after binding.

| Form | Typing rule |
|---|---|
| Literal with an inherent type | Uses the literal's type, then converts if allowed |
| `default` | Requires a target type |
| `null` | Requires a pointer-like or callable-compatible target |
| String literal | Targeted as `string`, `wstring`, `astring`, character pointer, counted text, or fixed character storage |
| Interpolated string | Constant text when all holes are constant text; otherwise eager UTF-8 text targeted as `string`, `char[]`, `const char[]`, or fixed `char[N]` storage |
| Positional list `{ a, b }` | Can initialize an array, a pointer or an aggregate directly. With no target, Camp infers an array view and its element type |
| Empty list `{}` or named list `{ .x = 1 }` | Requires a target: an array element type, or an aggregate, optional, or other initializer-compatible type |
| Lambda | Requires or infers a callable target |
| Method reference | Has the callable type or callable newtype implied by the referenced method |
| `auto` local initializer | Infers one fixed static type |

```camp
string title = "Report";
const char[] label = "Ready";
int? maybeCount = default;
auto values = { 1, 2, 3 };
```

`auto` does not make a local dynamic. The inferred type is fixed after the
initializer is analyzed.

An `auto` declaration needs an initializer with an inferable type, and it takes
that expression's natural type: `5` is `int`, `5u` is `uint`, and a conditional
or positional list is the common type of its parts. Write an explicit type when
there is no initializer, when the initializer is a call that returns nothing, or
when the value supplies no type of its own: `null`, `default`, an
empty `{}`, and conditionals or lists made only of those. `auto` takes
no modifiers, so `const auto limit = 5;` is an error; write `const int limit = 5;`.

```camp
auto count = 5;            // int
auto mask = 1u << 3;       // uint
auto weights = { 1, 2.5 }; // double[]

```

`out auto name` and `catch auto name` declare a local of the type the callee
gives that slot, so `catch auto fault` is a `Fault` when the callee declares
`thrown Fault`.

## Literals

| Literal form | Notes |
|---|---|
| `0`, `42`, `0xFF` | Integer literals are checked against the target type where needed; without a target they are `int`, or `long` when the value needs it |
| `42u`, `42l`, `42ul` | Suffixed integer literals have the fixed type `uint`, `long` and `ulong` |
| `1.5`, `1e3` | Floating literal; `double` unless the target is `float` |
| `1.5f`, `2d` | Suffixed floating literals have the fixed type `float` and `double` |
| `true`, `false` | `bool` |
| `'x'`, `'é'`, `'😀'` | Character literal, inferred or target-typed as a compatible character/code type |
| `"ready"` | String literal, target-driven |
| `null` | Null pointer/callable-like value where a compatible target exists |
| `default` | Default value for the target type |
| `{ 1, 2, 3 }` | Positional list. The target can select array elements, storage for a pointer or struct fields in order |
| `{ .x = 1, .y = 2 }` | Named initializer list; needs a struct target |
| `{}` | Empty list; needs a target |

Initializer entries are either named or positional. Do not mix both in one
initializer. Assume `struct Point { int x; int y; }` here:

```camp
Point origin = { .x = 0, .y = 0 };
fixed byte[4] signature = { 0x43, 0x41, 0x4D, 0x50 };
```

## Literal Expressions And Constants

An unsuffixed literal, a constant built only from unsuffixed literals, and a
conditional whose two arms are such constants all adapt to where they are used.
They go to any integer type that holds every value they can produce, and to
`float` and `double`. Here `ready` is a `bool` and `used` and `count` are `uint`:

```camp
uint budget = 256 * 1024 * 1024;
nuint blockSize = 64 * 1024;
byte tier = ready ? 1 : 33;
float weight = 0.1 + 0.2;
bool belowLimit = used < (ready ? 100 : 50);   // used is a uint
uint total = 2 + count + (ready ? 1 : 0);      // count is a uint
```

A value that does not fit is reported at the value: `byte tier = ready ? 1 : 300;`
is an error at `300`.

A wider destination cannot rescue an overflowing shift. Choose the type
of the left operand before shifting:

```camp
uint mask = 1u << 31;        // valid: 1u is a uint

long far = 1L << 40;         // valid
```

`1 << 31` overflows `int` and `1 << 40` shifts too far for it.
The same applies to run-time arithmetic. `1 << index` is an `int`, so write
`1u << index` to get a `uint`, and add a suffix when a conditional of constants
feeds a sum: `(ready ? 1u : 5) + (full ? 10 : 20)` is a `uint`, while the sum of
two unsuffixed conditionals is an `int`. A suffixed literal keeps its type, so
`byte tier = ready ? 1u : 33u;` is an error: write `ready ? 1 : 33`.

An `inline` constant has the type you declare. Using it is the same as writing
`(T)value`, so it does not adapt: with `inline int PAGE_SIZE = 4096;`, the line
`nuint bytes = PAGE_SIZE * 4;` is an error, while `long bytes = PAGE_SIZE * 4;`
and `nuint bytes = (nuint)PAGE_SIZE * 4;` are valid.

## Operator Precedence

From tightest to loosest:

| Level | Forms |
|---|---|
| Postfix | calls `()`, indexing `[]`, slicing `[..]`, member `.`, postfix `++`, postfix `--`, generic postfix where applicable |
| Prefix | unary `+`, unary `-`, `!`, `~`, address-of `&`, dereference `*`, prefix `++`, prefix `--`, `await`, `postpone`, casts |
| Multiplicative | `*`, `/`, `%` |
| Additive | `+`, `-` |
| Shift | `<<`, `>>` |
| Relational | `<`, `<=`, `>`, `>=` |
| Equality | `==`, `!=` |
| Bitwise AND | `&` |
| Bitwise XOR | `^` |
| Bitwise OR | `|` |
| Logical AND | `&&` |
| Logical OR | `||` |
| Conditional | `?:` |
| Assignment | `=`, `+=`, `-=`, `*=`, `/=`, `%=`, `&=`, `|=`, `^=`, `<<=`, `>>=` |

Here `flags` and `FLAG_SELECTED` are integers, as are `left`, `right` and `factor`:

```camp
bool selected = (flags & FLAG_SELECTED) != 0;
int scaled = (left + right) * factor;
```

A cast is at the prefix level, below postfix member access, so `(P){ .a = 1 }.a`
casts `{ .a = 1 }.a`, and that brace list has no target aggregate. Write
`((P){ .a = 1 }).a` to read a member of the cast value.

The `^` token is also used in index and range contexts for from-end positions,
as in `values[^1]` or `values[2..^1]`. That is slice/index syntax, not the
bitwise XOR operator.

## Arithmetic, Bitwise, And Boolean Operators

| Family | Operators | Result |
|---|---|---|
| Arithmetic | `+`, `-`, `*`, `/`, `%` | Numeric result |
| Comparison | `<`, `<=`, `>`, `>=`, `==`, `!=` | `bool` |
| Logical | `!`, `&&`, `||` | `bool` |
| Bitwise | `~`, `&`, `|`, `^`, `<<`, `>>` | Integral result |
| Conditional | `condition ? whenTrue : whenFalse` | The target type, or the common type of both arms |

Equality of expanded values compares all the components. For views that
means the elements pointer and length, for optionals the payload and
presence flag, and for delegates the function and context. This doesn't
compare the contents of two arrays. The current compiler can miss a
difference in a later component. Compare the components explicitly when
it matters.

Use interpolated strings to build text from literal pieces and values.
Here `left`, `right` and `total` are integers:

```camp
Console.writeLine($"left={left}, right={right}");

string message = $"total: {total}";
```

Runtime interpolation produces text right away. With `auto`, the type is
`string`. When the target is a fixed or counted character array, the same
interpolation initializes that storage:

```camp
auto inferred = $"total: {total}";      // string
char[] chars = $"total: {total}";
fixed char[16] storage = $"total";
```

Without `new` or `stackalloc`, runtime interpolation uses compiler-selected
scoped storage. Use `stackalloc $"..."` when you want that storage choice to be
explicit. Use `new $"..."` when the produced text needs heap lifetime:

```camp
char[] scratch = stackalloc $"total: {total}";
string copy = within(default) new $"total: {total}" finally delete;
```

When text initializes a fixed character array of length `N`, Camp
writes at most `N - 1` code units of text followed by a zero. A plain
literal must fit. Even without holes, `$` opts into truncation.
See [How Much Text Fits?](04-everyday-types-values-text-arrays-and-optionals.md#how-much-text-fits)
for examples and the current compiler limitations.

With `auto` the following is an ordinary string:

```camp
auto literal = $"ready"; // string
```

Textual `+` is not string concatenation in Camp. Write an interpolated string
instead:

```camp
Console.writeLine($"total: {total}");
```

`+=` is still numeric addition assignment. It does not append text.

Conditions must be `bool`. Integers, pointers, enums, and newtypes do not
implicitly become truth values.

```camp
int count = 2;
int* buffer = &count;
if (count != 0) Console.writeLine(count);
if (buffer != null) Console.writeLine(*buffer);
```

**INVALID EXAMPLE:** An `int` isn't a condition. Use `count != 0` as above.

```camp
int count = 2;
if (count) Console.writeLine(count);
```

## Mixed Types In Conditionals And Array Literals

With a target type, each arm of a conditional and each element of an array
literal converts to it on its own, so `long total = ready ? count : bigCount;`
and `float[] weights = { 1, 2.5 };` just work. With no target, as under `auto` or
as an operand, Camp looks for one type that every part converts to. That is the
common type. Here `ready` is a `bool`, `count` an `int`, `bigCount` a `long`
and `small` a `uint`:

```camp
auto wider = ready ? count : bigCount;   // long, from an int and a long
auto weights = { 1, 2.5 };               // double[]
auto counts = { small, 2 };              // uint[]: the literal adapts
auto rows = { { 1, 2 }, { 3 } };         // int*[]: each inner list is a pointer to its elements
```

The result is always one of the types that appear, and it does not depend on the
order. `null`, `default` and `{}` take their type from the other parts, so
`ready ? buffer : null` has the type of `buffer`; a part that is only those gives
nothing to infer from. When no type works, as in `ready ? small : count` over a
`uint` and an `int`, or `{ 1, 2L, true }`, the compiler reports the first part that
does not convert to the widest type. Add a cast to say which you mean.

Pointers join to the more general pointer: `int*` with `const int*` is
`const int*`, and `Derived*` with `Base*` is `Base*`. Their lifetimes must agree
too. If one value can escape and the other cannot, use a scoped view for
the shorter lifetime. A cast cannot keep a local alive.

## Assignment And Update

The left side of an assignment must be writable.

| Form | Meaning |
|---|---|
| `target = value` | Assign converted value |
| `target += value` | Add then assign for numeric values |
| `target -= value` | Subtract then assign |
| `target *= value` | Multiply then assign |
| `target /= value` | Divide then assign |
| `target %= value` | Remainder then assign |
| `target &= value` | Bitwise AND then assign |
| `target |= value` | Bitwise OR then assign |
| `target ^= value` | Bitwise XOR then assign |
| `target <<= value` | Shift left then assign |
| `target >>= value` | Shift right then assign |
| `target++`, `++target` | Increment writable numeric location |
| `target--`, `--target` | Decrement writable numeric location |

Here `items` is a writable array, `position` an index into it, and
`FLAG_VISIBLE` a bit in the integer `flags`.

```camp
index++;
flags |= FLAG_VISIBLE;
items[position] = nextItem;
```

Writable locations include mutable locals, mutable fields, writable array
elements, pointer targets, and setter-backed properties or indexers. `const`
views, getter-only properties, and read-only receiver views are not writable.

## Names And Member Access

| Surface | Meaning |
|---|---|
| `name` | Resolve a local, parameter, member, type, namespace, generic parameter, or imported declaration |
| `Namespace::Name` | Qualified source name |
| `value.member` | Field, method, property, expanded component, or static member access |
| `Type.member` | Static member access |
| `pointer.member` | Pointer receiver member access; Camp does not use `->` |
| `this.member` | Current receiver member |
| `base(...)` | Base constructor call in a class constructor |

For a `List<int>*` named `list`:

```camp
Std::Console.writeLine("ready");
list.add(42);
(*list).add(43);
```

Member access uses `.` for values and pointers. This is source syntax only; it
does not erase the difference between a value and a pointer.

Compiler-expanded values expose components through member access. Here
`data` is a `byte[]`, `maybeValue` an `int?` and `callback` a delegate:

```camp
nuint length = data.length;
byte* elements = data.elements;

if (maybeValue.specified)
	Console.writeLine(maybeValue.value);

auto callTarget = callback.call;
auto callContext = callback.context;
```

Use `data.elements` to get the pointer. Neither assignment nor a cast
converts the view itself to a `byte*`. On a writable optional, changing
`.value` leaves `.specified` alone and vice versa.

## Property And Indexer Rewrites

Property syntax rewrites to eligible methods.

| Surface | Rewritten form |
|---|---|
| `value.Name` | `value.getName()` |
| `value.Name = next` | `value.setName(next)` |
| `value.Item[index]` | `value.getItem(index)` |
| `value.Item[index] = next` | `value.setItem(index, next)` |
| `await value.Result` | `await value.getResultAsync()` |

After rewriting, the expression is analyzed as the method call. `thrown`,
`await`, generic arguments, visibility, lifetimes, and overload resolution all
follow the method's rules.

Iterator-returning getters are not property-like; call those methods
explicitly.

## Indexing, From-End Indexes, And Ranges

| Surface | Meaning |
|---|---|
| `values[index]` | Element/indexer access |
| `values[^1]` | From-end index, when the target has a visible length |
| `values[start..end]` | Range boundary form |
| `values[start..]` | Range from start to length |
| `values[..end]` | Range from zero to end |
| `values[..]` | Whole range |
| `method(start, count)` | Direct index/count call |
| `method(start..end)` | Boundary form for an `@range` pair |

`@index` enables index-aware behavior such as from-end indexes. `@range` marks
the first parameter in an `index, count` pair and enables range boundary syntax.

Direct comma form and boundary form are different:

```camp
nuint spanSize(const int[] this, @range nuint start, nuint count) => count;

export int main()
{
    int[] data = { 1, 2, 3, 4 };
    Console.writeLine(data.spanSize(1, 2)); // index 1, count 2
    Console.writeLine(data.spanSize(1..3)); // start 1, stop before 3
    return 0;
}
```

For a range, Camp resolves from-end positions and clamps each boundary
to the interval from zero through the length before computing `count`.
A negative start becomes zero. The end is exclusive. Direct form passes
the explicit `index, count` values.

## Calls And Arguments

| Call form | Notes |
|---|---|
| `target()` | Ordinary call |
| `target(a, b)` | Positional arguments |
| `target(name: value)` | Named arguments |
| `target(a, name: value)` | Positional arguments precede named arguments and `catch` |
| `target(out value)` | Caller-provided success result slot |
| `target(out int value)` | The same slot, declaring the local `value` in the call; `out auto value` takes the slot's type |
| `target(catch error)` | Caller-provided thrown/error slot |
| `target<T>(value)` | Explicit generic argument |
| `target(value)` | Generic arguments may be inferred when possible |
| `target(sizeof(T))` | Explicit generic size capability |
| `target(vtableof(T: I))` | Explicit typed witness capability for `T` implementing `I` |

Supply each parameter or component at most once. Defaults come from
the static signature being called. An ordinary call evaluates each
supplied argument exactly once. The order is unspecified, even when
you name the arguments.

A supplied output requires `out` even when named. Use positional outputs
for now, as in [Chapter 06](06-functions-methods-and-callables.md).
Here's a call with an open `FileHandle file` and a `byte[] buffer`.

```camp
file.read(buffer, out nuint bytesRead, catch auto error);
if (error == default) Console.writeLine(bytesRead);
```

Overload selector parameters participate in Camp's intentionally limited
overload resolution:

```camp
void report(overload const char[] value) { Console.writeLine(value); }
void report(overload int value) { Console.writeLine(value); }

export int main()
{
    report("ready");
    report(42);
    return 0;
}
```

The `overload` keyword belongs to the declaration. The call site uses the
ordinary argument expression, and the selector keeps the overload family small
and ABI-visible.

## Method References And Callable Invocation

A method name without a call refers to the method:

```camp
void printLine(const char[] text) { Console.writeLine(text); }

void greet()
{
    fn void(const char[]) writeLine = printLine;
    writeLine("ready");
}
```

Bound method references carry their receiver in the callable context:

```camp
class Printer
{
    void write(const char[] text) { Console.writeLine(text); }
}

void greet(Printer* printer)
{
    delegate void(const char[]) write = printer.write;
    write("ready");
}
```

Callable newtype ascription can give the reference a nominal callable type:

```camp
newtype LineWriter: fn void(const char[] text);

void print(const char[] text): LineWriter { Console.writeLine(text); }

void accept(LineWriter writer)
{
	writer("ready");
}
```

Callable values invoke with the same `target(arguments)` surface as functions.
An interpolation hole can use a `toString` method with a `prep char[]` buffer.
For an `int count`, the plain formatter takes no additional arguments:

```camp
Console.writeLine($"count: {count.toString()}");
```

## Prepared Allocation

Here `count` is an `int`. Calling a `prep` function without supplying
its buffer produces a scoped prepared array. Put `(new)` directly before that call when the result
needs allocated lifetime. Capture the owning result or attach cleanup directly:

```camp
char[] text = within(default) (new) count.toString();
Console.writeLine(text);
within (default) delete text;

within(default) (new) count.toString() finally delete;
```

The `(new)` form owns the direct prepared result. Apply member, index, or slice
operations only after capturing it so the owning reference is not lost.

## Lambdas

Lambdas are callable expressions. They are target-typed by `fn`, `delegate`,
`once`, or escaped `async` callable types, including callable newtypes with
those underlying forms. A lambda may return an iterator value through a target
such as `fn iter T(...)` or `delegate iter T(...)`. It cannot itself be an
iterator and cannot contain `yield`.

```camp
int minimum = 1024;
delegate bool(int width) keepLarge = width => width >= minimum;
```

Captures are inferred from the lambda body and must satisfy the lifetime of the
callable context. Escaped callables need escaped-safe captures.

## Casts And Conversion Boundaries

| Cast form | Use |
|---|---|
| `(T)value` | Ordinary explicit conversion |
| `(unsafe T)value` | Explicit unsafe conversion across an unproven boundary |
| `(escaped T)value` | Lifetime cast to escaped form where allowed |
| `(scoped T)value` | Lifetime cast to scoped form where allowed |
| `(unscoped(anchor) T)value` | Lifetime relation cast where allowed |
| `(constof(anchor) T)value` | Dependent constness relation where allowed |

```camp
unscoped(owner) const char[] trustOwner(escaped void* owner, const char[] text)
{
    return (unscoped(owner))text;
}
```

Here the author promises that `owner` keeps the text alive. Only use this
cast when you can back up that promise. See [Lifetimes](07-lifetimes-allocation-and-within.md).

An optional conversion converts the payload and carries `.specified`
unchanged. Numeric widening and narrowing work like this:

```camp
int? count = { 300, true };
long? wide = count;            // implicit, as int converts to long
byte? narrow = (byte?)count;   // explicit, as (byte)300; still specified
```

Don't assume that any conversion works inside a wrapper. `int[]?` can't
be widened to `long[]?`. For `newtype N: int;`, crossing between `N?`
and `int?` takes an explicit cast in either direction. The current compiler
can reject those casts. [Chapter 11](11-enums-newtypes-and-inline-constants.md)
shows how to convert the payload and keep the flag.

A target-selected integer alias with signed and unsigned alternatives
requires an explicit conversion to a fixed-width integer before division,
remainder, right shift, ordering comparisons, implicit integer widening, or
conversion to a floating-point type. The diagnostic names the alias and its
alternatives. See [Chapter 10](10-names-imports-visibility-and-symbols.md).

## Construction, Initialization, And Cleanup Expressions

| Form | Meaning |
|---|---|
| `Type(args)` | Construct in storage selected by the destination |
| `stackalloc Type(args)` | Allocate activation-stack storage, then construct |
| `new Type(args)` | Allocate storage, usually heap-like, then construct |
| `within (allocator) expression` | Evaluate allocation-aware expression in allocator context |
| `within(default) expression` | Use the default allocation path for the wrapped expression |
| `delete value` | Destroy/deallocate according to the operand and allocation path |
| `expression finally cleanup` | Register cleanup for the surrounding scope |
| `Type(args) { .field = value }` | Construct, then apply trailing initializer as one initialization operation |
| `new Type(args) { .field = value }` | Allocate and construct, then apply trailing initializer |
| `new T[count]`, `stackalloc T[count]` | Allocate `count` elements, all in their default (zero) state |
| `new T[count] { a, b }` | Set the leading elements, zero the rest; the list may not exceed `count` |
| `new T[count] { ? }` | Create the array without zeroing; write each element before reading it |

```camp
struct Size
{
    int width;
    Size(int width) { this.width = width; }
}

void buildSizes()
{
    Size local = Size(1024);
    Size* scratch = stackalloc Size(1024);
    Size* heap = new Size(1024) finally delete;
}
```

Constructor-shaped calls create the value in storage that is already present
for the local, field, or destination. In ordinary local code, that usually
means storage with the current block's lifetime. `stackalloc` explicitly
selects activation-stack storage. `new` allocates storage before construction;
in ordinary code that usually means heap-like storage through the current
allocator path.

A brace list after an array allocation initializes that allocation, and a fixed
array declaration treats its list the same way. Omitted and empty initializers
zero every element; `{ ? }` is the explicit request to skip that, valid only for
a freshly created `new` or `stackalloc` array or a local `fixed` array. See
[New Arrays Start At Zero](04-everyday-types-values-text-arrays-and-optionals.md#new-arrays-start-at-zero).

## Special Expressions

| Form | Meaning |
|---|---|
| `sizeof(T)` | Size capability or concrete type size |
| `typenameof(T)` | Source-level type name as `string` |
| `vtableof(T: Interface)` | Typed witness for a concrete/generic target and interface; ordinary slots take `T*` |
| `symbolof(Name)` | Metadata-only symbol reference inside attribute arguments |
| `await expression` | Await an async/callback-shaped operation |
| `configured(condition)` | Ask whether a configuration condition holds |
| `postpone call` | Capture a call for later invocation |
| `throw value` | Produce a value for the active `thrown` destination |
| `this` | Current receiver |
| `classtype` | Limited class-relative type form in allowed class member positions |
| `default` | Target-typed default value |
| `null` | Target-typed null value |

`symbolof(...)` is not a runtime expression. It is valid only inside metadata
attribute arguments.

```camp
void writeType<T>(typenameof(T))
{
	Console.writeLine(typenameof(T));
}

void showTarget()
{
    if (configured(OS_WINDOWS)) Console.writeLine("Windows");
}
```

## Blocks, Locals, And Fixed Storage

| Statement | Notes |
|---|---|
| `{ ... }` | Block scope |
| `;` | Empty statement |
| `Type name;` | Local declaration |
| `Type name = value;` | Local declaration with initializer |
| `auto name = value;` | Inferred local declaration |
| `fixed T[n] name;` | Inline fixed storage |
| `expression;` | Expression statement |
| `_ = expression;` | Intentional discard |

```camp
{
	fixed byte[256] scratch;
	byte[] view = scratch;
	_ = view.length;
}
```

Fixed storage owns inline storage and starts zeroed, so `scratch` above begins as
256 zero bytes. A span view over local fixed storage must not escape that
storage's lifetime.

`_` is write-only. It may be assigned to, used as an `out _` slot, or used as a
`catch _` slot, but it cannot be read or declared as an ordinary name.

## Conditions

The controlling value must be `bool` in:

| Form |
|---|
| `if (condition)` |
| `while (condition)` |
| `do ... while (condition)` |
| `for (...; condition; ...)` |
| `condition ? left : right` |
| `left && right` |
| `left || right` |

Some statement forms allow declarations in the condition where the grammar
permits them, but the final controlling value is still `bool`.

## Control-Flow Statements

| Statement | Notes |
|---|---|
| `if (condition) statement` | Optional `else` |
| `while (condition) statement` | Pre-test loop |
| `do statement while (condition);` | Post-test loop |
| `for (init; condition; next) statement` | Init may declare a local or evaluate an expression |
| `switch (value) { ... }` | `case` and optional `default` labels |
| `break;` | Exit nearest loop or switch |
| `continue;` | Advance nearest loop |
| `label:` | Label inside current function body |
| `goto label;` | Jump to a visible label in the same function body |
| `return;` | Return from `void` function or early exit where valid |
| `return value;` | Return a value compatible with the function result |

```camp
nuint find(const int[] values, int match)
{
    for (nuint index = 0; index < values.length; index++)
    {
    	if (values[index] == match)
    		return index;
    }
    return values.length;
}
```

`break`, `continue`, `return`, and `throw` participate in ordinary cleanup flow.
Pending `finally` cleanup for scopes being exited runs as structured control
leaves.

`goto` is intentionally low-level. Unlike structured exits, it may jump out of
blocks without running skipped `finally` work. Use structured control flow when
cleanup and lifetime reasoning matter.

## `switch`, `case`, And `default`

```camp
enum Mode { READ, WRITE }

void show(Mode mode)
{
    switch (mode)
    {
        case READ:
            Console.writeLine("reading");
            break;
        case WRITE:
            Console.writeLine("writing");
            break;
        default:
            Console.writeLine("unknown mode");
            break;
    }
}
```

Two `case` labels in one switch must have different constant values. The
compiler reports a duplicate at the later label.

`break` exits the switch. Prefer an explicit `break`, `return`, or `throw` at
the end of each case unless fallthrough is deliberate and clear.

Enum values usually do not need qualification when the target enum type is
known:

```camp
Mode mode = READ;
```

Qualify when the target type is not known or when it improves clarity:

```camp
show(Mode.READ);
```

## `foreach` And `yield`

| Form | Notes |
|---|---|
| `foreach (T value in source) statement` | Iterate array or iterator-compatible source |
| `foreach (auto value in source) statement` | Infer loop variable type |
| `yield value;` | Produce one value from a generator body |

With an array of integers and an `int total` initialized to zero:

```camp
foreach (auto item in values)
	total += item;
```

For arrays, iteration proceeds in index order. For iterators, `foreach` drives
the iterator protocol and runs iterator cleanup on normal exit, `break`,
`return`, and `throw`.

`yield` is valid only in a `struct iter` or `class iter` generator body. An
iterator yields one ordinary value at a time; use a named struct when each item
contains multiple fields.

## Error Handling And Cleanup Statements

| Statement/form | Notes |
|---|---|
| `try { ... } catch (E error) { ... }` | Handle compatible `thrown` value |
| `try { ... } finally { ... }` | Cleanup on exit from protected block |
| `catch (E error)` | Catch variable is an ordinary local in the catch body |
| `finally statement;` | Register statement-level cleanup where allowed |
| `expression finally cleanup` | Register expression-level cleanup |
| `throw value;` | Write compatible thrown value and exit current path |
| `delete value;` | Destroy/deallocate operand |
| `delete delegate;` | Delete generated context inside a valid `new delegate` lambda |
| `delete callback;` | Delete the context of an escaped delegate value, like `delete array;` |

Given a `string path` on a target with `STD_FILE`:

```camp
try
{
	FileHandle file = FileHandle.open(path, READ, OPEN_EXISTING)
		finally close();
	byte[] buffer = stackalloc byte[16];
	file.read(buffer, out nuint count);
	Console.writeLine(count);
}
catch (IoError error)
{
	Console.writeLine("Could not read the file.");
}
```

`catch` and `out` are both caller-provided storage patterns, but they are not
the same. `catch` handles error flow. `out` is ordinary success data.

`delete delegate` is not a general delete operand. It is valid only inside a
`new delegate` lambda, where it refers to the generated delegate context. In a
void-returning lambda it may be the final statement; in a non-void lambda, use
`finally delete delegate` as the final cleanup registration. To release the
context of an owned, allocated callback elsewhere, use `delete callback;`.
Do that only if the callback has not already released its own context.

## `within` Statements

```camp
void printCopy(Allocator* allocator, int value)
{
    within (allocator)
    {
        char[] copy = (new) value.toString() finally delete;
        Console.writeLine(copy);
    }
}
```

A `within` statement establishes the allocation context for operations in the
body that use allocator context. It does not extend the lifetime of existing
values and does not make scoped data escaped.

## Async And Deferred Call Forms

| Form | Notes |
|---|---|
| `await call` | Valid in async bodies; waits for awaitable async/callback result |
| `postpone call` | Captures a call and its supplied argument slots for later |
| `@noawait async ...` | Async body contract: no suspension |
| `@awaitwith parameter` | Selects the resumer for a suspending async body |

Inside `calculateAsync` from the queued example in
[Chapter 15](15-async-await-and-deferred-calls.md), you could write:

```camp
int value = await addOneAsync(4);
auto later = postpone addOneAsync(value);
later((int n) => { Console.writeLine(n); });
return value;
```

`await` is an expression operator. `postpone` captures a call shape; it is not a
general closure literal.

## Quick Statement Table

| Category | Forms |
|---|---|
| Scope | block, local declaration, fixed storage, empty statement |
| Selection | `if`, `else`, `switch`, `case`, `default`, `?:` |
| Loops | `while`, `do`, `for`, `foreach` |
| Loop exits | `break`, `continue` |
| Function exits | `return`, `throw` |
| Generator output | `yield` |
| Errors | `try`, `catch`, `throw`, `catch` arguments |
| Cleanup | `finally`, expression-level `finally`, `delete` |
| Allocation context | `within` statement, `within` expression |
| Low-level jump | label, `goto` |
| Discard | `_` |

## Quick Expression Table

| Category | Forms |
|---|---|
| Values | literals, `default`, `null`, `this` |
| Names | unqualified names, `::` qualified names |
| Access | `.`, `[]`, property/indexer rewrites, expanded components |
| Calls | ordinary calls, named arguments, defaults, `out`, `catch` |
| Construction | constructor-shaped type calls, `stackalloc`, `new`, initializer lists, trailing initializers |
| Conversion | casts, unsafe casts, lifetime casts |
| Operators | arithmetic, comparison, logical, bitwise, assignment, update |
| Capabilities | `sizeof`, `typenameof`, `vtableof` |
| Metadata-only | `symbolof` |
| Async/deferred | `await`, `postpone` |
| Error flow | `throw` |
