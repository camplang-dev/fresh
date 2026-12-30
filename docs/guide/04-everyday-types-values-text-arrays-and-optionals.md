+++
nav_title = "4. Everyday Types"
+++

# Everyday Types: Values, Text, Arrays, And Optionals

Most Camp code is busy moving integers, booleans, text, byte spans,
arrays of values, optional results, and small records. This chapter is
about the types you reach for before interfaces, async calls, iterators
or generics enter the picture.

One Camp idea is worth keeping in mind as you read. A type can describe
a value without saying who owns the storage behind it. `int` is a scalar
value. `char[]` is a counted view. `string` is a pointer to zero-terminated
text. None of those spellings tells you whose job it is to free a buffer.

## A Small Program With Everyday Types

Let's go back to the scores from the last chapter. We'd like the total
and the first score. An empty list has a perfectly good total, but what
should `first` return? Zero might be somebody's score.

```camp
export int main()
{
	int[] scores = { 10, 20, 30 };
	int total = sum(scores);
	int? firstScore = first(scores);

	if (!firstScore.specified)
		return 1;

	Console.writeLine(total);
	Console.writeLine(firstScore.value);
	return 0;
}

int sum(const int[] values)
{
	int total = 0;
	for (nuint index = 0; index < values.length; index++)
		total += values[index];
	return total;
}

int? first(const int[] values)
{
	if (values.length == 0)
		return default;

	return values[0];
}
```

This prints `60` and `10`. Try changing the list to `{ 0, 20, 30 }`.
The program prints `50` and `0`. Now try `{}`. There's no first score,
so the program exits with status 1 before printing anything.

The question mark in `int?` makes the difference. Returning an integer,
even zero, sets `.specified`. Returning `default` here gives the caller
an empty optional. We can ask whether a score was supplied without
setting aside a perfectly good integer to mean "no score."

## Values, Views, And Storage

Here are three useful ways to think about the values in a Camp program.

| Category | Examples | What to remember |
|---|---|---|
| Scalar values | `int`, `bool`, `double`, `char` | The value is the thing. |
| Views | `T*`, `T[]`, `string`, interface pointers | The value points at or describes other storage. |
| Aggregate values | structs, fixed arrays, optionals | The value has internal shape. |

This distinction is more useful than asking whether something "is a reference"
in the abstract. A `byte[]` array view can be copied cheaply, but copying the
view does not copy the bytes. A `string` can point at literal storage or owned
allocated storage. A `struct` can contain pointer-like fields whose storage
lives somewhere else.

When reading or designing an API, ask two questions.

1. What is the source type?
2. Who owns the storage, if any, behind that value?

The type answers the first question. Lifetimes, allocation, cleanup, and API
documentation answer the second.

## Primitive Scalars

Camp's scalar primitive types are built into the language. You do not import
them from `Std`.

| Family | Types |
|---|---|
| Signed integers | `sbyte`, `short`, `int`, `long`, `nint` |
| Unsigned integers | `byte`, `ushort`, `uint`, `ulong`, `nuint` |
| Floating point | `float`, `double` |
| Boolean | `bool` |
| Character/code values | `char`, `wchar`, `uchar`, `achar` |
| Raw boundary carrier | `untyped` |
| No value | `void` |

Character types deserve a second look if you usually write C# or Java.

- `char` is the ordinary UTF-8 text unit used by `string` and `char[]`.
- `wchar` is a UTF-16 code unit used by `wstring` and `wchar[]`.
- `uchar` holds a Unicode code point.
- `achar` is a narrow code unit for `astring` and `achar[]` at native
  code-page boundaries.

Use fixed-width integers for stable formats and ABIs. Here and throughout
this chapter, examples that start with local declarations or statements
can go inside `main`. Start each example fresh unless it says otherwise.

```camp
uint messageId = 0x000E;
ushort protocolVersion = 3;
```

Use `nint` and `nuint` for target-natural integers. `nuint` is the type
of an array length, which is why the loop in `sum` used it for the index.

`bool` is a real Boolean type. C programmers will want to make their
integer and pointer tests explicit.

```camp
int[] values = { 10, 20 };
nuint count = values.length;
int* buffer = values.elements;

if (count != 0)
	Console.writeLine("has values");

if (buffer != null)
	Console.writeLine("has buffer");
```

## Numeric Literals And Conversions

An unsuffixed integer literal can take its type from its destination if
the value fits.

```camp
byte level = 12;
uint capacity = 4096;
double ratio = 1;
```

