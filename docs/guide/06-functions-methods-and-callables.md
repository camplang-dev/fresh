+++
nav_title = "6. Functions And Callables"
+++

# Functions, Methods, And Callables

Camp function signatures look familiar, but they carry more of the API contract
than a C signature usually does. A signature can say where outputs go, how
errors move, which allocation context is active, what the receiver is, whether
a callable carries context, and whether a callback is meant to run once.

This chapter is a reference for reading and writing callable surfaces: ordinary
functions, methods, named and default arguments, `out`, `thrown`, `within`,
receiver methods, function values, delegates, `once` callbacks, callable
newtypes, lambdas, method references, and overloads.

The details can look dense at first. The guiding idea is simple: a Camp
signature is not only a list of values. It is the contract for how a call moves
values, errors, allocation, and sometimes execution itself.

We'll look at calls first, then methods, then what happens when you pass
the operation itself to somebody else. Each example starts fresh unless
it refers to an earlier declaration. Put statements in `main` and keep
their helpers at file scope.

## Function Declarations

A function declaration has a return type, name, parameter list, and either a
body or a valid bodyless surface.

```camp
int add(int left, int right)
{
	return left + right;
}
```

Read the declaration in layers:

| Layer | Example | Meaning |
|---|---|---|
| visibility and behavior | `export`, `public`, `internal`, `extern` | Where the function is visible and who implements it. |
| result | `int` | Primary success result. |
| name | `add` | Source name used by callers. |
| parameters | `(int left, int right)` | Inputs and special call slots. |
| body or surface | `{ ... }`, `=>`, or `;` | Block body, expression body, or bodyless contract. |

For exported functions, the source signature is part of the API and ABI
contract. Special forms such as arrays, delegates, `out`, `thrown`, `within`,
and generic capabilities may lower to more than one ABI component, but the
source signature is what callers read and write.

## Parameters And Arguments

Ordinary parameters are inputs:

```camp
int clamp(int value, int low, int high)
{
	if (value < low)
		return low;
	if (value > high)
		return high;
	return value;
}
```

Arguments are usually positional:

```camp
int requested = 120;
int volume = clamp(requested, 0, 100);
```

Named arguments use `name: value` and are useful when a call has several
defaulted or same-typed parameters:

```camp
int digits(int a = 1, int b = 2, int c = 3) => 100 * a + 10 * b + c;

export int main()
{
	Console.writeLine(digits(c: 7, a: 4));
	Console.writeLine(digits(5, c: 9));
	return 0;
}
```

That prints `427` and `529`. In both calls we left the middle digit
alone. Named arguments clarify binding to parameters. They don't make
a bad call valid if required arguments are still missing.

Positional arguments come first and fill non-thrown parameters in declared
order, continuing into compiler-supplied parameters when they are written.
After the first named argument or `catch`, every remaining argument must be
named or `catch`. These may appear in any order. A `catch` argument always
selects the thrown parameter. We'll use one below.

Does writing `c:` first mean its expression runs first? No. In an
ordinary call, Camp evaluates each argument exactly once, but it
doesn't specify the order. That goes for positional arguments too.
If one step depends on another, put them in separate statements before
the call.

## Default Arguments

Does the first default put an end to required parameters? In Camp it
doesn't. Here's a common case for somebody reading a file format with
two different versions.

```camp
int version(int major = 1, int minor) => 100 * major + minor;

export int main()
{
	Console.writeLine(version(minor: 7));
	Console.writeLine(version(2, 7));
	return 0;
}
```

That prints `107` and `207`. A lone positional argument would fill
`major` and leave `minor` missing. In a new API we'd usually put the
required parameter first.

Defaults are part of the declaration. In public APIs, keep them simple
and stable. A default that depends on private implementation details can make an
API harder to call correctly from generated metadata, wrappers, or other
languages.

Library APIs that need logging, assertion, or property-bag convenience can use
source-capture defaults. These intrinsics are valid only as parameter default
values:

```camp
void check(bool condition, string expression = sourceof(condition),
	uint line = caller(sourceline))
{
	if (!condition)
	{
		Console.writeLine(expression);
		Console.writeLine(line);
	}
}

export int main()
{
	int width = 0;
	check(width > 0);
	return 0;
}
```

