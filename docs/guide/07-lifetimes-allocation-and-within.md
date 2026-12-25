+++
nav_title = "7. Lifetimes And Allocation"
+++

# Lifetimes, Allocation, And `within`

You have already seen `new`, `delete`, delegates, arrays, methods, and
`within` parameters. Those features all have one thing in common: they can move
pointer-shaped values around. A pointer may be copied, stored, returned, passed
through a callback, or kept in an object.

Camp's lifetime annotations give those movements names. They do not replace
ownership design, and they do not make memory automatic. They let a signature
say which values are only borrowed, which values may be retained, and which
returned views are tied to an input that the caller already owns.

When you're reading somebody else's code, keep three questions handy.

1. Who owns the bytes?
2. How long can I use this view of them?
3. Who releases the allocation, and with which allocator?

The vocabulary is small. The trick is learning to read `scoped`, `escaped`,
`unscoped` and `within` as part of the API's story. Unless marked
as a complete program, the examples below are separate declarations or
statements for the body of a function.

## The Shape Of The Problem

Start with a simple borrowed view:

```camp
scoped const char[] prefix(const char[] text, nuint count)
{
	return text[..count];
}
```

The function does not allocate text. It returns a view into the caller's
existing text. The result should not be stored somewhere that can outlive
`text`, because the result is only meaningful while the original storage is
still meaningful.

That is what `scoped` says: the returned view is borrowed from what the caller
passed in, and only `text` could have supplied it. The caller can use it
immediately, pass it to another borrowed-view API, or copy its contents
somewhere else. The caller should not treat it as an owned buffer.

Leaving the annotation off would make a different promise. An ordinary
free function borrows its pointer-bearing inputs for the call, but its
unannotated result is independent of those inputs. For instance, this
function can return the same literal no matter what you pass it.

```camp
string status(bool ready) => ready ? "ready" : "busy";
```

Either string can outlive the call. Neither belongs to you to free.

## The Lifetime Vocabulary

The three most common lifetime words describe where a pointer-bearing value may
go. Two of them can also name an anchor, the value whose lifetime matters:

| Form | Use It When |
|---|---|
| `scoped` | An input or a local is borrowed for the current call or scope. A result is borrowed from the caller's inputs. |
| `scoped(anchor)` | The value is borrowed from a named anchor, such as one of several parameters or `this`. |
| `escaped` | The value may be retained beyond the current call or scope. |
| `unscoped` | An input of a method or constructor must last long enough for the object to keep it. |
| `unscoped(anchor)` | An input must last long enough to be kept by the named destination. A result can follow what the named object retains. |

A value's lifetime is not the same thing as its ownership. An `escaped byte*`
may still be borrowed from a long-lived owner. A `scoped byte*` may point to
valid memory. The annotations say what the callee is allowed to do with the
value, not who must eventually free it.

```camp
const byte[] saved;

nuint inspect(scoped const byte[] data) => data.length;
void remember(escaped const byte[] data) { saved = data; }
```

`inspect` can look at `data` during the call. `remember` may store `data` for
later, so callers must pass a value that is safe to retain.

## Anchors

An anchor is a visible name that another lifetime depends on. It is usually a
parameter or the receiver `this`.

**INVALID EXAMPLE:** This free function promises an independent result
but returns part of its input.

```camp
const char[] withoutPrefix(const char[] text, const char[] prefix)
{
	return text.startsWith(prefix) ? text[prefix.length..] : text;
}
```

Keep the body and tell the caller where the characters came from. This time
there are two inputs that hold pointers, so name the one you mean.

```camp
scoped(text) const char[] withoutPrefix(const char[] text, const char[] prefix)
{
	return text.startsWith(prefix) ? text[prefix.length..] : text;
}
```

The result lasts as long as `text`. The prefix only has to survive the call, so
a caller can build it in a temporary buffer. A bare `scoped` would tie the
result to both.

Anchors are part of the source contract. If a signature says
`scoped(text)`, the parameter name `text` matters. Rename it with the same
care you would use when renaming a public parameter that documentation or named
arguments depend on.