**INVALID EXAMPLE:** The value 300 doesn't fit in a `byte`.

```camp
byte tooLarge = 300;
```

Change `byte` to `ushort` to keep the value. When nothing selects a
type, as with `auto`, the literal has a natural type of its own.

| Literal | Type | Notes |
|---|---|---|
| `42`, `5000000000` | `int`, or `long` when the value needs it | Use `ul` for a larger value that fits a `ulong` |
| `42u` | `uint`, or `ulong` when the value needs it | |
| `42l` | `long` | |
| `42ul`, `42lu` | `ulong` | |
| `1.5`, `1e3` | `double` | An unsuffixed literal can initialize a `float`, as in `float f = 1.04;` |
| `1.5f`, `1f` | `float` | The suffix may follow digits with no decimal point |
| `1.5d`, `2d` | `double` | |

Suffixes ignore case. Decimal and hexadecimal integers follow the
same rules, so `0xFFFFFFFF` is a `long` because it doesn't fit an `int`.
Write `0xFFFFFFFFu` for a `uint`. In a hexadecimal literal `f` and `d`
are digits. Negating an unsigned literal is an error.

```camp
auto offset = 5000000000;   // long
auto flags = 0xFFFFFFFFu;   // uint
auto scale = 2.5f;          // float
```

A suffixed literal already has a type. `long wide = 5u;` works because
every `uint` fits in a `long`. A `byte` can hold 5, but it can't hold
every `uint`. Leave the suffix off when you want `byte small = 5;`.

Here are the conversions you'll use most often.

- An integer converts to a wider integer of the same signedness. An
  unsigned integer also converts to a strictly wider signed integer.
- A signed integer needs a cast to become unsigned, whatever the width.
- Every integer converts to `float` and `double`, even when that costs
  precision. A `float` converts to `double`.
- For conversions, `nint` and `nuint` rank between 32 and 64 bits on
  every target. An `int` converts to `nint` and a `nint` to `long`.
- An integer variable needs a cast to become a character. A `char` widens
  to `wchar` or `uchar`, and `wchar` to `uchar`. Crossing between `achar`
  and another character type requires a cast. A character converts to an
  integer of at least 16 bits that can hold its whole range. Even `char`
  needs a cast to become a `byte`.

```camp
int count = 7;
uint small = 7;
long total = count;                // wider
long fromUnsigned = small;         // unsigned to wider signed
double average = count;            // integer to floating point
uint unsignedCount = (uint)count;  // signed to unsigned needs a cast
```

When two numeric types meet in arithmetic, Camp looks for a common type.
Add `total` and `count` above and you get a `long`. Add `small` and
`4` and you get a `uint`. Replace that literal with an `int` variable and
you have a different story.

**INVALID EXAMPLE:** In the preceding example neither `uint` nor `int`
converts implicitly to the other.

```camp
auto combined = small + count;
```

Use `(long)small + count` to give both operands room.

## Text: `string` And Counted Character Views

Camp has primitive string pointers and counted character views. Before
passing text across a boundary, ask how the other side finds the end.

| Type | Model | Good for |
|---|---|---|
| `string` | Zero-terminated UTF-8 string pointer. | Compact string values and native string-like APIs. |
| `const char[]` | Counted UTF-8 byte view. | Camp APIs that need an explicit length. |
| `char[]` | Mutable counted UTF-8 byte view. | Writable buffers and in-place edits. |
| `const char*` | Pointer to character storage. | Native C-style boundaries. |

A literal can supply any of these read-only forms.

```camp
string title = "Camp";
const char[] label = "ready";
const char* nativeText = "native";
```

Strings and characters use C# escape spellings, including `\n`, `\t`, `\\`,
`\"`, and `\e` (escape, U+001B). Hexadecimal `\x` consumes one to four digits.
`\u` requires four and `\U` requires eight. For example, `"\x0041"` is `"A"`,
while `"\x41B"` is `"Л"`. Unknown and incomplete escapes are compiler errors.

The same pattern exists for wide and system-code-page text. `wstring` pairs
with `wchar` storage, and `astring` pairs with `achar` storage. Use those forms
when an API or target boundary is explicitly UTF-16-oriented or native
code-page-oriented.

**INVALID EXAMPLE:** A writable view would let us change literal storage.

```camp
char[] mutableLabel = "ready";
```

Use `const char[]` to read the literal. For a writable copy, give the
characters storage of their own. We'll do that with a fixed array below.

