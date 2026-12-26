+++
nav_title = "17. Native Interop"
+++

# Native Interop And ABI Boundaries

Camp is designed for programs that have to meet C at the door. Sometimes that
means calling a platform function directly. Sometimes it means exposing a clean
Camp library to C callers. Most of the time it means both: a raw native binding
near the boundary, then a smaller and safer Camp surface for the rest of the
program.

You have already seen the pieces: exported functions, structs, classes,
newtypes, arrays, strings, delegates, interfaces, iterators, async functions,
`thrown`, `within`, `@symbol` and target-specific declarations. This chapter
puts them together from the ABI side. We'll start by calling C from Camp,
then turn things around and call a small Camp library from C.

The examples use a Windows x64 host with the Microsoft C compiler.
Check your own generated header for the exact types, allocator parameters
and calling conventions on your target.

## A First Native Wrapper

The smallest interop surface is an `extern` function. Here's a complete
program on a host that provides the C library function `puts`:

```camp
@import("c")
@symbol("puts")
extern int cPuts(string text);

void writeNativeLine(const char[] text)
{
    string terminated = new $"{text}" finally delete;
    cPuts(terminated);
}

export int main()
{
    const char[] message = "ready!";
    writeNativeLine(message[..5]);
    return 0;
}
```

The imported C function is the familiar one:

```c
int puts(const char *text);
```

You get `ready`, without the exclamation mark. Why go to the trouble of
making a copy? Try pointing at the first five characters of `"ready!"`.
Where's the zero that tells `puts` to stop?

The wrapper accepts counted UTF-8 text, makes an owned zero-terminated copy
for the native call, and deletes the copy when the function exits. A zero
*inside* the text would still stop `puts`. For that we need a counted API.

## Native Variables

An `extern` variable names storage owned by native code. Its declaration binds
the library's native symbol; Camp does not allocate or initialize that storage.

```camp
extern int nativeCounter;
extern const int nativeLimit;
```

Camp code can read and write `nativeCounter`. The ordinary const rule refuses
a write to `nativeLimit`. Neither declaration can have an initializer: remove
the initializer and let the native library initialize its own storage.

The address of an `extern` variable isn't known until the program loads, so it
can't appear in the initializer of a global, alone or inside an aggregate. Set
such a global at run time instead.

## Native Library Metadata

`@import("c")` on an extern declaration names a native library for
implementations that bind externs at run time. It selects a provider when more
than one library can supply the symbol. Use a stable lower-case logical name,
such as `c` or `kernel32`, only where that selection is needed.

The attribute takes one unnamed string literal. It doesn't choose the
symbol spelling. That's `@symbol`. And it's separate from a build's
`--import` option, which names a native library for external calls.
You still need the actual provider.

## Reserved Atomic Identities

The standard library's `atomicExchange` and `atomicCompareExchange` overloads
use the reserved `@symbol` identities `__intrinsic_atomic_exchange` and
`__intrinsic_atomic_compare_exchange` under `requires (HAS_ATOMIC)`.
They operate on `nint`, `nuint`, and `void*` storage and return its previous
value. Compare-exchange takes destination, expected value, then replacement.
These identities select type-specific native atomic helpers in this compiler;
they are not ordinary foreign symbol names. Unsupported declaration shapes
are diagnosed. Use the standard library functions in application code.

## Platform-Specific Imports

Platform APIs should be made available with requirements. This program
asks the host for its process ID. It returns zero for a positive ID
and one when the wrapper has no supported implementation or the result
isn't positive.

```camp
namespace global
{
	requires (SYSABI_DARWIN || SYSABI_GLIBC || SYSABI_MUSL)
	extern int getpid();

	requires (OS_WINDOWS)
	extern _winapi uint GetCurrentProcessId();
}

int getCurrentProcessId()
{
	if (configured(SYSABI_DARWIN || SYSABI_GLIBC || SYSABI_MUSL))
		return global::getpid();
	if (configured(OS_WINDOWS))
		return (int)global::GetCurrentProcessId();
	return -1;
}

export int main()
{
    return getCurrentProcessId() > 0 ? 0 : 1;
}
```

