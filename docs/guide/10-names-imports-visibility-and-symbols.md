+++
nav_title = "10. Names And Symbols"
+++

# Names, Imports, Visibility, And Symbols

Names matter most when code becomes a library. Inside one file, a name is
mostly a convenience. At a module boundary, a name becomes part of the source
API, the metadata story, and sometimes the native ABI.

Camp separates those concerns. `using` affects source lookup. `namespace`
declares the source/API namespace for this file. `internal` lets other Camp
source in the current project see a declaration. `public` lets statically
linked Camp modules in the same final artifact see it. `export` puts a
declaration or projection on the external boundary. `@symbol` controls the
native symbol used for C-facing emission or interop.

Those are deliberately different tools. This chapter explains when to use each
one, and how the choices show up for consumers of a Camp library.

## Qualified Names

```camp
Std::Console.writeLine("ready");
```

Put that line inside `main`. The namespace prefix tells Camp where to
look. No namespace object gets allocated.

Here `Std::Console` is the qualified static class name, and `.writeLine` is
ordinary static member access.

Qualified names are useful at module boundaries, in examples, and anywhere two
imports would otherwise make an unqualified name ambiguous.

## `using`

`using` imports names for source lookup in the current file:

```camp
using Std;
```

It does not re-export those names, change their namespace, or affect their C
symbols. It only makes source code in this file easier to write.

When the standard library is enabled, each ordinary source file gets an implicit
root import equivalent to `using Std;`. Do not write it just as boilerplate. If
the file contains an explicit root `Std` import, that explicit import replaces
the implicit one for that file:

```camp
using Std as S;
```

or:

```camp
using Std { Console };
```

With the alias, write `S::Console.writeLine("ready");`. With the selected
import, `Console` itself is in scope. Fully qualified names still work.
An import of a child namespace doesn't replace the implicit root import.

Selected imports bring in only the names you ask for:

```camp
using Std { min, max };

export int main()
{
	return min(7, 4);
}
```

This returns `4`. You can give your own namespaces short local names
in the same way we gave `Std` the name `S`.

When a file imports several libraries with overlapping vocabulary, prefer
selected imports or qualification. A little explicitness at the call site is
better than making the reader guess which module supplied the name.

## `namespace`

`namespace` declares the source/API namespace for declarations in this file:

```camp
namespace Imaging;

export enum ImageError
{
	OK = 0,
	FAILED
}

export struct Size
{
	int width;
	int height;
}
```

Suppose the declarations above live in `imaging.camp`. Put this in
`client.camp` and include both files in the same executable.

```camp
export int main()
{
	Imaging::Size imageSize = { 320, 200 };
	return imageSize.width > imageSize.height ? 0 : 1;
}
```

The program returns zero. Now put `imaging.camp` in a library and give
the executable a reference to it. The client doesn't change. Try the
same experiment with `internal struct Size`. It works while the files
belong to one module. Across modules the client loses the name. With
`public` it can use the type through a static reference. With `export`
it can also use it through a shared reference.

For exported or native-facing declarations, the namespace also contributes to
the default emitted ABI name. A function declared as `Pixel::open` has a
source name of `open`, but its default C symbol is prefixed for the namespace.
Camp source still calls `open`, imports `Pixel`, or qualifies the source name
as `Pixel::open`; it does not call the generated ABI spelling.

The statement form sets the default namespace for the rest of the file. A file
can also use namespace blocks when a small group of declarations belongs
somewhere else:

```camp
namespace Imaging;

export struct Image
{
	int width;
	int height;
}

namespace Imaging::Codecs
{
	export enum CodecKind
	{
		PNG,
		JPEG
	}
}
```

A namespace block replaces the file default for the declarations inside the
block. It does not append to it, so the block above declares
`Imaging::Codecs::CodecKind`, not `Imaging::Imaging::Codecs::CodecKind`.

Use `namespace global` for the root namespace:

```camp
namespace Platform;

namespace global
{
	extern int puts(string text);
}

void log(string text)
{
	_ = global::puts(text);
}
```

Root declarations have no namespace prefix in source or in their default native
symbol. `global::` is useful when code inside a namespace must name a root
declaration explicitly. Inside a root namespace block, qualify names from the
file's default namespace or import them explicitly to use them unqualified.

