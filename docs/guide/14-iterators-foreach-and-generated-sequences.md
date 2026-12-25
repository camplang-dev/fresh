+++
nav_title = "14. Iterators"
+++

# Iterators, `foreach`, And Generated Sequences

An iterator is what you use when a value can produce a sequence without already
being an array. It might walk a buffer, filter another iterator, parse tokens,
read from a device, or generate numbers on demand. Camp gives that pattern a
source-level shape with `iter`, `yield`, and `foreach`, while keeping the
underlying ABI close to ordinary state plus ordinary functions.

That last part matters. A Camp iterator is not a hidden runtime object. It has
state, a `next(...)` protocol, and deterministic cleanup. `foreach` is the
comfortable surface over that protocol; manual iteration is still available
when you need to see the machinery.

This chapter starts with the everyday path: consume a generator with
`foreach`. Then it opens up the iterator type forms, failure flow, cleanup,
generic iterators, and the C-shaped model that makes iterators useful at native
boundaries.

## The Everyday Shape

Most iterator code looks like this. Try it as a complete program:

```camp
int sumRange(int first, int last)
{
	int total = 0;

	foreach (int value in range(first, last))
		total += value;

	return total;
}

struct iter int range(int first, int last)
{
    for (int value = first; value <= last; value++)
    {
        yield value;
        if (value == last) yield break;
    }
}

export int main()
{
    Console.writeLine(sumRange(1, 4));
    return 0;
}
```

That prints `10`. The `yield break` stops us incrementing past the last
value, even if it happens to be the largest `int`.

`range` is a generator. Calling it creates iterator state. The body runs as the
iterator is advanced, and each `yield` writes one current value for the caller.

`foreach` drives that process. It asks the iterator for a value, runs the loop
body when one is produced, and cleans up the iterator when the loop is done.

## Iterator Type Forms

The ordinary iterator type is `iter T`. If it can fail, put the yielded
type and the error slot in parentheses. Here are two fields of a struct:

```camp
enum ReadError { OK = 0, END_OF_STREAM, INVALID_DATA }

struct Inputs
{
    iter int values;
    iter(int, thrown ReadError) checkedValues;
}
```

An iterator type has exactly one yielded type and may optionally end with
one `thrown` type. To produce a pair, yield a struct with two fields.
The current item is a value, so you don't write `in` or `out` here.

## Plain Iterator Values

A function can return an iterator value without being a generator:

```camp
class iter int repeated(int value, nuint count)
{
    for (nuint index = 0; index < count; index++)
        yield value;
}

iter int threeSevens() => repeated(7, 3);
```

`threeSevens` runs normally when called. It doesn't get a generated state
type merely because its return type is `iter int`. It returns an iterator
over the state created by `repeated`. Keep `repeated` for the examples below.

This distinction is useful at ABI boundaries. A library may expose a function
that returns a named iterator contract, while the actual state comes from
native code, a generated class iterator, or another Camp routine.

## Generator Declarations

Use `struct iter` or `class iter` when the function body itself contains
`yield` or `yield break`:

```camp
nuint countPowers(int limit)
{
	nuint count = 0;

	foreach (int value in powersOfTwo(limit))
		count++;

	return count;
}

struct iter int powersOfTwo(int limit)
{
	int value = 1;

	while (value <= limit)
	{
		yield value;
		if (value > limit / 2) yield break;
		value *= 2;
	}
}
```

The prefix chooses the generated state container:

| Form | Generated state | Typical use |
|---|---|---|
| `struct iter T` | generated fixed struct | local, zero-allocation iteration |
| `class iter T` | generated class | stored, escaped, or exported iteration |

Both generated state types are real Camp-visible types. For a generator named
`powersOfTwo`, the generated iterator state type is named `powersOfTwoIter`.

## What Calling A Generator Does

Calling a generator stores its arguments in iterator state. The generator body
does not run immediately:

```camp
struct iter int repeat(int value, nuint count = 1)
{
	for (nuint index = 0; index < count; index++)
		yield value;
}
```

When code calls `repeat(7, 3)`, it gets iterator state containing `value` and
`count`. The first loop iteration starts only when `foreach` or a manual
`next(...)` call advances that state.

Because generator parameters are retained state, generator parameter lists
cannot contain:

