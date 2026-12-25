+++
nav_title = "13. Generics"
+++

# Generics And Capabilities

How big is a `T`? It depends. How many elements are in a `T[]`? We
can answer that one without knowing a thing about `T`.

```camp
nuint countOf<T>(const T[] values) => values.length;
T first<T>(const T[] values, sizeof(T)) => values[0];

export int main()
{
    int[] values = { 7, 9 };
    Console.writeLine(countOf(values));
    Console.writeLine(first(values));
    return 0;
}
```

That prints `2` and `7`. The count travels with the view. To fetch the
first element, though, we have to know how much to copy and whether we're
allowed to copy it. That's the job of the extra parameter, `sizeof(T)`.
The caller supplies it for us. As written, `first` expects a nonempty view.

Camp checks a generic body once. Its type parameters describe how values are
represented; capability parameters supply the extra facts needed for copying,
storage, type names and interface dispatch. Selecting a concrete argument does
not compile a new body or grant it extra operations.

## Borrowing Storage

An omitted representation, `<T>`, means unspecified-size or void
representation. It can hold otherwise legal scalar, aggregate, pointer,
optional and expanded type arguments. Here is a slot that remembers a pointer:

```camp
class BorrowedSlot<T>
{
    T* value;

    void set(unscoped T* value) { this.value = value; }
    T* getValue() => this.value;
}
```

The setter keeps the pointer, hence `unscoped`. The pointed-to value
has to live long enough for the slot to keep using it.

A pointer to `T` refers to the complete represented storage of the argument.
For an expanded argument such as an optional or array view, that is one
storage object containing every component. Transporting a view does not copy
its elements or grant permission to index them.
An opaque `void[]` is also a valid array-view argument. Its storage contains
the pointer and count, and it still needs a cast before accessing an element.

With this representation you can’t take a plain `T` by value, even if
you know its size and have a witness. You can’t put a `T` field in the
class either. How much room would you leave for it? Pointer and view fields still obey normal lifetimes.

## Copying With sizeof

Use `sizeof(T)` when an operation needs to copy a value or work out where it lives:

```camp
T choose<T>(in T left, in T right, bool useLeft, sizeof(T))
{
    return useLeft ? left : right;
}
```

Inside `main`:

```camp
int selected = choose<int>(10, 20, true);
```

The caller normally supplies size automatically. The argument must be copyable:
ordinary scalars, copyable structs, array views, delegates and ordinary
optionals qualify. Direct classes, fixed structs and fixed-size array values
do not. Pointers to them do, because only the pointer is copied.

This restriction applies even when the body ignores the size slot. If we
added `sizeof(T)` to `countOf`, we couldn't count a view of noncopyable
objects with it anymore. The caller has to satisfy the signature.

An ordinary `sizeof` expression just asks for a size. Knowing an object's
size doesn't make it copyable. An arbitrary byte count or a size for another
type can't stand in for the capability.

For an erased `T`, both `in T` and `out T` require this capability.
It also authorizes assignment,
default fill, copied results, indexing, slicing, element stride and permitted
allocation and enumeration:

```camp
void copyTo<T>(const T[] source, T[] destination, sizeof(T))
{
    nuint count = source.length;
    if (destination.length < count) count = destination.length;
    for (nuint index = 0; index < count; index++)
        destination[index] = source[index];
}
```

The size covers the complete represented value, including all expanded
components. Copying a view or delegate copies its components, not the data or
object graph behind them. Size does not grant construction, destruction,
ownership transfer or a longer lifetime.

A generic callback with `in T` or `out T` declares its own size contract:

```camp
void visitEach<T>(
    T[] values,
    delegate void(in T item, sizeof(T)) visit,
    sizeof(T))
{
    foreach (stackalloc T item in values)
        visit(item);
}
```

The callback's size slot is compiler-supplied at invocation. A matching concrete
callback declares the corresponding operand, such as `sizeof(int)`. A target-typed
lambda receives the target's capability slots along with its ordinary inputs.

Here is the other end. Add this to `visitEach` and run it:

```camp
void printItem(in int item, sizeof(int)) { Console.writeLine(item); }

export int main()
{
    int[] values = { 4, 8 };
    visitEach<int>(values, printItem);
    return 0;
}
```

The size at the end of `visitEach` lets it walk the array. The size
inside the delegate type belongs to the callback. Leave it off `printItem` and the signatures no
longer match, even though printing `4` and `8` doesn't need it.