`sourceof(parameterName)` captures the source text that the caller wrote for
that argument. `caller(...)` captures facts about the caller, such as source
file, source line, function name, qualified name, or property name.

When a function with defaults is converted to a callable value, the compiler
may need a wrapper that supplies omitted arguments. That is still the same
source contract: callers can omit the defaulted slots where the callable shape
allows it.

## Passing By Reference With `in` And `out`

Say we want to inspect the header of a packet and return its payload
size. Here's a complete program.

```camp
struct Header
{
	fixed byte[32] signature;
	uint length;
}

bool tryPayloadSize(in Header header, out uint size)
{
	size = 0;
	if (header.length < 32)
		return false;
	size = header.length - 32;
	return true;
}

export int main()
{
	Header packet = default;
	packet.length = 48;
	if (tryPayloadSize(packet, out uint size))
		Console.writeLine(size);
	return 0;
}
```

This prints `16`. With `in` we can borrow the caller's record without
asking for a copy of all 32 signature bytes. The call still looks like
a value argument. Camp can provide temporary storage if a conversion is
needed. You can't replace the `in` parameter itself. That restriction
doesn't freeze everything reachable through it.

An `out` parameter works in the other direction. The caller supplies
storage, and the function must write it before reading it. A normal
return owes the caller a value even if it returns `false`. That's why
we set `size` before testing the header. A throw can leave an output
unset. Don't use that output on the error path.

Write `out` at the call site even if you already declared the variable.
Naming the argument doesn't take the place of `out` either.

> **Compiler note.** Use the positional form shown above for now.
> Fresh can accept a missing marker and reject a named output with
> the marker.

A pointer would leave you to agree on those rules separately. Use one
when a null address means something, or when you actually want to
read and update the same object.

Use `out` for a small number of additional results. If a function naturally
returns several related values, a named result struct may be clearer.

Remember the missing score in Chapter 04? A row might exist with no
score yet. Or there might be no such row. We can answer both questions
in one call.

```camp
struct Row { int? score; }

bool tryScore(const Row[] rows, nuint row, out int? score)
{
    score = default;
    if (row >= rows.length) return false;
    score = rows[row].score;
    return true;
}

export int main()
{
    Row[] rows = { { 0 }, { default } };
    for (nuint row = 0; row < 3; row++)
    {
        if (!tryScore(rows, row, out int? score))
            Console.writeLine("no such row");
        else if (!score.specified)
            Console.writeLine("no score yet");
        else
            Console.writeLine(score.value);
    }
    return 0;
}
```

That prints `0`, `no score yet`, then `no such row`. The Boolean tells
us whether we found the row. Only then do we ask whether somebody has
entered a score.

## `thrown` Parameters And `catch` Arguments

Write the ordinary parameters first. If you have a `thrown` parameter,
put `within` before it and any generic capabilities (`sizeof`, `typenameof`
or `vtableof`) after it. Without `thrown`, you can put `within` and the
capabilities in either order.

Camp uses explicit error values rather than runtime exception handling. The
keywords are familiar, but their job is closer to the error-return patterns C
libraries already use: a value travels through an explicit error slot instead
of unwinding the stack through a runtime exception system.

A function that can fail can expose a `thrown` slot:

```camp
enum ParseError { OK = 0, EMPTY, INVALID_DIGIT }

int parseDigit(const char[] text, thrown ParseError)
{
	if (text.length == 0)
		throw ParseError.EMPTY;
	if (text.length != 1 || text[0] < '0' || text[0] > '9')
		throw ParseError.INVALID_DIGIT;
	return text[0] - '0';
}

export int main()
{
	int digit = parseDigit("7", catch ParseError fault);
	if (fault != default)
		return 1;
	Console.writeLine(digit);
	return 0;
}
```

This prints `7`. Try `"70"` in place of `"7"`. You get status 1.
The parameter declared `thrown ParseError` has the implicit name `error`.
The caller chose the name `fault` for its own variable.

If the caller has a compatible `thrown` slot, the error can propagate through
the caller. If not, the call must catch or discard it deliberately. The same
holds for a call through a `fn`, `delegate` or callable newtype value whose type
has a `thrown` slot: a call that neither catches the error nor sits in a
compatible `thrown` context is an error at the call.