- `in` parameters;
- `out` parameters;
- trailing `thrown` parameters.

Default arguments are allowed because they are resolved when the iterator state
is created.

Where the generator keeps its parameters depends on the state container. A
`struct iter` keeps them in a generated fixed struct that the caller owns, so it
can retain a scoped value as long as the state cannot outlive it.

A `class iter` lowers to an `escaped class`. The generated state is an escaped
class object, and every parameter, every ordinary local, and the receiver of an
instance generator is a field of it. Fields of an escaped class are escaped
storage, which means storage that is not bound to the call stack. So a
pointer-bearing parameter (a pointer, an array view, or a struct that holds one)
is escaped, and so is the receiver. The compiler applies `escaped` implicitly;
writing it is allowed and never required. The implicit contract is part of the
declaration. It appears in the exported API and metadata, as `escaped` on the
parameter type and `escaped this` on the receiver, and every caller, including
one in another artifact, is checked against it. A call that passes a scoped
value is rejected.

**INVALID EXAMPLE:** Both the pointer into `local` and the receiver `holder`
would be retained by an escaped iterator.

```camp
class iter int total(int* values, int count)
{
	for (int index = 0; index < count; index++)
		yield values[index];
}

struct Holder
{
	int start;

	class iter int counts(int count)
	{
		for (int index = 0; index < count; index++)
			yield this.start + index;
	}
}

export int main()
{
	fixed int[3] local = default;
	Holder holder = default;

	foreach (int value in total(&local[0], 3))
		return value;

	foreach (int value in holder.counts(2))
		return value;

	return 0;
}
```

Use `struct iter` for a loop over that local storage. For a class generator
on an instance, give it a receiver that can escape, and keep it alive until
iteration ends.

Calling a `class iter` generator returns an escaped pointer to the heap state,
so the result can be passed to an `escaped` parameter, bound with `auto`, and
destroyed with `delete`. Try this in `main` with `repeated`:

```camp
int count = 0;
auto state = repeated(7, 3);   // repeatedIter*
int current = 0;
while (state.next(&current))
	count++;
delete state;
Console.writeLine(count);     // 3
```

`auto` always binds the state a generator call produces: the `struct iter`
state value, or the escaped pointer of a `class iter`. It never binds an `iter T`
value; convert the state explicitly (`iter int values = state;`) for that.

With `range` the corresponding declaration inside `main` is:

```camp
auto state = range(1, 3) finally delete;   // rangeIter
```

## `yield`

`yield` produces one logical current value and suspends the generator until the
next advance:

```camp
struct iter int firstThree()
{
	yield 1;
	yield 2;
	yield 3;
}
```

The yielded expression must be compatible with the iterator's yielded type. To
yield multiple pieces of information, make one value that carries them:

```camp
enum TokenKind
{
	IDENTIFIER,
	NUMBER
}

struct Token
{
	TokenKind kind;
	const char[] text;
}

struct iter Token tokens(unscoped const char[] source)
{
	if (source.length == 0) yield break;
	yield { .kind = TokenKind.IDENTIFIER, .text = source[..1] };
}
```

Lifetime checks apply to yielded values. A yielded view must remain valid for
the iterator protocol surface:

```camp
struct iter const char[] firstPart(unscoped const char[] text)
{
	if (text.length != 0) yield text[..1];
}
```

That works because the yielded slice is tied to the caller-provided `text`.

A generator cannot yield a pointer to its own `stackalloc` local, or to an alias
of it, because that storage exists only for one resume. Yield the value (a copy)
instead.

**INVALID EXAMPLE:** The yielded view points at scratch storage for this call.

```camp
struct iter const char[] badLocal()
{
	char[] scratch = stackalloc char[16];
	yield scratch;
}
```

The array view can be a local in the iterator, but its backing storage belongs
to the current resume. It can be used as scratch space, passed to a helper, or
used to produce a plain value to yield. The view itself cannot escape through
the current-value slot. In a `struct iter`, the compiler leaves use of these
pointer and array locals after a `yield` to the author; named `stackalloc`
storage below has separate assignment checks.

A `class iter` is stricter, because its locals are fields of escaped state (see
"Where `class iter` values live"):

