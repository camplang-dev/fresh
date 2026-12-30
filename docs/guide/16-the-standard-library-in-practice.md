+++
nav_title = "16. Standard Library"
+++

# The Standard Library In Practice

Camp's standard library is deliberately ordinary Camp code. It gives you the
pieces that small programs reach for first: console I/O, allocation helpers,
array and string operations, formatting, files, streams, collections, math,
time, timers, and a few native-facing utility types.

Rather than trying to memorize every overload, read this as a tour of the
library's style. The examples are small on purpose: they show how `Std` fits
with the language features you already know, and where to look when you need
the exact shape of a specific API.

Try the short statements inside `main`. Put the function and type
declarations alongside it. The examples use the usual desktop library
configuration. We'll point out a few places where that matters.

## Using `Std`

Unless the build uses `--nostdlib`, ordinary source files receive an implicit
root `Std` import. Most examples can therefore start directly with the code that
uses the library:

```camp
export int main()
{
	Console.writeLine("ready");
	return 0;
}
```

`Std` is a namespace, not a runtime prelude. The implicit import makes ordinary
standard-library declarations visible: `Console`, `List<T>`, `FileHandle`,
`CharWriter`, array helpers, string helpers, and so on.

You may still write an explicit root import when you want a different lookup
shape. `using Std as S;` aliases the namespace, and `using Std { Console };`
selects only named declarations. Any explicit root `Std` import replaces the
implicit one for that file.

The current standard library keeps its everyday surface in the root `Std`
namespace. Prefer a normal `Std` import or selected root imports for standard
library code.

## Language Forms Versus Library APIs

Camp keeps a sharp line between the language and the library.

The language gives you forms such as:

- primitive types, pointers, arrays, optionals, delegates, iterators, and async;
- `thrown`, `within`, lifetimes, `new`, `delete`, and `finally`;
- `struct`, `class`, `interface`, `enum`, `newtype`, and generics;
- `extern`, `@symbol`, call specs, and type specs.

The standard library gives you ordinary declarations built from those forms:

- `Console`, `Env`, `Path`, `FileSystem`, `FileHandle`, `List<T>`,
  `HashMap<K, V>`, and `HashSet<T>`;
- `Allocator` and `HeapAllocator`;
- array copying, sorting, searching, and resizing helpers;
- string searching, trimming, copying, case conversion, and parsing helpers;
- `CharReader`, `CharWriter`, `ByteReader`, and `ByteWriter`;
- formatting, math, date/time, timers, and atomics.

That line helps when reading code. If something is a keyword or a type form, it
belongs to the language. If it is a class, newtype, function, method, or inline
constant in `Std`, it is library code.

## Console I/O

`Console` is the first library static class most programs touch:

```camp
export int main(string[] args)
{
	Console.write("argument count: ");
	Console.writeLine(args.length);
	return 0;
}
```

`Console.write` and `Console.writeLine` are overloaded for text, characters,
booleans, and common numeric types. They are useful for simple programs,
diagnostics, examples, and tests.

When code wants a stream-shaped surface instead of a static helper, ask the
console for a writer:

```camp
void writeReportHeader()
{
	CharWriter writer = Console.Writer;
	writer.writeLine("Report");
	writer.writeLine("------");
}
```

