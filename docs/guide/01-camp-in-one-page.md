+++
nav_title = "1. Welcome"
+++

# Welcome to Camp

Camp is the language for people who value C for its power, portability, and
pervasive syntax, but tire of its interminable ceremony and flimsy contracts.

It begins with the premise that C's reading model still works. Types stand
before names, braces mark scope, control flow is plain to the eye, and pointers
do not hide what they are. Modern C programs express an awful lot of meaning
through discipline, naming patterns, comments, and convention. Camp keeps
the familiar shape, improves the ergonomics, and gives the missing contracts
a place to live in the language itself.

This page is the short tour. We'll look at a small program, the shape of a
Camp file, and the ideas that matter most when you start reading real code.
It won't teach you the whole language, but it should give you the landmarks
you need for the chapters that follow.

## A Tiny Program

Here is a complete Camp program.

```camp
export int main()
{
	Console.writeLine("Hello, Camp.");
	return 0;
}
```

Save it as `hello.camp` and run `campc run hello.camp`. It prints
`Hello, Camp.` and returns zero.

There is not much ceremony here. The compiler makes standard-library names
available by default. `main` is an ordinary function, and marking it
`export` makes it eligible to serve as the program's entry point.
`Console.writeLine` is a standard-library call.

## Familiar Ground

Camp source is made of declarations. At the top level you will write functions,
types, aliases, constants, and exported API surfaces. Inside types you will
write fields, methods, properties, constructors, destructors, and static
members.

A small value type and a function that uses it should look familiar.

```camp
export struct Size
{
	int width;
	int height;
}

export int area(Size size)
{
	return size.width * size.height;
}
```

Control flow and expressions mostly stay where you expect them to be.
Ordinary code remains ordinary.

Camp does make nominal boundaries count. A `struct`, a `class`, an
`interface`, an `enum`, and a `newtype` are different promises. For instance,
a width and a height in pixels might occupy exactly the same storage as an
x and a y in pixels. That hardly makes a position a size.

## A Pointer And A Count

Think about the last time you passed an array to a C function. Chances are
you passed a pointer to the first element and, somewhere nearby, a count.
If you wanted to skip the first element, you had to remember to adjust
both arguments. The compiler was perfectly happy to let you adjust just one.

Say you're running the box office for three shows, one each on Friday,
Saturday and Sunday. You want the total ticket sales and a separate total
for the weekend. Here's the whole program.

```camp
export int main()
{
	int[] tickets = { 12, 18, 9 };
	auto weekend = tickets[1..];

	Console.writeLine(total(tickets));
	Console.writeLine(total(weekend));
	return 0;
}

int total(const int[] counts)
{
	int sum = 0;
	foreach (int count in counts)
		sum += count;
	return sum;
}
```

You get `39` and `27`. An `int[]` is a *view* of some integers. It keeps
the address and count together. The slice `tickets[1..]` gives us a view
starting at Saturday and running to the end.

Now suppose the box office missed two sales on Saturday. Insert this line
*after* the declaration of `weekend`, before printing either total.

```camp
tickets[1] = 20;
```

You get `41` and `29`. We made `weekend` before we corrected the figures,
and it saw the correction anyway. The two views share the same storage.

Could `total` make the correction itself? Its parameter says `const int[]`.
The compiler will hold it to that bargain.

**INVALID EXAMPLE:** Inside `total`, this would write through a read-only view.

```camp
counts[0] = 0;
```

## What Camp Makes Explicit

The first unusual thing you will notice is that Camp APIs often carry more of
their contract in the type or signature.

`const` answered one question about `total`. Can it keep the view for
later? That's a different question. By default, a function like `total`
borrows the array for the duration of the call.

Suppose we actually want to hand the caller a pointer into an array.
Here's a helper for use with a nonempty buffer.

```camp
export scoped(bytes) byte* firstByte(const byte[] bytes)
{
	return bytes.elements;
}
```

`scoped(bytes)` ties the result to the storage the caller supplied.
It also makes the result follow the argument's constness. Pass a mutable
array and the pointer is mutable. Pass a const view and the pointer is
const. Neither call transfers ownership of the buffer.