Receivers can be anchors too:

```camp
class ByteStore
{
	const byte[] data;

	const byte[] view(const this)
	{
		return this.data;
	}
}
```

The returned view uses the method output default, `unscoped(this)`. That
matches the way a reader would describe the method in plain language: "give me
a view of this store's data."

The default means "something the receiver retains", such as a pointer or slice
stored in one of its fields. A result that points into the receiver's own memory
is a different promise: it is valid only as long as the receiver is. Write
`scoped(this)` for it, as for a name stored in a fixed character field:

```camp
struct Entry
{
	fixed char[16] characters;
	uint length;
	bool enabled;

	scoped(this) const char[] name()
	{
		return this.characters[..this.length];
	}
}
```

The compiler rejects `name` without the annotation, because `this.characters`
lives inside the receiver. A caller cannot return `entry.name()` from a function
where `entry` is a local, while it can return a view the local only retains.

A method that stores views of its own storage in a caller-provided array says
so on the receiver with `unscoped(anchor) this`. The receiver is retained by the
anchor, so it must outlive the array it is stored into. Keep `Entry` above, and supply room for `count` views.

```camp
struct NameView
{
	const char[] name;
	bool enabled;
}

struct Settings
{
	fixed Entry[8] entries;
	uint count;

	uint copyViews(unscoped(destination) this, NameView[] destination)
	{
		for (uint i = 0; i < this.count; i++)
			destination[i] = { this.entries[i].name(), this.entries[i].enabled };
		return this.count;
	}
}
```

The body may store the views because the receiver outlives `destination`. A caller
that passes a local `Settings` and an array that outlives it is rejected.

An array input can state the same relation. Both a direct view of an element's
inline storage and its `scoped(this)` accessor keep the array’s lifetime. Here we read the first entry twice, so we need one entry and room for two views.

```camp
void copyEntryViews(unscoped(destination) Entry[] entries, NameView[] destination)
{
	destination[0] = { entries[0].characters[..entries[0].length], entries[0].enabled };
	destination[1] = { entries[0].name(), entries[0].enabled };
}
```

An input can supply a view to a local because the input outlasts that
local. Two unrelated parameter arrays need an explicit relationship.
A local in an inner block can't lend storage to an outer destination.

## `escaped`

`escaped` means the value may be retained somewhere that outlives the immediate
scope. That includes global storage, static fields, fields of long-lived
objects, heap-allocated delegate contexts, and any API whose contract says it
stores the value for later.

```camp
class Session
{
	escaped delegate void() onClose;

	void setOnClose(escaped delegate void() callback)
	{
		this.onClose = callback;
	}
}
```

The callback may run after `setOnClose` returns, so the callback and anything it
captures must be safe to retain. Passing an escaped callback does not say who
will delete its context; it says retaining the callable value is allowed.

String literals and function symbols are common escaped values. A pointer into
a local fixed buffer is not:

```camp
const char[] literal = "ready";      // escaped storage

fixed char[16] scratch = { 'r', 'e', 'a', 'd', 'y' };
const char[] temporary = scratch[..]; // scoped to this block
```

That distinction is why copying a pointer into a local variable does not make
it safe to store forever. The value still points where it pointed before.

A type can carry the lifetime instead of each declaration. Every pointer to an
`escaped class` or `escaped interface` is escaped without an annotation,
because instances of those types are never declared on the stack. Escaped
still means only "not bound to the call stack"; it does not say the value lives
on the heap or who deletes it.

## `scoped`

`scoped` is the borrowed side of the story. A scoped value can be used during
the current call or while its anchor remains valid, but it must not be retained
in escaped storage.

```camp
bool isComment(const char[] line)
{
	return line.length != 0 && line[0] == '#';
}
```

Scoped values are useful because many APIs only need a temporary view. A parser
can scan a line, a formatter can write into a caller's buffer, and a callback
can run immediately without requiring heap-safe captures.

```camp
int runNow(delegate int() callback)
{
	return callback();
}
```

