+++
nav_title = "3. Declarations"
+++

# Declarations And Program Shape

By the time we gave `greet` a name of its own, we had a Camp file with
two declarations. That's the first real shift from "I can read a function
body" to "I can read a Camp program."

Functions, structs, classes, interfaces, enums, newtypes, aliases, variables
and constants are all declarations. They're also where Camp puts most of
the information that matters at a native boundary. Who can see this name?
Who supplies the implementation? What will a caller need to pass?

This chapter is the map. Later chapters go deep on each feature. This one
helps you look at a source file and understand what kind of thing each
declaration is and why it belongs there.

## Source Files Contain Declarations

A Camp source file is mostly a set of declarations. It may begin with file-level
setup such as imports, build prelude directives, or a `namespace`, but
ordinary program logic lives inside function and method bodies.

Here's a complete file. We've put the four declarations in almost
exactly the order you wouldn't put them in C.

```camp
export int main()
{
	Size size = { .width = DEFAULT_WIDTH, .height = 3 };
	Console.writeLine(area(size));
	return 0;
}

int area(Size size)
{
	return size.width * size.height;
}

struct Size
{
	int width;
	int height;
}

inline int DEFAULT_WIDTH = 4;
```

It prints `12`. By the end of `main` we've used a type, a constant and
a function, and we haven't got around to declaring any of them yet.

Within the same source scope, top-level declaration order generally does not
control visibility. Camp does not need the C habit of putting callees or types
first just to satisfy forward declarations, so examples in this guide often use
call order. Show the entry point first, then the declarations it uses.

Order still matters where it tells you something about the program.
Field order affects layout. Enum member order affects default numbering.
An interface's method order can matter to a native caller.

## Executable Entry Points

In the last chapter we could pick out the entry point at a glance. What
if two people each wrote a `main` in their own namespace?

A namespace groups declarations under a name. For instance, `Tools::main`
belongs to `Tools`, while `global::main` lives at the root. When building
an executable, Camp considers top-level functions named
`main` marked `public` or `export` in the executable's own module. An entry
point returns `int` or `void` and takes either no parameters or a single
`string[]`. Returning `void` gives a successful exit status.

1. A sole candidate is the entry point, wherever it is declared.
2. If there are several candidates and exactly one is at the root, Camp
   selects the root function.
3. If there are several candidates and all are namespaced, Camp selects the
   one declared with `@symbol("main")`. Without a unique selection, an executable
   build reports an ambiguous entry point.

These rules apply to both inferred and explicit executable builds. An
explicit library build needs no entry point and can contain several
namespaced `main` functions.

In a file with a default namespace, a `namespace global { ... }` block
puts its declarations back at the root. We'll look at imports and
qualified names in Chapter 10.

## Top-Level Declarations

Top-level declarations live directly in a source file or module. They introduce
the names other declarations can use.

Here are the forms you'll run into most often.

| Form | Introduces | Use it when |
|---|---|---|
| function | A callable operation. | You want named executable behavior. |
| `struct` | A value type. | Storage shape and field layout matter. |
| `class` | An object type. | Instances have identity, allocation, or virtual behavior. |
| `static class` | A static member container. | Related helpers, constants, or properties should share a qualified name but have no instances. |
| `interface` | A dynamic contract. | Different types can supply the same operations. |
| `enum` | A named integer choice. | A raw integer would hide meaning. |
| `newtype` | A distinct nominal wrapper. | Existing representation needs a new meaning. |
| `alias` | Another source name. | You want readability without a new nominal type. |
| variable | Storage. | The program needs a named storage location. |
| inline constant | A compile-time value. | You need a name for a value without reserving storage. |

Take these three declarations, for example.

```camp
alias ByteCount = nuint;

enum FileKind
{
	REGULAR,
	DIRECTORY,
	DEVICE
}

inline ByteCount DEFAULT_BUFFER_SIZE = 4096;
```

`ByteCount` is only another name for `nuint`. `FileKind` is a distinct
type. Pass `FileKind.REGULAR` to a function that expects a `FileKind`
and you're in business. Pass the integer zero instead and the compiler
will object, even though zero is the value of `FileKind.REGULAR`.

`DEFAULT_BUFFER_SIZE` is a compile-time value. All three declarations
are private to this file. There's nothing about being a constant that
makes a name public.

