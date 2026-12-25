+++
nav_title = "8. Pointers And Conversion"
+++

# Pointers, Constness, And Conversion Boundaries

Camp pointers are deliberately plain. A pointer is an address; it is not an
ownership model, not a lifetime proof, and not a promise that the target can be
mutated. You have already learned how lifetimes describe where pointer-bearing
values may go. This chapter looks at the other half of the story: what kind of
address you have, what view of the pointee it gives you, and what a conversion
is allowed to change.

The practical rule is: if a conversion changes meaning, make the change visible
in source. Camp accepts ordinary conversions where the relationship is clear,
requires casts where the programmer needs to acknowledge the change, and uses
`unsafe` or raw carriers when the program crosses a boundary the type system
cannot protect.

## Pointer Values

Here's a complete program. The only store through a pointer is the one
that adds two. How many of the printed numbers change with it?

```camp
export int main()
{
	int[] values = { 5, 8 };
	int[] same = values;
	int* address = values.elements;
	int copy = *address;
	*address += 2;
	Console.writeLine(copy);
	Console.writeLine(same[0]);
	Console.writeLine(values[0]);
	return 0;
}
```

You get `5`, `7` and `7`. Copying a pointer copies the address. Copying
the array view copies that address and a count. Only `copy` got its own
integer. Neither operation on the view transferred ownership or made the
storage live any longer.

You might have seen `int* address = { 5, 8 };` and figured Camp can
turn an array into a pointer for you. In that declaration the list
initializes a pointer directly. Here `values` is already a view. Use
`values.elements` to pick out its pointer. Even an explicit cast from
the view to `int*` is an error.

> **Compiler note.** Fresh can accept that cast. Stick to `.elements`.

As you saw in the object chapter, Camp uses `.` for member access through
both values and pointers. There's no separate `->` operator.

## Pointer Depth

If you want to change where a pointer points, take the address of the
pointer. Put this and the other local examples in separate function bodies.

```camp
int first = 3;
int second = 7;
int* current = &first;
int** slot = &current;
*slot = &second;
Console.writeLine(*current);
```

This prints `7`. If a native API calls for pointer-to-pointer storage,
supply that storage. Casting `&first` to a deeper pointer wouldn't put
another address in it.

## `const` And `volatile`

`const T` gives a read-only view of `T`.

```camp
byte[] writable = { 1, 2 };
const byte[] readonly = writable;
writable[0] = 7;
Console.writeLine(readonly[0]);
```

This prints `7`. Adding constness removes mutation rights through that
view. It says nothing about writes through other views.

**INVALID EXAMPLE:** In the preceding example the second view can't
make the change itself.

```camp
readonly[0] = 7;
```

Keep the write on `writable`.

`volatile` is for target-sensitive access where reads and writes must remain
observable to the target environment. Like `const`, it is part of the type's
view of the storage. Removing it is an unsafe operation because it can discard
an access guarantee the target may require.

### Where A Qualifier Applies

`const` and `volatile` apply to the type written on their left. With nothing on
the left, they apply to the type name on the right. Both take the same positions
and may appear together.

| Spelling | Meaning |
| --- | --- |
| `const int*`, `int const*` | a pointer to a read-only `int` |
| `int* const` | a read-only pointer to a writable `int` |
| `const int[]`, `int const[]` | a view of read-only elements |
| `int[] const` | a view that cannot be replaced; its elements stay writable |
| `int const[] const` | both |
| `const int?` | a read-only payload. You can still change the presence flag or replace the whole optional |
| `int? const` | a read-only optional, including both of its parts |
| `const string`, `string const` | a `string` that cannot be replaced |

`string` is one name, as is a callable type. `const` written before `fn`,
`delegate`, `once` or `async`, or after the parameter list, makes the slot that
holds the callable read-only. It says nothing about the result, and a trailing
`const` is never a `const` receiver; write `const this` for that.

A qualifier on the value itself only stops that storage from being replaced. It
is allowed on fields and locals, and it does not travel with a copy: a value
copies to unqualified storage, `auto` takes the type without it, and generic
inference does the same, so `T` inferred from an `int* const` argument is
`int*`. Qualifiers on what a value points to or holds travel with it.

A qualifier on the value itself is refused where it would promise nothing to the
other side: on a parameter, a result, a parameter or result of a callable type,
and a generic argument. Camp does not freeze a parameter against reassignment in
its own body. A cast may write one.

## Returning A Borrowed View

Sometimes an API should preserve the caller's constness. If the caller
passes a mutable buffer, the result should be mutable. If the caller
passes a read-only buffer, the result should be read-only.