The compiler keeps one source graph for tooling and metadata, then emits only
the selected native branches. This means platform-specific call specs and type
specs can appear in declarations guarded by requirements, while ordinary code
continues to read like normal Camp.

Conditional aliases are useful at the ABI boundary when the selected platform
changes a type or symbol family:

```camp
alias TSTRING = configured(UNICODE): wstring, astring;
void titleText() { TSTRING title = "Camp"; }
```

The alias follows the `UNICODE` selection. It doesn't transcode an
existing buffer for you.

## Source Surface And Native Shape

Camp signatures are source contracts. Native headers receive the ABI components
needed to call those contracts from C.

| Camp source form | ABI idea |
|---|---|
| `int`, `uint`, `nuint`, `bool` | target primitive C spelling |
| `struct Size` | visible struct layout when exported |
| `class Image` | opaque handle type when exported |
| `extern class NativeWindow` | foreign opaque object pointer |
| `byte[]` | element pointer plus length |
| `string` | zero-terminated UTF-8 pointer |
| `wstring`, `astring` | zero-terminated UTF-16 or narrow text pointer |
| `delegate`, `once`, `iter`, `async` | callable pointer plus context/protocol state |
| `out T` | caller-provided result storage |
| `thrown E` | caller-provided error storage |
| `within allocator` | allocator context supplied through the call |

The important habit is to read both views at once. The Camp declaration says
what the library means. The lowered C shape says what a native caller must
pass.

## Exported Functions

An exported function is part of the public Camp API and the native ABI.
Let's make a little shared library called `pixels`. We'll add to it in
pieces. Collect the Camp examples marked **pixels** in one source file.

For the C side, include the generated header. Unless a snippet defines
a function, try it inside `main`. Keep assertions enabled. The snippets
are independent, so put each in its own block.

```c
#include "pixels.h"
#include <assert.h>
#include <stdio.h>
```

In a real image library there's quite a bit you wouldn't want in that
header. We'll start by deciding what to show.

## Structs And Classes Across The Boundary

Structs expose layout. Classes expose identity without exposing fields.

**pixels**

```camp
export struct ImageInfo
{
    int width;
    int height;
    bool hasAlpha;
}

export class Image
{
    ImageInfo info;
    export Image(int width, int height)
    {
        this.info.width = width;
        this.info.height = height;
    }
    export ~Image() { }
    export ImageInfo describe() => this.info;
}
```

Our `Image` doesn't have to decode anything. Its only job here is to
give us a handle with a couple of dimensions. The public header gives
C the three fields of `ImageInfo` and a forward declaration for `Image`.

```c
Image *image = Image_create(640, 480, NULL);
ImageInfo info = Image_describe(image);
assert(info.width == 640 && info.height == 480);
Image_destroy(image, NULL);
```

This build uses the explicit allocation policy for the library. The last
argument of `Image_create` and `Image_destroy` selects the allocator.
Here `NULL` selects the default path. Destruction releases the object.
Don't follow it with `free`.

This is one of Camp's most important ABI distinctions. Changing an exported
struct field changes the public layout contract. Changing implementation fields
in a class does not change the public class layout, because callers only hold
pointers to the opaque type.

Use a struct when visible layout is the API. Use a class when the implementation
should be allowed to change without changing the ABI.

When a private type itself needs to stay out of the public API,
`void<PrivateType>*` lets implementation code keep typed access while
consumers that can't see the annotation get `void*`. Publish a size
function or an allocation API if those callers must provide storage.

## Extern Classes And Opaque Native Values

An `extern class` names a foreign object type whose storage Camp does not own.
This separate binding needs a native provider if you want to use it:

```camp
extern class NativeWindow
{
    extern void show();
}
```

