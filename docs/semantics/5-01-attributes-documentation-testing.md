<a id="attributes-documentation-testing"></a>

# 1. Attributes, documentation and testing

An attribute can describe a declaration, change how a caller may use it or determine whether it participates in a program. This section explains where attributes go, how documentation reaches the right declaration and how Camp discovers, runs and measures tests.

## Contents

- [1.1 Attribute syntax and placement](#attribute-syntax-placement)
- [1.2 Attribute arguments](#attribute-arguments)
- [1.3 Built-in attributes](#built-in-attributes)
- [1.4 Documentation comments](#documentation-comments)
  - [1.4.1 References and inline code](#documentation-code-references)
  - [1.4.2 Fenced code blocks](#documentation-code-blocks)
  - [1.4.3 Parameter targets](#documentation-parameter-targets)
- [1.5 Documentation targets and inheritance](#documentation-targets-inheritance)
- [1.6 Production and test declarations](#production-test-declarations)
- [1.7 Test functions](#test-functions)
- [1.8 Test-only declarations and requirements](#test-only-declarations-requirements)
- [1.9 Factory tests](#factory-tests)
- [1.10 Test names and skipped tests](#test-names-skipped-tests)
- [1.11 Test dependencies and visibility](#test-dependencies-visibility)
- [1.12 Test execution and failure propagation](#test-execution-failure-propagation)
- [1.13 Source coverage semantics](#source-coverage-semantics)

<a id="attribute-syntax-placement"></a>

## 1.1 Attribute syntax and placement

Write `@` followed by the attribute name before the declaration it describes. Several attributes can apply to one declaration. Put a parameter attribute on the parameter itself, before its type or modifier.

```camp
@category("Text")
public nuint remaining(const char[] this, @index nuint start)
{
    return this.length - start;
}
```

`@category` describes the extension function. [`@index`][index-aware-parameters] lets a caller supply a from-end index for `start`. Moving it to the function would lose the identification of the parameter.

A program can attach its own metadata to a declaration. Camp assigns no calling, storage or visibility rules to an author’s own metadata. An attribute name does not reserve the same word as a keyword. The meaning of each built-in attribute determines its allowed targets. In particular, a declaration written outside a type may still be a member. A static extension method cannot serve as a top-level test.

A semicolon immediately after an attribute gives it a different target. The [file default](#documentation-targets-inheritance) `@category("Text");` applies to the file. Without the semicolon, the attribute applies to the following declaration.

<a id="attribute-arguments"></a>

## 1.2 Attribute arguments

Write arguments in parentheses. Positional arguments supply values in order. A named argument has the form `name: value`. Omit the parentheses when the attribute needs no arguments. The attribute determines the number, names and permitted forms of its arguments. A requirement for a string literal is stricter than a requirement for a value of type `string`.

```camp
@summary("Adds two integers.")
@returns("The sum of a and b.")
public int sum(int a, int b) => a + b;
```

Both attributes take a positional string literal. The first describes `sum` and the second describes its result. Neither adds an argument to a call of `sum`.

```camp
@symbol("point_t")
public struct Point { int x; }

@summary("Reads %s of %s.", symbols: { symbolof(Point.x), symbolof(Point) })
public int read(Point p) => p.x;
```

Here `@summary` takes the text as a positional argument and a list of references as the named argument `symbols:`. Each `%s` refers to the next entry in that list. The first refers to the field `Point.x` and the second to its owner, `Point`. The documentation can link to both by source name even though `symbolof(Point)` resolves to the [effective native name][explicit-symbol-names] `point_t`.

`symbolof` is available only in metadata attribute arguments. It resolves a declaration, including a child declaration where the attribute admits one. Failure to resolve the reference is an error at the expression. It cannot supply a runtime value or a constant initializer.

**INVALID EXAMPLE:** The function body tries to evaluate a metadata reference.

```camp
string name() => symbolof(name);
```

Returning the literal `"name"` instead is valid. That string will remain the same if the function’s native symbol changes.

<a id="built-in-attributes"></a>

## 1.3 Built-in attributes

The following attributes affect how Camp interprets a declaration. Follow the link for the argument and placement rules.

| Attribute | Effect |
|---|---|
| [`@symbol`][explicit-symbol-names], [`@import`][external-declarations] | Choose an emitted name or identify the provider of an external declaration. |
| [`@index`][index-aware-parameters], [`@range`][range-aware-parameters] | Identify a parameter that accepts a from-end index or the start of a pair that accepts a range. |
| [`@getshadow` and `@setshadow`][shadow-storage-base-hooks] | Identify the hooks that retrieve and install a shadow attachment. |
| [`@awaitwith`][awaitwith-resumeasync], [`@noawait`][non-suspending-asynchronous-functions] | Identify a resumer or exclude suspension in an async body. |
| [Documentation attributes](#documentation-comments) | Describe a declaration, its children or an overload family and group related declarations. |
| [`@test`](#test-functions), [`@testonly`](#test-only-declarations-requirements), [`@factorytest`](#factory-tests) | Select a runner entry, test helper or callable child test. |
| [`@testname` and `@skip`](#test-names-skipped-tests) | Supply a child’s display name or suppress execution. |

Use [`requires`][declaration-requirements] to make a declaration conditional on configuration. Of the string-valued attributes, only `@symbol` accepts a [configuration-dependent string][configured-expression].

<a id="documentation-comments"></a>

## 1.4 Documentation comments

A series of `///` lines or a `/** … */` block documents the following declaration. It can precede the declaration’s attributes and `requires` clause. An intervening ordinary comment breaks the attachment.

Camp translates the comment into metadata attributes. Ordinary text becomes `@summary`. On a test function that summary also supplies the test description. A command at the start of a line begins a new attribute.

| Command | Describes |
|---|---|
| `@summary`, `@remarks` | A short description and further explanation |
| `@returns` | The result |
| `@example`, `@see` | An example or a related reference |
| `@deprecated` | Deprecation of this declaration |
| `@overload` | The whole overload family |
| `@category` | The declaration’s documentation group |

Camp removes the comment markers and leading block-comment stars. Ordinary lines in a paragraph join with spaces. A blank line separates paragraphs. Malformed commands, unknown documentation commands and unresolved links are errors at the offending text.

Each pair below shows two ways to document the same declaration. Use either form.

<a id="documentation-code-references"></a>

### 1.4.1 References and inline code

In prose, brackets around a name link to the declaration it identifies. Backticks keep the enclosed text literal.

```camp
export struct Point { int x; }

/// Reads [Point.x] from [Point].
/// @remarks The text `[Point]` is literal.
export int read(Point p) => p.x;
```

The summary has two links. The remarks have none. Written as [metadata attributes](#attribute-arguments), the same documentation looks like this.

```camp
export struct Point { int x; }

@summary("Reads %s from %s.", symbols: { symbolof(Point.x), symbolof(Point) })
@remarks("The text `[Point]` is literal.")
export int read(Point p) => p.x;
```

Each link contributes one `%s` to the text and one `symbolof` reference to that attribute’s `symbols:` list, in reading order. The first placeholder refers to the field `Point.x` and the second to the type `Point`. A literal percent sign becomes `%%` in the metadata text. The backticks and brackets in `@remarks` remain part of the text.

<a id="documentation-code-blocks"></a>

### 1.4.2 Fenced code blocks

Use a fenced block to keep the line breaks in an example.

```camp
/// Doubles an integer.
/// @example
/// ```camp
/// int[] values = { 3, 5 };
/// int n = twice(values[0]);
/// ```
export int twice(int value) => value * 2;
```

The entire block belongs to `@example`, including the opening fence, the language name and the closing fence. In a string literal, `\n` represents each line break.

```camp
@summary("Doubles an integer.")
@example("```camp\nint[] values = { 3, 5 };\nint n = twice(values[0]);\n```")
export int twice(int value) => value * 2;
```

The example sets `n` to `6`. The brackets in `values[0]` are part of the code. Camp does not look for a declaration named `0` or add an entry to `symbols:`. A line inside the fence that begins with `@` or `- name:` also remains code.

<a id="documentation-parameter-targets"></a>

### 1.4.3 Parameter targets

A line beginning with `- name:` selects the [child declaration](#documentation-targets-inheritance) that receives the documentation. Here each parameter gets its own summary.

```camp
/// Advances a counter.
/// - value: Starting value.
/// - step: Amount to add.
/// @returns The new value.
export int advance(int value, int step) => value + step;
```

In attribute form, put each parameter’s `@summary` directly on that parameter.

```camp
@summary("Advances a counter.")
@returns("The new value.")
export int advance(
    @summary("Starting value.") int value,
    @summary("Amount to add.") int step) => value + step;
```

The function `advance` owns the summary “Advances a counter.” and the `@returns` text. The summary “Starting value.” belongs to `value` and “Amount to add.” belongs to `step`. Writing `[step]` in the function summary would link to the parameter while leaving that summary on the function.

<a id="documentation-targets-inheritance"></a>

## 1.5 Documentation targets and inheritance

A line beginning with `- name:` documents a child of the declaration. It can name a parameter, the receiver `this`, a type parameter, a field, a method or an enum value. Resolve it on that declaration even if another name is visible in the surrounding scope.

**INVALID EXAMPLE:** `square` has no parameter named `extra`.

```camp
/// - extra: Value to square.
public int square(int n) => n * n;
```

Changing `extra` to `n` attaches the text to the parameter. Documentation follows the source declaration into each [published view][metadata-identity-source-representation] that includes it. Generated helpers do not acquire independent copies of the documentation.

A single declaration can supply `@overload` text for its whole [overload family][overload-families]. The text stays attached to the declaration that supplied it. If several declarations supply it, Camp warns at each occurrence.

For `@category`, supply one string literal. A file may set one default after its namespace, imports and other prelude declarations, before aliases or ordinary declarations. A second or late file default is an error.

```camp
@category("Geometry");

@category("Coordinates")
public struct Point { int x; }

public int horizontal(Point this) => this.x;
public int origin() => 0;
```

`Point` and its extension `horizontal` belong to Coordinates. `origin` belongs to Geometry. Camp determines the category of a top-level declaration in this order.

1. Use its own explicit category if present.
2. For a `this` extension or a static extension declared outside its type, use the extended type’s effective category, including a default from the type’s file.
3. Otherwise use the default of the declaration’s own file, if any.

Nested declarations, including members of a static class, do not inherit a file category. An explicit category on a nested declaration, including a field, parameter or enum value, produces a warning.

<a id="production-test-declarations"></a>

## 1.6 Production and test declarations

A test module includes its production declarations and the test code selected for that module. A production module excludes tests, factories, test-only helpers and declarations they own. The distinction applies even when the declarations share a source file. Merely placing a file in a directory of tests does not add it to the module.

Participation and [visibility][file-module-public-visibility] answer different questions. A file-local helper remains file-local when tests run. An export cannot make a test helper available to production code.

The implementation supplies [`TEST_MODULE`][configuration-flags] for modules participating in tests, including a test module measuring coverage. A separately instrumented production library remains a production module. Defining a user flag cannot turn it into a test module.

Production lookup, API declarations, metadata and native code exclude test-only declarations and their generated members, wrappers, runners and coverage machinery. A test view can describe the selected tests and factories. Neither view changes a production declaration’s access level. In an executable under test the runner supplies the [entry point][entry-during-tests]. The production `main` remains callable under its usual visibility and signature rules.

<a id="test-functions"></a>

## 1.7 Test functions

`@test` marks a function for independent discovery. It takes no arguments. The function must be top-level and have no visibility modifier. It may belong to a namespace. Combining `@test` with `@testonly` or `@factorytest` is an error. Methods, constructors, destructors, accessors, local functions and lambdas cannot be tests.

With the standard library, a test can report failure through `Assertion*`.

```camp
int twice(int n) => n * 2;

/// Checks doubling at zero.
@test
void doubleZero(thrown Assertion*)
{
    assert(twice(0) == 0);
}
```

The test passes. Only the runner may invoke `doubleZero`. Calling a test explicitly, taking its address or converting it to a callable value is an error in every mode. Put reusable work in a helper or [factory](#factory-tests).

A runnable test has a synchronous, non-generic, non-iterator `void` body. It cannot be `extern`. It takes no ordinary arguments. It has one final [`thrown`][error-channels-thrown] pointer, optionally preceded by `within Allocator* allocator` or the shorthand `within allocator`.

The name `Assertion` is incidental. The pointed-to type must have the following instance fields. The runner uses the declared pointer type.

| Field | Type |
|---|---|
| `message` | `string` or `escaped string` |
| `sourcefile` | `string` or `escaped string` |
| `sourceline` | `uint` |

```camp
struct Failure
{
    string message;
    string sourcefile;
    uint sourceline;
}

@test
void succeeds(thrown Failure*) {}
```

This test returns without reporting a failure. Compare a test that asks the runner for an ordinary input.

```camp
@test
void needsInput(int n, thrown Assertion*) {}

@test
void ready(thrown Assertion*) {}
```

Both declarations compile. Discovery marks `needsInput` invalid and the runner still runs `ready`. A placement error has a different effect.

**INVALID EXAMPLE:** A test declares a visibility modifier.

```camp
@test
public void check(thrown Assertion*) {}
```

Removing `public` makes this a runnable test. A placement or attribute error prevents compilation even when discovery would otherwise skip the test.

<a id="test-only-declarations-requirements"></a>

## 1.8 Test-only declarations and requirements

`@testonly` takes no arguments. It admits a file-local or `internal` top-level declaration to test code without registering a test. It can mark a function, variable, inline constant, alias, class, struct, interface, enum or newtype, including a callable newtype. It covers all members and generated declarations of that declaration.

```camp
@testonly
internal struct Fixture { int expected; }

@test
void readsFixture(thrown Assertion*)
{
    Fixture sample = { 3 };
    assert(sample.expected == 3);
}
```

The test can read `expected`. Neither the field nor its owner exists in the production view. Applying `@testonly` to a nested declaration, parameter, namespace, import, export projection, statement or `public` or `export` declaration is an error.

[`requires (TEST_MODULE)`][declaration-requirements] expresses availability through the ordinary proof rules. It does not register a test or impose the placement and visibility restrictions of `@testonly`. For example, a type used in production can guard one member.

```camp
struct Sample
{
    int value;
    requires (TEST_MODULE) int expected;
}
```

`value` participates in both modes. `expected` participates only in the test module. A production API excludes conditions that cannot hold with `TEST_MODULE` false. A disjunction that another flag can satisfy can still appear in a [portable API][configuration-dependent-apis].

<a id="factory-tests"></a>

## 1.9 Factory tests

A `@factorytest` function records a child result each time a test invokes it. The runner discovers the declaration separately and never starts it on its own. The attribute takes no arguments and has the same top-level placement and visibility restrictions as `@test`. The two attributes cannot appear together.

The [runner signature](#test-functions) admits ordinary parameters on a factory. They go first, then the optional single `within` parameter, then the required `thrown` pointer. A factory uses ordinary [allocator binding][allocator-arguments]. The parent’s presence alone does not supply an unrelated allocator. An otherwise legal function with an unsupported factory signature has an invalid discovery record. The runner does not schedule a factory as an independent test.

```camp
@factorytest
void positive(@testname string label, int n, thrown Assertion*)
{
    assert(n > 0);
}

@test
void signs(thrown Assertion*)
{
    positive("sample", 0);
    positive("sample", 1);
}
```

The first child fails. The second still runs and passes. The parent fails because one child failed. The [names](#test-names-skipped-tests) are `sample.1` and `sample.2`.

A factory behaves as if a wrapper received its arguments and checked whether to run the body. When the body runs, its ordinary cleanup finishes before the wrapper reports the outcome. The `thrown` parameter remains part of the signature. The wrapper handles an assertion delivered there and records a failed child, so the parent can continue. The same checks apply to indirect calls.

Test code can call a factory directly, from a helper or lambda, or through a function pointer or delegate. It can also pass the factory to another function. The active top-level test remains the parent through these calls. Having no syntactically enclosing test is valid. The [runtime rules](#test-execution-failure-propagation) apply when the call actually executes.

<a id="test-names-skipped-tests"></a>

## 1.10 Test names and skipped tests

A top-level test’s identity uses its qualified source name. Discovery retains the description, source location, skip information and runner eligibility separately.

A factory’s visible function name supplies the base child name unless `@testname` marks one ordinary `string` or `const char[]` parameter. In that case its argument value supplies the name. The parameter still behaves like an ordinary parameter. For a `const char[]` name the call passes both the pointer and the count. Discovery identifies a single parameter by its source name. The generated [length component][native-argument-order] is never a second naming parameter. The attribute takes no arguments. A second marked parameter or use on any other target is an error.

**INVALID EXAMPLE:** The factory uses an integer as a child name.

```camp
@factorytest
void child(@testname int index, thrown Assertion*) {}
```

Making `index` a `string` lets the caller supply the display name. A call still supplies that argument in the ordinary way.

Within one parent, a name used once has no suffix. If another call supplies the same base name, number **every** occurrence from `.1` in call order, including the first. The runtime retains the full name independently of the argument’s storage. It cannot truncate names for comparison or filtering.

Selecting a child runs its parent. A selection can match the base name or the prospective one-based name, even `.1` before a second call exists. Filtered attempts count toward the ordinal. They evaluate arguments but run no body and contribute no ordinary child result.

`@skip` applies only to a test or factory. It accepts an optional reason as one unnamed string literal. The reason accompanies discovery and the skipped result. A skipped parent never starts. A skipped factory still evaluates each call’s arguments and records each selected invocation as a skipped child.

```camp
@factorytest
@skip("Waiting for the device")
void send(int value, thrown Assertion*) { assert(false); }

@test
void prepare(thrown Assertion*)
{
    int count = 0;
    send(++count);
    assert(count == 1);
}
```

`prepare` passes and `send` is skipped. The increment happens before the skip decision. Put work that must run only for a selected, active child inside its body.

<a id="test-dependencies-visibility"></a>

## 1.11 Test dependencies and visibility

Tests and helpers may depend on production code and other available test code within their ordinary visibility limits. A production declaration must never depend on a test-only declaration, even in a test build. Check the declarations that references and calls actually select. This includes dependencies in types, callable signatures, defaults, error slots and attributes.

**INVALID EXAMPLE:** The production function `start` calls a test-only helper.

```camp
@testonly int seed() => 3;
int start() => seed();
```

Marking `start` with `@testonly` makes the dependency valid. Alternatively, a helper that production code needs can itself participate in production.

An in-module test may use the same file-local declarations as other code in its file. A runner’s access to private entry points gives no additional rights to Camp code. A separate test module sees the production library through its ordinary [exported API][public-exported-surfaces], even during coverage measurement.

<a id="test-execution-failure-propagation"></a>

## 1.12 Test execution and failure propagation

Only selected, runnable top-level tests begin execution. A skip takes precedence over an invalid runner signature. Neither case runs the body. An unsupported runner signature gives an invalid result, distinct from a failed assertion and from a failure of the test infrastructure. An observed runtime error outside the assertion channel must be reported separately from an assertion failure.

On normal return a test passes if it has no failure of its own and every child passed or was skipped. A non-null error pointer supplies the failure message, file and line. An unhandled assertion in the parent ends its body with ordinary cleanup and preserves earlier children.

A factory call evaluates each argument once before the decision to run, skip, filter or reject the call. The ordinary [argument evaluation rules][argument-evaluation] leave the order of those evaluations unspecified.

| Situation | Effect |
|---|---|
| The factory returns normally. | Record a passing child and return to the caller. |
| The factory reports an assertion through its failure slot. | Record a failed child. The assertion does not propagate to the caller. Later calls and parent cleanup still run. |
| No top-level test is active. | Report infrastructure misuse and suppress the body. |
| Another factory is active under this parent. | Record both attempts as invalid. The nested body never starts. The interrupted body exits with ordinary cleanup. Catching the nested call’s assertion channel cannot resume it. |

A failed or invalid child prevents the parent from passing. Failure to record or close a child cannot silently turn it into a pass. Ordinary [lifetimes][lifetimes-escaping-values], error handling and cleanup apply inside a running factory.

```camp
@factorytest
void inner(thrown Assertion*) { assert(false); }

@factorytest
void outer(thrown Assertion*)
{
    inner();
    assert(false);
}

@test
void parent(thrown Assertion*) { outer(); }
```

This program compiles. Calling `inner` records two invalid children, `outer` and `inner`. Neither assertion runs. The parent fails.

With a tracked allocator, the parent’s leak check occurs at parent completion. A factory with no allocator parameter or one using the parent’s active allocator gets no separate tracker. The parent can release a child’s allocation before the check. An outstanding tracked allocation counts against the parent when leak checks are enabled. Allocations outside that allocator are outside its accounting.

**Rationale (non-normative).** Why detect nesting at execution? The same helper can invoke a factory through a callable value for either a parent or a child. Only the latter call interrupts an active factory.

<a id="source-coverage-semantics"></a>

## 1.13 Source coverage semantics

Coverage measures entry to production functions and execution of Camp source lines in the selected subject. In-module coverage defaults to the module’s own production code. A separate test module defaults to its single shared dependency after excluding test support libraries. If there is no unique such dependency, the subject must be selected explicitly. A selection can name the module itself or shared subjects.

A positive count means the location ran. Zero means an executable location did not run. A line without a counter makes neither claim. Several expressions on one line need not have separate counts. Executing a line alone cannot show that every branch ran.

In [`doubleZero`](#test-functions), the call counts toward `twice`. The assertion and the test function itself do not count. The same applies to production work reached from a factory. Exclude test helpers, generated wrappers, harness code, unselected dependencies and generated operations with no source location of their own. Attribute work to the originating expression or statement, including a hole or its enclosing interpolation.

Associate each counter with its source location before lowering loses that information. A generated call, branch or cleanup path does not by itself add another executable source line. Instrumentation must preserve evaluation order and count, short-circuiting, constness, lifetimes, cleanup, allocator context and error flow. It cannot introduce user-visible allocations or thrown errors.

<!-- references -->

[allocator-arguments]: 3-01-functions-parameters-calls.md#allocator-arguments
[argument-evaluation]: 3-01-functions-parameters-calls.md#argument-evaluation
[awaitwith-resumeasync]: 4-05-asynchronous-functions.md#awaitwith-resumeasync
[configuration-dependent-apis]: 5-02-exported-apis-module-compatibility.md#configuration-dependent-apis
[configuration-flags]: 1-03-configuration-availability.md#configuration-flags
[configured-expression]: 1-03-configuration-availability.md#configured-expression
[declaration-requirements]: 1-03-configuration-availability.md#declaration-requirements
[entry-during-tests]: 1-01-source-files-program-structure.md#entry-during-tests
[error-channels-thrown]: 3-07-errors-cleanup.md#error-channels-thrown
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[external-declarations]: 5-03-native-interoperability.md#external-declarations
[file-module-public-visibility]: 1-02-names-namespaces-visibility.md#file-module-public-visibility
[index-aware-parameters]: 3-02-members-methods-properties.md#index-aware-parameters
[lifetimes-escaping-values]: 3-04-lifetimes-escaping-values.md#lifetimes-escaping-values
[metadata-identity-source-representation]: 5-02-exported-apis-module-compatibility.md#metadata-identity-source-representation
[native-argument-order]: 5-03-native-interoperability.md#native-argument-order
[non-suspending-asynchronous-functions]: 4-05-asynchronous-functions.md#non-suspending-asynchronous-functions
[overload-families]: 3-01-functions-parameters-calls.md#overload-families
[public-exported-surfaces]: 5-02-exported-apis-module-compatibility.md#public-exported-surfaces
[range-aware-parameters]: 3-02-members-methods-properties.md#range-aware-parameters
[shadow-storage-base-hooks]: 3-05-structs-classes-inheritance.md#shadow-storage-base-hooks

<!-- /references -->