```camp
scoped(source) int* firstInt(const int[] source)
{
	return source.elements;
}

export int main()
{
	int[] values = { 1, 2, 3 };
	const int[] readonlyValues = values;
	int* mutableFirst = firstInt(values);
	const int* readonlyFirst = firstInt(readonlyValues);
	*mutableFirst = 9;
	Console.writeLine(*readonlyFirst);
	return 0;
}
```

The answer is `9`. Inside `firstInt`, `source` permits only reads. At
the call site, `scoped(source)` ties the result to the lifetime of the
argument and also carries its constness. A second annotation to say the
same thing would just be paperwork.

The same rule applies to a borrowed `out` result. Here's the explicit
spelling for a pointer output.

```camp
void borrow(const int* source, out scoped(source) constof(source) int* result)
{
	result = source;
}
```

> **Compiler note.** On an output, Camp lets you omit `constof(source)`
> here. Current Fresh still needs it. Stick to the pointer example above.
> The corresponding array-view output can fail at runtime on this build.

## Dependent Constness In Parameters

Here's where `constof` earns its keep. Suppose two inputs have to agree
on access, but neither borrows storage from the other. In this example
we'll just check whether two buffers have room for the same number of
bytes. Watch which pairs the declaration lets us pass.

```camp
bool sameSize(const byte[] source, constof(source) byte[] other)
{
	return source.length == other.length;
}

export int main()
{
	byte[] left = { 1 };
	byte[] right = { 2 };
	const byte[] readonlyLeft = left;
	const byte[] readonlyRight = right;

	Console.writeLine(sameSize(left, right));
	Console.writeLine(sameSize(readonlyLeft, readonlyRight));
	Console.writeLine(sameSize(readonlyLeft, right));
	return 0;
}
```

All three calls print `true`. If the first argument is read-only, the
second is viewed as read-only. A writable buffer can always lend that
much access. If the first argument is writable, the second must be able
to supply writable access too.

**INVALID EXAMPLE:** Insert this before the return. The second argument
cannot meet the requirement set by the first.

```camp
sameSize(left, readonlyRight);
```

Pass `right` instead. If you wanted only a size comparison in real code,
you'd make both parameters independently read-only. Use the dependency
when preserving the caller's access matters to the API.

## Conversion Levels

Camp classifies conversions by the source action they require:

| Level | Source Form | Meaning |
|---|---|---|
| implicit | `Target value = source;` | The movement is accepted without cast syntax. |
| explicit | `(Target)source` | The conversion is known, but source must acknowledge it. |
| unsafe | `(unsafe Target)source` | The conversion breaks a protected guarantee. |
| raw fence | cast through `void*`, `fn*`, `nint`, `nuint`, or `untyped` | Type information is deliberately erased before recovery. |
| reconstruct | build a new value | The target is a different shape, not a cast. |
| forbidden | none | The conversion is not valid for this source and target. |

The categories are about source promises. An explicit cast says "I know this
conversion changes the view." An unsafe cast says "I know this removes a
guarantee." A raw fence says "I am crossing an ABI boundary where the precise
source type is intentionally erased."

## Ordinary Explicit Casts

Use an ordinary cast when the conversion is known and related, but should be
visible:

```camp
long wide = 42;
int narrow = (int)wide;

byte byteCount = (byte)narrow;
```

The cast makes the decision to narrow visible. With a variable that
comes from outside the program, check the range first.

Ordinary casts should not be used as a design shortcut. If the target value is
really a different aggregate, callback shape, array element type, or generic
constructed type, build a new value instead.

## `unsafe` Casts

Use `(unsafe T)` when the source and target are directly related enough for the
compiler to model the operation, but the operation removes a guarantee.

```camp
byte storage = 7;
const byte* readonlyBytes = &storage;
byte* writableBytes = (unsafe byte*)readonlyBytes;
```

Here we happen to know where the pointer came from. The cast doesn't
make a literal writable, and it won't persuade a read-only page of
memory to change its mind.

Common unsafe casts include:

- removing `const` or `volatile`;
- changing pointer depth;
- narrowing target-defined pointer or integer domains;
- downcasting class pointers where the hierarchy relationship exists;
- certain changes to a callable's signature. A cast between typed
  callables can't strip the dependency of a result on an input.

`unsafe` still has limits. If an API passes a pointer through `void*`,
you need to know what went in before you can safely use what comes out.

## Raw Data Carriers

`void*` is the raw carrier for data pointers. It erases the pointee type while
remaining a data pointer carrier.