That `CharWriter` is an ordinary delegate (see [Streams](#streams)). The console is not a
special language feature; it is a standard-library static class exposing the
same stream model other APIs can use.

## Environment, Paths, And Filesystem

`Env` exposes process-level environment information:

```camp
auto cwd = Env.getCurrentDirectory();
auto exe = Env.getExecutablePath();

if (Env.hasVariable("CAMP_HOME"))
	Console.writeLine(Env.getVariable("CAMP_HOME"));
```

The read APIs use ordinary prepared-result style. Most code calls them as shown
above and receives a `char[]`. When you need to reuse storage, pass an explicit
buffer.

`Path` is for lexical path text. It answers questions such as “does this text
look rooted for this target?” or “what is the file-name span?” without touching
the host filesystem:

```camp
const char[] name = Path.fileNameSpan("logs/today.txt");
const char[] ext = Path.extensionSpan(name);
```

Use `FileSystem` when you want to query or mutate the host filesystem:

```camp
IoError error = default;

FileSystem.createDirectory("logs", true, catch error);
if (error == default && FileSystem.exists("logs"))
	Console.writeLine("logs directory is ready");
```

Host-facing `Env` and `FileSystem` inputs are `string` values because operating
systems expect null-terminated path and environment text. If you only have a
span, copy it to a string before passing it to these APIs.

Directory enumeration yields immediate entry names in the host's native order.
Both this and the preceding filesystem example need `STD_FILE`. Here we
let the caller choose the allocator and handle any open or read error:

```camp
void listLogs(within allocator, thrown IoError)
{
    within (allocator)
    {
        foreach (string name in FileSystem.iterateDirectory("logs"))
            Console.writeLine(name);
    }
}
```

Each name borrows the iterator's reusable buffer. Use it during that loop
iteration, or copy it before retaining it. `FileSystem.isDirectory(path)` follows
directory links and reparse points by default; pass `noFollow: true` to test the
entry itself instead.

## Allocation And `within`

Here is the interface from `std_alloc.camp`. The library already declares it:

```camp
public escaped interface Allocator
{
	escaped void* alloc(nuint size);
	escaped void* realloc(void* ptr, nuint newSize);
	void free(void* ptr);
}
```

`Allocator` is an escaped interface: every `Allocator*` is escaped, so APIs
can retain one without a lifetime annotation, and allocator implementations
live in static storage or on the heap rather than on the stack.

`HeapAllocator` is the default heap-backed allocator value, and the library
also exports native allocation functions such as `malloc`, `realloc`, and
`free`.

Most code does not call those functions directly. It uses `new`, `delete`, and
`within`:

```camp
void collectValues(Allocator* allocator)
{
	within (allocator)
	{
		auto values = new List<int>() finally delete;
		values.add(10);
		values.add(20);
		Console.writeLine(values.Length);
	}
}
```

The `within` block chooses the allocation context for operations inside it.
The list remembers the allocator it uses for element storage, and
`finally delete` makes the local ownership easy to see.

Try `collectValues(HeapAllocator)`. It prints `2`.

## Arrays

Arrays are language values, but the standard library layers useful operations
over them:

```camp
int compareInt(in int left, in int right, sizeof(int))
{
	if (left < right)
		return -1;
	if (left > right)
		return 1;
	return 0;
}

void sortScores()
{
	int[] scores = { 3, 1, 4, 2 };
	scores.sort<int>(compareInt);

	int[] copy = scores.copyArray<int>() finally delete;
	foreach (int score in copy) Console.writeLine(score);
}
```

Call `sortScores()` and you get `1`, `2`, `3`, `4`. That extra parameter
on `compareInt` is the callback size slot we met in Chapter 13.

`sort` leaves items that compare equal in the order they were in. So to
order records by name within each age, sort by name first and by age second.
It allocates nothing, and stays fast on a long array.

Helpers such as `copyTo`, `copyFrom`, `copyArray`, `reverse`, `sort`,
`binarySearch`, and `findIndex` keep the same generic discipline you saw in
the generics chapter. Operations that copy or rearrange elements use
checked `sizeof(T)` contracts. An `in T` callback also declares `sizeof(T)`;
its concrete helper must match that slot, or a target-typed lambda supplies it.

For one-off loops, plain indexing is still often clearer:

```camp
int sum(const int[] values)
{
	int total = 0;
	for (nuint index = 0; index < values.length; index++)
		total += values[index];
	return total;
}
```

Use the helper when it captures a real operation; use the loop when the loop is
the clearest description of the work.

## Text And Strings

Camp has both zero-terminated string pointer types and counted text views. The
standard library helps you move between them and perform common text
operations.

```camp
void inspectText(string text)
{
	const char[] view = text[..];

	if (view.trim().startsWith("camp", true))
		Console.writeLine("matched");
}
```

Search and comparison helpers operate on counted text:

```camp
bool hasExtension(const char[] path)
{
	return path.endsWith(".camp", true);
}
```

Borrowing helpers such as `trim`, `trimStart`, and `trimEnd` return views into
the original text. Prepared helpers produce a fresh result at the call site:

```camp
void printUpper(const char[] text)
{
	auto upper = text.toUppercase();
	Console.writeLine(upper);
}
```

Heap-allocated prepared results use `(new)` and should be cleaned up according
to the API contract:

```camp
void printUpperLater(const char[] text)
{
	char[] upper = (new) text.toUppercase() finally delete;
	Console.writeLine(upper);
}
```

The same general pattern exists for `wstring` and `astring` helpers. Use the
string family that matches the native boundary or storage convention you are
working with.

## Formatting

Formatting in `Std` uses `toString` methods with `prep char[]` results. Calling
them normally produces the formatted character array. Supplying `buffer:` lets
you reuse storage and returns the required length. Interpolated strings use the
same preparation shape for runtime holes. Character, text, primitive, and
date/time formatting APIs use this `toString` convention.

The primitive character-code types also provide the ordinary primitive helper
surface: `MIN`, `MAX`, `min`, `max`, `toString`, `hashcode`, `hashEquals`, and
`HASH_POLICY`.

You often do not need to see that two-step protocol directly:

```camp
void printTotal(int total)
{
	Console.writeLine($"total: {total}");
}
```

An interpolation with no holes still follows the interpolation rules.
With `auto` the result here is a `string`:

```camp
auto title = $"Camp"; // string
```

An interpolation that contains runtime values produces text at the expression
site. With `auto`, the result is `string`:

```camp
int total = 42;
auto text = $"total: {total}";
Console.writeLine(text);
```

Without `new`, that runtime text uses scoped storage. Use `new` when you need
heap lifetime:

```camp
escaped string formatTotal(int total)
{
	return within(default) new $"total: {total}";
}
```

That returns an owned `string`, so ordinary cleanup applies:

```camp
void showTotal(int total)
{
	string text = formatTotal(total) finally delete;
	Console.writeLine(text);
}
```

Date/time values use the same style, which makes library formatting feel
consistent across domains.

You can make your own formatting surface by adding a formatter method. The
method writes as much of the formatted text as fits in `buffer` and returns the
required character count. It does not write a null terminator.

```camp
public prep char[] formatHex(in byte this)
{
	const char[] digits = "0123456789ABCDEF";
	uint value = (uint)this;
	nuint required = 2;

	if (buffer.length > 0)
	{
		buffer[0] = digits[(nuint)(value >> 4)];
	}
	if (buffer.length > 1)
		buffer[1] = digits[(nuint)(value & 15)];

	return required;
}

void printByte(byte value)
{
	Console.writeLine($"0x{value.formatHex()}");
}
```

The interpolation uses the `formatHex` call as the hole's formatter. That keeps
the formatting choice local to the expression without changing how plain `byte`
values format elsewhere.

For a whole array of bytes, such as a digest, `Std` already has `toHex`. It
writes two lower-case digits for each byte, with nothing between them:

```camp
export int main()
{
	byte[] bytes = { 0, 15, 255 };
	Console.writeLine(bytes.toHex());
	return 0;
}
```

This prints `000fff`.

For direct formatting, put these lines in a function with an `int total`
parameter. Call `toString()` normally:

```camp
char[] text = total.toString();
```

Use `.length` when only the required character count matters. When formatting
many values, measure and reuse a buffer instead of repeatedly creating scoped
arrays:

```camp
nuint required = total.toString().length;
char[] storage = stackalloc char[required];
total.toString(buffer: storage);
```

To append several values to a buffer, keep the number of characters already
written. In a function with `int total` and `int other` parameters, the formatter
returns the length needed, so check that it fits before using the result as the
start of the next slice. If it does not fit, part of the value may already be
in the buffer:

```camp
fixed char[32] storage = default;
nuint used = 0;
nuint needed = total.toString(buffer: storage[used..]);
if (needed <= storage.length - used)
{
    used += needed;
    needed = other.toString(buffer: storage[used..]);
    if (needed <= storage.length - used)
        used += needed;
}
Console.writeLine(storage[..used]);
```

For `total` 12 and `other` 34, this prints `1234`.

### Text From `double` And `float`

What should `0.1` print? `toString` on a `double` or a `float` gives the
shortest text that reads back as the same value. When you want a set number of
decimals instead, ask for them with `toFixed`:

```camp
export int main()
{
	double third = 1.0 / 3.0;
	Console.writeLine($"{0.1} {5.0} {third}");
	Console.writeLine(third.toFixed(2));

	double parsed = 0.0;
	if ("2.5e3".tryParse(out parsed))
		Console.writeLine($"{parsed}");
	return 0;
}
```

This prints:

```text
0.1 5 0.3333333333333333
0.33
2500
```

From `1e16` up, and below `0.0001`, the text has an exponent, as in `1e+16` and
`1e-07`. Infinity and not-a-number are `inf`, `-inf` and `nan`, and `tryParse`
reads all of these back. It reads a `float` too, rounding the text once, and
returns `false` for a number too large for the type you ask for.

`toFixed` rounds the value the `double` really holds, which isn't always the
one you typed: `1.005.toFixed(2)` is `1.00`, because the nearest `double` to
`1.005` is a little below it. A value exactly halfway goes to the even digit.

`Console.write` has no form for `double` yet. Use interpolation, as above.

## Files

The file API wraps native handles in a `FileHandle` newtype. It is not a class,
and `delete file` is not how you close it. Call `close`, usually as cleanup.

```camp
void writeSmallFile(string path, thrown IoError)
{
    FileOptions options = SHARE_READ | WRITE_THROUGH;
    FileHandle file = FileHandle.open(
        path,
        FileAccess.WRITE,
        FileMode.CREATE_OR_TRUNCATE,
        options) finally close();

    const byte[] bytes = { (byte)'o', (byte)'k', (byte)'\n' };
    file.write(bytes);
}
```

Choose a disposable path. This creates the file or replaces its contents
with `ok` and a newline. If the open fails we never get a handle to close.
Once it succeeds, the handle is closed on the way out, even if the write
fails. Both errors go back to the caller as `IoError`.

The file API requires `STD_FILE`. End of file for a nonempty read is a
successful read with a count of zero.

## Streams

Streams in `Std` are ordinary delegates. A reader fills a caller-provided buffer
and returns how many elements it produced. A writer consumes a buffer and
returns how many elements it accepted. Each call borrows the buffer for that
call only, and failures arrive through the `IoError` slot. These are
excerpts from `std_stream.camp`, so no need to declare them yourself:

```camp
public newtype ByteReader: delegate nuint(byte[] buffer, thrown IoError error);
public newtype ByteWriter: delegate nuint(const byte[] buffer, thrown IoError error);
public newtype CharReader: delegate nuint(char[] buffer, thrown IoError error);
public newtype CharWriter: delegate nuint(const char[] buffer, thrown IoError error);
```

`WChar` and `AChar` readers and writers follow the same shape. Counts are
elements of the buffer's type, not Unicode code points, and nothing here
transcodes.

The rules are the same for every endpoint:

- A read may fill less than the buffer. A nonempty read that returns zero is end
  of input; zero never means "try again later".
- A write may accept less than the buffer, but a nonempty write either makes
  progress or reports an error.
- An empty buffer returns zero without touching the endpoint.
- When a call reports an error, its count is not a result, and anything already
  read or written stays that way.

Higher-level helpers sit on top. `writeAll` keeps writing the remaining suffix
until everything is out or an error happens, and the text helpers use it:

```camp
void writeLines(CharWriter writer)
{
	writer.writeLine("alpha");
	writer.writeLine("beta");
}
```

Files, the console and `List<char>` all produce stream values:

```camp
void copyGreetingToConsole()
{
	CharWriter writer = Console.Writer;
	writeLines(writer);
}
```

You can write your own endpoint by ascribing a method to the stream type. The
method declares the stream's parameters, and a bound reference to it already
has the stream type:

```camp
struct LineCounter
{
	nuint lines;

	nuint count(const char[] buffer, thrown IoError) : CharWriter
	{
		for (nuint i = 0; i < buffer.length; i++)
		{
			if (buffer[i] == '\n')
				this.lines++;
		}
		return buffer.length;
	}
}
```

Then, inside `main`:

```camp
LineCounter counter = default;
CharWriter writer = counter.count;
writer.writeLine("alpha");
Console.writeLine(counter.lines); // 1
```

Calling a stream directly needs no allocation. Copying between two endpoints
uses a fixed buffer and borrows both of them:

```camp
void copy(CharReader reader, CharWriter writer, thrown IoError)
{
	fixed char[4096] storage;
	while (true)
	{
		nuint count = reader(storage[..]);
		if (count == 0)
			break;
		writer.writeAll(storage[..count]);
	}
}
```

If a read fails, we leave before looking at the count. If a write fails,
we leave before reading again. That's why there's no `catch` argument on
either call. We want the error to reach our caller.

A stream value borrows its endpoint: it does not close a file or own the
resource behind it. Close the file or dispose the resource yourself, and do not
call a stream after that. `readChar` returns `'\0'` at end of input; use
`tryReadChar` when a NUL character in the data must be told apart from the end.
Helpers that allocate, such as `readLine` and `readToEnd`, say so in their
signatures and take a `within` allocator.

The `write`, `writeLine` and `newLine` helpers discard errors; the `try`
variants and `writeAll` report them.

## Lists

`List<T>` is the standard growable contiguous collection. It stores and moves
values, so its constructor retains checked `sizeof(T)` for its void-represented
type parameter. Noncopyable arguments fail construction.

```camp
void collectReadings()
{
	auto readings = new List<int>() finally delete;

	readings.add(10);
	readings.add(20);
	readings.add(15, 1);

	Console.writeLine(readings.Length);
	Console.writeLine(readings.Item[1]);
}
```

The list exposes common collection operations: add, insert, remove, clear,
copy, sort, search, and indexed access. Its backing storage belongs to the
list until you explicitly copy it or take it:

```camp
int[] takeReadings(List<int>* readings)
{
	return readings.takeBuffer();
}
```

After `takeBuffer`, the caller owns the returned array and should eventually
delete it.

## Hash Maps And Hash Sets

Hash-based collections make hashing and equality explicit through
`HashPolicy<T>`. That matters because strings, pointers, and handles do not
all have one obvious identity rule.

```camp
void countNames()
{
	auto counts = new HashMap<string, int>(string.CASE_INSENSITIVE_HASH_POLICY)
		finally delete;

	counts.Item["North"] = 1;
	counts.Item["north"] = counts.Item["north"] + 1;

	Console.writeLine(counts.Item["NORTH"]);
}
```

Sets use the same idea:

```camp
void rememberIds()
{
	auto ids = new HashSet<int>(int.HASH_POLICY) finally delete;

	ids.add(10);
	ids.add(20);

	if (ids.contains(10))
		Console.writeLine("seen");
}
```

When a collection takes a policy, choose the policy that matches the meaning of
the key. Pointer identity, case-sensitive string identity, and
case-insensitive string identity are different choices.

## Hashing Bytes With SHA-256

A hash map's hash code only has to spread keys around. When you need to tell
whether two pieces of data are the same, or to check a download against a
published digest, use `SHA256`:

```camp
export int main()
{
    fixed byte[3] bytes = { (byte)'a', (byte)'b', (byte)'c' };
    fixed byte[32] digest = default;
    SHA256.compute(bytes[..], digest[..]);
    Console.writeLine(digest[0] == 0xBA && digest[31] == 0xAD ? "abc" : "something else");
    return 0;
}
```

This prints `abc`. The digest is always 32 bytes. An array that is shorter
is left as it was, so give it room. When the data arrives in pieces, start
with `SHA256 hash = SHA256();`, call `hash.append` for each piece and
`hash.finish` for the digest. Reading a digest doesn't end the hash, and
nothing here allocates.

## Math Helpers

`Std` provides numeric limits and small helpers:

```camp
int clampScore(int value)
{
	return min(max(value, 0), 100);
}

bool isByteSized(int value)
{
	return value >= byte.MIN && value <= byte.MAX;
}
```

These are ordinary overloaded functions and inline constants. Numeric types,
casts, and overflow behavior are language topics; `min`, `max`, `abs`, and
type limits are library conveniences.

## Time

`Std` contains small value types for dates, times, instants, offsets, and
durations:

```camp
void printDate()
{
	Date date = { 2026, 7, 14 };
	char[] text = date.toString();
	Console.writeLine(text);
}
```

The time API is intentionally modest. It includes useful value types and ISO-ish
formatting/parsing helpers, not a full calendar/time-zone framework.

```camp
bool parseDate(const char[] text, out Date date)
{
	return text.tryParse(out date) && date.isValid();
}
```

Values are ordinary structs and newtypes. If input may be untrusted, check
`isValid`.

## Timing, Timers, And Atomics

The timing helpers require `STD_TIMER` and one of `SYSABI_DARWIN`,
`SYSABI_GLIBC`, `SYSABI_MUSL` or `OS_WINDOWS`. Here's the blocking call:

```camp
void pauseBriefly()
{
	sleep(10);
}
```

To measure how long something took, read a monotonic clock before and after.
It doesn't jump when someone changes the system's time, which the date and
time functions above do:

```camp
export int main()
{
    ulong started = getMonotonicMicroseconds();
    sleep(50);
    ulong took = getMonotonicMicroseconds() - started;
    Console.writeLine(took >= 30000 ? "waited" : "too short");
    return 0;
}
```

This prints `waited`. Only the difference between two readings means
anything, and a reading of 0 means that the platform gave none.

Async sleep uses the callback form from Chapter 15. How do you test a
timer without guessing how long to wait for it? For this example we can
take advantage of two guarantees the library makes about zero:

```camp
void tick(TimerHandle handle) { Console.writeLine("tick"); }

export int main()
{
    Console.writeLine("before");
    sleepAsync(0, () => { Console.writeLine("awake"); });
    Console.writeLine("after");
    TimerHandle handle = startTimer(0, tick);
    return handle == default ? 0 : 1;
}
```

You'll see `before`, `awake`, `after`, and no `tick`. A zero delay
completes immediately. A zero interval doesn't start a repeating timer,
so `startTimer` returns a default handle.

With a positive interval, check the handle before using it. The callback
can run on a timer thread. It must be escaped, and anything it uses has to
remain alive. `stopTimer(handle)` requests cancellation. A tick already
in progress may still finish after the call returns.

The atomic operations require `HAS_ATOMIC`. For example:

```camp
void publish(nint* slot, nint value)
{
	atomicExchange(slot, value);
}
```

They cover native integers and pointers. Build richer synchronization
abstractions in a library layer when a program needs them.

## Reading The Library

When you need exact signatures, use the source and metadata rather than this
guide. In the Fresh checkout the library lives under `projects/std-lib/src`.
The files are small enough to
read directly:

- `std_console.camp` for `Console`;
- `std_array.camp` for arrays;
- `std_string.camp`, `std_wstring.camp`, and `std_astring.camp` for text;
- `std_format.camp` for formatting;
- `std_stream.camp` for readers and writers;
- `std_file.camp` for files;
- `std_list.camp`, `std_hashmap.camp`, and `std_hashset.camp` for collections;
- `std_sha256.camp` for SHA-256 digests;
- `std_numerics.camp` for limits and numeric helpers;
- `std_time.camp` and `std_timing.camp` for time and timers;
- `std_atomic.camp` for native integer and pointer atomics.

The patterns are more important than memorizing every method:

- standard-library types are ordinary Camp declarations;
- allocation is explicit through `within`, owned returns, and cleanup;
- arrays and strings keep their source-level storage shapes;
- streams are ordinary delegates over caller-provided buffers;
- collections state their copy and equality requirements;
- target-backed features may be unavailable on some targets.

Once those patterns feel natural, reading a new standard-library API is mostly
reading ordinary Camp.