## Private, `internal`, `public`, And `export`

Ordinary top-level declarations are file-private unless marked otherwise.
The next two declarations are alternatives.

```camp
struct DecodeState
{
	nuint offset;
}
```

A private declaration can support exported code, but consumers cannot name it.

`internal` makes a declaration visible to other Camp files in the current project:

```camp
internal struct DecodeState
{
	nuint offset;
}
```

Use `internal` for library-internal surface: helpers, shared implementation
types, or cross-file building blocks that are not part of the public ABI.

`public` makes a declaration available across static Camp modules that are
linked into one final artifact:

```camp
public struct PixelBuffer
{
	byte[] bytes;
}
```

Static package and project references expose `public` and `export`
declarations under their source names. Static is the default for both kinds
of reference. A shared reference exposes the library’s exported view.

`export` puts a declaration directly on the external API and ABI boundary:

```camp
export struct ImageInfo
{
	int width;
	int height;
}
```

The distinction matters. An `internal` declaration may appear in broader
metadata views or private generated headers. A `public` declaration is visible
inside the final artifact. An `export` declaration appears in the exported Camp
API and the public native surface where the target emits one.

A class may not be declared more visible than its base class, using the order
private, `internal`, `public`, `export`; export projections may still omit a
base from the view shared with clients.

## Export Projections

An export projection publishes a selected declaration under the projection's
namespace for shared clients. Static clients and code in the producer use the
original declarations and names. The target must be public in the producer's
view. An imported declaration can qualify even if its provider wrote `export`.
Publish a module's own direct exports at their declarations.

```camp
namespace Pixel;

public enum PixelFormat
{
	RGBA,
	BGRA
}

export PixelFormat;
```

To rename the external type, replace the last line with this one.

```camp
export PixelFormat as px_format;
```

For the following alternatives use this declaration in the same namespace.

```camp
public class Container
{
	int stored;
	public Container() { }
	public ~Container() { }
	public int getValue() => this.stored;
	public void setValue(int value) { this.stored = value; }
	public static inline int DEFAULT_CAPACITY = 16;
	public static int getDefaultCapacity() => Container.DEFAULT_CAPACITY;
}
```

A bare projection includes the eligible members. An empty selection
publishes just the type. For a struct, even an empty selection keeps
the fields that describe its layout.

```camp
export Container {} as px_container;
```

A member block exports selected in-scope members, optionally with external
member names. The type rename appears at the end, and renamed member symbols
use the projected type name as their prefix:

```camp
export Container
{
	Container as make,
	~Container as unmake,
	getValue as value,
	setValue as put_value,
	DEFAULT_CAPACITY
} as px_container;
```

Constructors and destructors are named the same way they are declared inside the
type. For overloaded methods, project the real declared callable name rather
than relying on a display overload name.

An exported signature can name a type published by the root or by a required
shared provider. If an absorbed module supplied the type, publish it explicitly
from the root. The compiler reports a missing type at the exposing declaration.

A class projection can list the interfaces to publish after the member
block. A projected struct keeps its layout and its published interface
relationships without a separate interface list. We'll look at interface
implementations in Chapter 12.

Base class relationships are implicit. If both a base class and a derived class
are exported or projected, consumers can see the relationship. If only the
derived class is exported, the external view simply omits the base relationship.
Listing a base class in the projection interface list is an error; export the
base class separately when that relationship should be visible. The shared view
exposes the hierarchy's root destructor contract.

Only one export projection of a source declaration is allowed in a final
artifact. That keeps the external API from having two competing public names for
the same declaration.

## Exported Types And ABI Shape

You have already learned that exported structs and classes make different ABI
promises. Naming and visibility are what put those promises on the boundary.

```camp
export struct ImageInfo
{
	int width;
	int height;
}

export class Image
{
	int width;
	int height;
}

export ImageInfo getImageInfo(const Image* image)
{
	return { .width = image.width, .height = image.height };
}
```

A client can see the layout of `ImageInfo`. It can't reach into an
`Image` for either field. A native caller can ask for the record through
`getImageInfo` without knowing the layout of an image at all.

## Exported Functions

Walk the signature of `getImageInfo` from left to right. If you remove
`export` from either type, the function is trying to expose a name
missing from its API. Publish the types along with the operation.

