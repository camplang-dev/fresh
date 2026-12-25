+++
nav_title = "11. Enums And Newtypes"
+++

# Enums, Newtypes, And Inline Constants

Some names should make a program clearer without making the value heavier.
An error code wants a small closed set of meanings. A native handle wants to
stop looking like any other integer. A limit or protocol value wants to appear
in the public API without becoming storage.

That is the work of enums, newtypes, and inline constants. They sit close to
the ABI, but they are not just decoration over integers. They tell Camp, its
metadata, and its readers which values are interchangeable and which ones are
not.

This chapter is about choosing the lightest tool that still carries the
meaning you need.

## A Small API Shape

A native library often gives us a small status, a handle and a size
limit. Here are the declarations on the Camp side. The file operations
are external bindings. They need a provider before you can call them.

```camp
export enum OpenError
{
	OK = 0,
	NOT_FOUND,
	ACCESS_DENIED
}

export newtype NativeResourceHandle: nint
{
	bool isValid()
	{
		return (nint)this != 0;
	}
}

export inline uint DEFAULT_BUFFER_SIZE = 4096;

extern NativeResourceHandle openFile(const char[] path, thrown OpenError);
extern void closeFile(NativeResourceHandle handle);
```

`OpenError` gives names to the failure cases. `NativeResourceHandle` keeps a native
handle from being casually mixed with every other `nint`. `DEFAULT_BUFFER_SIZE`
is visible to callers without creating a global variable.

None of those declarations says "make an object." They say "keep this small
value meaningful."

## Enums For Named Choices

An `enum` declares a nominal integer type whose values are named.

```camp
enum FileKind
{
	REGULAR,
	DIRECTORY,
	DEVICE
}
```

Use an enum when the set of values is part of the contract:

- modes and states;
- status and error values;
- small protocol tags;
- options where a raw integer would hide intent.

Enum values are constants in the enum's member scope, but you do not usually
need to write the enum type when the target type is already known:
Keep `FileKind` for the next few examples. Put local declarations inside a function.
```camp
void inspectFile()
{
	FileKind kind = REGULAR;
	describeFile(DIRECTORY);
}

void describeFile(FileKind kind)
{
	Console.writeLine((uint)kind);
}
```

Camp can see from the variable type and the parameter type that `REGULAR` and
`DIRECTORY` are `FileKind` values.

Use qualification when the target type is not known, or when it makes a dense
piece of source easier to read:

```camp
auto kind = FileKind.DEVICE;
```

Qualification is also the way to break ties if two visible enum types use the
same member name and the surrounding expression does not already decide which
enum you mean.

An unqualified name is tried as an enum member only after ordinary lookup fails.
A local variable, parameter, or field that has the same name wins, so
`FileKind kind = DEVICE;` uses a local named `DEVICE` if one is in scope. Without
a known target type there is nothing to look in, and `auto kind = DEVICE;` is an
error that asks for `FileKind.DEVICE`.

A conditional or array literal that nothing else types can borrow the type from
a neighbour. One operand that is already a `FileKind` is enough, in either order:

```camp
bool ready = true;
auto kind = ready ? FileKind.REGULAR : DEVICE;
auto kinds = { DEVICE, FileKind.REGULAR, DIRECTORY };  // FileKind[]
```

Without such an operand, `ready ? REGULAR : DEVICE` is still an error.

## Underlying Types And Numbering

If you do not choose an underlying type, an enum uses `uint`. When ABI width
matters, write the width explicitly:

```camp
export enum PacketKind: ushort
{
	HELLO = 1,
	DATA,
	GOODBYE = 100
}
```

Explicit underlying types may be `sbyte`, `byte`, `short`, `ushort`, `int`,
`uint`, `long`, `ulong`, `nint`, or `nuint`.

Values auto-increment from the previous value. In the example above, `DATA` is
`2`. Camp checks that every value fits in the underlying type:

```camp
enum Small: byte
{
	LAST = 255
	// Another unassigned value here would be an error.
}
```

For exported enums, the underlying type is not trivia. It is the ABI width of
the value.