Camp code can name `NativeWindow*`, call the declared extern methods, and use
`new` or `delete` only when the corresponding extern constructor or destructor
surface exists. Camp does not invent instance fields or layout for an extern
class.

Here we only have a borrowed window. We can show it, but we can't
create or delete one using this declaration. Knowing a pointer's type
doesn't mean you own it.

Extern classes may inherit only from other extern classes. Ordinary classes and
extern classes stay in separate object models because one is Camp-owned storage
and the other is foreign opaque storage.

## Shadow Classes For Foreign Extension

Some native or cross-module APIs own an opaque object but still provide an
attachment slot for caller state. A shadow class lets Camp layer fields,
interfaces, and virtual shadow behavior over that existing object without
changing the object's native layout.

The base surface must expose shadow hooks with the required signatures. The
method names are not fixed; the compiler selects the hooks by `@getshadow` and
`@setshadow`, not by their names.

Here is a complete Camp stand-in for the host, so you can see both
sides without a windowing library:

```camp
class NativeControl
{
    escaped void* data;
    NativeControl() { }

    @getshadow
    escaped void* getShadow(const this) => this.data;

    @setshadow
    void setShadow(escaped void* value) { this.data = value; }
}

shadow class ButtonView: NativeControl
{
    int buttonId;
    ButtonView(int buttonId) { this.buttonId = buttonId; }
    void detach() { delete shadow; }
}

export int main()
{
    ButtonView* button = new ButtonView(7);
    int id = button.buttonId;
    button.detach();
    delete button;
    return id;
}
```

This returns `7`. The host stores one pointer. It doesn't even know what
a button ID is.

The `ButtonView*` pointer is still physically a `NativeControl*` pointer. The
compiler allocates a separate shadow data block, installs it through
`@setshadow`, and rewrites `this.buttonId` through `@getshadow`. Interface
slots and virtual shadow dispatch state also live in the shadow data.

Use a shadow class when the base library owns the object and layout, and you
need a Camp view that adds state or interface behavior. Use an ordinary class
when Camp owns the storage. Shadow classes cannot declare destructors.

`delete shadow` deletes only the generated shadow data. It does not delete the
base object, call a destructor, or clear the base object's hook storage. If the
base object needs teardown, call the base API that performs that teardown. The
base class will often own destroy semantics itself, perhaps through reference
counting or by providing a manual destroy method.

Notice the order in `main`. While the host still exists, `detach` can
find the attachment and release it. We immediately delete the host, which
doesn't consult that stale pointer again. A host that stays in service
would also need its hook storage cleared before anyone used it again.
If a native library reports its own destruction with a callback, that
callback may be the last opportunity to release the attachment.

## Symbols And Native Spelling

The Camp name is for Camp lookup. The native symbol is for the ABI.

Here is a separate Windows binding. It's the wide-character version
of the message box API:

```camp
requires (OS_WINDOWS)
@symbol("MessageBoxW")
extern _winapi int messageBoxWide(void* parent, wstring text, wstring caption, uint options);
```

Camp code calls `messageBoxWide`. The import is `MessageBoxW`.

`@symbol` is also useful for exported functions, inline constants, enum types,
enum members, class/struct/interface/newtype declarations, static fields, and
type members whose native names must match an existing ABI. It does not change
source lookup. On type declarations, the override becomes the native type
symbol and the default prefix for generated ABI helpers and static members.
Once a declaration has a symbol override, treat the override as the stable ABI
name and the Camp name as the stable source name.

The `@symbol` string may match a Camp reserved word or known specifier, including
`_targetcall` and `_targettype`, when it is valid for the native target. It still
must be a valid C identifier, avoid C reserved words, and avoid native collisions.
Extern function symbols may additionally contain `$` for native ABI suffixes,
such as Darwin's `readdir$INODE64`, when the native toolchain supports them.
On a struct field, `@symbol("_far") int far;` emits member `_far` while Camp
lookup uses `far`. Generated Camp APIs retain the source name and attribute.