Lifetimes also describe whether a value may be stored, captured, or retained
after a call. Consider a cache that remembers a piece of text.

```camp
class TextCache
{
	const char[] text;

	void remember(unscoped(this) const char[] value)
	{
		this.text = value;
	}
}
```

`remember` stores the view. It doesn't make a private copy of the text.
`unscoped(this)` tells the caller to supply storage that can live as long
as the cache needs it. That's a fairly important detail to leave in a
comment.

Allocation is another example. Here's a complete program.

```camp
escaped byte[] makeBuffer(nuint count, within allocator)
{
	return new byte[count];
}

export int main()
{
	auto data = makeBuffer(4096) finally delete;
	Console.writeLine(data.length);
	return 0;
}
```

`within allocator` gives the caller a say in which allocator `makeBuffer`
uses. Here we let the executable supply the default. The buffer can outlive
the call, and `main` takes responsibility for releasing it. We can put
`finally delete` right where we acquire the buffer, even if there are a
dozen ways out of the function. This program prints `4096`.

Errors are explicit too. Say we want to accept a decimal port number from
0 through 65535.

```camp
enum ParseError
{
	OK = 0,
	E_EMPTY,
	E_INVALID
}

int parsePort(const char[] text, thrown ParseError)
{
	if (text.length == 0)
		throw ParseError.E_EMPTY;

	int port = 0;
	foreach (char c in text)
	{
		if (c < '0' || c > '9')
			throw ParseError.E_INVALID;
		port = 10 * port + (c - '0');
		if (port > 65535)
			throw ParseError.E_INVALID;
	}
	return port;
}
```

The error type is right there in the signature. A caller can catch the
value or forward it, and can arrange cleanup with `finally` either way.
Camp does not require a runtime exception system in order to write code
that reads like it has structured errors.

Callbacks and async calls follow the same philosophy. A raw function pointer,
a delegate with context, a one-shot callable, an iterator, and an async
completion have different ownership stories, so Camp gives them different
source forms.

## ABI Boundaries Are First-Class

Camp can emit C and use native toolchains. Camp source is the contract.
The generated C, headers, metadata, and native artifacts serve that
contract.

Remember `total`? Put that function in a library and add `export` to
its declaration.

```camp
export int total(const int[] counts)
{
	int sum = 0;
	foreach (int count in counts)
		sum += count;
	return sum;
}
```

Here's the corresponding declaration from the library's C header on
64-bit Windows, with the platform import decoration left out.

```c
int32_t total(const int32_t * counts, uintptr_t counts_length);
```

There's our pointer and count again. A C caller supplies both. A Camp
caller passes one view. Even the promise to leave the figures alone made
it across the boundary.

The way the two sides agree on how to pass those values is part of the
*application binary interface*, or ABI. The exact C spelling depends
on the compiler and target. The same idea turns up all over Camp.

- A delegate carries a call target and context.
- An interface call goes through a table of operations.
- An async function takes a completion callback at the boundary.
- An iterator carries the state needed to pick up where it left off.

A C library can already express these patterns with structs,
function pointers, context pointers, opaque handles, and callbacks. Camp's job
is to let you write them as language features and still expose a clean native
surface.

## Contracts Belong In The Code

A good C API is rarely simple because its problem is simple. It is simple
because someone worked hard to make ownership, errors, memory, callbacks, and
object boundaries understandable from the outside.

Camp makes that work part of the language. It gives those API
contracts a source-level form, so the compiler, the caller, and the generated
C-facing surface can agree on what the code means.

Camp has a few strong goals.

1. Make native API design readable in the source.
2. Map cleanly to the patterns C developers already use to build libraries.
3. Keep allocation, lifetime, error, and callback contracts visible.
4. Expose high-level features across ABI boundaries without hand-written glue.
5. Stay useful on targets that do not look like a modern desktop runtime.

Camp has classes, interfaces, generics, properties, iterators, lambdas, async
calls, overloads, named arguments, and documentation comments. Those features
exist because library code should be pleasant to read and hard to misuse.

But Camp is careful about which high-level features it chooses. If a feature
cannot be expressed across a native boundary, Camp is suspicious of it.

