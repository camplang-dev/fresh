+++
nav_title = "19. Attributes And Metadata"
+++

# Attributes, Documentation Comments, And Metadata Hints

Attributes are Camp's way of attaching small pieces of source metadata to a
declaration, parameter, type position, or declaration child. You have already
seen the attributes that change how a feature behaves: `@symbol` for native
names, `@index` and `@range` for indexing and slicing, and `@awaitwith` and
`@noawait` for async bodies.

This chapter fills in the metadata side, then puts a few tests alongside
the code they exercise. Each pair of documentation examples shows two
ways to write the same thing. Pick one if you're trying them out.

## Attribute Syntax

An attribute begins with `@` and appears immediately before the thing it
describes, or inside the type/parameter position where the grammar permits it.

Here's a native declaration with two attributes. The first supplies a
native name. The second tells the reader what the function does.

```camp
@symbol("native_add")
@summary("Adds two integers.")
extern int add(int left, int right);
```

Attribute arguments may include literal values, named arguments where the
attribute accepts them, arrays where the attribute accepts them, and
metadata-only symbol references through `symbolof(...)`.

## Native Library Metadata

`@import("name")` is valid only on extern declarations and requires exactly
one unnamed string literal. It identifies a native-library provider for
implementations that bind externs at run time. It doesn't change the
name chosen by `@symbol` or tell a linker where to find a library.
See [Native Library Metadata](17-native-interop-and-abi-boundaries.md#native-library-metadata).

The reserved `@symbol` identities `__intrinsic_atomic_exchange` and
`__intrinsic_atomic_compare_exchange` select atomic operations for the standard
library's `nint`, `nuint`, and pointer overloads. They require matching extern
function signatures and a mutable destination pointer; an unsupported shape
is an error. See [Native Interop And ABI Boundaries](17-native-interop-and-abi-boundaries.md#reserved-atomic-identities).

## Documentation Comments

Line documentation comments use `///`. Block documentation comments use
`/** ... */`.

```camp
/// Advances a counter.
/// - value: Starting value.
/// - step: Amount to add.
/// @returns The new value.
export int advance(int value, int step) => value + step;
```

Plain text becomes the declaration summary. Blank documentation-comment lines
create paragraph breaks. The comment attaches to the next declaration or
declaration child; an ordinary token between the comment and the declaration
breaks the attachment.

The same documentation can be written directly as attributes:

```camp
@summary("Advances a counter.")
@returns("The new value.")
export int advance(
    @summary("Starting value.") int value,
    @summary("Amount to add.") int step) => value + step;
```

Direct attributes are useful for generated source and very small declarations.
For hand-written APIs, `///` is usually easier to read.

## Documentation Attributes

Recognized documentation attributes are:

| Attribute | Use |
|---|---|
| `@summary` | Main one- or two-sentence description |
| `@remarks` | Longer notes, contracts, ownership, or behavior |
| `@returns` | Return value description |
| `@example` | Example text, usually a fenced Camp block |
| `@see` | Related symbol or topic |
| `@deprecated` | Deprecation message |
| `@overload` | Summary for an overload family in generated docs |
| `@category` | Category name for grouping a top-level declaration in generated docs |

If most declarations in a file belong to the same documentation category, write
`@category("Name");` as a standalone file metadata attribute near the top of the
file:

```camp
namespace Reports;

@category("I/O");

public class File
{
}

public class Directory
{
}
```

The semicolon matters: it makes the category a file default instead of attaching
the attribute to the next declaration. A declaration can still use its own
`@category(...)` when it belongs somewhere else.

Inside a doc comment, write the attribute as a command. For instance,
`@deprecated` gives tools a message to show at a use site. The function
is still available under its old name:

```camp
/// Writes one line.
/// @deprecated Use [printLine] for new code.
export void writeLineUtf8(const char[] text) { printLine(text); }

export void printLine(const char[] text) { Console.writeLine(text); }
```

## Child Targets

Remember `- step:` in the first example? It gave the parameter its own
summary. Putting `[step]` in the description of `advance` would instead
leave the text on the function and link to the parameter.

Child targets may name type parameters, receiver parameters, ordinary
parameters, fields, methods, enum values, interface members, and similar
source-visible children. If the child does not exist, the compiler reports an
error.

A child target can also carry a specific documentation attribute:

```camp
/// Describes parser states.
/// - BODY: @remarks The parser has accepted the header and is reading content.
export enum ParserState
{
	START,
	BODY,
	DONE
}
```

## Links And `symbolof`

Inside doc-comment text, brackets around a name create a documentation
link. Use backticks when the brackets should stay literal:

```camp
export struct Point { int x; }

/// Reads [Point.x] from [Point].
/// @remarks The text `[Point]` is literal.
export int read(Point p) => p.x;
```

The compiler resolves the symbol from the declaration you're documenting.
If it can't find the name, it tells you. Here is what our two links become:

```camp
export struct Point { int x; }

@summary("Reads %s from %s.", symbols: { symbolof(Point.x), symbolof(Point) })
@remarks("The text `[Point]` is literal.")
export int read(Point p) => p.x;
```

One `%s` for each link, in order. The brackets inside the backticks
stay put. `symbolof` is only for metadata arguments. You can't call it
at runtime.

## Examples In Documentation

Use `@example` when a declaration benefits from a small call-site sketch.
This one uses the very function we're documenting:

````camp
/// Doubles an integer.
/// @example
/// ```camp
/// int[] values = { 3, 5 };
/// int n = twice(values[0]);
/// ```
export int twice(int value) => value * 2;
````

The fence and the line breaks belong to the example. Here is how you'd
expect to write that metadata directly:

```camp
@summary("Doubles an integer.")
@example("```camp\nint[] values = { 3, 5 };\nint n = twice(values[0]);\n```")
export int twice(int value) => value * 2;
```

There's a wrinkle in the current compiler. Both declarations compile,
but the direct attribute preserves the two characters `\n` where the
comment produces an actual line break. Use the comment form for a
multiline example.

Here `n` is `6`. Inside the code block `[0]` is just an index. The compiler
doesn't try to look up a declaration called `0`. It doesn't run the example
for you either. If that answer matters, put it in a test.

## Target Availability With `requires`

`requires` looks a little like metadata. It also affects where a declaration
can be used. Here's a file of its own:

```camp
namespace Reports;

requires (STD_FILE);

public bool reportExists(string path) => FileSystem.exists(path);
```

The semicolon makes this a file-wide requirement. Leave it off to attach
the requirement to just the next declaration. A declaration can add another
requirement of its own. Both conditions have to hold.

Inside a function, query the facts with `configured`. Here's a separate
example that also works on a target without the file API:

```camp
bool reportExists(string path)
{
    if (configured(STD_FILE)) return FileSystem.exists(path);
    return false;
}
```

See [Chapter 10](10-names-imports-visibility-and-symbols.md) for choosing a
flag across a project and its dependencies.

## Testing Attributes

Camp tests are ordinary top-level functions marked with `@test`. A small test
usually reads like the code it is checking: set up a value, call the operation,
and use `assert(...)` for the condition that should hold.

Put the remaining examples together in one test file.

```camp
int add(int left, int right)
{
	return left + right;
}

@test
void addReturnsSum(thrown Assertion*)
{
	assert(add(2, 3) == 5);
}
```

The `thrown Assertion*` parameter is the runner's failure channel. You do not
write to it directly in ordinary tests; `assert(...)` and `fail(...)` use it
when a check fails. `assert(...)` also captures the source expression, file, and
line for the failure report, so the test can stay focused on the behavior:

```camp
bool canDivide(int value, int divisor) => divisor != 0;

@test
void divideRejectsZero(thrown Assertion*)
{
	if (canDivide(10, 0))
		fail("division by zero should be rejected");
}
```

The thrown slot may have an explicit parameter name when a function needs to
refer to it directly. Most tests do not need one.

Tests that allocate in an explicit-`within` context, which is common when
testing libraries, may ask the built-in runner for the default allocator:

```camp
@test
void bufferCreatesStorage(within allocator, thrown Assertion*)
{
	byte[] buffer = new byte[32] finally delete;
	assert(buffer.length == 32);
}
```

The allocator slot must appear before the thrown slot. It may use the implicit
form `within allocator`, or the explicit form `within Allocator* name` when the
project provides an accessible `Allocator` type. The runner supplies the same
default allocator representation used by `within(default)`.

For the standard interface-shaped `Allocator*`, the runner-supplied allocator
also tracks allocations made through that parameter. If a tracked allocation is
still live when the test returns, the test fails with a memory-leak result.

With that file listed in `app.campbuild`, run the tests with:

```sh
campc test app.campbuild
```

When a test needs a helper that is not part of the real program, mark the helper
with `@testonly`. Test-only helpers are useful for fixtures, sample values,
small adapters, and helper types that make tests clearer without becoming part
of the production module.

```camp
@testonly
internal int expectedSum()
{
	return 5;
}

@test
void addUsesExpectedValue(thrown Assertion*)
{
	assert(add(2, 3) == expectedSum());
}
```

Use `internal` when a test-only helper should be shared across test files in the
same project. If a whole helper type is marked `@testonly`, its body travels
with it, so its fields and methods are available to tests and absent from
ordinary builds.

Sometimes a test should remain visible even though it is not ready to run. Add
`@skip("reason")` above the test, and the runner will report it as skipped:

```camp
@skip("waiting on parser fix")
@test
void futureParserCase(thrown Assertion*)
{
	fail("not ready");
}
```

When a test checks the same behavior against several inputs, write the
repeated check once as a `@factorytest` function and call it with different
arguments from an ordinary `@test`. A `@factorytest` function is never run
automatically and never appears as a test of its own; it is only callable
from inside a running test, the same way an ordinary helper function is.

```camp
@test
void addCases(thrown Assertion*)
{
	checkAdd("onePlusTwo", 1, 2, 3);
	checkAdd("twoPlusFive", 2, 5, 7);
}

@factorytest
void checkAdd(@testname const char[] name, int left, int right, int expected, thrown Assertion*)
{
	assert(add(left, right) == expected);
}
```

Each call is reported as its own named result under the parent test, using
the `@testname` argument (`"onePlusTwo"`, `"twoPlusFive"`) to tell the cases
apart. If one call's `assert(...)` fails, the parent test still keeps going
and makes the remaining `checkAdd` calls; a factory-test failure does not
stop the rest of the parent test the way an ordinary assertion failure does.

Many projects keep tests beside the code they check. Running `campc test` on
that module builds a test version of the module, so those tests can exercise the
implementation directly. Larger projects can also use a separate test module
that references the production module as a shared library; that style tests the
same exported API a real consumer would use.

## Metadata Attributes And Generated Output

Documentation comments become metadata attributes before the compiler
writes the API. That's why either spelling of `advance` gives a tool the
same two parameter descriptions, even when the tool can't see the source.

Generated C headers currently describe the ABI, not API prose. Use Camp API
output or the original metadata when tools need documentation, summaries, child docs,
symbol links, or deprecation messages.

## Attribute Summary

| Attribute | Applies to | Short explanation |
|---|---|---|
| `@import("name")` | Extern declarations | Identifies a native provider |
| `@symbol("Name")` | Native declarations and supported members | Changes the native name |
| `@index` | Index-like parameters | Enables index-aware syntax and diagnostics, including from-end indexes where length is visible |
| `@range` | First parameter in an `index, count` pair | Enables range boundary syntax such as `start..end` for slice-like APIs |
| `@awaitwith` | One ordinary runtime parameter of a concrete async body | Selects the resumer used after `await` suspension |
| `@noawait` | Concrete async definitions with Camp bodies | Declares that the async body cannot suspend and may not contain `await` |
| `@getshadow` | Shadow-capable base methods | Marks the getter hook that returns attached shadow data |
| `@setshadow` | Shadow-capable base methods | Marks the setter hook that stores attached shadow data |
| Documentation attributes | Declarations and their children | See [Documentation Attributes](#documentation-attributes) |
| `@test` | Top-level test function | Discover and run the test |
| `@testonly` | Private or internal declaration | Include a helper in test builds |
| `@skip("reason")` | Test or factory test | Report a skipped case |
| `@factorytest` | Top-level function | Check a case when called from a test |
| `@testname` | One string or counted text parameter | Name each case |

## Where To Look Back

For the feature-specific attributes already introduced:

- `@symbol` belongs with native names and exported ABI design.
- `@index` and `@range` belong with arrays, slicing, and indexer-like APIs.
- `@awaitwith` and `@noawait` belong with async bodies and resumers.
- `requires` belongs with target-conditioned APIs and standard-library
  portability.
- `@test`, `@testonly`, `@skip`, `@factorytest`, and `@testname` belong with
  first-class test runs.
- `@getshadow` and `@setshadow` belong with shadow classes and native extension
  surfaces.

For documentation, the useful rule is simple: write comments for the source API
you want callers to understand, and let metadata carry that source API to tools.