`thrown` is a callable slot, not a general everyday type. Use optionals for
ordinary absence; use `thrown` when failure should participate in explicit
error flow.

## Intentional Discards

Sometimes ignoring a result is the clearest thing to do, but Camp wants that
choice to be visible. `_` is a write-only discard. Use it when a value, `out`
slot, or `catch` slot is produced and the program is intentionally not keeping
it.

For instance, keep `parseDigit` from the last example. Suppose we're
only checking whether the input is a digit.

```camp
bool isDigit(const char[] text)
{
	_ = parseDigit(text, catch ParseError fault);
	return fault == default;
}
```

Likewise, if you only want to know whether the packet was long enough,
replace the condition in the header example with this call and print a
message instead of the size.

```camp
if (tryPayloadSize(packet, out _))
	Console.writeLine("complete header");
```

Each discard is separate hidden storage as needed. You cannot read from `_`,
declare it as an ordinary local, or use it as a real name. Treat it as a small
signal to the next reader: "yes, this value exists, and this code is choosing
not to use it."

## `within` Parameters And Allocation Context

`within` carries allocation context through a signature.

```camp
escaped byte[] createBuffer(nuint capacity, within allocator)
{
	return new byte[capacity];
}

export int main()
{
	within (default)
	{
		byte[] buffer = createBuffer(4096) finally delete;
		Console.writeLine(buffer.length);
	}
	return 0;
}
```

The call supplies one ordinary argument. The enclosing block selects the
default allocator for both the allocation and its cleanup. We'll revisit
this in [the next chapter](07-lifetimes-allocation-and-within.md).

`within` is not just a naming convention. It affects `new`, `delete`,
delegate-context allocation, async-frame allocation where applicable, and
generated cleanup that must return storage to the correct allocator.

## Caller-Prepared Results

Some APIs produce a result whose size is not known until the function looks at
its inputs. Text formatting, byte serialization, and platform-style queries
often use the same pattern: first ask how much storage is needed, then call
again with a buffer to receive the result.

Camp gives that pattern a direct signature shape with `prep` in the return
position. The method body writes the result into `buffer` and returns the
length needed for the complete result:

```camp
struct Status { bool enabled; }

prep char[] toString(in Status this)
{
	const char[] text = this.enabled ? "enabled" : "disabled";
	nuint count = min(text.length, buffer.length);

	for (nuint index = 0; index < count; index++)
		buffer[index] = text[index];

	return text.length;
}
```

Omit the buffer in an ordinary call when you want the prepared result. The
compiler asks for the required length, creates scoped storage, and calls the
method again to fill it:

```camp
Status status = { true };
char[] text = status.toString();
Console.writeLine(text);
```

That prints `enabled`. With the same `status`, supply the buffer to
make an ordinary call returning the required length.

```camp
nuint required = status.toString(buffer: default);
char[] storage = stackalloc char[required];
status.toString(buffer: storage);
```

When composing several prepared pieces into one result, track the required
length and pass the remaining slice to later writes:

```camp
struct User { string name; int age; }

prep char[] describe(User user)
{
	auto need = "name: ".toString(buffer);
	need += user.name.toString(buffer[need..]);
	need += " age: ".toString(buffer[need..]);
	need += user.age.toString(buffer[need..]);
	return need;
}
```

An omitted buffer can allocate input-sized scoped storage, so keep the result
when it will be used repeatedly. For large or repeated results, measuring once
and reusing explicit storage can reduce stack use and repeated work.

If the prepared result needs allocated lifetime, put `(new)` directly before
the call and use the ordinary allocation context. Keep the owning array so it
can be cleaned up:

```camp
char[] owned = within (default) (new) status.toString() finally delete;
Console.writeLine(owned);
```

Prep-bearing getter methods use explicit method-call syntax. This keeps an
allocation-producing operation visible instead of making it look like a field:

```camp
struct Control
{
	prep char[] getText(const this)
	{
		const char[] text = "Ready";
		nuint count = min(text.length, buffer.length);

		for (nuint index = 0; index < count; index++)
			buffer[index] = text[index];

		return text.length;
	}
}

export int main()
{
	Control control = default;
	char[] label = control.getText();
	Console.writeLine(label);
	return 0;
}
```