When a native-facing declaration has no `@symbol`, Camp computes a default ABI
symbol from the declaration's source namespace and kind. That makes Camp
libraries safer to link because namespaced source declarations naturally get
namespaced native symbols. It does not change how Camp source names the
declaration. `extern` declarations follow this same rule; `extern` does not
make a declaration escape the current namespace.

For existing APIs, write `@symbol` when the native spelling is fixed.
Here are two alternative files for a system that supplies `getpid`:

```camp
namespace Posix;

@symbol("getpid")
public extern int getpid();
```

Camp source still calls `getpid()` or `Posix::getpid()` according to ordinary
source lookup. The C import uses `getpid`.

If the raw import does not need to be part of a namespaced Camp source API, put
it in the root namespace instead:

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

Use `@symbol` when you want a namespaced Camp declaration with a different ABI
spelling. Use `namespace global` when the declaration itself should live at the
root and its default native symbol should be unprefixed.

## Call Specs And Type Specs

Call specs describe native calling conventions:

```camp
requires (OS_WINDOWS)
{
    extern _cdecl int compareBytes(const void* left, const void* right);
    newtype WindowProcedure: fn _stdcall nint(
        void* window, uint message, nuint wparam, nint lparam);
}
```

The selected target defines its platform call specs. The standard library
provides `_winapi` as a public alias for `_stdcall` on every target. The alias
has no guard of its own; use it in a declaration or context that proves
`OS_WINDOWS`, as required by `_stdcall`. An unguarded use on a
non-Windows target is a requirement error.
`--nostdlib` builds use `_stdcall` directly or declare their own alias.
A call spec is part of
the callable's ABI contract and participates in callable compatibility.

The compiler-defined `_targetcall` explicitly selects the target's default
calling convention and is available on every target. Use it as the fallback
when only one platform needs an override:

```camp
alias _someapi = configured(OS_WINDOWS): _stdcall, _targetcall;
extern _someapi int platformOperation(int value);
```

Unlike an omitted callspec, explicit `_targetcall` on an interface implementation
does not inherit a nondefault interface convention; that mismatch is an error.

Type specs describe target-specific carrier variants:

```camp
byte* _targettype buffer;
fn* _targettype handler;
```

These matter on targets that distinguish pointer spaces, function-pointer
domains, or natural-integer carriers. A type spec applies to the carrier it is
written on; it does not automatically tunnel through arrays, delegates, generic
arguments, or other constructed types.

The compiler-defined `_targettype` selects that carrier's ordinary target
default, including the selected target variant. A target with multiple
pointer spaces can offer additional choices. Do not assume a name like
`_far` is available just because the machine runs Windows.

Code pointers, data pointers, and natural integers each retain their own defaults.

## Newtypes, Enums, And Inline Constants

Newtypes are the right way to give native handles a Camp name. Here's
the handle from Chapter 11 again, with just its representation.

**pixels**

```camp
export newtype NativeResourceHandle: nint;
```

The carrier is still `nint`. Camp can tell this handle apart from a timer
handle even if a C caller sees the same integer width for both.

Let's pick an explicit width for our status codes too.

**pixels**

```camp
export enum ImageStatus: int
{
	OK = 0,
	INVALID_DATA,
	UNSUPPORTED_FORMAT
}
```

The header uses `int32_t` for `ImageStatus` and defines typed constants
such as `ImageStatus_OK` and `ImageStatus_INVALID_DATA`. We'll use both
shortly. An inline constant is another way to give a value a name
without reserving an address for it.

**pixels**

```camp
export inline uint MAX_IMAGE_PLANES = 4;
```

A Camp caller can use `MAX_IMAGE_PLANES`, and so can a C caller. The
header has a macro with that name and the constant's type and value,
even if no function uses it.

Use UPPER_SNAKE_CASE for inline constants and enum values. That keeps Camp
source and generated C surfaces aligned.

## Arrays And Counted Text

A zero byte is perfectly ordinary data. Here's a function whose whole
purpose is to find those zeroes.