## Status And Error Enums

Camp's `thrown` convention treats the default value of the thrown type as
success. If an enum is used as a status or error type, make the success value
explicit and put it first:

```camp
enum ParseError
{
	OK = 0,
	EMPTY,
	INVALID_DIGIT
}
```

That keeps three things lined up:

- `default(ParseError)` means success;
- C-style zero status means success;
- readers can see the success case without hunting.

Do not use a large enum as a substitute for diagnostics. Throw the small
status, and let the API provide a separate way to retrieve detailed context
when that context is needed.

## Enum ABI And Symbols

Camp does not depend on target C enum layout for ABI width. The C-facing shape
of an exported enum is conceptually a typedef of the chosen integer width plus
named constants.

```camp
@symbol("Difficulty")
export enum DifficultyLevel: ushort
{
	@symbol("DIFFICULTY_EASY") EASY,
	HARD = EASY + 100
}
```

A native consumer can store this value in a 16-bit unsigned integer.
The type override gives us `Difficulty`. The first member asks for
`DIFFICULTY_EASY`, but there's a catch. The current C99 header emits
`Difficulty_EASY` for this example. Check the actual header before
relying on an enum member override in C.

Use symbol overrides when another API already has a name for something.

## Value Newtypes

A value `newtype` creates a nominal type over an existing numeric or pointer
representation.

```camp
newtype UserId: uint;
newtype WindowHandle: nint;
newtype NativeBuffer: void*;
```

When the native ABI already has a type name, keep the Camp source name readable
and use `@symbol` for the emitted spelling:

```camp
@symbol("HWND")
export newtype WindowHandle: nint;
```

The representation may be familiar, but the source type is distinct:

```camp
newtype UserId: uint;
newtype GroupId: uint;

void loadUser(UserId id) { Console.writeLine((uint)id); }
void loadGroup(GroupId id) { Console.writeLine((uint)id); }

export int main()
{
	UserId user = (UserId)10;
	GroupId group = (GroupId)10;
	loadUser(user);
	loadGroup(group);
	return 0;
}
```

Both calls print `10`. Swap the arguments and neither call will compile.
That's the point. Two IDs can have the same representation without
meaning the same thing.

Use value newtypes for handles, identifiers, flags, native scalar types, and
pointer-shaped tokens where the representation is already right but the
meaning needs protection.

Newtype values support `==` and `!=` with another value of the same newtype,
and `default` on either side. Arithmetic, ordering, bitwise, shifts, numeric
unary operators, and updates require an explicit cast to the underlying type. For
example, to add two `UserId` carriers deliberately, write
`(UserId)((uint)left + (uint)right)`. Compound assignments such as `id += other`
are also rejected.

### Crossing The Boundary

A newtype is convertible to its representation, but it is not an instance of it.
When the destination already names a non-newtype type, a `UserId` converts to
the representation and then to anything the representation converts to:

```camp
newtype UserId: uint;
void consume(ulong value) { Console.writeLine(value); }

export int main()
{
	UserId id = (UserId)7;
	uint raw = id;
	ulong widened = id;
	consume(id);
	uint[] ids = { id, id };
	return 0;
}
```

The destination has to be fixed by something other than the newtype. `int`,
`byte` and other types that `uint` does not convert to implicitly are still
rejected, and a different newtype is never a destination: `UserId` does not
become `GroupId` just because both are `uint`.

Conversion in is always written. A plain `uint`, a literal or another newtype
never becomes a `UserId` by itself. For integer-backed newtypes the cast follows
the ordinary integer conversion in both directions:

Add `newtype GroupId: uint;` alongside `UserId` and insert these lines
before the return.

```camp
ulong someUlong = 8;
UserId fromLiteral = (UserId)7;
UserId fromWide = (UserId)someUlong;  // narrows like (uint)someUlong
ulong back = (ulong)id;
GroupId group = (GroupId)(uint)id;     // two casts, deliberately
```