The receiver and ordinary arguments are evaluated once. The generated sizing
and writing calls reuse those values, so `next().toString()` does not call
`next()` twice. The `prep` modifier remains part of callable and interface
contracts; calls through a prep-bearing surface get the prepared-result
behavior, while calls through an ordinary mutable-array surface remain ordinary
calls.

## Methods And Receiver Calls

A method is a function associated with a type. The receiver is the value the
method is called on. Instance fields and methods are reached through `this.`
or another receiver, never by a bare name.

```camp
class Counter
{
	int value;

	void add(int amount)
	{
		this.value += amount;
	}

	int getValue()
	{
		return this.value;
	}
}
```

Call methods with member syntax:

```camp
Counter* counter = stackalloc Counter();
counter.add(3);
int value = counter.getValue();
```

Camp uses `.` for both value and pointer receivers. There is no separate `->`.
Receiver type controls whether the call mutates, dispatches virtually, calls
through an interface, or captures receiver context in a method reference.

Get-style methods have an implicit const receiver. Add this method
inside `Counter` to give an ordinary method the same protection.

```camp
int computeTotal(const this)
{
	return this.value + 10;
}
```

## Property Accessors

Camp property syntax is method syntax with a nicer face. There is no separate
runtime property object, no hidden backing field, and no different ABI rule.
When a method has an accessor-shaped name and signature, the compiler can
rewrite property syntax to the method call.

```camp
class Counter
{
	int value;

	int getValue()
	{
		return this.value;
	}

	void setValue(int value)
	{
		this.value = value;
	}
}

export int main()
{
	Counter* counter = stackalloc Counter();
	int count = counter.Value; // counter.getValue()
	counter.Value = count + 1; // counter.setValue(count + 1)
	Console.writeLine(counter.Value);
	return 0;
}
```

Named accessors begin with `get` or `set` followed by the property name. A
getter reads; a setter takes the assigned value as its final ordinary
parameter and returns `void`. Get-style instance methods have the same implicit
`const this` receiver rule you saw above, so a simple getter is normally a
non-mutating operation.

Indexed properties use ordinary parameters before the setter value:

```camp
class ReadingList
{
	int[] values;

	nuint getLength()
	{
		return this.values.length;
	}

	int getItem(@index nuint index)
	{
		return this.values[index];
	}

	void setItem(@index nuint index, int value)
	{
		this.values[index] = value;
	}
}

export int main()
{
	ReadingList* readings = stackalloc ReadingList();
	int[] data = { 1, 2, 3 };
	readings.values = data;
	int last = readings.Item[^1];
	readings.Item[0] = 10;
	return last + data[0];
}
```

Overloaded setters are useful when the index or key is stable and the assigned
value chooses the stored type:

```camp
class Log
{
	void setEntry(nuint index, overload int value)
	{
		Console.writeLine(value);
	}

	void setEntry(nuint index, overload string value)
	{
		Console.writeLine(value);
	}
}

export int main()
{
	Log* log = stackalloc Log();
	log.Entry[0] = 10;
	log.EntryString[1] = "ready";
	return 0;
}
```

This prints `10` and `ready`. The second call spells out the concrete
property name, `EntryString`, from the method name `setEntryString`.
Use the concrete form when the assigned value has no type of its own.
We'll look at overload selection below.

After rewriting, the call follows the method's normal rules. `thrown` slots,
`await`, generic arguments, overloads, visibility, constness, and lifetimes all
belong to the accessor method. If the method call would need `catch`, the
property form needs it too. If the getter is async, write `await value.Name`;
Camp does not insert `await` for you.

Property rewriting is a fallback. If a visible field or member named `Value`
already exists, `counter.Value` binds to that member rather than rewriting to
`getValue()`. Use accessors when the surface should feel field-like; call the
method directly when the operation is heavy, surprising, or iterator-like.

## Receiver-Preserving `this` Returns

An instance method can return `this` to preserve the receiver's static shape.
This is useful for fluent APIs.

```camp
class Builder
{
	int count;

	this add(int value)
	{
		this.count = this.count + value;
		return this;
	}

	this addTwo()
	{
		return this.add(2);
	}
}
```