The Camp API keeps the original parameter types. At a C boundary, a
single Camp parameter can take several arguments. Remember the pointer
and count in [the ticket example](01-camp-in-one-page.md#abi-boundaries-are-first-class).

## `extern`

An `extern` function gets its implementation elsewhere. The declaration
can stay file-private even if you export a wrapper. Here the wrapper
expects a pointer to zero-terminated text.

```camp
@symbol("strlen")
extern nuint nativeStringLength(const char* text);

export nuint textLength(const char* text)
{
	return nativeStringLength(text);
}
```

Use `export extern` when the native declaration itself is part of your public
surface:

```camp
export extern void flushLog();
```

Use a private `extern` plus an exported wrapper when the native shape is too
raw for ordinary Camp callers.

## `@symbol`

In the last example Camp source calls `nativeStringLength` and the
linker looks for `strlen`. A namespace doesn't change an explicit symbol.
Here's another binding, this time for a POSIX library. The two files
below are alternatives.

```camp
namespace Posix;

@symbol("getpid")
public extern int getpid();
```

Without `@symbol`, the declaration uses Camp's normal namespace-prefixed
default symbol, which is what you usually want for Camp-authored libraries but
not for existing platform APIs.

If a raw foreign declaration does not need a namespaced Camp API at all, put it
in `namespace global` instead:

```camp
namespace Posix;

namespace global
{
	extern int getpid();
}

public int currentProcessId()
{
	return global::getpid();
}
```

Camp API output preserves the Camp declaration name and the `@symbol` attribute
instead of renaming the declaration to the native symbol.

## Reserved Names

A C programmer can live quite happily for years without naming a
function after a C keyword. It's rather easier to collide with a name
you never wrote.

**INVALID EXAMPLE:** Both declarations claim the native name `LeftBox`.

```camp
namespace Left
{
	export struct Box { int width; }
}

export struct LeftBox { int height; }
```

The Camp names `Left::Box` and `global::LeftBox` are distinct. You
can't use one to refer to the other. Give the second type a different
source name, or put `@symbol("TallBox")` on it to change just its
native spelling.

Keep namespaces shallow. A namespace is also a symbol prefix. Between
namespace components Camp inserts an underscore unless the first ends
with a lowercase letter and the next begins with an uppercase letter.
For example, `Tools::IO::open` gives `ToolsIO_open` and
`TOOLS::IO::open` gives `TOOLS_IO_open`. The join to a declaration then
uses the rules for that kind of name.

> **Compiler note.** Current Fresh also inserts a separator in the
> first example. Check the header and pin an existing native name with
> `@symbol` when compatibility matters.

Leave leading underscores and C keywords alone. Remember the names
generated for expanded values too. An array parameter called `items`
already has a use for `items_length`.

## Symbol Rules

Symbol overrides are checked because they affect linkable names. The symbol
must be a valid emitted identifier for the target, must not be a reserved word,
and must not collide with another emitted symbol.

Valid uses include ABI-visible type declarations (`class`, `struct`,
`interface`, `enum`, and `newtype`), functions and methods, variables, static
fields, inline constants, and enum members where those declarations support
native symbols:

```camp
@symbol("ImageCount")
export int imageCount = 0;
```

With `imageCount` from the previous example, add this class.

```camp
@symbol("NativeWidget")
export class Widget
{
	export static int getDefaultSize() => 12;

	@symbol("NativeWidget_reset_now")
	export static void resetNow()
	{
		imageCount = 0;
	}
}
```

```camp
@symbol("Difficulty")
export enum DifficultyLevel : ushort
{
	@symbol("DIFFICULTY_EASY") EASY = 0,
	HARD
}
```

For a type declaration, the override becomes the type's effective native
symbol. Generated ABI helpers and default static member symbols use that
effective type symbol as their prefix, so `Widget.getDefaultSize` above emits
with a `NativeWidget_` prefix. A member-level `@symbol` overrides the full
member symbol and wins over the containing type's default prefix.

Without an override, a namespace and an ordinary function name are
separated by an underscore. A type beginning with a capital joins the
namespace directly. A lowercase initial needs a separator. A member
uses the effective type symbol as its prefix. Source lookup still uses
the original Camp names.

Struct and class instance fields accept `@symbol` to select a native layout
member name. Parameters of function and method declarations accept it to select
the emitted C parameter name. The body still refers to the parameter by its Camp
source name. Aliases and generic parameters do not accept it. The string may
match a Camp reserved word or known specifier when the native target allows that
identifier. Camp lookup still uses the source declaration name.

Once a declaration has a symbol override, the default generated native name is
not the ABI name to depend on. Treat the override as the stable
native name.

## Aliases

An alias gives a source name to a built-in type or an existing declaration.

```camp
export alias TCHAR = wchar;

export extern void setTitle(TCHAR* text);
```

An alias preserves the target's identity. Use a `newtype` when values with the
same representation need distinct identities.

Generated Camp API output can preserve the exported alias declaration. The
C declaration uses the selected underlying type.

A conditional alias tries its arms in order and ends with a fallback. Write
each arm as a name, including a namespace qualifier if needed. Put pointers
and generic type arguments where the alias is used. Generic targets are
diagnosed at the arm even when the arm is inactive.

```camp
alias TitleUnit = configured(OS_WINDOWS): wchar, achar;

export int main()
{
	TitleUnit initial = 'C';
	return (int)initial;
}
```

The program returns `67` either way. The choice affects the type of the
unit, even on a path that never asks what system it's running on. Every
unguarded operation has to work for all reachable choices.

## Configuration And Availability

Suppose a library has a fast path that needs a bigger lookup table.
We'd like a small build to work without it. Here's a complete example.
The two versions report their working space in pages.

```camp
requires (FAST)
int fastPages() => 7;

export int main()
{
	if (configured(FAST))
		return fastPages();
	return 2;
}
```

Save this as `pages.camp`. Declare the flag in both builds and select
it in the second.

```sh
campc run pages.camp -d FAST --explicit-requires
campc run pages.camp -d FAST -c FAST --explicit-requires
```

The exit codes are 2 and 7. The declaration says when `fastPages` is
available. The guard proves that the call is safe. That's why a true
default alone doesn't do the job. An open setting can change.

Replace `main` with an unconditional call and try the two policies.

```camp
export int main() => fastPages();
```

Under explicit requirements, the usual library policy, the compiler
rejects that call. Put the guard back, or declare the requirement on the
caller. Under implicit requirements, usual for an executable, Camp can
add the missing requirement to the module. That build now needs `FAST`.
You haven't supplied a slow path by leaving out the check.

### Who Chooses A Flag?

A module can declare an open setting. A selection can apply across the
static dependency graph, including a setting declared by a dependency.
A prebuilt module may already have fixed the choice. A shared library
has its own build boundary. Selecting a flag on a client doesn't
rebuild the library.

The target supplies facts such as `OS_WINDOWS`. A supported variant can
select a character set or memory model. The compiler supplies its own
facts, and libraries advertise facilities such as `STD_FILE`. Don't
infer the last one from the operating system. Try this in explicit mode.

```camp
requires (OS_WINDOWS && STD_FILE)
int fileValue() => 4;

export int main()
{
	if (configured(OS_WINDOWS && STD_FILE))
		return fileValue();
	return 0;
}
```

**INVALID:** Dropping `STD_FILE` from just the guard leaves the call
unproved. Both requirements matter, even on a machine where the standard
library happens to provide file support.

## Public Headers And Private Headers

Read the exported Camp API to see what a shared Camp client can name,
and the public native header to see what a C caller passes. The fact
that you found a declaration in a private build file gives you no
promise about the next release.

## Organizing A Small Library

A small library often ends up with this shape:

```camp
namespace Imaging;

internal struct DecodeState
{
	nuint offset;
}

public struct ImageInfo
{
	int width;
	int height;
}

public class Image
{
	int width;
	int height;
}

public ImageInfo getImageInfo(const Image* image)
{
	return { image.width, image.height };
}

export Image {};
export ImageInfo;
export getImageInfo;
```

A Camp client sees `Imaging::Image`, `Imaging::ImageInfo` and
`Imaging::getImageInfo`. A C caller can use `Imaging_getImageInfo`.
The implementation can share `DecodeState` between files, and neither
client depends on that helper or the fields of `Image`.

That is the point of the naming system: source names stay pleasant, exported
API stays intentional, and native symbols stay stable where the ABI needs them.