The callback is scoped by default, so it is allowed to borrow local state.
If the same API accepted `escaped delegate int()`, a lambda that captures local
stack state would need to prove those captures can escape.

A result declared `scoped` without an anchor hands back something the caller
supplied:

```camp
scoped int* pick(int* a, int* b)
{
	return *a >= *b ? a : b;
}
```

The function may return only values that come from its inputs: a parameter
or `this`, a view of one, or something it points to or holds. It cannot
return its own locals, and it cannot return a global or a string literal
either; declare an `escaped` or anchored result for those. The caller treats
the result as living only as long as the shortest-lived argument. So
`pick(&outer, &inner)` cannot be kept after `inner`’s block ends.

## `unscoped(anchor)`

`unscoped` is easy to misread. It does not mean "global" or "owned."
It means the value is not limited to the immediate call or local expression
because it is known to be valid with respect to an anchor.

One common use is constructing an aggregate that keeps a borrowed view. A
constructor or method keeps things in `this`, so there's no need to name it:

```camp
struct View
{
	const char[] text;

	View(unscoped const char[] text)
	{
		this.text = text;
	}
}
```

The constructor stores `text`, so it cannot accept a value that is only scoped
to the constructor call. It needs a view that can live at least as long as the
constructed `View` will be used.

Another use is a narrow proof boundary. Suppose native code gives you a pointer
and a length, and an escaped owner is responsible for the storage:

```camp
unscoped(owner) char[] trustedView(escaped void* owner, char* data, nuint length)
{
	char[] view = { .elements = data, .length = length };
	return (unscoped(owner))view;
}
```

The cast is a promise: `view` is valid because `owner` keeps the storage alive.
The return type tells callers about that relationship; the cast in the body is
the local proof that the constructed view satisfies it. That proof should be
rare and local. If many callers need to write the same cast, the API probably
needs a clearer lifetime shape.

## Constructor Calls, `stackalloc`, `new`, And `delete`

Camp has three everyday storage choices for construction. A constructor-shaped
call such as `Buffer(4096)` constructs into storage already selected by the
surrounding declaration or destination. `stackalloc` selects short-lived
activation-stack storage. `new` allocates storage first, then constructs the
value there.

Here is a complete program. Keep the `Buffer` declaration for the
following variations.

```camp
class Buffer
{
	escaped byte[] data;
	Buffer(nuint size) { this.data = new byte[size]; }
	~Buffer() { delete this.data; }
}

export int main()
{
	Buffer* scratch = new Buffer(4096) finally delete;
	Console.writeLine(scratch.data.length);
	return 0;
}
```

There are two allocations here. `new Buffer(4096)` buys us a `Buffer`, and
its constructor buys us 4096 bytes. When we leave `main`, `finally delete`
runs the destructor, which releases the bytes, and frees the `Buffer` itself.

Use `stackalloc` for short-lived scratch storage that is explicitly dynamic but
still tied to the current function activation:

```camp
char[] scratchText = stackalloc char[256];

```