**pixels**

```camp
export nuint countZeroes(const byte[] data)
{
    nuint count = 0;
    foreach (byte b in data)
        if (b == 0) count++;
    return count;
}
```

One argument in Camp, two in C. The pointer says where the bytes start
and the length says where to stop.

```c
uint8_t bytes[] = { 0, 7, 0, 9 };
assert(countZeroes(bytes, 4) == 2);
```

This is ideal for modern C APIs that already use counted buffers. It is
also the right shape for binary data, strings with embedded zeroes,
slices and views into larger storage.

## Zero-Terminated Strings

Use `string`, `wstring` and `astring` for native APIs that expect
zero-terminated text in the corresponding encoding. String literals can
target either kind of text, but the destination matters:

```camp
void textForms()
{
    string terminated = "ready";
    const char[] counted = "ready";
    wstring wide = "ready";
    astring nativeCodePage = "ready";
}
```

Do not rely on hidden null termination for counted arrays. If a native API
needs a terminated pointer, create a terminated copy or accept a terminated
string type in the first place.

## `out`, `thrown`, And C-Style Results

Here are three different things you might mean by "get the width".
Add all three to our little library.

**pixels**

```camp
export void getImageSize(Image* image, out int width, out int height)
{
    ImageInfo info = image.describe();
    width = info.width;
    height = info.height;
}

export int checkedWidth(Image* image, thrown ImageStatus)
{
    int width = image.describe().width;
    if (width <= 0) throw ImageStatus.INVALID_DATA;
    return width;
}

export ImageStatus tryWidth(Image* image, out int width)
{
    width = image.describe().width;
    if (width <= 0) return ImageStatus.INVALID_DATA;
    return ImageStatus.OK;
}
```

`getImageSize` writes two ordinary results. `checkedWidth` returns the
width and gets a separate error pointer. `tryWidth` does it the other way
around. Its status is an ordinary return value.

```c
Image *image = Image_create(640, 480, NULL);
int32_t width, height;
getImageSize(image, &width, &height);
assert(width == 640 && height == 480);
ImageStatus error;
int32_t result = checkedWidth(image, &error);
assert(error == ImageStatus_OK && result == 640);
assert(tryWidth(image, &width) == ImageStatus_OK && width == 640);
Image *empty = Image_create(0, 480, NULL);
checkedWidth(empty, &error);
assert(error == ImageStatus_INVALID_DATA);
assert(tryWidth(empty, &width) == ImageStatus_INVALID_DATA);
Image_destroy(empty, NULL);
Image_destroy(image, NULL);
```

The second image is deliberately empty. We ignore the success value of
`checkedWidth` on that path. The error is what matters. There's no
unwinding through native stack frames here.

## `within` And Allocator Context

An allocation-aware function gets its allocator from the caller. That's
another argument at the ABI boundary. This separate Camp program makes
the selection visible on both sides of the allocation:

```camp
escaped string label(int width, within allocator)
{
    return new $"width: {width}";
}

export int main()
{
    string text = within (default) label(24);
    Console.writeLine(text);
    within (default) delete text;
    return 0;
}
```

It prints `width: 24`. The result belongs to the caller. If you replace
the default allocator, remember to change the cleanup too.

## Raw Function Pointers And Camp Callables

`fn` is a concrete function type. `fn*` is a raw function-address carrier.

Imagine binding a library with a record sorter and a callback registry:

```camp
newtype CompareBytes: fn int(const void* left, const void* right);
extern void sortRecords(void* data, nuint count, nuint size, CompareBytes compare);
extern void storeRawCallback(fn* value);
```

A `fn` value is callable with a known signature. A `fn*` value is not callable
by itself; it is just a raw function address. Cast back to a concrete callable
shape before calling, and use unsafe casts when the ABI has erased information
the compiler cannot prove.

Delegates and `once` callables are richer. They can carry context:

**pixels**