- A local declared directly from `stackalloc` is stack storage of one resume. It
  is unassigned after each `yield`, and reading it again without assigning it is
  an error.
- Every other pointer-bearing local is a field, so it must hold an escaped value.
  Assigning a view of `stackalloc` storage to it, at the declaration or later, is
  an error. An alias of scratch storage is therefore rejected, but a copy of the
  data is not.
- A yielded pointer-bearing value must be escaped. Yielding `stackalloc` storage,
  an array literal, or a view of either is an error.
- A `foreach` that yields from its body, and a `finally` statement that is
  followed by a `yield`, keep their hidden state in the iterator too. Iterate an
  escaped source, and do not read scratch storage in a `finally` before a later
  `yield`. Loops and cleanups with no yield after them may use scratch storage.

```camp
class iter int checked(int count)
{
	char[] scratch = stackalloc char[16];   // stack storage of one resume
	fixed int[4] buffer = default;          // a field of the state
	const int[] view = buffer[..];          // fine: a view of a field
	int* first = &buffer[0];                // fine: a field's address is escaped

	yield count;
	// scratch is unassigned here; assign it before reading it again.
	scratch = stackalloc char[16];
	yield (int)scratch.length + (int)view.length + *first;
}
```

For erased generic value iteration, use explicit stack storage for the current
item when the compiler cannot know the value's size at compile time:

```camp
struct iter T each<T>(T[] values, sizeof(T))
{
	foreach (stackalloc T item in values)
		yield item;
}
```

Use `yield break;` to end a generator early without producing another value:

```camp
struct iter int nonnegativePrefix(int[] values)
{
	foreach (int value in values)
	{
		if (value < 0)
			yield break;
		yield value;
	}
}
```

A generator body must contain at least one `yield` or `yield break` statement,
even if the statement is not reachable on every path. `yield break;` is the
right spelling for an iterator that intentionally produces no values.

A `yield` or `yield break;` cannot appear inside a `finally` block or a `finally`
statement. That code runs when the iterator finishes or is destroyed, when the
consumer has stopped advancing it, so a suspension there would never be resumed
and the iterator is already ending. The compiler rejects it at the statement.
Yield, or end the iterator, from the `try` body instead.

Do not use `return` inside a generator. `return` remains valid in ordinary
functions that return an `iter T` value without being generators.

## Failing Iterators

Iterator failure belongs in the iterator type, not the generator parameter
list:

```camp
enum ReadError
{
	OK = 0,
	END_OF_STREAM,
	INVALID_DATA
}

struct iter(int value, thrown ReadError) readNumbers(int failAt)
{
	yield 1;

	if (failAt == 2)
		throw ReadError.INVALID_DATA;

	yield 3;
}
```

The yielded type appears first. The `thrown` slot appears after it inside the
`iter(...)` type form.

Calling `readNumbers(2)` only creates iterator state. The error can occur later
when the iterator is advanced. That is why `thrown` does not belong in the
generator parameter list.

An ordinary function that prepares an iterator can still fail before
returning it. For example, opening a file can fail before you have an
iterator at all. A later read error belongs to the advance that encountered it.

## `foreach`

`foreach` is the ordinary way to consume arrays and iterators:

```camp
int sumValues(iter int values)
{
	int total = 0;

	foreach (int value in values)
		total += value;

	return total;
}
```

For arrays, `foreach` enumerates elements in order. For iterators, it drives
the iterator protocol until no more values are produced or an error leaves the
loop.
`foreach` over a state that already lives in a variable, field or element
advances that very state and destroys it on loop exit. A fixed struct
still exists afterwards, but it's finished. A class state has been freed.
Start a new call if you want another trip through the sequence.

Try this inside `main` with the original `range`:

```camp
int count = 0;
rangeIter state = range(1, 4);
int current = 0;
state.next(&current);          // 1
foreach (int value in state)   // 2, 3, 4, then the state is destroyed
	count++;
state.next(&current);          // false: the loop finished the state
```

The loop variable is scoped to the loop body. `continue` advances to the next
item. `break` exits the loop and still runs iterator cleanup.
Sequential or nested loops may reuse the variable name. The source expression
is bound before that variable enters scope, so it may refer to an enclosing
variable with the same name.

