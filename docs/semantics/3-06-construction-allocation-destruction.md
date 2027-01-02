<a id="construction-allocation-destruction"></a>

# 6. Construction, allocation and destruction

This section describes how a program obtains storage, initializes a value and releases resources when the value is destroyed.

See [Errors during construction][errors-during-construction] for what happens when initialization fails.

## Contents

- [6.1 Construction and destination storage](#construction-destination-storage)
- [6.2 Constructors](#constructors)
- [6.3 Default construction](#default-construction)
- [6.4 Field initialization and definite assignment](#field-initialization-definite-assignment)
- [6.5 Base construction](#base-construction)
- [6.6 Aggregate initializers](#aggregate-initializers)
- [6.7 Trailing initializers](#trailing-initializers)
- [6.8 Dynamic stack allocation with `stackalloc`](#dynamic-stack-allocation-stackalloc)
  - [6.8.1 Named storage sized at run time](#named-stack-storage)
- [6.9 Heap allocation with `new`](#heap-allocation-new)
- [6.10 Allocation contexts and `within`](#allocation-contexts-within)
- [6.11 Retained allocators](#retained-allocators)
- [6.12 Destructors](#destructors)
- [6.13 Destruction and `delete`](#destruction-delete)
- [6.14 Inherited lifecycle behavior](#inherited-lifecycle-behavior)
- [6.15 Shadow destruction](#shadow-destruction)
- [6.16 Allocation and destruction failures](#allocation-destruction-failures)

<a id="construction-destination-storage"></a>

## 6.1 Construction and destination storage

Construction answers two questions. Where will the value live, and how will it be initialized? The surrounding operation can already provide storage. A constructor call alone does not request a separate allocation.

| Form | Destination |
|---|---|
| `Point(3)` | Storage selected by the surrounding operation |
| `stackalloc Point(3)` | Storage in the current activation |
| `new Point(3)` | Storage obtained from an allocator |

An initializer, assignment, argument, return, array item or yielded value can supply a destination, including a temporary when required. Construct there directly. A type call requires a constructible type and a matching constructor. A primitive or callable value is not such a target. For arrays choose [fixed storage][fixed-arrays], `stackalloc` or `new` explicitly.

<a id="constructors"></a>

## 6.2 Constructors

A constructor has the containing type’s name and no written result type. Declare it inside the type. The instance is available as `this`. A type has one constructor contract, possibly generated. Constructors cannot form an overload family, declare a `thrown` parameter or acquire a separate `requires` clause. They inherit the type’s availability. These placement and availability rules apply to destructors too.

```camp
struct Point
{
    int x;
    Point(int x) { this.x = x; }
}

export int main()
{
    Point p = Point(7);
    return p.x;
}
```

This returns `7`. The destination is `p`. Bind the source arguments, defaults, owner type arguments, [capabilities][capability-forwarding-retention] and [allocator](#allocation-contexts-within) before expanding arguments. An array or delegate still supplies one argument. A constructor or destructor cannot be used as an ordinary method ascription.

<a id="default-construction"></a>

## 6.3 Default construction

When the type permits generated construction and has no written constructor, an empty argument list can select its generated constructor. The [visibility of lifecycle members][lifecycle-visibility] still applies. Constructing an imported class requires a published creation operation. An [abstract class][published-class-methods] has none, even if its published declaration omits `abstract`. A generated constructor may itself require an allocator.

Both written and generated lifecycle operations can [reserve names][generated-name-reservations]. For example, a constructor can require `Box_create` even when no method named `create` appears in `Box`. An instance field named `Box_create` occupies a different scope. See [native lifecycle boundaries][native-lifecycle-boundaries] for the names and responsibilities of the operations.

Apply the language defaults (zero, `null` or `default`) for the actual storage, including fixed fields and dispatch state. A generic type may require evidence for size, copying or initialization. Report a missing operation at the use. Neither an unknown generic layout nor an external representation implies that filling bytes with zero is valid. [`default`][default-values-null] as a value does not call a user constructor.

<a id="field-initialization-definite-assignment"></a>

## 6.4 Field initialization and definite assignment

A struct constructor must assign every required field before normal completion, on every path. This includes inline storage and pointer-bearing fields. Count initialization supplied by the construction path only where it is guaranteed before a read.

**INVALID EXAMPLE:** The constructor can finish without assigning `y`.

```camp
struct Point
{
    int x;
    int y;
    Point(int x) { this.x = x; }
}

export int main() => 0;
```

Assign `this.y = 0;` in the constructor as well. A trailing initializer at one call site cannot repair the constructor’s contract.

Combine the [lifetimes][fields-containing-objects] retained from the arguments and initializers of the construction. Retaining a scoped reference limits the resulting contents. A heap object requires retained values safe to escape, or harmless empty values such as null. Unknown provenance cannot establish that a borrow is safe.

<a id="base-construction"></a>

## 6.5 Base construction

A derived constructor calls `base(...)` first. The call can be implicit only when the base needs no explicit source argument. Check the actual constructed base’s parameters after substitution, including literal ranges, defaults, allocator and capability arguments. If a required call is missing, diagnose the derived constructor or, for an implicit constructor, its base type. Diagnose a wrong argument count at `base`.

```camp
class Base
{
    int n;
    Base(int n) { this.n = n; }
}

class Child: Base
{
    Child(int n)
    {
        base(n);
        this.n += 1;
    }
}

export int main()
{
    Child* child = stackalloc Child(4);
    return child.n;
}
```

This returns `5`. The base field is initialized before the derived constructor reads it. Construction preserves inherited interface state. A [virtual call in a base constructor][class-dispatch-tables] can already reach an override on the class being built.

For a [shadow chain][shadow-inheritance-dispatch], create the first non-shadow base once, using the exposed creation operation for an extern base. Forward only the arguments intended for that base. When that base takes arguments, the object does not exist until `base(...)` runs, so those arguments cannot use `this`.

Allocate and zero one most-derived attachment for the module, initialize its dispatch and interface state and save the object pointer when needed. Install it through `@setshadow` before running shadow constructor bodies. Initialize base prefixes before the derived portion. No intermediate initializer replaces the attachment.

<a id="aggregate-initializers"></a>

## 6.6 Aggregate initializers

An aggregate target determines how a brace list is read. Positional items follow declaration order. Named items select fields. Omitted fields keep their defaults. Do not mix positional and named items, repeat a field, name an unknown field or supply excess items. A set of names alone cannot infer a struct type. An invalid aggregate is not retried as an [array literal][array-aggregate-initializer-selection].

```camp
struct Size { int width; int height; }

export int main()
{
    Size a = { 3, 4 };
    Size b = { .height = 5 };
    return a.width + b.width + b.height;
}
```

This returns `8`. The omitted width is zero. Establish defaults before applying the items in source order. For an indexed write, evaluate the index once before the value. Check field access, conversions and retention for each item. With a [configured type][configuration-bound-operations], each named item must work in every reachable alternative.

<a id="trailing-initializers"></a>

## 6.7 Trailing initializers

A brace list after a construction expression modifies the newly constructed value. Evaluate constructor arguments once, construct once, then apply the items in source order. A trailing list on an ordinary function call is an error.

```camp
struct Pair
{
    int a;
    int b;
    Pair(int n) { this.a = n; this.b = n; }
}

export int main()
{
    Pair p = Pair(4) { .b = 9 };
    return p.a + p.b;
}
```

This returns `13`. The constructor’s write to `a` survives. A field or component initializer writes its storage. A [property or indexer][property-assignment] uses the setter. The entire expression uses the same destination and lifetime, including non-copyable, stack and allocated destinations.

<a id="dynamic-stack-allocation-stackalloc"></a>

## 6.8 Dynamic stack allocation with `stackalloc`

`stackalloc` obtains storage in the current activation. An instance expression gives a scoped pointer. An array expression evaluates the extent once and gives a view of that length. An instance needs a known layout. An imported class with hidden size, an abstract class and an [escaped instance][escaped-types] cannot be stack allocated.

```camp
export int main()
{
    int n = 3;
    int[] values = stackalloc int[n];
    values[0] = 4;
    return values[0] + (int)values.length;
}
```

This returns `7`. Repeated dynamic allocations accumulate until return or suspension, even when an inner block ends. A loop can request this explicitly. An implicit dynamic allocation for a [prepared result][temporary-prepared-storage] or interpolation is an error if a path revisits it without suspension. Choose storage explicitly on such a path.

The allocation itself needs no allocator. A constructor or destructor can still require one. A stack object can be destroyed without freeing its storage. A known stack array, including an implicit prepared buffer, cannot be the target of `delete` or `finally delete`.

<a id="named-stack-storage"></a>

### 6.8.1 Named storage sized at run time

A named `stackalloc` local or `foreach` target reserves space for one object whose size is known only at run time. Its type must be `void<V>` for a payload type `V` or a void-represented parameter with matching [size evidence][size-capabilities]. A witness alone is insufficient. `auto` cannot infer this storage.

**INVALID EXAMPLE:** `int` already has a specified size.

```camp
export int main()
{
    stackalloc int n = 4;
    return n;
}
```

Write `int n = 4;`. Integer carriers and integer-represented parameters also use ordinary locals. For a valid named allocation, reserve the storage once per activation entry and evaluate initialization at the declaration. After a [suspension][suspension-lifetime-boundaries] the storage is new and must be assigned again.

<a id="heap-allocation-new"></a>

## 6.9 Heap allocation with `new`

`new` selects an allocator, obtains escaped storage and initializes the concrete type directly in that storage. `new` and pointer deletion use the current allocator. That is the one selected by the innermost `within`, or the function's own `within` parameter. If there is none, or it is null, they call `malloc` and `free`. Ordinary name lookup must find these functions where the operation is written, even if an allocator is selected, because it can be null at run time. Otherwise the operation is an error. Local values and `stackalloc` need neither function. The selected `malloc` or `alloc` operation must promise an escaped result. For a class, establish the initial field state and dispatch tables, execute construction and apply any trailing initializer before converting the pointer to a base or interface type.

An extern class needs an exposed native constructor or creation method. A shadow class needs `new` or the corresponding creation operation. A [new array][array-initialization] supplies a pointer and count. The returned view alone does not grant ownership to every slice or copy.

<a id="allocation-contexts-within"></a>

## 6.10 Allocation contexts and `within`

A `within` parameter receives an allocation context. The short form `within allocator` uses the visible `Allocator*` type. The standard allocator interface requires escaped storage. A static or suitably allocated implementation can satisfy it. An arena on a local stack cannot claim that lifetime.

- `within (region) expression` selects the allocator for one expression.
- `within (region) { ... }` selects it for the block, including expanded initializers.
- `within (default)` deliberately selects the receiving library’s default. A null allocator selects that default too.

Evaluate the context expression once and use that same pointer until the context ends. A nested selection restores the outer context. An explicit positional or named argument can fill an allocator parameter even in a context. The caller cannot use `within` as an argument modifier or put a written default on that parameter.

When omitted, use the active context or enclosing allocator parameter. The effective file policy controls fallback. Libraries default to requiring explicit selection. Executables and C-only builds default to permitting implicit selection. Under explicit policy, diagnose each missing context independently for direct and indirect calls, construction in existing or stack storage, allocation and pointer deletion. Imported and generated lifecycle calls follow the same rule.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

export int main()
{
    within (default)
    {
        int[] values = new int[2];
        values[0] = 7;
        int result = values[0];
        delete values;
        return result;
    }
}
```

This returns `7`. Both allocation and release occur inside the selection.

Use ordinary conversion first. For an allocator slot only, an interface with a compatible leading sequence of slots can supply the allocator. Compare in order after inheritance and substitution, including receivers, conventions, parameter and result types and extra native arguments. Names can differ and trailing slots are allowed. First convert a class to its supplying interface. This permission does not apply to ordinary interface assignment.

A context that cannot supply the allocator an operation needs is an error at the context expression, whether it selects for one expression or for a block. A context used only for `within` parameters of another type needs to convert only to those types.

[Lifetime rules][parameters-receivers] still apply. A plain allocator input is scoped unless its type requires escape. A declared relationship can depend on ordinary inputs or the receiver. Ensure the allocator lives through every use, including cleanup of saved contexts.

<a id="retained-allocators"></a>

## 6.11 Retained allocators

A lifecycle root class can declare `within this.allocator` in its constructor. This introduces an `Allocator*` instance field. It cannot duplicate a field or appear twice. The name after the dot names the field. Use `this.allocator` to read it. A bare name requires a separate declaration.

Initialize the field before user constructor code on every construction path. The supplied allocator must outlive the object and must escape for `new`. Its relation to the object is implicit. An explicit lifetime on this declaration is an error. A direct source assignment to the field is permitted with a warning because it changes which allocator will release the storage.

Only the root can retain an allocator this way. Derived, extern, shadow and non-class constructors, ordinary methods and destructors cannot declare it. The constructor’s context covers its nested operations. Other methods must select the field explicitly to allocate through it.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

interface Allocator
{
    escaped void* alloc(nuint size);
    void* realloc(void* p, nuint size);
    void free(void* p);
}

sealed class Item
{
    int n;
    Item(int n, within this.allocator) { this.n = n; }
    ~Item() { }
}

export int main()
{
    Item* p = within (default) new Item(6);
    int n = p.n;
    delete p;
    return n;
}
```

This returns `6`. The constructor requests and retains the selected allocator. The destructor has no allocator parameter. The owning release obtains the allocation context from the object.

Without retention, explicit construction and destruction must agree on allocator participation. Generated counterparts supply required slots. With retention, the destructor and its overrides take no allocator. An owning release destroys once and frees the complete object through the stored allocator, or the default path for a null allocator. Destruction in borrowed storage leaves the storage in place. The retained field stays hidden from [importing code][hidden-representation-details]. Use the root’s published destruction operation, preserving any actual allocator parameter in an imported signature.

<a id="destructors"></a>

## 6.12 Destructors

A destructor is declared inside its type with `~` followed by the type name. It has no written result type and produces no value. It runs at a destruction operation or a registered [cleanup][finally-statements-blocks]. Destruction of contents and release of the containing storage are separate steps.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

int destroyed;
class Item
{
    Item() { }
    ~Item() { destroyed++; }
}

export int main()
{
    Item* a = stackalloc Item();
    Item* b = new Item();
    delete a;
    delete b;
    return destroyed;
}
```

This returns `2`. Both operations run the destructor. Only the second releases allocated storage.

<a id="destruction-delete"></a>

## 6.13 Destruction and `delete`

Evaluate the target once. A null pointer requires no destructor, dispatch lookup, allocator access or free. Otherwise the target’s origin and the caller’s ownership determine the operation.

| Target | Effect |
|---|---|
| Owned escaped allocation | Destroy as required, then release the complete allocation once with the matching allocator. |
| Owned escaped delegate | [Delete its context][deleting-delegate-value] without invoking it. A [self-deleting lambda][delete-delegate-statement] performs its own cleanup instead. |
| Local object or proven instance allocated on this activation’s stack | Destroy only. Subsequent uses cannot treat the object as constructed. |
| Borrowed pointer, address of a local, or pointer of unresolved ownership | Deletion is an error. |

A call of the generated `destroy` follows the same origins. On a struct or class object held by value, or through a pointer proven to name this activation’s `stackalloc` storage, it runs the destructor and releases nothing. On the address of a local, written with `&` or held by a pointer, it is an error. Through any other pointer it releases the object. No cleanup already registered with `finally` is withdrawn.

A function result is never proof of this activation’s own stack allocation, even if the caller passed such a pointer. A field or copy that loses the origin cannot justify destructor-only deletion either. A returned pointer needs an escaped result contract for deletion. A known stack array is never freed.

An extern class requires an explicit destructor for deletion. An interface uses its [destruction contract][interface-constructors-destructors]. Keep the required allocator alive through destruction. Registering [`finally delete`][finally-statements-blocks] also commits the cleanup path to deleting the captured value once. A pointer that `delete` refuses is refused there too.

<a id="inherited-lifecycle-behavior"></a>

## 6.14 Inherited lifecycle behavior

Only the ultimate non-shadow base can introduce a destructor. Without a virtual or abstract destructor slot, a derived declaration is an error. Otherwise use `override` or `sealed`. A concrete class must implement an outstanding abstract destructor. A sealed slot cannot be replaced.

Run the most-derived destructor body and field cleanup, then call the nearest base implementation directly. Even an early return runs the base step. Explicit `delete base` is an error, including inside parentheses or a `within` selection. Release the complete object only after the chain finishes.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

int trace;
virtual class Base
{
    Base() { trace = 1; }
    virtual ~Base() { trace = 10 * trace + 4; }
}

sealed class Child: Base
{
    Child() { base(); trace = 10 * trace + 2; }
    override ~Child() { trace = 10 * trace + 3; }
}

export int main()
{
    Child* c = stackalloc Child();
    delete c;
    return trace == 1234 ? 1 : 0;
}
```

This returns `1`. Construction records `1` then `2`. Destruction records `3` then `4`. The final test checks the entire sequence.

When the base constructor takes an allocator, derived constructors accept and directly forward their own allocator, including in implicit, generated and imported base calls. Do not substitute another allocator. Under a retained root, keep every destructor parameterless. A base pointer still dispatches to the dynamic destructor and releases the complete allocation once.

<a id="shadow-destruction"></a>

## 6.15 Shadow destruction

Deleting a shadow object through its visible base contract is legal only when deletion through that base is legal. The base protocol determines whether it also calls the code that releases the attachment.

`delete shadow;` releases **only the attachment**. Use it inside an instance method declared in the owning shadow class. Static methods, external helpers, nested functions, lambdas and ordinary derived methods cannot issue it. A visible local or parameter called `shadow` causes a warning at the token. The statement still targets the attachment.

Release resources owned by the fields first. Use the library’s protocol for notifications, callback removal and clearing the attachment pointer. None happens automatically. No shadow destructor runs. The base remains alive. Repeated deletion and subsequent access to invalidated data are errors in the program. Diagnose obvious later field access through `this` in the same body. Detection across aliases or callbacks is not guaranteed.

Warn if the class contains no reachable attachment deletion, or if a constructor accepts an allocator and deletion selects the default, even explicitly. Creation uses the selected allocator once. It does not save it automatically. Store and supply the matching allocator when needed.

<a id="allocation-destruction-failures"></a>

## 6.16 Allocation and destruction failures

A known allocation byte size that cannot be represented is an error. Runtime array extents and products have no guaranteed overflow check. If allocation returns null, skip construction, writes and fills. Do not release storage that was never obtained. Failure paths clean up only initialized state.

A missing constructor, wrong argument count, unavailable capability or incompatible allocator is a declaration or call error. These checks are distinct from [error propagation while acquiring a value][errors-during-construction]. Shadow creation follows the same failure rules.

<!-- references -->

[array-aggregate-initializer-selection]: 2-04-arrays-fixed-storage-slices.md#array-aggregate-initializer-selection
[array-initialization]: 2-04-arrays-fixed-storage-slices.md#array-initialization
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[class-dispatch-tables]: 3-05-structs-classes-inheritance.md#class-dispatch-tables
[configuration-bound-operations]: 1-03-configuration-availability.md#configuration-bound-operations
[default-values-null]: 2-01-types-values-storage.md#default-values-null
[delete-delegate-statement]: 4-02-callables-lambdas-captures.md#delete-delegate-statement
[deleting-delegate-value]: 4-02-callables-lambdas-captures.md#deleting-delegate-value
[errors-during-construction]: 3-07-errors-cleanup.md#errors-during-construction
[escaped-types]: 3-04-lifetimes-escaping-values.md#escaped-types
[fields-containing-objects]: 3-04-lifetimes-escaping-values.md#fields-containing-objects
[finally-statements-blocks]: 3-07-errors-cleanup.md#finally-statements-blocks
[fixed-arrays]: 2-04-arrays-fixed-storage-slices.md#fixed-arrays
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[hidden-representation-details]: 5-02-exported-apis-module-compatibility.md#hidden-representation-details
[interface-constructors-destructors]: 3-08-interfaces-dynamic-dispatch.md#interface-constructors-destructors
[lifecycle-visibility]: 1-02-names-namespaces-visibility.md#lifecycle-visibility
[native-lifecycle-boundaries]: 5-03-native-interoperability.md#native-lifecycle-boundaries
[parameters-receivers]: 3-04-lifetimes-escaping-values.md#parameters-receivers
[property-assignment]: 3-02-members-methods-properties.md#property-assignment
[published-class-methods]: 3-05-structs-classes-inheritance.md#published-class-methods
[shadow-inheritance-dispatch]: 3-05-structs-classes-inheritance.md#shadow-inheritance-dispatch
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[suspension-lifetime-boundaries]: 3-04-lifetimes-escaping-values.md#suspension-lifetime-boundaries
[temporary-prepared-storage]: 4-03-prepared-results-string-interpolation.md#temporary-prepared-storage

<!-- /references -->