Here's a complete program. Predict the second line before you run it.

```camp
export int main()
{
	string name = "Ada";
	Console.writeLine(name);
	Console.writeLine(byteLength("café"));
	return 0;
}

nuint byteLength(const char[] text)
{
	return text.length;
}
```

You get `Ada` and `5`. The last letter takes two UTF-8 bytes. The count
excludes the terminating zero. A counted view can also describe the
middle of a buffer, with no terminator at all.

### Interpolated Text

```camp
int count = 3;
Console.writeLine($"Found {count} files");
```

This prints `Found 3 files`. When the holes contain constant text or
characters, Camp can fold the whole expression into constant text.
Runtime interpolation produces UTF-8 text where the expression is
evaluated. With `count` as above, you can save the result in a local.

```camp
auto message = $"Found {count} files";
```

Here `auto` gives you a `string`. The text lives in scoped storage.
When the text needs to outlive that scope, you can ask for an allocation.
For example, replace the declaration of `message` with this one.

```camp
string message = within (default) new $"Found {count} files" finally delete;
```

Here we arranged to release the text ourselves at scope exit. If you
hand ownership to a caller, the cleanup goes with it.

The standard library supplies helpers for trimming, searching, comparing,
copying, and transcoding text. The language guide uses only a small amount of
that surface so it does not turn into an API catalog.

## Arrays Are Counted Views

An array view `T[]` has two visible components. `.elements` points to the
first element and `.length` counts elements, whatever their size.

```camp
nuint countBytes(const byte[] data)
{
	return data.length;
}

scoped byte* firstByte(const byte[] data)
{
	return data.elements;
}
```

Both functions borrow the array. `countBytes` returns a number you can
keep indefinitely. The pointer from `firstByte` depends on `data`, just
as it did in Chapter 01. Only dereference it for a nonempty view.

Copying a view leaves the elements right where they were.

```camp
int[] values = { 1, 2, 3 };
int[] sameStorage = values;

sameStorage[0] = 9;
Console.writeLine(values[0]); // prints 9
```

That behavior is not surprising once you read `T[]` as "pointer plus length."
It is a small source value describing storage elsewhere.

Keep `values` from that example for the next few lines.

```camp
int firstValue = values[0];
int lastValue = values[^1];
int[] middle = values[1..3];
int[] tail = values[1..];
```

The first value is now `9`, the last is `3`, and both slices cover `2`
and `3`. A range includes its start and stops just short of its end.
An omitted end means the length. Count backwards from there with `^`.
The last element is `^1`. The position `^0` can end a range, but there's
no element there to read.

What if you ask for a slice that starts too early or ends too late?
Camp brings each boundary back into the range from zero through the
length, then works out the count. With our three elements, `values[-1..2]`
starts at zero and includes `9` and `2`. Even `values[^5..]` starts at
zero, so you get all three elements. This applies to slices. It doesn't
make an out-of-bounds element access safe.

> **Compiler note.** Fresh can give you an empty slice for those two
> starts. Use `values[..2]` and `values[..]` here.

A slice borrows the original storage. Here's a helper that drops the
first score and returns the rest.

```camp
scoped int[] afterFirst(const int[] scores)
{
	return scores[1..];
}
```

The caller can use the result as long as the scores are still there.
Pass a read-only view and you get a read-only view back. What if the
function supplies the scores itself?

**INVALID EXAMPLE:** The local array goes away when the function returns.

```camp
int[] lastTwo()
{
	int[] scores = { 10, 20, 30 };
	return scores[1..];
}
```

Moving the list into the caller and passing it to `afterFirst` solves
the problem. Adding a lifetime annotation to `lastTwo` can't make its
local storage live any longer.

## Fixed-Size Arrays Store Inline

Use `fixed T[N]` when the elements belong to the local, the field or the
containing value itself.

```camp
fixed byte[4] magic = { 0x43, 0x41, 0x4D, 0x50 };
```

Inside a struct, fixed arrays are useful for native records and packet
headers. Here the four bytes live right in the header.

```camp
struct PacketHeader
{
	fixed byte[4] magic;
	uint length;
}
```

Use `T[]` when you want a view over storage. Use `fixed T[N]` when you want the
storage itself to be inline. The difference matters for layout, copying,
initialization, and native interop.

A fixed array always has its declared length. A shorter list initializes the
first elements and sets the rest to zero, so the length never changes with the
list.

```camp
fixed int[5] counts = { 7, 8 };   // 7, 8, 0, 0, 0
fixed int[5] cleared;             // 0, 0, 0, 0, 0
```