## Functions

Here is the sort of helper you might put just below `main`. Suppose you
want to keep the exit codes your program returns in the range 0 through
255, treating a negative result as a general failure.

```camp
int clampExitCode(int value)
{
	if (value < 0)
		return 1;
	if (value > 255)
		return 255;
	return value;
}
```

The interesting part is what happens when a function needs more from
its caller than an integer.

Remember `parsePort` and `makeBuffer` in [the opening chapter](01-camp-in-one-page.md#what-camp-makes-explicit)?
One declares `thrown ParseError`. A caller has to handle the error or
pass it along. The other declares `within allocator`. It can use the
allocation context selected by its caller. Neither needs a second ordinary
argument in the call.

Later we'll add output parameters, receivers, defaults and generic
capabilities. For now, treat the signature as the place where a function
says what it needs from callers.

## Bodies And Semicolons

A function like this one supplies its own implementation.

```camp
int doubleValue(int value)
{
	return value * 2;
}
```

For a single expression, you can replace that whole declaration with this
one.

```camp
int doubleValue(int value) => value * 2;
```

That semicolon ends a perfectly good body. What about a declaration
with no body at all?

```camp
@symbol("strlen")
extern nuint nativeStringLength(const char* text);

interface Reader
{
	nuint read(byte[] buffer);
}
```

The native library supplies `strlen`. Camp code calls it by the name
`nativeStringLength`. As in C, the caller must supply a pointer to
zero-terminated text. The `Reader` interface leaves the job of providing
`read` to a type that implements it. An abstract method can leave the
job to a derived class.

Don't read every semicolon as a C-style prototype. You can't strip the
body off `doubleValue` and put the definition further down the file.
There's no need to do that in the first place.

## Type Declarations

Type declarations introduce names for values and objects.

```camp
struct Position
{
	int row;
	int column;
}

class Window
{
}

interface Writer
{
	void write(const char[] text);
}
```

Here are a few places where those choices pay off.

| Type form | Think of it as | Typical use |
|---|---|---|
| `struct` | Direct value storage. | Coordinates, headers, spans, small records. |
| `class` | Allocated identity with lifecycle. | Handles, services, mutable objects. |
| `interface` | Dynamic dispatch contract. | Plug-in points and abstraction boundaries. |
| `enum` | Nominal integer choice. | Modes, states, status values, error kinds. |
| `newtype` | Nominal wrapper around a representation. | IDs, handles, typed callbacks. |

This guide will return to all of them. The important early rule is that
two types aren't interchangeable just because a target could represent
them with the same bits.

## Members Inside Types

One of the first things a C# or Java programmer is likely to ask about
this class is "Who can get at `value`?"

```camp
class Counter
{
	int value;

	void increment()
	{
		this.value += 1;
	}

	int getValue()
	{
		return this.value;
	}

	int remaining(const this, int limit)
	{
		return limit - this.value;
	}
}
```

If you can see the class definition, you can get at the field. That
includes inherited fields visible through the definition. A separate
`public` on each field isn't needed. Import the class from another
module, though, and you get an opaque class. Its fields aren't there
for you to name. Methods and static members have their own visibility
rules.

In an instance method, `this` is the receiver. Getter methods such as
`getValue` have an implicit const receiver. Other methods can ask for
the same restriction explicitly. In `remaining`, `const this` says that
the method can read the counter but can't change it through that
receiver. It doesn't add an argument to the call.

Add this entry point to the same file.

```camp
export int main()
{
	Counter* counter = stackalloc Counter();
	counter.increment();
	Console.writeLine(counter.Value);
	Console.writeLine(counter.remaining(10));
	return 0;
}
```

This prints `1` and `9`. The counter lives in local storage for this
call. Notice the spelling `counter.Value`. Camp finds `getValue()` for
that property read. The lowercase `counter.value` would read the field
directly. Give the getter a more interesting body and the difference
will matter.

## Static Classes

A `static class` groups static members without declaring an object type.

```camp
static class ExitCodes
{
	static inline int OK = 0;
	static inline int USAGE = 2;

	static bool isSuccess(int code)
	{
		return code == ExitCodes.OK;
	}
}
```

Use a static class when the grouping name is useful but there is no meaningful
instance to construct, store, inherit from, or delete. Standard-library
`Console` is the common example. Calls such as `Console.writeLine("ready")`
are ordinary static member calls on a library container.

Members inside a static class are still explicit declarations. Write `static`
on methods, fields, and properties that belong to the container. If the
operation really needs receiver state, use an ordinary `class` or `struct`
instead.

## Visibility And Exported Shape

For an ordinary function or type, ask how far you want the name to travel.

| Modifier | Who can use the declaration? |
|---|---|
| None | Other code in this file. |
| `internal` | Other files in the same module. |
| `public` | Camp clients with a static reference to the module. |
| `export` | Clients of the external API, including native callers. |

Each step includes the preceding ones. The static class we just saw is
a special case. The container itself takes no visibility modifier. Put
the modifier on each member you want to share.

`extern` answers a different question. It says the definition comes from
elsewhere. That's why we wrote it on `nativeStringLength`.

Think twice before treating `export` as "public, but louder." An exported
declaration can affect generated headers, metadata, native symbols, layout
commitments and downstream compatibility. Most helpers shared between
files need only `internal`.

```camp
export struct PacketHeader
{
	uint magic;
	ushort version;
}

int headerVersion(PacketHeader header)
{
	return header.version;
}
```

Here `PacketHeader` is external API. A consumer gets the field layout.
`headerVersion` is private to the file.

A shared library can also export a `public` declaration through a separate
*projection*. This is useful when a type should expose only selected
members or the external names should differ from the ones we use inside
the library. Here's a small library source file.

```camp
namespace Pixel;

public class Container
{
	int stored;

	public int getValue() => this.stored;
	public void setValue(int value) { this.stored = value; }
}

export Container { getValue as value, setValue as put_value } as px_container;
```

The source still uses `Pixel::Container`, `getValue` and `setValue`. The
exported type has the name `px_container` in its namespace and its methods
are `value` and `put_value`. The field stays inside the library.

## Static Members And Inline Constants

`ExitCodes.OK` belongs to the container. There's no `ExitCodes` object
involved. A static variable would give the container storage of its own.
An `inline` constant gives it a compile-time value instead.

Add this to the `ExitCodes` example. As in the greeting program, we
expect at least one argument after the program name.

```camp
export int main(string[] args)
{
	return args.length < 2 ? ExitCodes.USAGE : ExitCodes.OK;
}
```

An inline constant can be part of the API just as easily.

```camp
export inline uint PROTOCOL_VERSION = 3;
```

There's a good reason for the capitals. A C header can publish an inline
constant as a macro. Camp reserves its native name even inside a function,
so you can't reuse `PROTOCOL_VERSION` as a parameter or local. The
`UPPER_SNAKE_CASE` convention saves you a surprising amount of grief.

Use `const` to restrict writes through a particular view. Use `inline`
when you mean a compile-time constant.

## Generic Declarations At A Glance

A generic parameter isn't a blank check. Suppose we want the second
element of an array, whatever the element type happens to be.

```camp
T second<T>(const T[] values, sizeof(T))
{
	return values[1];
}

export int main()
{
	int[] scores = { 10, 20, 30 };
	Console.writeLine(second(scores));
	return 0;
}
```

This prints `20`. The caller supplies an array with at least two elements.
Camp infers `T` from `scores`. To get to the second element, the function
has to know how far to step past the first one. It also needs permission
to copy the value out. The `sizeof(T)` parameter supplies both. Camp
can supply it for `int` without making you write a second argument.

You'll meet other *capabilities* in Chapter 13. The useful habit for now
is to look at a generic declaration and ask what it actually needs to
know about its arguments.

## Choosing The Right Declaration Form

When you are deciding how to introduce a name, start with the promise you want
the name to make.

| Need | Prefer |
|---|---|
| Named behavior | Function or method |
| Small record with visible layout | `struct` |
| Object identity, allocation, or virtual behavior | `class` |
| Qualified helper group with no instances | `static class` |
| Dynamic contract | `interface` |
| Named set of integer values | `enum` |
| Strong name for an existing representation | `newtype` |
| Readable synonym only | `alias` |
| Stored mutable state | variable or field |
| Compile-time API value | `inline` constant |
| Native function or type from elsewhere | `extern` declaration |

In the next chapter we'll put the declarations to work. We'll start
with that array of scores and ask a question `second` neatly ducked.
What if there aren't enough elements?