```camp
export void visitImage(Image* image, delegate void(ImageInfo info) visit)
{
    visit(image.describe());
}
```

In this build `visitImage` takes three native arguments. There's the
image, the call target and then the context. When the visitor runs,
it receives the context followed by the `ImageInfo` value. Here the
visitor is borrowed for one call. A `once` value can use the same two
components but permits at most one invocation.

## Interfaces Across The ABI

An interface is a named vtable contract. An `Interface*` value is an interface
pointer for a particular object or adapter.

**pixels**

```camp
export interface TextSink
{
	void write(const char[] text);
}

export void writeBanner(TextSink* sink)
{
	sink.write("ready");
}
```

Take a look at the header.
On this target the native argument to `writeBanner` is a `TextSink **`.
One star gets us a pointer to the table. The other gets us the address
of the slot holding that pointer. We can make a perfectly good sink in C.

Put this function outside `main`:

```c
static void writeText(void *context, const char *text, uintptr_t length)
{
    (void)context;
    fwrite(text, 1, length, stdout);
}
```

Then, inside `main`:

```c
TextSink table = { writeText };
TextSink *slot = &table;
writeBanner(&slot);
```

This writes `ready`. Notice the count passed to `fwrite`. Once again,
there is no reason to go looking for a terminating zero.

The interface pointer supplies the context. The vtable supplies the slot
function. The slot function knows how to recover the concrete receiver when it
needs to.

Class implementations store durable interface slots inside the object, so a
class-backed interface pointer can live as long as the object. Struct
implementations use scoped adapters, so a struct-backed interface pointer is
for calls and locals whose lifetime is clearly bounded. That distinction is not
an implementation curiosity; it is what keeps the ABI explicit without forcing
every struct into heap boxing.

## Iterators Across The ABI

Remember the choice between caller storage and a heap allocation in
Chapter 14? Here's how that choice looks from C.

**pixels**

```camp
export struct iter int planes(int count)
{
    for (int i = 0; i < count; i++) yield i;
}

export class iter int streamPlanes(int count)
{
    for (int i = 0; i < count; i++) yield i;
}
```

```c
planesIter state = planes(3);
int32_t current;
while (planesIter_next(&state, &current))
    printf(" %d", (int)current);
planesIter_destroy(&state);

streamPlanesIter *stream = streamPlanes(3);
if (streamPlanesIter_next(stream, &current))
    printf(" %d", (int)current);
streamPlanesIter_destroy(stream);
```

The first loop prints `0 1 2`. The second prints just `0` because we
stopped after one item. Both need cleanup. `planesIter_destroy` finishes
the caller's struct in place. `streamPlanesIter_destroy` also frees the
class state. Don't use `stream` again.

The factory's native name supplies the prefix. Append `Iter` for the
state and then `_next`, `_destroy` or `_op_iter` for the helpers. The
last of these is the adapter for an `iter int` value. Trust the header
for the fields of the struct. The class layout stays private.

## Async Across The ABI

Let's use the simplest async body from Chapter 15 so the C caller
doesn't need an event loop.

**pixels**

```camp
@noawait
export async int widthAsync(Image* image, thrown ImageStatus)
{
    return checkedWidth(image);
}
```

The last two arguments to `widthAsync` are the completion pointer and
its context, in that order. The callback receives the context first,
then the result and the error. Put this function outside `main`:

```c
static void completed(void *context, int32_t width, ImageStatus error)
{
    int32_t *answer = context;
    *answer = error == ImageStatus_OK ? width : -1;
}
```

```c
Image *image = Image_create(640, 480, NULL);
int32_t answer = 0;
widthAsync(image, completed, &answer);
assert(answer == 640);
Image_destroy(image, NULL);
```

It's safe to use a local for `answer` here because we know this particular
implementation completes inline. You couldn't tell that from the C
prototype alone. For a genuinely delayed operation, keep the context
and anything the operation borrows alive through completion.

## Generic Code At ABI Boundaries