A list longer than the array is an error at the first extra element.

### How Much Text Fits?

How many slots do you need for `"Camp"`? Five. When you initialize a
fixed character array from text, Camp always writes a terminating zero.
The array's length still counts **all** the slots.

```camp
fixed char[5] label = $"Camp";
Console.writeLine(label[..4]);
Console.writeLine(label[4] == 0);
```

This prints `Camp` and `true`. The slice passes just the four letters
to `writeLine`. The final slot holds the terminator.

Why the `$` when there are no holes? Interpolation gives Camp permission
to shorten the text if it runs out of room. In four slots, `$"Camp"`
should give you `'C'`, `'a'`, `'m'` and zero. A plain literal has to fit
in full, terminator included.

**INVALID EXAMPLE:** Four letters in four slots leave no room for the zero.

```camp
fixed char[4] label = "Camp";
```

> **Compiler note.** Fresh can reject a plain literal even in five slots
> and use the last slot for text when truncating an interpolation. If you
> need a known four-letter label with its terminator, a list works too.

```camp
fixed char[5] label = { 'C', 'a', 'm', 'p' };
```

Here the fifth element is zero because the list left it out. A list of
four characters in **four** slots would give you four characters and
no terminator.

## Array Literals And Allocated Arrays

When the declaration names an array type, a brace list takes that element
type. Otherwise Camp can often infer one from the elements.

```camp
int[] values = { 1, 2, 3 };
auto inferred = { 1, 2, 3 };                           // int[]
const byte[] bytes = { (byte)'a', (byte)'b', (byte)'c' };
int[] none = {};                                       // length zero
```

An empty list needs a target because it has no elements to infer from.
What about a list with two numbers in it? Give it a struct target and
they'll fill its fields in order. Here's a complete example.

```camp
struct Point { int x; int y; }

export int main()
{
	Point p = { 1, 2 };
	int[] v = { 1, 2 };
	Point* origin = { 0, 0 };
	Point[] points = { { 1, 2 }, { 3, 4 } };
	Console.writeLine(p.y + v[1] + origin.x + points[1].x);
	return 0;
}
```

This prints `7`. The list for `origin` initializes one `Point`. The
list for `points` supplies two of them. A pointer to a scalar can take a
list too. With `int* digits = { 1, 2, 3 };` you get a pointer to the
first integer and no count. The declaration tells Camp what to make
from the list. Once you have a view like `v`, use `v.elements` to get
the pointer. You can't assign the view to an `int*` or cast it to one.

To describe storage that already exists, name the view's components.
Positional items in an array initializer are elements.

```camp
fixed char[4] data = { 'C', 'a', 'm', 'p' };
char[] view = { .elements = data.elements, .length = 2 };
Console.writeLine(view);
```

That prints `Ca`. You're responsible for making the count agree with
the storage available through the pointer. A slice does that work for
you. Neither spelling makes the underlying storage live any longer.

Here are four common places for the elements to live.

| Form | Storage |
| --- | --- |
| `{ a, b, c }` | A literal in scoped storage |
| `fixed T[N]` | Inline in the local, field, or containing value |
| `stackalloc T[count]` | Short-lived scratch storage for the current function activation |
| `new T[count]` | Allocator-backed storage that must later be cleaned up |

```camp
char[] heapBuffer = within (default) new char[128] finally delete;
char[] scratchBuffer = stackalloc char[128];
```

Allocation and cleanup rules get their own chapter. The everyday rule is simple.
An array view can describe allocated storage, literal storage, fixed storage,
stackalloc scratch storage, or borrowed storage. The API around the array says
which one you have.

### New Arrays Start At Zero

New array storage starts in its default state unless you opt out.
Numbers start at zero, Boolean values at `false` and pointers at `null`.

```camp
int[] counts = new int[16] finally delete;    // sixteen zeros
int[] scratch = stackalloc int[16];           // sixteen zeros
fixed bool[8] seen;                           // eight falses
```

A list after the allocation sets the first elements and zeroes the rest.

```camp
int[] primes = new int[8] { 2, 3, 5 } finally delete;   // 2, 3, 5, 0, 0, 0, 0, 0
```

With listed items, the extent has to be a compile-time constant. The
compiler can tell you right away if the list is too long. A runtime count
is fine when you leave off the list or write `{}`. Either way, the
elements start at their defaults each time you allocate the array.

Now watch what happens when we assign an empty list to a view.