Add a derived class and call the inherited methods.

```camp
class FancyBuilder: Builder { }

export int main()
{
	FancyBuilder* builder = stackalloc FancyBuilder();
	FancyBuilder* same = builder.add(3).addTwo();
	return same.count;
}
```

This returns `5`.

`this` as a return type means "the receiver," not "some value of this class."
A method returning `this` should return the receiver or a chain of calls on the
receiver that also returns `this`.

## Callable Type Families

Camp has several callable families. Choose the one that matches the ownership
and invocation contract.

| Form | Meaning |
|---|---|
| `fn R(P)` | Direct function target, no captured context. |
| `delegate R(P)` | Callable target plus context. |
| `once R(P)` | Callable with at most one invocation, shared across copies. |
| `iter T` | Iterator protocol surface. |
| `async R(P)` | Callback-shaped async callable. |

Examples:

```camp
fn int(int value) transform;
delegate void(const char[] message) logger;
once void() completion;
```

The return type, parameter list, `out` slots, `thrown` slots, lifetimes,
call-specs, and generic capabilities are part of the callable type. Signature
compatibility does not insert arbitrary caller-side conversions. If a callback
needs a different shape, write an adapter.

At a native boundary the calling convention and pointer representation
can matter too. We'll leave those details for Chapter 17.

## `fn` Values

Use `fn` for direct functions without captured context.

```camp
int doubleValue(int value)
{
	return value * 2;
}

export int main()
{
	fn int(int) transform = doubleValue;
	int result = transform(21);
	return result;
}
```

A `fn` value is not the same as a `delegate`. It has no hidden context. That
makes it useful for plain function tables and native callback surfaces that
expect only a function target.

A known function declaration can be used directly where a matching `delegate`
is expected; the compiler supplies its context-free adapter. A stored `fn`
value does not implicitly make that conversion. Wrap the value in a delegate
lambda when an adapter is needed.

The program returns `42`. Insert the following after declaring
`transform` to erase and then recover the signature.

```camp
fn* raw = (fn*)transform;
fn int(int) recovered = (fn int(int))raw;
```

`fn*` is not callable until it is recovered to a concrete function type. Use it
only at low-level boundaries where signature erasure is deliberate.

## Delegates And Captured Context

Use `delegate` when a callable may carry context: a bound method, a lambda with
captured values, or a callback object. Use `default` for an empty delegate.
Comparing a delegate with `default` checks both `call` and `context`. The whole
delegate cannot be assigned or compared with `null`. A comparison such as
`callback.call == null` checks only the call target.

```camp
newtype Mapper: delegate int(int value);

int apply(Mapper mapper, int value)
{
	return mapper(value);
}
```

Lambdas can target delegates and callable newtypes. A lambda takes its target's
type after its parameters, result and captures are checked against that target:

```camp
int offset = 4;
Mapper mapper = value => value + offset;
int result = apply(mapper, 6);
```

A `Mapper` converts to `delegate int(int)` without a cast, but the other
direction needs one: `Mapper mapper = (Mapper)structuralDelegate;`. The same
holds for a function or method reference (`(Mapper)someFunction`) unless the
function is ascribed to the newtype.

If a delegate escapes, its captured context must also be safe to retain. When
you allocate delegate context explicitly, you are responsible for the cleanup
contract exposed by the producer.

Let's start with a callback that releases its own captured context.
The caller promises exactly one invocation.

`delete delegate` is valid only inside a `new delegate` lambda. It deletes the
generated delegate context when there is one, and does nothing for a valid
`new delegate` lambda whose context is null. For a void-returning lambda, it
can be the final statement. For a non-void lambda, register it with `finally`
so it runs after the return value is produced:

```camp
escaped delegate int() makeOneShotScore(int baseScore)
{
	return new delegate () =>
	{
		finally delete delegate;
		return baseScore + 10;
	};
}
```

Use this only when the callback contract makes self-cleanup correct, such as a
one-shot native callback that will not call the delegate again. When you use
`finally delete delegate`, make it the final cleanup registration in that
lambda. It is invalid in `fn` lambdas, scoped delegate lambdas, direct `once`
lambdas, and ordinary lambdas that did not use `new delegate`.