With a failing iterator, `foreach` participates in ordinary thrown flow:

```camp
int sumUntilFailure(thrown ReadError)
{
	int total = 0;

	foreach (auto value in readNumbers(2))
		total += value;

	return total;
}
```

Or the loop can catch the error locally:

```camp
int sumOrZero()
{
	int total = 0;

	try
	{
		foreach (auto value in readNumbers(2))
			total += value;
	}
	catch (ReadError error)
	{
		total = 0;
	}

	return total;
}
```

This is the same `try` / `catch` surface you saw in the errors chapter. Camp is
still modeling explicit error slots, not runtime exception objects.

## The Iterator Protocol

Beneath `foreach`, a generated iterator has a `next` method. You pass
the address of a variable for the current item. A `true` result means
the method wrote a value. On `false` it leaves the variable alone. For
a failing iterator, the error slot follows the current-value slot.
You can propagate or catch the error just as you did with `foreach`.

## Manual Iteration

Most code should use `foreach`, but manual iteration is useful at low-level
boundaries and in iterator adapters. Keep `range` from the opening example:

```camp
int sumManual(int first, int last)
{
	rangeIter iterator = range(first, last) finally delete;
	int current = 0;
	int total = 0;

	while (iterator.next(&current))
		total += current;

	return total;
}

```

The `finally delete` cleanup is not decoration. It makes sure the iterator
state is destroyed if the loop exits early or an error leaves the function.

Iterator callable values can also be called directly:

```camp
nuint countValues(iter int values)
{
	int current = 0;
	nuint count = 0;

	while (values(&current))
		count++;

	values(null);
	return count;
}
```

Passing `null` as the current slot is the low-level cleanup call for an
iterator callable value. Prefer `foreach` or `finally delete` unless you are
intentionally working at this protocol level.

## Cleanup

Iterator cleanup is deterministic. It runs when iteration finishes normally,
when `break` exits a loop, or when an error leaves the loop.

A generator can register cleanup in its body. Let’s leave early and watch it run:

```camp
struct iter int numbersWithScratch()
{
    byte[] scratch = new byte[2] finally delete;
    finally Console.writeLine("leaving");
    yield 1;
    yield 2;
}

export int main()
{
    foreach (int n in numbersWithScratch())
    {
        Console.writeLine(n);
        break;
    }
    Console.writeLine("done");
    return 0;
}
```

You get `1`, `leaving`, `done`. Remove the `break` and you get `2` as well,
just before `leaving`. The scratch buffer is released in both cases.

Cleanup registered in a generator body runs when the iterator finishes or is
destroyed, newest first, and only for cleanup the body actually reached. A
`finally` inside a loop runs at the end of each iteration, and once more for the
iteration that was in progress if the iterator is destroyed there. Destroying
an iterator before its first advance runs none of the body. Destroying a
finished struct state does not run its cleanups again.

For a `struct iter`, cleanup destroys the generated fixed-struct state in
place. For a `class iter`, cleanup follows the generated class destruction
path.

If the iterator retains values that own resources, use the same cleanup
features you would use outside an iterator: `finally`, `finally delete`,
cleanup methods, and explicit ownership in the API contract.

## ABI Shape For `struct iter`

A `struct iter` generator lowers to caller-owned state plus helper functions.
Take `range`. The caller supplies storage for a `rangeIter`. Besides the
two arguments, picture a current number and a note saying where to pick
up next time. Those last two are a way to think about the implementation.
You shouldn't depend on the names or order of its private fields.

The native names, on the other hand, matter. In this example they're
`range`, `rangeIter`, `rangeIter_next`, `rangeIter_destroy` and
`rangeIter_op_iter`. The last one adapts the state to an `iter int` value.
Changing a generator's native symbol changes the prefix of the other
native names too.

For an instance generator, the generated state also retains the original
receiver. Inside the generator body, `this.member` continues to mean the
source receiver's member, not a field on the generated iterator state.

That is why `struct iter` is the natural form for short-lived local iteration
and adapters that do not need heap allocation.

## ABI Shape For `class iter`

`repeated` works the other way around. Its caller gets a `repeatedIter*`.
The factory allocates the state, and `repeatedIter_destroy` releases it.
The other two helpers are `repeatedIter_next` and `repeatedIter_op_iter`.