```camp
int[] owned = new int[3] { 1, 2, 3 } finally delete;
int[] view = owned;
view = {};            // view is now empty; owned still holds 1, 2, 3
```

The old storage is untouched. Try the same trick on a fixed array and
you'll clear the elements themselves. Camp evaluates the list before
writing the elements, so you can even swap two of them this way.

```camp
fixed int[2] pair = { 3, 7 };
pair = { pair[1], pair[0] };
Console.writeLine(pair[0]);
pair = {};
Console.writeLine(pair[0]);
```

This prints `7` and then `0`.

### Skipping The Zeroing

If you're about to overwrite every element, you can ask to skip the
initial fill. Here's a little table that reverses a grayscale intensity.

```camp
byte[] inverse = stackalloc byte[256] { ? };
for (nuint i = 0; i < inverse.length; i++)
	inverse[i] = (byte)(255 - i);
Console.writeLine(inverse[20]);
```

This prints `235`. Write each element before you read it, compare it,
or pass it to anything that might use it. You still own the same storage
and owe exactly the same cleanup.

The marker stands alone. You can use it for a fresh `new` or `stackalloc`
array or a fixed array declared as a local. You can't use it to skip
initialization of a global, a static array or a field in a record.
Assigning to an existing array is too late to skip its initialization.

## Custom Indexing And Slicing

What if the pixels in a row are tucked away inside an object? Camp lets
library types offer the same conveniences through ordinary methods. The
attributes on those methods tell the compiler which parameters behave
like indexes or ranges.

Use `@index` for a parameter that is an index into the receiver. This enables
from-end syntax such as `^1` when the receiver has a visible length through a
`.length` field, a `.Length` property, or a `getLength()` method.

Use `@range` on the first parameter of an `index, count` pair. That lets
callers use either direct `index, count` form or boundary range form.