The conversion is about values, not storage. `UserId*` is not a `uint*`,
`UserId[]` is not a `uint[]`, and an `out uint` parameter takes only a `uint`.
Extension methods of `uint` do not become members of `UserId`, and inference
keeps the newtype: `{ id, other }` is a `UserId[]`, while `{ id, 1u }` and
`flag ? id : 1u` are errors in either order. With a `uint[]` target or
`uint chosen = flag ? id : 1u`, the target is fixed first and the conversion
applies. Pointer-backed newtypes such as `NativeBuffer` unwrap to the implicit
pointer conversions their representation already has, so a `NativeBuffer`
converts to `void*`.

### Optional Newtypes

Converting a whole optional is a deliberate choice in either direction.
With `newtype N: int;`, the explicit casts are `(N?)number` for an
`int?` and `(int?)id` for an `N?`. Camp converts the payload and keeps
the presence flag, even if the flag is clear. Neither direction is
implicit.

> **Compiler note.** Fresh currently rejects both explicit casts.
> Here's the equivalent operation written out so you can try it today.

```camp
newtype N: int;

export int main()
{
	int? number = { 7, false };
	N? id = { (N)number.value, number.specified };
	int? back = { (int)id.value, id.specified };
	Console.writeLine(back.value);
	Console.writeLine(back.specified);
	return 0;
}
```

The output is `7` and `false`. Just converting the payload and returning
it as an optional would have reported a present value.

## Newtype Methods

A value newtype can have methods, but it is not a small struct in disguise.
It has no instance fields, constructors, destructors, virtual methods, or
stored object identity.

Replace the handle declaration in the opening bindings with this one.

```camp
newtype NativeResourceHandle: nint
{
	bool isValid()
	{
		return (nint)this != 0;
	}

	void close()
	{
		closeFile(this);
	}
}
```

Inside a value-newtype method, `this` is the value itself and is read-only.
The method receives a `NativeResourceHandle`, not a hidden `NativeResourceHandle*`.

That makes methods a good place for small conveniences and cleanup helpers:

```camp
void readFile(const char[] path, thrown OpenError)
{
	NativeResourceHandle handle = openFile(path) finally close();
	// Use the successfully opened handle here.
}
```

`finally close()` says how to clean up the native handle. `delete handle` would
not mean "close this resource"; `delete` is for deleting allocated storage.

When a method really needs pointer-style receiver behavior, write an explicit
receiver function:

For the earlier `UserId` declaration, for instance, add this function.

```camp
void clear(UserId* this)
{
	*this = default;
}
```

## Callable Newtypes As API Names

You already saw callable newtypes in the functions chapter. They belong here
too because they serve the same design purpose as value newtypes: they give a
role a name.

```camp
newtype ParseInt: fn bool(const char[] text, out int value);
newtype ProgressHandler: delegate void(int completed, int total);
```

A callable newtype is declared like a value newtype: the name comes first, then
a colon, then the whole callable type, parameter names and defaults included.
The same shape names an iterator type (`newtype Lines: iter string;`) or a
factory that creates one (`newtype LineFactory: delegate iter string(int count);`).

A callable newtype goes the other way from a value newtype. It converts
implicitly to its plain callable type, so a `Mapper` can be passed to a function
that accepts `delegate int(int)`. To produce one, write the conversion:
`(Mapper)((int value) => value + 4)`, `(Mapper)someFunction`, or `(Mapper)source`
from a structural value. A function ascribed to the newtype already has its type
(see Callable Newtypes And Ascription in the functions chapter). Two newtypes of
the same shape never convert implicitly, and a context-free `fn` newtype
converts to the raw `fn*` carrier while the way back is an explicit cast.

Two callbacks can have the same raw shape and still mean different things. A
named callable newtype lets an API say "this is a progress handler" or "this is
a parser" instead of handing readers an anonymous function type and hoping the
parameter name explains enough.

Callable newtypes can also carry defaults, receiver-context qualifiers, call
specifiers, lifetime annotations, and `thrown` slots. Reach for them when the
callback is part of an API contract or appears in more than one place.

## Inline Constants

An `inline` constant is a compile-time value with a name. We use
`UPPER_SNAKE_CASE` for good reason. Camp reserves the emitted name
against reuse, even by parameters and local variables. A native header
can turn it into a macro. The capitals are a convention, and a cheap
way to stay out of trouble.