Add this entry point to the same file. It prints `15`. Once the call
returns, the context is gone. A second call or a second deletion would
use freed storage.

```camp
export int main()
{
	auto callback = makeOneShotScore(5);
	Console.writeLine(callback());
	return 0;
}
```

Now change the agreement. The caller wants to use the callback twice,
so the caller takes responsibility for releasing it.

```camp
escaped delegate int() makeScore(int baseScore)
{
	return new delegate () => baseScore + 10;
}

export int main()
{
	auto callback = makeScore(5);
	Console.writeLine(callback());
	Console.writeLine(callback());
	delete callback;
	return 0;
}
```

Both lines print `15`. These examples use the default allocator for
creation and release. With a custom allocator, make sure the cleanup
uses the same one. Delete an owning escaped delegate as a whole. You
can't delete a scoped parameter, and you shouldn't free `.context`
yourself.

## `once` Callbacks

Use `once` when the API contract says a callable is consumed by a single
invocation.

```camp
int runOnce(once int() callback)
{
	return callback();
}

export int main()
{
	int value = 4;
	once int() later = () => value + 1;
	return runOnce(later);
}
```

This returns `5`. Copying `later` wouldn't buy you another invocation.
`once` is common for completions, postponed calls and ownership-transfer
callbacks.

`once` does not automatically mean "delete whatever context exists." The
producer of the callable owns that cleanup rule. Some generated once contexts
delete themselves after invocation; a `once` value received from another API is
just a one-call contract unless that producer says more.

## Callable Newtypes And Ascription

Callable newtypes give callback shapes meaningful names.

```camp
newtype Mapper: delegate int(int value);
newtype DigitParser: fn bool(const char[] text, out int value);
```

Use them when the role matters more than the raw signature. Two callbacks may
both be `delegate void()` but mean very different things: completion, cleanup,
notification, retry, cancellation. A newtype lets the API say which role it
expects.

A function or method can be ascribed to a callable newtype:

```camp
bool tryDigit(const char[] text, out int value) : DigitParser
{
	value = 0;
	if (text.length != 1 || text[0] < '0' || text[0] > '9')
		return false;
	value = text[0] - '0';
	return true;
}
```

Ascription is useful for public APIs, overload resolution, metadata, and
documentation. It names the callable contract without requiring callers to
reverse-engineer it from a raw signature.

For a generic callable, the ascription includes the type arguments.
We'll follow that through a complete example in Chapter 13.

## Lambdas

Lambdas are target-typed by the callable type expected at the assignment or
call site.

```camp
delegate int(int value) doubleValue = value => value * 2;
```

Use explicit parameter types when they make the example or API clearer:

```camp
Mapper mapper = (Mapper)((int value) => value + 4);
```

Captures are inferred from the lambda body. A scoped delegate can capture
scoped values. An escaped delegate can capture only values that are safe to
store in its generated context. This is where callables meet lifetimes: a
callback that runs later must not retain a pointer to storage that disappeared
earlier. A later chapter explains lambda lifetimes and capture storage in more
detail.

Camp reserves `_context` for compiler-managed lambda storage. Give your
own captured state a name that says what's in it.

## Method References

So far we've passed free functions around. What happens to `this` when
we pass a method?
A method reference can become a callable value. If the receiver is known, the
callable captures the receiver as context. If the receiver is not known, the
callable may expect a receiver parameter.

```camp
newtype ClickAction: delegate void();

class Button
{
	void click()
	{
		Console.writeLine("click");
	}

	void notify() : ClickAction
	{
		Console.writeLine("notify");
	}
}

export int main()
{
	Button* button = stackalloc Button();
	auto handler = button.click;
	delegate void() again = handler;
	auto action = button.notify;
	ClickAction named = action;
	again();
	named();
	return 0;
}
```

Method references preserve receiver constness, lifetime facts, virtual
dispatch, interface dispatch, and callable ascription. When the method is
ascribed to a callable newtype, `auto` keeps that named callable type instead
of reducing the value to only its raw delegate shape.

When a method reference crosses an API boundary, prefer a named callable
newtype so the callback's role is clear.

A callable newtype with `escaped this` requires its ascribed method to have an
escaped receiver. An escaped class supplies that default; other classes must
write it explicitly. A bound reference must also capture an escaped value:

