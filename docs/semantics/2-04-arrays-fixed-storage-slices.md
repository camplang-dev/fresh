<a id="arrays-fixed-storage-slices"></a>

# 4. Arrays, fixed storage and slices

This section explains when an array operation creates storage, shares elements or replaces a view. It covers fixed arrays, initialization, indexing, slicing and storage lifetime.

See [Storage lifetime](#storage-lifetime) and [Pointers and indirection][pointers-indirection].

## Contents

- [4.1 Array views](#array-views)
- [4.2 Elements and length](#elements-length)
- [4.3 Fixed arrays](#fixed-arrays)
- [4.4 Array literals](#array-literals)
- [4.5 Array and aggregate initializer selection](#array-aggregate-initializer-selection)
- [4.6 Array initialization](#array-initialization)
  - [4.6.1 Extents and evaluation order](#array-extents-order)
  - [4.6.2 Fixed fields, static storage and text](#array-inline-initialization)
- [4.7 Uninitialized storage](#uninitialized-storage)
- [4.8 Assignment to arrays and views](#assignment-arrays-views)
- [4.9 Indexing](#indexing)
- [4.10 From-end indexes](#from-end-indexes)
- [4.11 Ranges and slicing](#ranges-slicing)
- [4.12 Opaque arrays](#opaque-arrays)
- [4.13 Arrays of erased values](#arrays-erased-values)
- [4.14 Array equality](#array-equality)
- [4.15 Storage lifetime](#storage-lifetime)

<a id="array-views"></a>

## 4.1 Array views

An array view describes a sequence of elements in storage. Write `int[]` for a view of integers. The view carries an address and a count. Declaring a view alone neither allocates storage nor gives it ownership of any elements.

```camp
export int main()
{
    int[] a = { 1, 2 };
    int[] b = a;
    a = default;
    return b[1] + (int)a.length;
}
```

This returns `2`. The copy `b` keeps its own address and count. Assigning `default` to `a` sets its pointer to null and its length to zero. It leaves both elements accessible through `b`.

A view cannot take `null` directly. A [conversion from a null primitive string][expanded-value-conversions] can produce a default view because the conversion supplies both components.

<a id="elements-length"></a>

## 4.2 Elements and length

For element type `T`, the first component of `T[]` is `.elements`, a `T*`. The second is `.length`, a `nuint` count of elements, even when each element takes several bytes. A literal without a specified capacity has one element per item. A fixed declaration or allocation keeps its stated length even when given fewer items.

```camp
export int main()
{
    int[] a = { 1, 2 };
    int[] b = a;
    b.length = 1;
    return (int)(a.length + b.length);
}
```

This returns `3`. Changing the count in `b` leaves `a.length` equal to `2`. Writing an element visible through both views changes the shared storage. Changing either component through a pointer to a writable view changes the designated view itself.

With `int[] const` the view and both components are read-only, but `a[i]` and `a.elements[i]` still designate writable integers. With `const int[]` the view can be replaced, but its elements are read-only through either spelling. See [constness through pointers and views][constness-through-pointers-views].

Accessing a slice’s components directly gives the same offset pointer and count as first storing the slice in a local. To obtain a pointer to elements use `.elements`. [Taking the address of the view][pointers-indirection] gives access to the two component locations.

<a id="fixed-arrays"></a>

## 4.3 Fixed arrays

A declaration such as `fixed int[3] a` reserves space for the elements themselves. Its extent is an integer constant. It can be a folded expression, enum member, named constant or target-dependent constant. The extent must be positive except for a zero-length final instance field of a struct. That field contributes alignment but no element bytes.

A fixed array has one storage identity. It supports `.elements` and `.length` without introducing expanded bindings in the enclosing scope. Use `fixed` on the declaration. A bare sized type expression does not allocate an array. To pass the elements use a matching view or a pointer to the storage. A direct fixed array is not a by-value parameter, output or result.

```camp
export int main()
{
    fixed int[2] a = { 2, 3 };
    int[2]* p = &a;
    return (*p)[1];
}
```

This returns `3`. The pointer designates the whole fixed array. Dereference it before applying fixed-array indexing, slicing or conversion to a view.

**INVALID EXAMPLE:** A fixed array cannot be copied by value.

```camp
export int main()
{
    fixed int[2] a = { 1, 2 };
    fixed int[2] b = a;
    return b[0];
}
```

Writing `fixed int[2] b = { a[0], a[1] };` initializes each element in place and gives `1`. If the intent is to share elements, initialize a view instead.

```camp
export int main()
{
    fixed int[2] a = { 1, 2 };
    int[] b = a;
    b[0] = 4;
    return a[0];
}
```

This returns `4`. The view points into `a`.

<a id="array-literals"></a>

## 4.4 Array literals

Write the items between braces. Square brackets specify types, extents, indices, slices and indexed initializer targets. A bracketed list used as an expression is an error over the whole literal, even when empty or nested.

A known element type applies to each item independently. Check conversions, literal ranges, enum names, defaults, constness and lifetimes at the item. Without a target, infer the [best common type][best-common-type] of the positional items. An empty list, a list of untyped values or a list with named items needs a target. A typed sibling can supply one, even through parentheses or conditional arms.

```camp
export int main()
{
    auto rows = { { 1, 2 }, { 3 } };
    return rows[0][1] + rows[1][0];
}
```

This returns `5`. Each inner list supplies a pointer to its own integer storage. The inferred outer type is `int*[]`. The first row has two elements and the second has one. The pointers carry no row lengths. Incompatible pointer types fail inference.

**INVALID EXAMPLE:** Array literals require braces.

```camp
export int main()
{
    auto a = [1, 2];
    return a[1];
}
```

Changing the initializer to `{ 1, 2 }` makes this an `int[]`. The brackets in `a[1]` still select the second element, and the program returns `2`.

An inferable list can supply an array type for [generic inference][generic-inference] or an [overload selector][overload-selectors]. Camp does not try the aggregate types of successive overloads to give a target-only list a selector type. Once another selector chooses the declaration, the other parameters can supply their own targets.

<a id="array-aggregate-initializer-selection"></a>

## 4.5 Array and aggregate initializer selection

In statement position braces delimit a block. After object construction they can supply a [trailing initializer][trailing-initializers]. For a list in expression position use the first applicable rule. An error in the selected interpretation does not trigger a second attempt.

1. Recognize the [uninitialized marker](#uninitialized-storage) before looking for elements or fields.
2. Direct initialization of a fixed array, `new` array or `stackalloc` array takes the element type and capacity from that storage.
3. An independently known [aggregate target][aggregate-initializers], including one supplied through a pointer or cast, selects fields. Positional items follow declaration order. Named items select members. For a view, named `.elements` and `.length` initialize its components, while positional items initialize elements.
4. A view target supplies the element type. A pointer to an eligible element type supplies scoped element storage with no hidden count or heap allocation. An empty list for a pointer has no usable element and no guaranteed non-null address. A raw `void*` cannot supply an element type.
5. With no target, require a nonempty positional list with an inferable element type.

```camp
struct Point { int x; int y; }

export int main()
{
    Point* p = { 1, 2 };
    Point[] a = { { 3, 4 }, { 5, 6 } };
    return p.x + a[1].y;
}
```

This returns `7`. The first list initializes one pointed-to `Point`. In the second declaration each inner list initializes a `Point` because the view supplies that element type. Use `a.elements` for a pointer to the start of the sequence.

When a struct is still target-selected, every reachable layout must support each named field and its value. Apply defaults to omitted fields in the selected layout. Narrow the choice before using positional fields.

Report an untargeted empty or named list at the list. A failed item needs its own diagnostic without a second inference error caused by the same failure. For an invalid bracket literal, resume at the closing bracket so later independent errors are still visible.

<a id="array-initialization"></a>

## 4.6 Array initialization

Fresh fixed or allocated storage starts with each element at its default, unless the [uninitialized marker](#uninitialized-storage) applies. An omitted initializer and `{}` make the same request. A list fills a prefix, leaving the remainder at its default. An empty literal for a view instead supplies zero elements.

```camp
export int main()
{
    fixed int[4] a = { 5, 6 };
    return a[2] + (int)a.length;
}
```

This returns `4`. The last two elements are zero and the length is still four.

Numbers start at zero, Booleans at false and pointers at null. Eligible aggregates and complete stored values receive their required defaults recursively, including inline arrays. Defaulting does not call a user constructor or override requirements for construction, virtual state, layout or element eligibility. It cannot assume the layout of opaque external storage.

<a id="array-extents-order"></a>

### 4.6.1 Extents and evaluation order

On each execution, evaluate the extent once and obtain storage once. When storage is available, establish the defaults before applying items once each in source order. Static data, individual stores and a bulk fill are all permitted. An implementation can omit unobservable preliminary writes. A later fill must never overwrite explicit values. An allocation returning a null element pointer performs no fill or initializer writes.

An allocation with listed items requires a compile-time integer extent under the fixed-array rules. Constant calculations retain their normal type and overflow checks. An unrepresentable constant byte size is an error. Diagnose a list exceeding capacity at its first excess item. Ordinary dynamic allocation provides no automatic runtime check for overflow of the byte count.

**INVALID EXAMPLE:** An allocation with a listed item requires a constant extent.

```camp
export int main()
{
    int n = 3;
    int[] a = stackalloc int[n] { 1 };
    return (int)a.length + a[2];
}
```

Changing the extent to `3` makes the program return `3`. An empty list also permits the original runtime extent.

```camp
export int main()
{
    int n = 3;
    int[] a = stackalloc int[n] {};
    return (int)a.length + a[2];
}
```

This returns `3` because all three elements are zero. At length zero, no element is read or written. The view’s length is zero and its element pointer is unspecified. Ordinary allocation failure and release rules still apply.

<a id="array-inline-initialization"></a>

### 4.6.2 Fixed fields, static storage and text

A fixed array can take a list, `default` or a compatible string literal. A plain literal must fit in decoded units, together with the zero that ends it. Spare elements remain zero. Using [interpolation][result-types-destinations] opts into truncation, even without holes. An array of `N` elements then keeps at most `N - 1` code units, followed by zero.

```camp
export int main()
{
    fixed char[3] a = $"abc";
    return (int)a[1];
}
```

This returns `98`, the code for `b`. The first two units fit before the final zero and `c` is dropped.

**INVALID:** Removing the `$` requests a plain literal copy. Its three units and their zero exceed the three available slots.

For a global fixed array or a static fixed array field, every element left out of the initializer takes its default value. Listed values must satisfy the constant, address and storage-duration rules. Adding `const` cannot change the storage duration or make a runtime allocation a static initializer. Camp has no static local declaration.

An inline field receives its defaults with the enclosing aggregate. Explicit items then set the selected elements. Trailing initialization after construction applies to the existing state without starting the object over.

<a id="uninitialized-storage"></a>

## 4.7 Uninitialized storage

`{ ? }` asks to skip the initial fill of fresh element storage. The only token inside the braces must be `?`, apart from whitespace and comments. It has no value, type, count or lifetime. A mixed list, trailing comma or bare question mark as a field value is a syntax error at the offending token. A conditional expression inside a list remains an ordinary item.

```camp
export int main()
{
    fixed int[2] a = { ? };
    a[0] = 3;
    a[1] = 4;
    return a[0] + a[1];
}
```

This returns `7`. Each read follows a write to that element. The marker promises no particular initial bits. It supplies no valid references, ownership or destructor obligation for unwritten elements. Write every required part before any dependent use, including a read through an alias, a comparison, a call or cleanup. Writing one element does nothing for the next.

The marker is allowed only on a fresh `new` or `stackalloc` array or a directly declared automatic fixed array. The operation must supply an eligible element type and an extent, and must control the whole fill. A runtime allocation count qualifies. All allocation, capability, lifetime and lifecycle checks still apply. The view’s pointer, count and any required allocation metadata must still be initialized.

**INVALID EXAMPLE:** The view supplies no fresh sized storage for `{ ? }`.

```camp
export int main()
{
    int[] a = { ? };
    return 0;
}
```

Write `int[] a = stackalloc int[2] { ? };` to supply both storage and count. This program then returns `0` without reading either element.

A pointer, even one to a fixed array, a cast, an inferred local or a parameter type cannot authorize the marker. An independent allocation can use it inside an argument or on the right of an assignment. Static storage and inline fixed fields are ineligible, including nested fields and positional, named or trailing initialization.

For malformed syntax report the syntax error first. For a well-formed but misplaced marker report one reason at the marker. Check in order for a non-array destination, storage already subject to mandatory defaulting, assignment to existing storage, then absence of fresh sized storage.

<a id="assignment-arrays-views"></a>

## 4.8 Assignment to arrays and views

Assigning a list to a **view** replaces the pointer and length. It does not erase the old elements or release an allocation. Any prior ownership obligations remain. Assigning `{}` gives an empty view.

```camp
export int main()
{
    int[] a = { 1, 2 };
    int[] b = a;
    a = { 9 };
    return b[1] + (int)a.length;
}
```

This returns `3`. The old second element is still `2` through `b`. The new view `a` has one element.

Assigning a list to a **mutable fixed array** preserves its identity and extent. Evaluate all items once in source order before changing any destination element. Write the prefix and default the tail. Assigning `{}` clears the entire array.

```camp
export int main()
{
    fixed int[3] a = { 1, 2, 3 };
    a = { a[1], a[0] };
    return 100 * a[0] + 10 * a[1] + a[2];
}
```

This returns `210`. Both reads see the old values, so the first two elements exchange places. The unlisted third element becomes zero. The same mutability, capacity, conversion and lifetime checks apply as for other writes. The marker `{ ? }` cannot replace the list on existing storage.

<a id="indexing"></a>

## 4.9 Indexing

An index selects a single element starting at zero. For a view `a`, `a[i]` accesses the same element as `a.elements[i]`. Use an integral index in the range from zero up to but excluding `a.length`. The pointer by itself supplies no length. Indexing selects storage, so a write through one view is visible through other views of that element.

**INVALID EXAMPLE:** The assignment targets a read-only element.

```camp
export int main()
{
    const int[] a = { 1, 2 };
    a[0] = 4;
    return a[0];
}
```

Removing `const` lets the write proceed and the program returns `4`. A pointer to a view accesses the element storage through the designated view’s element pointer.

For a configured array, indexing must work in every reachable arm. Use the selected extent and element size. The result keeps the common or configuration-dependent element type, including through a slice.

<a id="from-end-indexes"></a>

## 4.10 From-end indexes

`^` before an index counts back from the receiver’s length. `a[^1]` selects the last element of a nonempty array. `^0` denotes the position just past the end. It can close a range but does not designate an element.

A method can accept the same syntax by marking an integral parameter with [`@index`][index-aware-parameters]. This [metadata attribute][attribute-syntax-placement] belongs on the declaration. The caller can pass an ordinary index or write `^n`, in which case Camp passes the receiver’s length minus `n`. The receiver must provide a fixed extent, `.length`, `.Length` or an accessible `getLength()` accessor. A missing length is an error at the from-end expression or the default that requires it.

<a id="ranges-slicing"></a>

## 4.11 Ranges and slicing

A slice describes part of the same storage. In `a[start..end]` the start is inclusive and the end is exclusive. An omitted start means zero. An omitted end means the length. Resolve from-end bounds relative to the length and clamp both bounds to the interval from zero through the length. If the end precedes the start, the count is zero. Unsigned subtraction must not wrap to a large count.

```camp
export int main()
{
    int[] a = { 1, 2, 3, 4 };
    int[] b = a[1..^1];
    b[0] = 8;
    return a[1] + (int)b.length + a[^1];
}
```

This returns `14`. The slice covers the middle two elements. Writing its first element changes `a[1]` to `8`. Its length is `2` and the last element of `a` is `4`.

```camp
export int main()
{
    int[] a = { 1, 2, 3 };
    int[] b = a[1..10];
    int[] c = a[2..1];
    return (int)(b.length + c.length);
}
```

This returns `2`. The first end stops at the length, giving two elements. The reversed range contributes none.

Mark the first of two consecutive integral parameters with [`@range`][range-aware-parameters] to let a caller supply a single range. Camp resolves the bounds just as it does for a slice and passes the start and **count**. Passing a range to an unmarked parameter is an error.

These [extension methods][extension-methods] show what the two attributes supply to the method body.

```camp
nuint position(const int[] this, @index nuint i) => i;
nuint spanSize(const int[] this, @range nuint start, nuint count) => count;

export int main()
{
    int[] a = { 1, 2, 3, 4 };
    return (int)(10 * a.position(^1) + a.spanSize(1..^1));
}
```

This returns `32`. With four elements, `^1` gives `position` the index `3`. The range `1..^1` ends just before index `3`, so `spanSize` receives `1` for `start` and `2` for `count`.

<a id="opaque-arrays"></a>

## 4.12 Opaque arrays

`void[]` can carry elements whose size is unknown. Its components are a `void*` and a `nuint` count of the original elements. A read-only view uses `const void*`. Storage, argument passing, return, equality and component access remain available, including through an optional.

Any typed view can convert implicitly to an opaque view, including views of pointers, aggregates, nominal types and erased storage. Keep constness, volatility and lifetime restrictions. Explicit recovery to a typed view asserts the element type, including a possible annotation. It preserves the address and count without checking the size or rescaling the count. Both directions compose with optional lifting.

```camp
export int main()
{
    int[] a = { 2, 4 };
    void[] raw = a;
    int[] b = (int[])raw;
    return b[1];
}
```

This returns `4`. The count remains two throughout.

**INVALID:** Replacing the last two statements with `return raw[1];` is an error. The view does not supply the distance between adjacent elements. Recover the typed view before indexing, taking element addresses, writing, updating, slicing or enumerating. Element allocation, element initializers and helpers that require the layout are also errors, including for const or optional opaque views.

When an exported interface hides a private annotated element type, the opaque pointer and count can still travel together. Preserve read-only access in that [projection][hidden-representation-details].

<a id="arrays-erased-values"></a>

## 4.13 Arrays of erased values

A dynamic or fixed array cannot directly contain views, optionals, delegates or pointers distributed over such values. For an element type `V` that expands, `void<V>[]` holds one complete object per element. Its stride, the distance between elements in bytes, includes every component of `V`.

```camp
export int main()
{
    int? x = 3;
    void<int?>[] a = stackalloc void<int?>[2];
    a[0] = x;
    int? first = a[0];
    return first.value;
}
```

This returns `3`. Writing `a[0]` stores the integer and its presence flag together. Reading it recovers the optional.

Index and take addresses in units of the whole object. An `in` parameter expecting that object receives the actual address of an element indexed through the annotated array or pointer. Evaluate the source and index once. No temporary copy intervenes.

For a generic element of unknown size, pointer and count access alone need no stride. Address calculation, copying, slicing, iteration and allocation require checked [size evidence][size-capabilities] for the exact type parameter. A number, another type’s size or the size of a pointer does not suffice. Neither `@index` nor `@range` supplies that evidence. Integer representations provide it intrinsically.

The requirement applies even for zero elements and `{ ? }`. Normal default fill zeroes the represented byte count per erased element. Copies still require copyability, writes require mutable storage and enumeration needs the state to advance through the elements.

<a id="array-equality"></a>

## 4.14 Array equality

Two compatible views compare equal with `==` only when they have the same element pointer and the same length. A difference in either makes `!=` true. This is the [component rule for expanded values][expanded-equality]. Neither operator compares the elements themselves.

```camp
export int main()
{
    int[] a = { 1, 2 };
    int[] b = { 1, 2 };
    int[] c = a;
    return a != b && a == c ? 7 : 0;
}
```

This returns `7`. `b` has separate storage. `c` describes the same storage as `a`.

The next example spells out the two tests required by `a == b`.

```camp
export int main()
{
    int[] a = { 1, 2, 3 };
    int[] b = a[..2];
    return a.elements == b.elements && a.length == b.length ? 1 : 0;
}
```

This returns `0`. The views start together, but the slice is one element shorter. To compare contents, check lengths and then compare corresponding elements using an appropriate equality test.

A comparison with `default` tests for a null element pointer **and** a zero count. To test only for an empty sequence, use `a.length == 0`. Comparing the whole view with `null` is an error.

<a id="storage-lifetime"></a>

## 4.15 Storage lifetime

A view or slice refers to storage whose lifetime is determined by its origin. Copying it, casting it or placing it in an aggregate cannot extend the storage’s life. A view of a fixed field borrows the enclosing object. A local fixed array lasts to the end of its owning block. A literal creates scoped storage even if every item is constant. Neither a literal nor a fixed initializer allocates on the heap.

**INVALID EXAMPLE:** The returned view would outlive its local storage.

```camp
int[] values()
{
    int[] a = { 1, 2 };
    return a;
}

export int main() => 0;
```

The return would leave the caller with a view of expired storage. Replacing `return a;` with `return default;` is valid when an empty result is intended.

Initializing a fixed destination directly uses that destination’s storage. Pointers stored inside it retain their own lifetimes. This also holds for every level of a nested list. A value borrowed from an element can be stored back into the same array through copies. Other destinations need a valid [retention relationship][assignment-retention]. A read through an escaped element retains its escaping status.

[Allocator-backed storage][heap-allocation-new] keeps its release obligations. [Stack allocation][dynamic-stack-allocation-stackalloc] keeps its activation and suspension restrictions. No initialization mode permits a borrowed value to outlive its storage across a return, field store or suspension.

<!-- references -->

[aggregate-initializers]: 3-06-construction-allocation-destruction.md#aggregate-initializers
[assignment-retention]: 3-04-lifetimes-escaping-values.md#assignment-retention
[attribute-syntax-placement]: 5-01-attributes-documentation-testing.md#attribute-syntax-placement
[best-common-type]: 2-02-expressions-operators-inference.md#best-common-type
[constness-through-pointers-views]: 3-03-constness-signature-compatibility.md#constness-through-pointers-views
[dynamic-stack-allocation-stackalloc]: 3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc
[expanded-equality]: 2-02-expressions-operators-inference.md#expanded-equality
[expanded-value-conversions]: 2-03-conversions-casts.md#expanded-value-conversions
[extension-methods]: 3-02-members-methods-properties.md#extension-methods
[generic-inference]: 4-01-generics-representations-capabilities.md#generic-inference
[heap-allocation-new]: 3-06-construction-allocation-destruction.md#heap-allocation-new
[hidden-representation-details]: 5-02-exported-apis-module-compatibility.md#hidden-representation-details
[index-aware-parameters]: 3-02-members-methods-properties.md#index-aware-parameters
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[pointers-indirection]: 2-01-types-values-storage.md#pointers-indirection
[range-aware-parameters]: 3-02-members-methods-properties.md#range-aware-parameters
[result-types-destinations]: 4-03-prepared-results-string-interpolation.md#result-types-destinations
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[trailing-initializers]: 3-06-construction-allocation-destruction.md#trailing-initializers

<!-- /references -->