Here's a piece of the published Camp API of a small shared library.
This is what a consumer sees, with the allocator interface omitted.
The bodies live in the library.

```camp
export enum ImageError: uint
{
	OK = 0,
	E_EMPTY = 1,
}

export extern class Image;

export extern escaped Image* createImage(ushort width, ushort height,
	within Allocator* allocator, thrown ImageError error);

export extern void closeImage(escaped Image* image);
```

A caller can create an image, check for an error, and eventually close
the image without ever finding out how a pixel is stored. In this library,
the caller owns each image it successfully creates and calls `closeImage`
once to release it. You still need to document that agreement. `escaped`
says the pointer can outlive the call. It doesn't tell you who owns it.

This is the kind of API C libraries already tend to design by convention.
An opaque handle, a create/close pair, an error channel, and a decision about
where allocation comes from all have a place in the declarations.

## What Camp Leaves Out

Camp is not trying to smuggle a managed runtime through a C compiler. It avoids
features that only make sense when every caller shares the same runtime model.
In particular, Camp doesn't require runtime reflection or an exception
system with stack-unwinding metadata. A generic function can have a stable
native calling convention. And the language leaves room for targets with
very different ideas about the size of a pointer.

This is a tradeoff. You give up some conveniences that managed languages can
provide when they own the whole world. In exchange, the language stays useful
when the world is a C header, a static library, an embedded firmware image, or
a target with unusual pointer and memory rules.

## What Camp Borrows

Camp is not shy about its influences.

- From C, it borrows seriousness about headers, native compilation, object
  layout, and toolchains.
- From C++, it borrows respect for construction, destruction, value layout,
  and zero-overhead intent.
- From C# and Java, it borrows comfortable declarations, properties,
  interfaces, and readable library surfaces.
- From Rust, it borrows the instinct that lifetimes and unsafe boundaries
  should be visible rather than folkloric.
- From modern languages generally, it borrows the expectation that named
  arguments, iterators, lambdas, and async code should be usable in ordinary
  source.

Camp combines those ideas around native ABI control and C emission without
a single required runtime.

## Where Camp Asks For Care

Camp's precision is useful, but it is not free.

You will sometimes need to choose the right source shape.

- `struct` when layout and value storage are the promise.
- `class` when identity, lifecycle, or opacity matter.
- `interface` when callers need a dynamic contract.
- `newtype` when an existing representation needs a distinct meaning.
- `delegate` or `once` for a callback with context or a one-shot callback.
- raw pointers when the boundary really is raw.

You will also see native concerns earlier than you might in a managed
language. If an API allocates, you may need to know which allocator it uses. If
an API stores a callback, you may need to know how long the callback's receiver
and captured context remain valid. If an API is exported, you may need to care
about the source name, the native symbol, and the shape visible to consumers.

When you're building a native library, those answers are part of the design.

## When Camp Is Probably The Wrong Tool

Camp is probably not the easiest choice for quick scripts, purely managed
applications, or code that depends on a large built-in runtime. If you'd
prefer memory management to be completely implicit, Camp will ask you
questions you'd rather somebody else answered.

Camp starts to make more sense when the native boundary is real. You might be
writing a C-consumable library, building runtime or platform code, wrapping an
existing native API, targeting constrained environments, or designing a package
where ownership and ABI shape are part of the public surface.

## The Road Ahead

The next few chapters should make Camp feel concrete. First you will write a
small program and pull it apart. Then you will learn the declarations you can
make, the types you will use every day, and the difference between structs,
classes, functions, methods, callables, allocation, lifetimes, pointers, and
errors.

After that, the guide moves on to namespaces, enums,
newtypes, interfaces, generics, iterators, async calls, the standard library,
and native interop. The final reference chapters gather the syntax you will
want to look up while writing code, including expressions, statements, operators,
attributes, and documentation comments.

The important thing to carry forward is that Camp wants ordinary code to stay
ordinary, and important contracts to be visible. When the language feels
familiar, trust that familiarity. When it asks you to be more precise, it is
usually pointing at a boundary where precision will save someone trouble later.