That makes `class iter` a better fit when iterator state must be stored,
returned through escaped surfaces, or hidden behind an ABI boundary. The trade
is the ordinary class trade: allocation and escaped lifetime requirements are
now part of the shape.

### Where `class iter` values live

The generated state class has one field for every parameter and every ordinary
local, in addition to the resume state. The receiver of an instance generator is
a field too. Here is how you can tell what has to survive:

```camp
class iter int scan(const int[] values)
{
	int total = 0;                       // field
	char[] scratch = stackalloc char[8]; // not a field: a local of next()

	foreach (int value in values)
		total += value;
	yield total;
}
```

Three consequences follow, and the compiler checks each one:

- Everything stored in the state must be escaped, so pointer-bearing parameters,
  the receiver and pointer-bearing locals must hold escaped values.
- `&local`, `&parameter`, a view of a `fixed` buffer and `&this.field` of the
  retained receiver are addresses of fields of an escaped object, so they are
  escaped values and can be passed to an `escaped` parameter or kept in another
  local.
- Each local has one slot for the whole iterator. A nested block that reuses a
  name does not get a fresh slot per iteration, and a pointer to a local stays
  valid until the state is destroyed, which `foreach` does at loop exit.
  Do not keep such a pointer after the loop.

A local of an escaped class type cannot be declared by value in any generator.
Allocate it with `new` and keep the pointer:

```camp
escaped class Resource
{
	int count;
}

class iter int usesResource()
{
	Resource* resource = new Resource() finally delete;
	yield resource.count;

}
```

Putting `delete resource;` after the `yield` would leak the resource if
our caller stopped after one item. Registering it up front covers that case.

A delegate stored in a local is a field as well, so a capturing lambda kept in
a local must be an escaped delegate.

## Iterator Values As Callables

Iterator values participate in Camp's callable model. An `iter int` is a
call target plus a context pointer. Copying it gives you another way to
advance the *same* iterator. You still owe it just one cleanup.

This is why iterator values can be passed around and adapted without a special
runtime collection interface. It is also why the ABI remains understandable to
C code: advancing an iterator is ultimately a function call with a context and
a current-value pointer.

A manually written function with a similar low-level shape is not
automatically an iterator. Use an iterator type, a generated iterator, a
callable newtype, or an explicit conversion when the value is meant to
participate in iterator semantics.

A newtype can name an iterator type. The name wraps an ordinary `iter` type and
adds only the nominal identity; advancing it takes no extra inputs:

```camp
newtype Strings: iter string;
newtype CheckedStrings: iter(string, thrown ReadError);
```

A callable that creates an iterator is a different thing and says so with an
outer `fn` or `delegate`. Its inputs are supplied once, when the iterator is
created, not on every advance:

```camp
newtype NumberFactory: fn iter int(int initial);
newtype BoundNumberFactory: delegate iter int(int initial);
```

Calling the factory twice can give us two independent iterators. Use
`NumberFactory` above with this generator and ordinary function:

```camp
class iter int pair(int n)
{
    yield n;
    yield n + 1;
}

iter int counted(int initial): NumberFactory => pair(initial);

export int main()
{
    NumberFactory make = counted;
    iter int first = make(10);
    iter int second = make(20);
    int total = 0;
    foreach (int value in first) total += value;
    foreach (int value in second) total += value;
    Console.writeLine(total);
    return 0;
}
```