`void[]` is the corresponding opaque carrier for an array view. `T[]` converts
to it implicitly; `(T[])opaque` recovers a typed view explicitly. Both keep the
same pointer and element count, without rescaling, allocation, or copying.
Const element views stay const. Unlike a typed array, `void[]` has no element
stride and cannot be indexed, sliced, allocated, or enumerated.

```camp
byte value = 7;
byte* bytes = &value;
void* rawData = (void*)bytes;
byte* restored = (byte*)rawData;
```

Use a matching depth when the API expects a pointer to a pointer.
Here's the same round trip with the address of the `bytes` variable.

```camp
byte** slot = &bytes;
void** rawSlot = (void**)slot;
byte** recovered = (byte**)rawSlot;
```

`nint` and `nuint` are natural integer carriers:

```camp
byte value = 7;
byte* bytes = &value;
nuint bits = (nuint)bytes;
byte* again = (byte*)bits;
```

Pointer-to-integer conversions are native interop operations. They discard
pointer type information, qualifiers, and lifetime facts. Use them when the
native API really speaks in pointer-sized integers, not as a general-purpose
cast style.

## Raw Function Carriers

`fn*` is the raw carrier for function pointers:

```camp
int twice(int n) => n * 2;

export int main()
{
	fn int(int) transform = twice;
	fn* rawTransform = (fn*)transform;
	fn int(int) recovered = (fn int(int))rawTransform;
	return recovered(4);
}
```

You already saw that `fn*` is not callable. Now you can see why: it has erased
the return type, parameter types, callable newtype identity, call specifier, and
callable lifetime annotations. The recovered concrete type is a new source
promise that the raw function pointer really has that ABI shape.

Delegates, `once` values, async callables, and iterators are not just function
pointers. They can carry context and protocol state. Reconstruct or adapt them
instead of pretending a raw function pointer captures the whole value.

## `untyped`

`untyped` is the broadest raw scalar carrier. It can erase scalar carrier
identity for data pointers, function pointers, natural integers, and other
target-supported scalar values.

```camp
byte value = 7;
byte* bytes = &value;
untyped erased = (untyped)bytes;
byte* restored = (byte*)erased;
```

Use `untyped` sparingly. It tells the reader that the program is leaving the
ordinary typed world for a moment. Prefer `void*` for data-pointer erasure and
`fn*` for function-pointer erasure when those describe the boundary precisely.

`untyped*` is not the same thing. It is a pointer to storage whose element type
is `untyped`; it is not the universal raw fence.

## Reconstruct Instead Of Cast

Conversions happen at value boundaries. They do not secretly rewrite every
component inside a larger shape.

```camp
int[] input = { 1, 2, 3 };
long[] output = stackalloc long[input.length];
for (nuint i = 0; i < input.length; i++)
	output[i] = input[i];
```

Each integer widens easily enough. A cast of the view couldn't make the
elements twice as wide. The same issue comes up with arrays of pointers
on targets with several pointer sizes. We'll meet those in Chapter 17.

## Class, Interface, And Newtype Boundaries

Class pointer conversions follow the declared class hierarchy:

```camp
class Control { }
class Button: Control { }

export int main()
{
	Button* button = stackalloc Button();
	Control* control = button;
	Button* again = (unsafe Button*)control;
	return again == button ? 0 : 1;
}
```

The upcast is ordinary. The downcast is unsafe because the static type
`Control*` does not prove the object is actually a `Button`.

Interfaces have their own representation and dispatch rules, which the
interface chapter will cover in detail. For now, remember that an interface
pointer is not merely a class pointer with a different name. Let declared
interface conversions do their work instead of raw-casting object pointers into
interface pointers.

Newtypes are nominal boundaries. A value newtype may share representation with
its underlying type, and a callable newtype may share a callable shape, but the
name is part of the contract. Use construction, ascription, or an explicit cast
where the language permits crossing that boundary.

## Examples Worth Remembering

- To get the address of an array's elements, read `.elements`. Taking
  the address of the view itself gives you access to its components.
- A pointer to an optional integer gives you the addresses of its parts.
  It doesn't promise one contiguous object. Chapter 13 explains how to
  request whole storage explicitly.
- Passing a callback through `fn*` loses the signature. Passing a
  pointer through an integer loses the pointee type, access and lifetime.
  Neither operation performs an adaptation.

When in doubt, ask what is changing. If only the value view is changing, a cast
may be right. If a safety guarantee is being removed, say `unsafe`. If the
native ABI erases type information, use the narrowest raw carrier that describes
that erasure. If the shape changes, reconstruct the value.