```camp
inline uint PAGE_SIZE = 4096;
export inline uint PROTOCOL_VERSION = 3;
```

It has no ordinary storage. The value can appear in metadata, generated API
surface, or emitted code as needed, but callers are not taking the address of a
global variable.

Inline constants must have initializers, and the initializer must be a
compile-time constant expression:

```camp
inline uint HALF_PAGE = PAGE_SIZE / 2;
inline nuint NATURAL_BITS = sizeof(nuint) * 8;
inline uint BUDGET = 256 * 1024 * 1024;
```

The initializer is converted to the declared type like any other value, which is
why `BUDGET` needs no suffix or cast.

Start a fresh file for this example. A constant keeps its declared type.
Unlike a bare literal it doesn't adapt to its destination.

```camp
inline int PAGE_SIZE = 4096;

export int main()
{
	long wide = PAGE_SIZE * 4;
	nuint bytes = (nuint)PAGE_SIZE * 4;
	return wide == 16384 && bytes == 16384 ? 0 : 1;
}
```

Declare a constant with the type its users need, such as `uint` for sizes that
are compared with `uint` counts. In generated C, an exported constant is a
`#define` of the value cast to its type (`#define PAGE_SIZE ((int)4096)`).

Inline constants are intended for scalar, enum, string-like, pointer-null, and
function-null values. They are not aggregate storage:

```camp
struct Point
{
	int x;
	int y;
}

// inline Point ORIGIN = default; // aggregate storage, not an inline constant
```

Use an ordinary value, a static field, or a function when the value needs
storage, initialization behavior, or a meaningful address.

## Type-Scoped Constants

An inline constant can live in a type's member scope:

```camp
export struct Limits
{
	inline uint DEFAULT_CAPACITY = 16;
	export inline uint EXPORTED_CAPACITY = Limits.DEFAULT_CAPACITY * 2;
}

export int main()
{
	uint capacity = Limits.DEFAULT_CAPACITY;
	return (int)capacity;
}
```

The constant is a static member of the type and adds no storage to instances.
Always qualify the constant with the type name, including inside that type's
methods and in another member constant's initializer.

This is useful when the constant explains the type:

```camp
newtype WindowStyle: uint
{
	static inline WindowStyle VISIBLE = (WindowStyle)0x10000000;
	static inline WindowStyle DISABLED = (WindowStyle)0x08000000;
}
```

Inside a newtype body, spell these as `static inline`. Newtypes do not have
instance fields, so a member value must belong to the type rather than to an
instance.

Type-scoped constants are often better than a cluster of unrelated module
constants because the lookup path carries context.

## Inline Constant Symbols

Exported inline constants may appear in generated native headers where the
target supports constant emission. A symbol override can pin the native name:

```camp
@symbol("MAX_CONNECTIONS")
export inline uint CONNECTION_LIMIT = 64;
```

The override applies to the emitted constant symbol, not to source lookup.
Camp code still uses `CONNECTION_LIMIT`.

For enum declarations and enum members, `@symbol` controls the enum typedef
symbol and member constant symbols. For `class`, `struct`, `interface`, and
`newtype` declarations, `@symbol` controls the effective native type symbol and
the default prefix used by static members and generated ABI helpers. Use the
symbol rules in the names chapter for the full placement and precedence rules.

## Small Names, Stronger APIs

The common thread is not size; it is intent.

An enum says a value belongs to a closed vocabulary. A value newtype says two
values with the same representation are still not interchangeable. A callable
newtype says a callback has a role, not just a parameter list. An inline
constant says a value belongs in the API without becoming storage.

These are small tools, but they are often what make a low-level API pleasant to
use. A native boundary may still see integers, pointers, function pointers, and
constants. Camp callers see `OpenError`, `NativeResourceHandle`, `ParseInt`,
and `DEFAULT_BUFFER_SIZE`.

That is the shape to aim for: keep the machine representation simple, but do
not make the reader carry all of the meaning in their head.