Camp generics use type erasure. A generic body receives explicit capabilities
for the facts it needs:

**pixels**

```camp
export nuint byteLength<T>(const T[] values, sizeof(T))
{
	return values.length * sizeof(T);
}
```

The ABI needs the view components and the size capability:

```c
int32_t numbers[] = { 3, 5, 7 };
assert(byteLength(numbers, 3, sizeof numbers[0]) == 12);
```

A C caller has to supply the correct stride. Passing the size of the
pointer would give the wrong answer on this target.

When generic code needs a source-level type name, it asks for `typenameof(T)`.
When it dispatches through an interface, it asks for a typed witness
`vtableof(T: Interface)`; this is not an `Interface` table value or an
`Interface*` instance pointer.

For example, put this alongside `TextSink` in **pixels**:

```camp
export void writeReady<T>(T* sink, vtableof(T: TextSink))
{
    sink.write("ready");
}
```

The two native arguments look like ordinary pointers in this build.
Don't pass a `TextSink*` view where the function expects the concrete
receiver, or try to make a witness by casting the table from `writeBanner`.
If the C side only has an interface view, use `writeBanner`. Let Camp
supply the witness when the concrete type is known.

An integer-represented slot crosses this boundary at its carrier width, not its
payload width. An erased result uses caller-owned whole-value storage, including
both components of an array or delegate. Use the generated C header for slot
order and types; a size argument must describe that represented storage.

Rebuild libraries and their Camp or C consumers together after changing a generic
representation or capability signature. Generated Camp APIs preserve constructed
callable/interface identities and checked capability obligations. Matching native
pointer sizes alone does not make two source contracts interchangeable.
Generics do not create a hidden reflection runtime.

## Target-Conditioned Imports

Keep platform splits close to the native boundary. In `getCurrentProcessId`
we selected the Windows API with `OS_WINDOWS` and selected `getpid` by
the system ABIs that supply it. Ordinary program code calls the wrapper.

A library feature can have a different requirement. For example, the
file API needs `STD_FILE`. Knowing that you're on Windows alone doesn't
tell you how the library was configured. See [Chapter 10](10-names-imports-visibility-and-symbols.md).

## Generated Headers And Metadata

Generated C headers describe the lowered ABI. Camp API output and metadata
describe the source API.

That difference is deliberate:

- an array remains `byte[]` in Camp API output, but pointer-plus-length in C;
- an async function remains `async` in metadata, but callback-shaped in C;
- a class remains opaque publicly, even though private generated code knows its
  fields;
- an iterator exposes its state type and protocol helpers, while private
  resume details and lambda contexts belong to the implementation.

If you are writing Camp code, depend on the Camp API surface. If you are writing
C code against a Camp library, depend on the generated C header. If you are
writing tooling, use metadata for source concepts and emitted C artifacts for
ABI concepts.

## Interop Design Patterns

A good Camp interop layer usually has two tiers. This separate example
assumes a provider that returns an `ImageStatus` and writes the number of
bytes read. Keep the `ImageStatus` and `NativeResourceHandle` declarations
from **pixels**.

```camp
extern ImageStatus nativeRead(nint handle, void* data, nuint length, out nuint count);

nuint read(NativeResourceHandle handle, byte[] buffer, thrown ImageStatus)
{
    ImageStatus status = nativeRead((nint)handle, buffer.elements,
        buffer.length, out nuint count);
    if (status != ImageStatus.OK) throw status;
    return count;
}
```

The extern declaration matches the native ABI. The wrapper speaks Camp:
nominal handles, counted arrays, `out` success data, and `thrown` error flow.

Prefer wrappers when native APIs use:

- nullable pointer sentinels;
- ownership transfer;
- global error state;
- platform-specific call conventions;
- raw function pointers;
- zero-terminated strings;
- target-specific integer or pointer widths;
- callbacks with separate context pointers.

The point is not to hide C from Camp. The point is to make the boundary honest
in one place, so the rest of the program can use the clearer Camp shape.