## Integer Representations

Write an integer representation when fixed scalar storage is the intended
contract:

```camp
struct WordSlot<T: nint>
{
    T value;
}
```

Let's use the handle from Chapter 11. This time the declaration alone
will do. No file needs to be open.

```camp
newtype NativeResourceHandle: nint;

export int main()
{
    WordSlot<NativeResourceHandle> slot = { (NativeResourceHandle)42 };
    NativeResourceHandle handle = slot.value;
    return (nint)handle == 42 ? 0 : 1;
}
```

`WordSlot` knows how much space to leave for the field. Its caller still
gets a `NativeResourceHandle` back. The same trick works with an enum:

```camp
enum Stage: byte { READY, DONE }
struct Pair<T: int> { T first; T second; }

export int main()
{
    Pair<Stage> stages = { Stage.READY, Stage.DONE };
    return stages.second == Stage.DONE ? 0 : 1;
}
```

Each field takes up an `int`, even though `Stage` fits in a byte.
Both programs return zero.

The choices are `byte`, `ushort`, `short`, `uint`, `int`, `ulong`, `long`,
`nuint` and `nint`, or an alias for one of them. Omit the representation
and you get `void`. Write `T: nint` if a native-sized integer is what you want.

Integer representations admit fitting scalar arguments, retaining their nominal
identity. Their width follows the selected target. Direct classes/structs,
expanded values and function pointers are not integer carrier arguments.
Representation supplies fixed carrier copy/layout facts, not an interface
witness or type-name capability.

A written carrier `R<A>`, such as `long<Color>`, stores and transports `A`
using `R`. Its address, array elements and callable signatures retain that
storage type. An ordinary read exposes `A`. Literals are checked against `A`, so
a wide carrier does not make an out-of-range byte literal valid.