This prints `62`. `iter T(args)` is not shorthand for such a factory. Streams that need a buffer
per call are ordinary delegates rather than iterators; see
[Streams](16-the-standard-library-in-practice.md#streams).

## Arrays And `foreach`

Arrays are built into `foreach` because they are already pointer-plus-length
sequence views:

```camp
nuint countNonZero(const byte[] bytes)
{
	nuint count = 0;

	foreach (byte value in bytes)
	{
		if (value != 0)
			count++;
	}

	return count;
}
```

In generic code, array iteration follows the same rules as other generic array
operations. For void-represented `T`, the loop may work
with element storage instead of pretending that each element can be copied as a
source value:

```camp
void visitEach<T>(T[] values, fn void(T* value) visit, sizeof(T))
{
	for (nuint index = 0; index < values.length; index++)
		visit(&values[index]);
}
```

Checked `sizeof(T)` supplies the element stride and requires a copyable actual
argument even when the body only borrows. The callback receives a pointer to the
element's storage form. For a noncopyable actual type, borrow a `T*` without
requesting `sizeof(T)`. A witness alone cannot authorize array indexing.

For fixed structs, classes, fixed-size arrays, and other non-copyable element
forms, prefer APIs that expose addresses or other storage-aware views rather
than copying elements out by value.

## Generic Iterators

Generic iterators obey the same generic rules you learned in the previous
chapter:

```camp
struct iter T iterate<T>(T[] values, sizeof(T))
{
	foreach (stackalloc T value in values)
		yield value;
}
```

This iterator asks for checked `sizeof(T)` because yielding, generated state
and array enumeration need copy/layout authority.

A generic adapter over an existing iterator also requests checked size when
it allocates storage for yielded values:

```camp
nuint countIterator<T>(iter T values, sizeof(T))
{
	stackalloc T current = default;
	nuint count = 0;

	while (values(&current))
		count++;

	values(null);
	return count;
}
```

The `T*` current slot points at the storage form of `T`. An expanded argument uses
materialized storage. Fixed structs and direct fixed arrays cannot satisfy
the checked size contract in this example.

An exported struct iterator may retain a `void<PrivateType>*` allocated on the
heap. Its implementation keeps typed access and cleanup; external consumers see
an opaque pointer in the state. A `stackalloc void<V>` local instead belongs to
one resume call. After a `yield`, assign it again before reading it.

## Iterators And Expanded Values

An iterator yields exactly one source value. That value can itself be an
expanded Camp value when the language permits it:

```camp
struct iter const char[] words()
{
	yield "alpha";
	yield "omega";
}
```

The current-value storage follows the expanded-form rules for the yielded type.
For arrays and counted text, be careful about the storage behind the yielded
view. String literals and caller-owned buffers can be fine. A span into local
temporary storage is not.

When the current item has several fields, prefer a named struct:

```camp
struct Line
{
	nuint number;
	const char[] text;
}

struct iter Line lines(unscoped const char[] source)
{
	if (source.length < 5) yield break;
	yield { .number = 1, .text = source[..5] };
}
```

That keeps the iterator's single yielded value honest while still giving
callers a rich item.

## Choosing `struct iter` Or `class iter`

Use `struct iter` when:

- the iterator is short-lived;
- caller-owned state is enough;
- avoiding allocation matters;
- retained references can be proven not to outlive their anchors;
- exposing the generated state shape is acceptable for this API.

Use `class iter` when:

- iterator state must be stored or returned through escaped surfaces;
- the state should be opaque at an ABI boundary;
- the ABI should remain stable even if the iterator's internal state changes;
- class identity or heap allocation is the right model;
- retained pointer-bearing values are already escaped, or can be made escaped
  (the implicit `escaped` on parameters and the receiver covers the call, not the
  values you pass).

This choice is part of the API. It affects allocation, lifetime requirements,
generated type shape, and cleanup. A `struct iter` exposes its generated
fixed-struct state over the ABI; changing the generator's retained state can
therefore become an ABI change. A `class iter` keeps that state private behind
an opaque class pointer, which gives the implementation more room to evolve
without breaking callers.

## Common Mistakes

Do not put `thrown` in a generator parameter list. Put it in the iterator type,
as we did with `readNumbers`.

Do not yield several ordinary values. Use a named struct.

Do not yield a span view to local temporary storage.

Do not treat `iter T` as a collection. It is a stateful protocol value and
must be cleaned up.

Do not use `class iter` with scoped retained pointers. Escaped state requires
escaped retained values.

Do not alias `stackalloc` storage in a `class iter` local, yield it, or loop over
it with a `yield` in the body. The state outlives the resume that allocated it.

Do not declare a local of an `escaped class` type by value in a generator.
Allocate it with `new`.

Do not keep a pointer to a `class iter` local after the iterator has been
destroyed. `foreach` destroys it at loop exit.

When in doubt, start with `foreach`. Drop down to manual `next(...)` only when
you need explicit protocol control, ABI adaptation, or an iterator adapter that
cannot be expressed cleanly as a `foreach` loop.