Array allocations work the same way and start with every element zeroed:
`stackalloc char[256]` is 256 zero characters. A list after the extent sets the
leading elements and zeroes the rest, and `{ ? }` skips the zeroing when you
will write every element yourself; see
[New Arrays Start At Zero](04-everyday-types-values-text-arrays-and-optionals.md#new-arrays-start-at-zero).

Do not return stackalloc-backed values, store them into longer-lived objects,
or keep using them across `await` or `yield`. When a value must survive those
boundaries, allocate it with `new` or arrange for caller-owned storage instead.

Use `new` when the object itself needs allocated storage and the caller will
hold an owning pointer:

```camp
void takeBuffer(escaped Buffer* buffer)
{
	Console.writeLine(buffer.data.length);
	delete buffer;
}

export int main()
{
	Buffer* buffer = new Buffer(4096);
	takeBuffer(buffer);
	return 0;
}
```

Here `new Buffer(4096)` allocates storage through the active allocation
context, constructs a `Buffer`, and returns a pointer. In this example,
`takeBuffer` takes ownership of `buffer`, so the caller does not write
`finally delete` at the declaration site. The cleanup responsibility has moved
to the receiving function. Whoever owns the pointer eventually calls `delete`,
which runs the destructor and frees the storage through the matching allocation
context.

`new` also allocates arrays. `new int[count]` returns a view over `count` zeroed
elements, and the owner calls `delete` on the view. Choosing `{ ? }` or a list
changes only what the elements start as; allocator selection, ownership, and
cleanup stay the same.

The distinction is lifetime-shaped as well as storage-shaped. A value
constructed into a local variable is normally scoped to the current block. A
`new` object is allocated storage that can be retained when the API's lifetime
contract allows it. The language still expects explicit ownership design:
copying a pointer does not copy the object, and `delete` must be applied
exactly where the ownership path says cleanup belongs.

## Allocation Contexts With `within`

Some APIs allocate as part of their work. When that allocation choice belongs
to the caller, put `within allocator` in the signature:

```camp
escaped char[] copyDisplayName(const char[] name, within allocator)
{
	return within (allocator) (new) name.toString();
}
```

Here's a caller. In an ordinary executable the default allocator is
available implicitly. The following body works there.

```camp
export int main()
{
	auto copy = copyDisplayName("Ada") finally delete;
	Console.writeLine(copy);
	return 0;
}
```

A library normally uses the explicit allocation policy. Try adding
`#within explicit` at the very top of the file. Now the call needs a
context. Keep `copyDisplayName` and replace `main` with this version.

```camp
export int main()
{
	within (default)
	{
		auto copy = copyDisplayName("Ada") finally delete;
		Console.writeLine(copy);
	}
	return 0;
}
```

Both working versions print `Ada`. A function that receives a context
can select it for the same block. Here's an example with the allocation
and release written out.

```camp
void display(within arena)
{
	within (arena)
	{
		auto copy = copyDisplayName("Ada");
		Console.writeLine(copy);
		delete copy;
	}
}
```

Inside the block, `new` uses `arena`, and `delete` uses the same active context
unless a more specific expression says otherwise. That matching is the point:
storage allocated through one allocator-shaped context should be cleaned up
through the same context unless the allocator's own contract says another path
is valid.

For a single operation, replace the block inside `display` with
two expressions.

```camp
auto copy = within (arena) copyDisplayName("Ada");
Console.writeLine(copy);
within (arena) delete copy;
```

Use the parameter form when allocation belongs to the function's public shape.
Use the statement or expression form when a caller is choosing where a
particular piece of work should allocate or clean up.

Constructors and destructors can also take `within allocator` when an instance
owns storage allocated through the active context:

```camp
class Buffer
{
	escaped byte[] data;

	Buffer(nuint capacity, within allocator)
	{
		this.data = new byte[capacity];
	}

	~Buffer(within allocator)
	{
		delete this.data;
	}
}
```

The constructor and destructor both accept the allocation context. A caller
does not need to pass it to every nested `new`; the active context flows through
source allocation inside the construction or cleanup path.

The implicit type of `within allocator` is the standard library's `Allocator*`
interface. You can write an explicit allocator type when an API really needs
one, but most APIs should not. Custom allocators normally participate by
implementing `Allocator`, so callers can supply them through the ordinary
`within allocator` contract.

`Allocator` is an escaped interface, so every `Allocator*` is escaped. A
`within` parameter has no lifetime rule of its own; its type does the work.
That is what lets a function construct an object that keeps its allocator:

```camp
void collect(within allocator)
{
	auto names = new List<string>() finally delete; // the list retains allocator
}
```

An allocator implementation must therefore not live on the stack, where it
would hand out pointers into a frame while promising escaped storage. Declare a
custom arena in static storage, or allocate it with `new`, and convert that to
`Allocator*`.

This flow also affects generated storage for some source constructs. A
capturing `new delegate` may allocate hidden context. If an API accepts a
`within` allocator and creates one, the allocator choice can matter even when
the source code does not spell a raw allocation call.

The policy controls whether you may leave the choice implicit. A library
can receive the context from its caller or deliberately choose a default.
A program using the implicit policy can still choose an allocator where
it matters.

## Captures And Callback Lifetimes

You already saw that delegates carry context. Lifetimes decide whether that
context may retain what it captures.

It matters *what* you capture. An integer can be copied into a new
context. A pointer into a local array will still point at that array.

**INVALID EXAMPLE:** The callback would outlive its scratch storage.

```camp
escaped delegate int() later()
{
	fixed int[1] scratch = { 4 };
	int* p = scratch.elements;
	return new delegate () => *p;
}
```

One repair is to copy the integer instead. See the owning callback
examples in [Delegates And Captured Context](06-functions-methods-and-callables.md#delegates-and-captured-context).

For an immediate callback, a scoped callable shape is enough:

```camp
void runNow(delegate void() callback)
{
	callback();
}

void update()
{
	int attempts = 0;
	runNow(() => { attempts += 1; });
}
```

The callable chapter introduced delegate shape; this chapter adds the lifetime
piece. For ordinary Camp code, the rule is simple: if a callback can run later,
its captured state must live later too.

## Aggregates And Retained Fields

Structs, classes, optionals, arrays, and delegates can all carry
pointer-bearing state. The lifetime of the whole value has to account for what
it retains.

```camp
struct NameView
{
	const char[] text;
}
```

**INVALID EXAMPLE:** Keep the `NameView` immediately above. The returned
record would retain a view of a local buffer.

```camp
NameView makeBadView()
{
	fixed char[4] scratch = { 'c', 'a', 'm', 'p' };
	NameView view = { .text = scratch[..] };
	return view;
}
```

The fix depends on the API:

- Return a view tied to a caller-provided anchor.
- Copy the text into storage that can escape.
- Keep the value local to the block where the borrowed storage lives.
- Change the type so ownership is explicit.

This is the same idea you saw with class fields in the object chapter. A field
that stores a pointer-bearing value is a promise about how long that value will
remain valid.

## Lifetime Casts

Here are two lifetime assertions. Use the first only when the text can
escape, and the second only when the owner really keeps it alive.

```camp
escaped const char[] trustStatic(const char[] text)
{
	return (escaped const char[])text;
}

unscoped(owner) const char[] trustOwner(escaped void* owner, const char[] text)
{
	return (unscoped(owner))text;
}
```

The lifetime is written on the cast, not on the local variable. A local never
carries `scoped`, `unscoped(...)` or `escaped` on its own type, wherever it is
declared (including `foreach`, `out` and `catch` declarations); the compiler
infers its lifetime from the value stored in it.

They do not copy storage, allocate memory, or extend a stack frame. They tell
the compiler that the program has a proof it could not infer from the local
syntax.

Use casts when crossing a narrow boundary where you really do know more than
the compiler:

- a native handle owns the bytes behind a pointer;
- a registry returns storage that lives for the program;
- an object field is valid because another retained field owns the backing
  allocation;
- a target API has a lifetime rule the Camp type cannot express directly.

Do not use lifetime casts as a way to make an error disappear. A wrong lifetime
cast is exactly the kind of bug the annotations are trying to keep visible.

## Common Fixes

Most lifetime diagnostics are asking one of a few questions:

| Diagnostic Shape | Usual Fix |
|---|---|
| Returning a local view | Tie the result to an input anchor, or copy into longer-lived storage. |
| Storing a scoped value | Require an `escaped` or `unscoped` input, or keep the storage local. |
| Capturing a local in an escaped delegate | Make the callback scoped, allocate retained state, or avoid the capture. |
| Allocator mismatch | Thread the same `within` context through construction and cleanup. |
| Aggregate retains a short-lived value | Change the aggregate lifetime, copy the data, or redesign ownership. |

The compiler is not trying to make borrowed data hard to use. It is trying to
make the moment of retention visible. Once you can see that moment, the right
fix is usually a design decision: borrow for less time, retain for real, or
write the relationship in the signature.