Eligible arguments are integers, booleans, characters, enums, `float`, `double`,
scalar newtypes over those, and data pointers or strings for `nint` and `nuint`.
For a data pointer, use a native-sized carrier even on a target where a
fixed-width integer happens to have the right size.
A signed value sign-extends into a wider carrier and an unsigned, boolean or
character value zero-extends. A `float` or `double` keeps its exact bits
(`long<float>` holds the `float`'s 32 bits, zero-filled) and is never converted
numerically.

Inside a generic body an integer-represented `T` supports assignment, `default`,
`==` and `!=` only. Compare the carrier first and compute on an ordinary
local of the carried type:

```camp
bool sameBits<T: long>(T left, T right) => left == right;
```

`==` compares every bit of the carrier, so for floating payloads `+0` and `-0`
are different and equal NaN bit patterns are equal; read both operands into
`float` or `double` locals when numeric equality is wanted. Carriers of different
representations or carried types do not compare directly; convert one first.

## Forwarding And Representation Replacement

Supplying an argument already carried as `S<A>` selects the destination’s `R<A>`.
For example, an int-carried byte forwarded to a long parameter becomes
`long<byte>`, and to a void parameter becomes `void<byte>`. The compiler preserves
the actual nominal argument and its nested types.

This type rule does not resize existing storage. Same-representation forwarding
preserves it. A pointer or array cannot silently change stride, and out storage
cannot acquire an implicit temporary adapter. An abstract representation change
needs proof of the actual transport; width alone is insufficient.

## Inferring Type Arguments

A call can leave out its type arguments when the arguments say what they are.
When several arguments feed the same `in T`, Camp picks the common type of all
of them, in either order, and converts each argument to it. A literal adapts:

```camp
T chooseFirst<T>(in T first, in T second, sizeof(T)) => first;

export int main()
{
    int count = 1;
    uint small = 2;
    long wide = chooseFirst(count, 5000000000L);   // T is long, count converts
    uint unsignedValue = chooseFirst(small, 2);    // T is uint, the literal adapts
    return wide == 1 && unsignedValue == 2 ? 0 : 1;
}
```

`chooseFirst(count, small)` would fail. An `int` and a `uint` have no common
type here. Convert one explicitly if you know the range of your values.

A type parameter inside another type, such as `T*` or `T[]`, is matched against
the argument's type. The first argument that supplies it fixes it, and a later
one must convert to that type. A qualifier the parameter adds does not take part,
so `const T*` accepts both `int*` and `const int*` and gives `T` as `int`.

An `out T` slot is an exact bound. The type of the storage you pass fixes `T`,
wherever the `out` argument is written, and each `in` argument must convert to
it. A typed declaration such as `out long result` gives its declared type, while
`out _` gives none:

```camp
void exchange<T>(in T source, out T destination, sizeof(T)) { destination = source; }
export int main()
{
    int small = 1;
    long wide = 2;
    exchange(small, out wide);     // T is long, small converts
    return wide == 1 ? 0 : 1;
}
```

Two `out T` arguments must have the same type, and so must the storage of an
`out` argument when the type argument is written (`exchange<int>(small, out wide)`
is an error at `wide`).

`null` takes its type from a sibling pointer in either order, so
`chooseFirst(buffer, null)` is a pointer to what `buffer` points to. `null`,
`default`, an empty `{}` and a list of untyped parts such as `{ null, default }`
supply no type on their own. If neither argument helps, write the type
argument, as in `chooseFirst<int>(default, default)`.

Constructors of generic classes and structs use the same inference rules.
For a `Box<T>` with a constructor taking `T*`, `new Box(pointer)`,
`stackalloc Box(pointer)`, and `Box(pointer)` infer `T` from the pointer.
Write the type arguments explicitly when the constructor arguments cannot
supply them, as in `new Box<int>()`.

## Type Names

`typenameof(T)` provides the source type name for exactly its operand:

```camp
string nameOf<T>(typenameof(T)) => typenameof(T);

export int main()
{
    Console.writeLine(nameOf<int>());
    return 0;
}
```

This prints `Int`. We can label a value without copying it or even passing it to `nameOf`.

It grants no size, copying, dispatch or reflection. A capability for `T` does not
also supply names for `T*`, `T[]` or `const T`. A known represented value names its
actual argument, not its carrier. Names are not type identities.

## Interface Witnesses

Use a typed witness when generic code needs interface dispatch:

```camp
interface Reader { int read(); }

int readOne<T>(T* value, vtableof(T: Reader))
{
    return value.read();
}
```

The actual argument must be a direct class or struct implementing `Reader`.
A pointer to such an object is a different argument and does not qualify as the
witness operand. Witnesses require void representation and provide dispatch,
not copying or size.

Ordinary witness slots receive `T*`, while ordinary interface-table slots receive
`Reader*`. Source typing preserves that distinction despite a shared C layout.
Lifecycle witness slots use the declared constructor/destroy and allocator
contracts. A witness-only class algorithm can dispatch without requesting size.
An ordinary implementing copyable struct may combine size and a witness through
legal indirect transport; that still does not permit direct `T` input.

A witness can name a constructed interface. `vtableof(T: Check<byte>)`
requires a type that implements exactly `Check<byte>`; its members are typed
with that construction, so `v.pass(x)` takes and returns `byte`. A type that
implements `Check<short>` does not qualify, and a call that would infer a
different construction from its other arguments is rejected.
Here are `Check` and `ByteCheck` again, followed by the generic call:

```camp
interface Check<A: int>
{
	bool same(A a, A b);
	A pass(A a);
}

class ByteCheck: Check<byte>
{
	bool same(int<byte> a, int<byte> b): Check<byte> => a == b;
	int<byte> pass(int<byte> a): Check<byte> => a;
}

byte viaWitness<T>(T* v, byte x, vtableof(T: Check<byte>))
{
    return v.pass(x);
}

export int main()
{
    ByteCheck* check = stackalloc ByteCheck();
    return viaWitness(check, 7);
}
```

This returns `7`. Notice what we passed to `viaWitness`. It was a
`ByteCheck*`. The compiler supplied the table separately.

## Construction And Cleanup Through A Witness

Remember the two lifecycle slots from Chapter 12? A generic function with
a `vtableof(T: Managed)` parameter can use `new T()` to call the constructor
through that witness. The constructor slot allocates and constructs the
object. The destructor slot destroys and frees it. Both get the allocation
context in our `Managed` example.

You need an escaped pointer for that deletion, which is just what `new`
gives us. You can't substitute `stackalloc T()` for a call through the
constructor slot.

There's a practical wrinkle here. The current compiler can crash on
Windows after calling the destructor through a witness. For now, keep
construction and cleanup in the code that knows the concrete type and
pass a pointer to the generic function, as we did with `ByteCheck`.

## Forwarding Capabilities

A generic function that calls another generic function supplies the callee's
capabilities from its own. Each capability follows its operand, not a name:

```camp
int pairRead<T, U>(T* first, U* second, vtableof(T: Reader), vtableof(U: Reader))
{
    return first.read() * 100 + second.read();
}

int swappedRead<T, U>(T* first, U* second, vtableof(T: Reader), vtableof(U: Reader))
{
    return pairRead<U, T>(second, first);
}
```

The caller must declare the capability for the operand it forwards; a size,
name or witness for another operand, a plain `nuint` or string, or a witness for
a different interface is rejected at the call. A signature declares at most one
witness for each parameter, even for the same interface.

## Retained Capabilities

```camp
class Label<T>
{
    Label(sizeof(T), typenameof(T)) { }
    int width() => (int)sizeof(T);
    string name() => typenameof(T);
}

export int main()
{
    Label<int>* label = stackalloc Label<int>();
    return label.width() == 4 && label.name()[0] == 'I' ? 0 : 1;
}
```

The constructor only runs once. Both `width` and `name` can use what
it was given. Compare that with this struct:

```camp
struct Slice<T>
{
    T[] items;
    T first(sizeof(T)) => this.items[0];
}

export int main()
{
    int[] numbers = { 7, 9 };
    Slice<int> s = { numbers };
    return s.first();
}
```

This returns `7`. Here the call to `first` supplies the size each time.

Generic class constructors retain requested size, name and witness values for
later instance operations. They do not make unknown-size `T` fields legal.
Method-local capabilities do not become class-wide state. A method cannot
request a second witness for a parameter whose witness the constructor retains,
even for the same interface; a method with its own type parameter may request a
witness for that parameter. A witness retained for a derived interface supplies
the inherited slots, including construction and destruction. Generic structs
receive required capabilities per call; ordinary integer/string/raw-pointer
fields do not manufacture evidence.

`List`, `HashMap` and `HashSet` retain checked constructor size capabilities for the
copying and layout work performed by their methods. Their array storage can
hold ordinary optional and expanded values whole.

## Local Storage And Results

How do we swap two items if we don’t know how big they are? Ask for
`sizeof(T)` and use `stackalloc` for the temporary:

```camp
void swapFirst<T>(T[] values, sizeof(T))
{
    if (values.length < 2) return;
    stackalloc T temporary = values[0];
    values[0] = values[1];
    values[1] = temporary;
}
```

The guard matters. An empty view or one item leaves us with nothing to
swap. For a longer view, `stackalloc T` gives us room for one complete
element. A plain `T` local or an `auto` that would need the same storage
won't work here. An integer representation has a known width, so there
we can use an ordinary local.

The compiler reserves that stack space on entry. The initializer still
runs when we reach the declaration. In an iterator or async function,
assign it again after `yield` or `await`. The next activation gets fresh
storage.

Remember `choose<int>`? Its caller sees an `int` result, but supplies the
storage for it. A reference to the function keeps `void<int>` in the
result position. A function that returns an ordinary `int`, or one with
a trailing `out int`, has a different callable type.

You can't write `T?` to make an arbitrary represented type optional.
You can still take an optional as the type argument. In `void<int?>`
the whole optional goes in one slot.

For instance, put these lines in `main`:

```camp
void<int?>[] items = stackalloc void<int?>[4];
items[0] = 3;
int? first = items[0];
void<int?>* address = &items[0];
```

The address is for the whole optional. A copy has to take the presence
flag with it.

## Giving A Generic Method A Callable Type

The ascription from Chapter 06 works here too. Let's turn the `Stage` test
into a callback. This example stands on its own.

```camp
newtype StageTest<U: int>: delegate bool(U value);

struct Matches<T: int>
{
    T expected;
    bool accepts(T value): StageTest<T> => value == this.expected;
}

enum Stage: byte { READY, DONE }

export int main()
{
    Matches<Stage> filter = { Stage.DONE };
    StageTest<Stage> test = filter.accepts;
    return test(Stage.DONE) ? 0 : 1;
}
```

`filter.accepts` keeps its receiver. The `: StageTest<T>` on the method
gives the bound value its name, `StageTest<Stage>`. Leave the ascription
off and `auto` would give us an anonymous delegate.

## What Does Your Function Need?

| If you want to… | Start with |
|---|---|
| Borrow storage or read a view's count | `T*` or `T[]` |
| Copy, index or slice | `sizeof(T)` |
| Print a type's name | `typenameof(T)` |
| Call an interface method on a concrete receiver | `vtableof(T: I)` |
| Keep an integer-sized field | A representation such as `T: int` |

Start small. You can always ask for another capability when you need it.
Every caller will have to supply it.