Here is a complete program. The row borrows the pixels supplied to its
constructor. The `unscoped` on the parameter is the same promise
we made to the [text cache](01-camp-in-one-page.md#what-camp-makes-explicit).
The row can keep the view, so the pixels have to last long enough.

```camp
class PixelRow
{
	byte[] pixels;

	PixelRow(unscoped byte[] pixels)
	{
		this.pixels = pixels;
	}

	nuint getLength()
	{
		return this.pixels.length;
	}

	byte getItem(@index nuint index)
	{
		return this.pixels[index];
	}

	byte[] slice(@range nuint index, nuint count)
	{
		return this.pixels[index..(index + count)];
	}
}

export int main()
{
	byte[] pixels = { 10, 20, 30, 40, 50, 60 };
	PixelRow* row = stackalloc PixelRow(pixels);
	byte first = row.Item[0];
	byte last = row.Item[^1];
	byte[] middle = row.slice(2, 4);
	byte[] trimmed = row.slice(2..^1);

	Console.writeLine(first);
	Console.writeLine(last);
	Console.writeLine(middle.length);
	Console.writeLine(trimmed.length);
	return 0;
}
```

You get `10`, `60`, `4` and `3`. As with `counter.Value` in the last
chapter, `row.Item` selects a getter. Here the index goes to `getItem`.

The comma form and the range form do different things. `row.slice(2, 4)`
passes index `2` and count `4`. `row.slice(2..^1)` treats the written values
as boundaries, clamps them to the receiver length, and computes the count from
the final start and end.

With six pixels, the second call amounts to `row.slice(2, 3)`. The
method never has to find out which spelling you used. If you export it,
a native caller still passes an index and a count.

## When You Don't Know The Element Type

A `void[]` can carry a pointer and an element count without knowing
how big an element is.

```camp
int[] scores = { 10, 20, 30 };
void[] opaque = scores;
int[] restored = (int[])opaque;
Console.writeLine(opaque.length);
Console.writeLine(restored[1]);
```

This prints `3` and `20`. The count still measures integers. Recovering
the type neither checks your guess nor rescales the count. Keep the
element type straight, and use `const void[]` for a read-only view.
You'll need the element type back before you can index, slice or iterate.

There's a different problem when a *single element* needs several parts,
as an optional does. Camp has a way to store those parts together. We'll
return to it in Chapter 13 when we have a use for it in a generic collection.

## Optional Values

We met `int?` at the beginning of the chapter. Let's look at the two
pieces separately.

```camp
int? maybeCount = default;
int? someCount = { 42, true };
int? zero = 0;

if (someCount.specified)
	Console.writeLine(someCount.value);
if (zero.specified)
	Console.writeLine(zero.value);
```

You see `42` and `0`. Only `maybeCount` is empty. The two pieces are
the payload, `.value`, and the presence flag, `.specified`.

You can change either part independently. Try clearing a count and
then changing just the number.

```camp
int? count = 4;
count.specified = false;
Console.writeLine(count.value);
count.value = 9;
Console.writeLine(count.specified);
```

That prints `4` and `false`. Clearing the flag left the old number in
place. Writing a new number didn't set the flag. To supply a count and
mark it present in one go, assign to the whole optional with `count = 9;`.

Why bother with a flag if you can compare against `default`? Try this.

```camp
int? missing = { 42, false };
Console.writeLine(missing.specified);
Console.writeLine(missing == default);
```

Both answers are false. The flag says there's no count to use. Equality
compares both parts, and `42` differs from the default payload of zero.
If you want to know whether somebody supplied a count, ask `.specified`.
There's a similar trap with arrays. Equality compares the pointer and
the count. An empty slice can still point into an array. To ask if
there's anything in it, test its length.

> **Compiler note.** When comparing two variables, the current Fresh
> compiler can miss a difference in the presence flags of two optionals
> or the lengths of two views. If you need whole-value equality in those
> cases, compare both components explicitly.

An optional can hold a copyable value such as an integer, an enum or a
small record. It can also hold an array view or a delegate. For a class,
fixed struct or fixed array, use a pointer as the payload. You get one
level of optionality. You can't wrap an optional in another optional.

Suppose you want to tell the difference between a missing row and a
row whose score hasn't been entered. You can report whether you found
the row separately from the optional score. We'll see how to do that
with an `out` parameter in Chapter 06.

Optional arrays let you use `.length`, `.elements`, indexing and slicing
directly. Optional delegates let you call the delegate directly. Check
`.specified` first. Copying a delegate copies its call target and context.
If it's a `once` callable, both copies share the one permitted invocation.

Use an optional when absence is an ordinary result. Here's a helper
that can quite reasonably come up empty.

```camp
int? findFirstEven(const int[] values)
{
	for (nuint index = 0; index < values.length; index++)
		if ((values[index] % 2) == 0)
			return values[index];

	return default;
}
```

Use `thrown` when failure should participate in explicit error flow. An absent
value and an error are different stories.

## `default`, `null`, And Literals

`default` is destination-typed. It means "the default value for the type the
compiler already expects."

```camp
int count = default;          // 0
bool ready = default;         // false
int? maybeCount = default;    // empty optional
int* position = default;      // null pointer
```

For an ordinary pointer you can also say exactly what you mean.

```camp
int* position = null;
void* context = null;
```

You can't assign `null` to a whole optional or array view or compare
either one with `null`. Use `default` to initialize all the components
together. To compare with `default`, every component must support
equality. For an optional struct, check `.specified` or compare the
payload's fields explicitly. You can compare an array's `.elements` or
an optional's `.value` with `null` when that component is a pointer.

We saw earlier how a destination can select a numeric literal's type.

```camp
byte small = 12;
long offset = 123456789;
double ratio = 0.5;
char marker = 'R';
```

With `auto`, a character literal takes the smallest ordinary character
type that can represent its value.

```camp
auto ascii = 'A';   // char
auto accent = 'é';  // wchar
auto face = '😀';   // uchar

uchar codepoint = '😀';
```

When a literal belongs to a protocol, file format, or ABI, give it an explicit
type or a named declaration. That keeps portability decisions near the boundary
that needs them.

## Choosing The Right Everyday Type

Here's a first pass at choosing a type.

| Need | Prefer |
|---|---|
| Ordinary signed arithmetic | `int` or a fixed-size signed type |
| Counts, lengths, indices | `nuint` |
| Stable protocol or ABI integer | Explicit fixed-size integer |
| True/false state | `bool` |
| Counted UTF-8 text | `const char[]` |
| Zero-terminated UTF-8 string pointer | `string` |
| Writable text or byte buffer | `char[]` or `byte[]` with clear ownership |
| Borrowed sequence of values | `const T[]` or `T[]` |
| Inline fixed storage | `fixed T[N]` |
| Ordinary absence | `T?` |
| Native raw data pointer | `void*` |

Values are one thing, the storage behind them is another, and ownership
is a contract you should be able to find in the surrounding API. Next
we'll look at two ways of putting several values together, and why
choosing between a struct and a class matters long before either one
crosses a native boundary.
