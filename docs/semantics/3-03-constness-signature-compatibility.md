<a id="constness-signature-compatibility"></a>

# 3. Constness and signature compatibility

This section explains which part of a type `const` and `volatile` qualify, how that affects reads, writes and copies, and how Camp compares signatures.

See [Parameter declarations][parameter-declarations] for the forms a parameter can take.

## Contents

- [3.1 Mutable and constant storage](#mutable-constant-storage)
  - [3.1.1 Where a qualifier applies](#qualifier-placement)
  - [3.1.2 Copying a qualified value](#qualifier-copies)
  - [3.1.3 Where top-level qualifiers are allowed](#qualifier-declarations)
  - [3.1.4 Callable storage](#qualified-callable-storage)
- [3.2 The `const` qualifier](#const-qualifier)
- [3.3 The `volatile` qualifier](#volatile-qualifier)
- [3.4 Constness through pointers and views](#constness-through-pointers-views)
- [3.5 Receiver constness](#receiver-constness)
- [3.6 Dependent constness with `constof`](#dependent-constness-constof)
- [3.7 Constness anchors](#constness-anchors)
- [3.8 Constness inside a function](#constness-inside-function)
- [3.9 Constness at a call site](#constness-at-call-site)
- [3.10 Return values and output parameters](#return-values-output-parameters)
- [3.11 Signature compatibility](#signature-compatibility)
- [3.12 Input and output variance](#input-output-variance)
- [3.13 Override compatibility](#override-compatibility)

<a id="mutable-constant-storage"></a>

## 3.1 Mutable and constant storage

A write needs mutable storage at the point of the write. Check the target of an assignment, compound assignment, prefix or postfix update. An update through a read-only receiver or pointer is an error even if another name could write the same storage.

For a [configured field][configuration-bound-operations], every reachable alternative must expose writable storage and accept the assigned value.

<a id="qualifier-placement"></a>

### 3.1.1 Where a qualifier applies

`const` and `volatile` qualify the type immediately to their left. At the start of a type, they qualify the type name to their right. A qualifier is **top-level** when it applies to the whole value being declared. Adding a pointer, view or optional around that type puts the qualifier one level further in.

| Type | What is qualified | What a write can change |
|---|---|---|
| `const int*` | The integer | The pointer can be replaced. The integer cannot be changed through it. |
| `int* const` | The pointer | The integer can be changed through the pointer. The pointer cannot be replaced. |
| `const int[]` | The elements | The view can be replaced. Its elements are read-only through this view. |
| `int[] const` | The view | The elements can change. The view, its `.elements` pointer and its `.length` cannot be replaced. |
| `const int?` | The payload | The optional can be replaced. A write to `.value` is an error. |

The table assumes otherwise writable storage. The same placement rules apply to `volatile`, which affects access to storage without making it read-only.

<a id="qualifier-copies"></a>

### 3.1.2 Copying a qualified value

A copy reads the original with its declared access. Top-level `const` and `volatile` do not carry over to the copy. The destination can have its own qualifiers. Qualifiers inside the type stay in place. Both [`auto`][local-type-inference-auto] and [generic inference][generic-call-inference] follow this rule.

```camp
export int main()
{
    int n = 3;
    int* const p = &n;
    *p = 5;
    int m = 7;
    auto q = p;
    q = &m;
    return *p + *q;
}
```

This returns `12`. The pointer `p` stays bound to `n`, so `*p = 5` changes `n`. The copy `q` has type `int*` and can be redirected to `m`.

**INVALID:** Changing the declaration to `const int* p = &n;` makes `*p = 5;` a write to a read-only integer.

<a id="qualifier-declarations"></a>

### 3.1.3 Where top-level qualifiers are allowed

A local, field or cast can have a top-level qualifier. An ordinary parameter, a result or a generic type argument cannot. An [`in` parameter][passing-inputs] is `const` at its top level without writing it. The restriction also covers parameters and results inside [callable types][callable-types] and explicitly typed lambda parameters. A [receiver](#receiver-constness) can still be `const this`.

**INVALID EXAMPLE:** The trailing `const` qualifies the entire parameter.

```camp
int first(int[] const items) => items[0];

export int main()
{
    int[] data = { 5, 6 };
    return first(data);
}
```

Changing the parameter to `const int[] items` makes the elements read-only and the program returns `5`. A generic argument follows the same distinction. For example, `const int*` is a pointer to a read-only integer and can be a type argument.

<a id="qualified-callable-storage"></a>

### 3.1.4 Callable storage

A qualifier before `fn`, `delegate`, `once` or `async` applies to the callable itself. A qualifier after its parameter list has the same meaning. A constant callable can still be called.

```camp
int seven() => 7;

export int main()
{
    const fn int() first = seven;
    fn int() const second = first;
    return first() + second();
}
```

This returns `14`. Neither local can be reassigned. Both calls return an ordinary `int`.

**INVALID:** `newtype Handler: const fn int();` qualifies the callable in a [newtype declaration][callable-newtypes]. The declaration must name the unqualified callable, as in `newtype Handler: fn int();`. A local or field of that type can then be `const Handler`.

<a id="const-qualifier"></a>

## 3.2 The `const` qualifier

`const` restricts access through the qualified value. Reading is allowed. Assigning a new value or updating in place through that view is an error. A read-only view can refer to storage that another view can change.

```camp
export int main()
{
    int n = 3;
    const int* p = &n;
    n = 5;
    return *p;
}
```

This returns `5`. The write uses `n`. Reading through `p` observes the new value.

<a id="volatile-qualifier"></a>

## 3.3 The `volatile` qualifier

`volatile` qualifies access to storage. Reading that storage to initialize a separate variable does not make the new variable volatile.

```camp
export int main()
{
    volatile int sample = 3;
    auto snapshot = sample;
    sample = 5;
    return snapshot;
}
```

This returns `3`. The initializer reads `sample` once. Changing `sample` later leaves the copy in `snapshot` unchanged.

A pointer to volatile storage must preserve that qualification when passed on. Adding `volatile` or `const` is implicit when the rest of a conversion is valid. Removing either through a typed pointer conversion or recovery from `void*` or `fn*` requires [`unsafe`][unsafe-conversions].

**INVALID EXAMPLE:** The initializer discards the pointee’s `volatile` qualification.

```camp
void inspect(volatile int* p)
{
    int* q = p;
}

export int main() => 0;
```

Declare `q` as `volatile int*` to preserve the access contract. [Scalar erasure][raw-carriers] through `nint`, `nuint` or `untyped` loses the qualifiers at erasure, so recovery has no additional qualifier check. For guarantees about indivisible operations, see [atomic operations][atomic-operations].

<a id="constness-through-pointers-views"></a>

## 3.4 Constness through pointers and views

Check the particular level being written. A mutable field of type `const int*` can receive a new pointer. It cannot be used to write an integer through that pointer. Conversely, reading an ordinary pointer field through a read-only receiver restricts replacement of the field. It does not add `const` to the pointed-to integer.

In `int* const*`, the inner pointer is read-only through the outer one. Copying the outer pointer keeps that restriction.

**INVALID EXAMPLE:** The conversion would let the function replace the protected inner pointer through `*p`.

```camp
int read(int* const* source)
{
    int** p = source;
    return **p;
}

export int main() => 0;
```

Declaring `p` as `int* const*` keeps the restriction and allows the read. The same rule protects the view in `int[] const*`. Converting it to `int[]*` requires [`unsafe`][unsafe-conversions].

A `const int[]` view permits reads. Its elements cannot be assigned, updated or used as mutable outputs. Neither can the fields and fixed arrays of an element, whether it is reached through such a view or by indexing a pointer to `const`: a method called on the element needs `const this`, and the address of any of them is a pointer to `const`. Slices and inferred copies preserve this restriction. In `const int*[]` the elements are replaceable pointers to read-only integers.

```camp
export int main()
{
    int[] items = { 2, 3 };
    int[] const fixedView = items;
    fixedView[0] = 7;
    auto copy = fixedView;
    copy = copy[1..];
    return items[0] + (int)fixedView.length + (int)copy.length;
}
```

This returns `10`. The element write changes `items[0]` to `7`. The [view][array-views] named `fixedView` still has length `2`. Only its copy now refers to a one-element slice.

**INVALID:** Replacing the element write with `fixedView.length = 1;` changes the protected view itself. Reassigning `fixedView` or `fixedView.elements` fails for the same reason.

<a id="receiver-constness"></a>

## 3.5 Receiver constness

A mutable method needs a mutable receiver. A method with `const this` accepts either view and sees the receiver’s fields as read-only. A [getter][getter-setter-recognition] with no written receiver has that contract even in method syntax.

**INVALID EXAMPLE:** The method writes a field through `const this`.

```camp
struct Box
{
    int value;
    void set(const this) { this.value = 2; }
}

export int main() => 0;
```

Write `set(this)` for a method that requires a writable receiver. The same access rules apply to the typed view of [shadow fields][shadow-storage-base-hooks] even when the raw storage hook has no const qualifier.

<a id="dependent-constness-constof"></a>

## 3.6 Dependent constness with `constof`

A function can read through a pointer without giving up the caller’s ability to write through the result. With dependent constness, the caller’s argument determines whether the result allows writes.

Camp infers this relationship for [scoped pointers and array views](#return-values-output-parameters) whether the function returns the value or supplies it through `out`.

```camp
scoped(source) int* first(const int* source) => source;

export int main()
{
    int n = 1;
    int* p = first(&n);
    *p = 7;
    return n;
}
```

This returns `7`. [`scoped(source)`][lifetime-anchors] ties the returned pointer to `source`. It also implies `constof(source)` on the pointed-to integer here. Passing `&n` gives the caller a writable pointer. Passing a pointer to a read-only integer gives a [read-only result](#constness-at-call-site).

Write `constof` when the dependency would otherwise be missing, for example on a [dependent input](#constness-at-call-site) or a result without `scoped`.

<a id="constness-anchors"></a>

## 3.7 Constness anchors

An *anchor* is an input named in the dependency. Bind a nonempty list within the current signature. Every name must resolve, each anchor can occur only once and each must be declared const. Use an ordinary input with one unambiguous ordinary const position or an available const receiver. Outputs, compiler-supplied parameters and inputs whose own qualification is dependent cannot be anchors.

An implicit getter receiver counts as `const this`. A `delegate`, `once` or `async` signature must declare its own `const this` to use `constof(this)`. Nested signatures have their own scopes. A lambda can name its parameters here, never an outer variable that it captures.

The following getter uses the receiver as its anchor. It returns the pointer stored in the buffer.

```camp
struct Buffer
{
    int* data;
    constof(this) int* getData(const this) => this.data;
}

export int main()
{
    int n = 1;
    Buffer b = { &n };
    int* p = b.Data;
    *p = 7;
    return n;
}
```

This returns `7`. The mutable receiver `b` lets the caller write through `p`. Reading the field `data` through a `const Buffer*` would still give an `int*`. The getter’s explicit `constof(this)` makes `Data` give a `const int*` through that same receiver.

**INVALID:** Replacing `constof(this)` with `constof(source)` names an input that `getData` does not declare.

<a id="constness-inside-function"></a>

## 3.8 Constness inside a function

Treat the const input and any dependent view as read-only inside the function. This holds even when all current callers pass mutable storage. The body must work for every permitted caller.

Check each return path and each assignment to a dependent `out` parameter separately. The value must provide writable access or derive its read-only access from the promised inputs. Following a receiver to an independently read-only field does not prove that the receiver controls that field’s constness.

<a id="constness-at-call-site"></a>

## 3.9 Constness at a call site

Determine the anchor arguments’ access **before** converting them to the declared parameter types. For several anchors, every one must be known writable to obtain a writable result.

| Access at the call | Dependent input accepts | Dependent result provides |
|---|---|---|
| All anchors writable | Writable access | Writable access |
| Any anchor read-only or unknown | Either view | Read-only access |

Use the argument’s static pointer or element qualification, including for a field, parameter or call result. Bare `null` and `default` contribute no const restriction. A typed null uses its static type. An omitted argument contributes its default expression’s own qualification. Still check ordinary conversions.

**INVALID EXAMPLE:** A read-only argument gives a read-only result that cannot initialize `int*`.

```camp
scoped(source) int* first(const int* source) => source;

void use(const int* x)
{
    int* p = first(x);
}

export int main() => 0;
```

Declaring `p` as `const int*` makes the call valid. The inferred dependency on `source` preserves the read-only access supplied by `x`.

Apply this test after [overload selection][overload-selectors], including at setters, indexers, lambdas, calls through interfaces and asynchronous calls. A bound method preserves the receiver’s access through copies. A known read-only or unknown context restricts dependent outputs. Remaining argument dependencies are resolved when invoked.

A [partially applied call][partial-application-postpone] that saves a read-only dependent input can require at least one of its remaining anchors to be read-only. Check each such requirement. A saved read-only anchor already satisfies its group. Copying the callable or extracting its call pointer must preserve these conditions. A target callable can accept the conversion only if its own conditions guarantee them.

<a id="return-values-output-parameters"></a>

## 3.10 Return values and output parameters

In a source declaration, `scoped` on a data pointer or array view infers constness on the immediate pointee or array element. Apply this rule separately to the return value and each `out` parameter, including in callable signatures. An explicit `const` or `constof` at that level takes precedence.

With `scoped(source)`, a single contributing input gives the same access as `constof(source)`. With several named inputs, the caller can write through the result only when every contributor allows writes. Bare `scoped` considers the receiver and the [pointer-bearing inputs covered by the lifetime rule][returned-values-output-parameters].

A writable-only input constrains lifetime alone. A record holding pointers may offer no single view of access. Give the result an explicit qualifier or name the particular lender. A function pointer contributes no context. A delegate, single-use or async callable can contribute one. Name the storage input alone when the result is independent of the context.

Inference leaves other pointer levels, records, fixed arrays, optional wrappers and callable values unchanged. Unannotated, `unscoped` and `escaped` results keep their declared access. For a getter returning the address of a stored pointer, a read-only receiver restricts writing the stored pointer, preserving the original pointee type.

The caller must supply a [writable destination][passing-outputs] for `out`. The inferred qualifier controls what the caller can change through the pointer or view stored there. The function can assign the output even when the caller receives read-only access.

```camp
struct Buffer
{
    int* data;

    void borrow(const this, out scoped(this) int* result)
    {
        result = this.data;
    }
}

export int main()
{
    int n = 1;
    Buffer b = { &n };
    int* p;
    b.borrow(out p);
    *p = 6;
    return n;
}
```

This returns `6`. Here `scoped(this)` implies `constof(this)` on the pointed-to integer. Because `b` is writable, the caller can assign through `*p`. A call through a `const Buffer*` receiver requires a destination that accepts a `const int*`.

Camp resolves all anchor inputs before checking any output destination, even an earlier one. A writable result can enter a read-only view. A read-only result cannot enter a writable one. The output destination never supplies the input’s access. For an [async call][awaiting-result], resolve these dependencies before typing the completion or the awaited result.

For storage conversions, writable access can satisfy any dependent promise. Dependent access can become ordinary const. Between dependencies, remap anchors through the actual arguments. Every source anchor must be covered by the destination. Ordinary const needs an explicit assertion to become dependent. Removing the dependency to obtain unconditional write access requires `unsafe`.

<a id="signature-compatibility"></a>

## 3.11 Signature compatibility

Compare what the target declaration requires with what the candidate implementation supplies. Match parameter modes, receiver, results, calling contract, [lifetimes][lifetime-relationships-at-calls] and [overload shape][overload-families]. Plain aliases stand for their targets. For conformance, ascription and overriding, a configured alias must match that same alias even if selection is already known.

Compare dependencies by corresponding parameter position. The receiver has a separate identity. Renaming or reordering the anchor list makes no difference. Equivalent inferred and written relations agree. Keep these relations in [published signatures][public-exported-surfaces] even when a native call erases them. Camp API headers spell the resolved qualifier for both returns and `out` parameters. An unqualified scoped result in a header promises writable access. Readers of the header do not repeat inference.

A method that implements an interface member or overrides a virtual method can promise its caller more about lifetimes than that declaration does, never less. Its result and each `out` value can depend on fewer of the inputs, or be `escaped`. They cannot depend on an input that the declaration leaves out. The method can keep a parameter only where the declaration says so. A [bare `scoped` result][lifetime-relationships-at-calls] depends on every input, so it does not satisfy a method that writes no lifetime, whose result covers only what the receiver holds.

**INVALID EXAMPLE:** A caller of `keep` reads its result as data that the receiver holds. `C.keep` hands back the argument.

```camp
interface I { int* keep(int* v); }
class C: I { scoped(v) int* keep(int* v): I => v; }

export int main() => 0;
```

After generic substitution apply the [annotation rules][annotated-storage-conversions] recursively. For a nonexpanding argument type `V`, `void<V>` matches `V` in input-reference, output, pointer and array positions. A `void<V>` result retains its distinction at every depth. Reading that call as `V` does not let a trailing output replace the result. An expandable annotation stays intact. An integer carrier retains its nominal identity in a signature.

<a id="input-output-variance"></a>

## 3.12 Input and output variance

A candidate must accept everything the target allows as input and produce everything the target promises as output.

| Target requirement | Compatible difference in the candidate |
|---|---|
| Dependent input | An ordinary const input accepts both views. |
| Ordinary const result | A dependent result sometimes gives the caller more access. |
| Two dependent positions being compared | Both must name the same set of corresponding anchors. |

The reverse changes impose an extra input requirement or lose a promised writable result. The subset rule for storing a value does not apply to callable matching. A `thrown` slot is separate from ordinary outputs.

Use this comparison for [callable conversions and ascriptions][callable-compatibility-ascription], target-typed lambdas, interface implementations and defaults, and accessors used as callables. When a view or optional is split, an anchor follows the data or payload pointer, never the count or presence flag.

<a id="override-compatibility"></a>

## 3.13 Override compatibility

A [virtual or abstract override][overrides] must match exactly. Preserve the written annotations, ordinary versus dependent qualifiers, corresponding anchors, overload membership, selector name and position, and preceding parameters. A difference allowed when assigning a callable can still make an override invalid. This keeps calls through the base declaration and the overriding declaration on the same contract.

<!-- references -->

[annotated-storage-conversions]: 2-03-conversions-casts.md#annotated-storage-conversions
[array-views]: 2-04-arrays-fixed-storage-slices.md#array-views
[atomic-operations]: 5-03-native-interoperability.md#atomic-operations
[awaiting-result]: 4-05-asynchronous-functions.md#awaiting-result
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[callable-newtypes]: 4-02-callables-lambdas-captures.md#callable-newtypes
[callable-types]: 4-02-callables-lambdas-captures.md#callable-types
[configuration-bound-operations]: 1-03-configuration-availability.md#configuration-bound-operations
[generic-call-inference]: 3-01-functions-parameters-calls.md#generic-call-inference
[getter-setter-recognition]: 3-02-members-methods-properties.md#getter-setter-recognition
[lifetime-anchors]: 3-04-lifetimes-escaping-values.md#lifetime-anchors
[lifetime-relationships-at-calls]: 3-04-lifetimes-escaping-values.md#lifetime-relationships-at-calls
[local-type-inference-auto]: 2-02-expressions-operators-inference.md#local-type-inference-auto
[overload-families]: 3-01-functions-parameters-calls.md#overload-families
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[overrides]: 3-05-structs-classes-inheritance.md#overrides
[parameter-declarations]: 3-01-functions-parameters-calls.md#parameter-declarations
[partial-application-postpone]: 4-02-callables-lambdas-captures.md#partial-application-postpone
[passing-inputs]: 3-01-functions-parameters-calls.md#passing-inputs
[passing-outputs]: 3-01-functions-parameters-calls.md#passing-outputs
[public-exported-surfaces]: 5-02-exported-apis-module-compatibility.md#public-exported-surfaces
[raw-carriers]: 2-03-conversions-casts.md#raw-carriers
[returned-values-output-parameters]: 3-04-lifetimes-escaping-values.md#returned-values-output-parameters
[shadow-storage-base-hooks]: 3-05-structs-classes-inheritance.md#shadow-storage-base-hooks
[unsafe-conversions]: 2-03-conversions-casts.md#unsafe-conversions

<!-- /references -->