```camp
newtype StoredAction: delegate void(escaped this);
class Worker { void run(escaped this): StoredAction { } }
escaped class Service { void run(): StoredAction { } }
void use()
{
	Worker* worker = new Worker();
	StoredAction action = worker.run;
	delete worker;
}
```

An ascribed method cannot explicitly demand `escaped this` against a callable
newtype with an ordinary receiver, because callers may supply scoped receivers.
An escaped class's implicit receiver default can ascribe an ordinary callable.

## Overloads And Overload Selectors

Camp supports a deliberately limited overload model. It is not trying to be
C++ or C# overload resolution. It exists for cases where one source-level call
name really should cover a small family of ABI-visible operations, while still
making the distinguishing parameter explicit in source and metadata.

An overload family uses an `overload` selector parameter:

```camp
class Writer
{
	static void write(overload int value)
	{
		Console.writeLine(value);
	}

	static void write(overload string value, bool newline = false)
	{
		if (newline)
			Console.writeLine(value);
		else
			Console.write(value);
	}
}
```

Here are two calls for the body of `main`.

```camp
Writer.write(123);
Writer.write("ready", newline: true);
```

The selector can also follow a common prefix. In this example we have
an array of settings. The type of the output tells us which field of
the selected record the caller wants.

```camp
struct Setting { int limit; bool enabled; }

bool tryGet(const Setting[] items, nuint index, overload out int value)
{
	value = 0;
	if (index >= items.length)
		return false;
	value = items[index].limit;
	return true;
}

bool tryGet(const Setting[] items, nuint index, overload out bool value)
{
	value = false;
	if (index >= items.length)
		return false;
	value = items[index].enabled;
	return true;
}

export int main()
{
	Setting[] items = { { 3, true } };
	if (tryGet(items, 0, out bool enabled))
		Console.writeLine(enabled);
	if (tryGet(items, 0, out int limit))
		Console.writeLine(limit);
	return 0;
}
```

This prints `true` and `3`. The compiler needs to locate the selector
before it knows which function to call. Keep the same required parameters
before it in every declaration, with matching names, types and passing
modes. Neither a default nor a compiler-supplied parameter can precede
the selector, and the selector itself can't have a default. Once you've
passed the selector the alternatives can differ.

The compiler chooses the candidate from the selector argument. Values such as
`null`, `default`, aggregate initializers, and untyped lambdas need a concrete
target type before they can select an overload, so use a cast or call the
concrete overload name when the selector value would otherwise be typeless.
The selector contributes to the concrete name. The two methods in
`Writer` can also be called as `Writer.writeInt` and `Writer.writeString`.
A native caller needs a distinct symbol for each exported function.

Use overloads for compact, type-directed API families. For broader behavior
differences, distinct function names, options structs, default arguments, or
separate result types are usually clearer.

## Async And Iterator Surfaces At A Glance

Async and iterator declarations build on the same callable-shape ideas.

An async function is callback-shaped at the boundary. Its completion is
`once`-like. Its signature can still include ordinary parameters, `thrown`
slots, `within` allocation context, and receiver information.

An iterator has protocol state and a callable surface that produces values over
time. It can also participate in `thrown` flow and cleanup.

The async and iterator chapters go deeper. For now, read their signatures the
same way you read any other Camp callable:

- What values go in?
- What values come out?
- Where do errors go?
- Is there an allocation context?
- Does the callable carry or retain context?
- Is the callable single-use?

## Choosing The Right Callable Form

Use this table as a first pass:

| Need | Prefer |
|---|---|
| Ordinary named behavior | function or method |
| Additional success output | `out` parameter or result struct |
| Explicit error flow | `thrown` slot |
| Allocation context | `within` parameter or `within` expression |
| Context-free callback | `fn` |
| Callback with receiver or captures | `delegate` |
| Single-use completion | `once` |
| Meaningful public callback role | callable `newtype` |
| Fluent method returning the receiver | `this` return |
| Dynamic behavior on a class hierarchy | virtual method |
| Dynamic behavior through a contract | interface method |

When in doubt, make the callable's contract visible in the signature. Camp's
call syntax stays familiar because the signature does the honest work.
