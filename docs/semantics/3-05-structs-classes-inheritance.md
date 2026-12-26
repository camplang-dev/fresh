<a id="structs-classes-inheritance"></a>

# 5. Structs, classes and inheritance

This section describes how structs and classes store their fields, how inheritance and receiver lifetimes affect a call, and how virtual methods and shadow classes work across module boundaries.

See [Member lookup][member-lookup] for how Camp finds a member by name.

## Contents

- [5.1 Struct declarations](#struct-declarations)
- [5.2 Fixed structs](#fixed-structs)
- [5.3 Class declarations](#class-declarations)
  - [5.3.1 Escaped classes and their receivers](#escaped-class-receivers)
- [5.4 Fields and object layout](#fields-object-layout)
- [5.5 Base classes](#base-classes)
- [5.6 Inherited members](#inherited-members)
- [5.7 Abstract classes and methods](#abstract-classes-methods)
- [5.8 Virtual methods](#virtual-methods)
  - [5.8.1 Class dispatch tables](#class-dispatch-tables)
  - [5.8.2 Passing arguments and results through a slot](#virtual-call-abi)
  - [5.8.3 Virtual methods across modules](#published-class-methods)
- [5.9 Overrides](#overrides)
  - [5.9.1 Overrides of generic base methods](#virtual-generic-bases)
- [5.10 Receiver-relative types](#receiver-relative-types)
- [5.11 Extern classes](#extern-classes)
- [5.12 Shadow classes](#shadow-classes)
- [5.13 Shadow storage and base hooks](#shadow-storage-base-hooks)
- [5.14 Shadow inheritance and dispatch](#shadow-inheritance-dispatch)
  - [5.14.1 Shadow classes across modules](#shadow-module-layers)

<a id="struct-declarations"></a>

## 5.1 Struct declarations

A `struct` declaration defines a named value type. The body declares its fields and methods. A struct can [implement interfaces][struct-implementations]. It has no class base or virtual class dispatch.

```camp
struct Point
{
    int x;
    int y;
    int sum() => this.x + this.y;
}

export int main()
{
    Point a = { 2, 3 };
    Point b = a;
    b.y = 6;
    return a.sum() + b.sum();
}
```

This returns `13`. An ordinary struct copy gives `b` its own field storage. A pointer field would copy the pointer and still refer to the same target.

<a id="fixed-structs"></a>

## 5.2 Fixed structs

A `fixed struct` has visible inline layout and cannot be copied as a value. Initialize it in its destination with `default`, an initializer or construction. Pass a pointer to let another function work on the instance, or supply an [output destination][passing-outputs] for the function to initialize. An `in` parameter still requires a [copyable type][copyable-non-copyable-types].

```camp
fixed struct Buffer { int n; }
void set(Buffer* b) { b.n = 3; }

export int main()
{
    Buffer b = default;
    set(&b);
    return b.n;
}
```

This returns `3`. The function writes the original field.

**INVALID EXAMPLE:** The parameter would take a fixed struct by value.

```camp
fixed struct Buffer { int n; }
void take(Buffer b) { }

export int main() => 0;
```

Change the parameter to `Buffer* b`. The same restriction rules out initializing another variable, including `auto`, from an existing value, assigning it to a field or returning it by value. Aliases and generic substitution do not make it copyable.

<a id="class-declarations"></a>

## 5.3 Class declarations

A class describes objects with their own storage and identity. [Construction][construction-destination-storage] initializes an object in a chosen destination. A class instance cannot be copied by ordinary assignment, passed as an ordinary value argument or returned as a result. To hand an instance to the caller, return a pointer to it, or construct it in storage that the caller supplies through an [output destination][passing-outputs]. Copying a pointer to the instance gives another reference to the same object.

A class declaration can name a base and [interfaces][class-implementations] after `:`. The following forms describe classes with instances. A [static class][static-classes] only groups members.

| Declaration | Effect |
|---|---|
| `class` | Allows derivation. Its own methods have no virtual slots. |
| `virtual class` | Allows derivation and can introduce virtual methods with implementations. |
| `abstract class` | Allows derivation and can introduce both abstract and virtual methods. Only a concrete descendant can be instantiated. |
| `sealed class` | Ends derivation. It can implement inherited slots. |

The class modifier does not make every method virtual. An ordinary instance method in a virtual class still calls the implementation selected by member lookup.

<a id="escaped-class-receivers"></a>

### 5.3.1 Escaped classes and their receivers

Declare an `escaped class` when every instance must be independent of a call’s local storage. A pointer to the class carries that lifetime wherever it appears. Its instance methods receive an escaped `this` by default, so a method can retain the receiver after the call.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

Session* current;

escaped class Session
{
    int id;
    void activate() { current = this; }
}

export int main()
{
    Session* s = new Session();
    s.id = 7;
    s.activate();
    int id = current.id;
    current = null;
    delete s;
    return id;
}
```

This returns `7`. The assignment to the global `current` is valid because `this` already has the required lifetime. The local `s` holds a pointer. The object lives separately, and the caller still has to release it.

**INVALID:** Removing `escaped` from the class leaves `activate` with an ordinary receiver. The method could then be called on a local object, so it cannot store `this` in `current`.

If only `activate` needs that guarantee, an ordinary class can declare `void activate(escaped this)` instead. The call on the allocated instance still succeeds. A call on a stack instance fails the receiver requirement.

An escaped receiver can still be [read-only][receiver-constness]. Values retained in the object’s [pointer-bearing fields][fields-containing-objects] must themselves be escaped. See [escaped types][escaped-types] for storage restrictions and [class implementations][class-implementations] for how the receiver satisfies an interface.

<a id="fields-object-layout"></a>

## 5.4 Fields and object layout

Instance fields occupy storage in the containing object. A pointer field refers elsewhere. A static field belongs to the type. Check inline containment after resolving aliases and constructed types, including the elements of fixed arrays.

| Container | Permitted inline aggregate fields |
|---|---|
| Ordinary struct | Copyable structs |
| Fixed struct | Copyable and fixed structs |
| Class | Copyable and fixed structs, and class fields that meet the construction and lifetime rules |

An escaped class can be embedded only in another escaped class. A direct instance field needs a known storage size. An integer representation can supply that size. Pointers and views of a type of unknown size still have [lifetime requirements][fields-containing-objects].

Only fields available in the selected configuration contribute to layout. A portable declaration keeps the conditions. A visible struct exposes its field layout across modules. Within a module, a visible non-extern class definition exposes ordinary fields, including inherited fields. An [imported class declaration][hidden-representation-details] hides instance layout. Its consumer cannot access those fields, compute the class size or reserve space for an instance with `stackalloc`. Methods and static fields have separate visibility.

<a id="base-classes"></a>

## 5.5 Base classes

A class has at most one direct class base. A class cannot be its own ancestor. The base must be available wherever the derived class is available. The derived class cannot have [greater visibility][member-visibility] than the base, even when an export projection omits the base. A sealed class cannot be extended.

A virtual or abstract class can derive from an ordinary class. Once a base is virtual or abstract, each descendant must be virtual, abstract or sealed, even when it inherits every method unchanged.

In an ordinary Camp hierarchy the root determines whether objects are [escaped](#escaped-class-receivers). Descendants of an escaped class must also declare `escaped`. An escaped class cannot derive from an ordinary non-escaped Camp class. [Extern](#extern-classes) and [shadow](#shadow-classes) boundaries have separate rules.

<a id="inherited-members"></a>

## 5.6 Inherited members

Member lookup starts with the nearest declaration. For an inherited member, Camp substitutes the declaring base’s type arguments through each intervening class. This applies to fields, properties, explicit receivers and bound references. Receiver qualifiers and pointer depth are preserved. A generic field retains its declaring storage representation while reads use the substituted type.

A derived method cannot hide an inherited method by redeclaring the same signature. Replacing an implementation requires a valid [override](#overrides). An [overload family][overload-family-shape] keeps its selector contract across inheritance.

Inside a derived instance method, `base.name(...)` searches the base and its ancestors. It calls the inherited implementation directly, even for a virtual method. An abstract declaration alone supplies no body to call. The receiver is still `this`, viewed as the base. The call must satisfy the method’s visibility, availability, lifetime and escape requirements. Calling [`base(...)` during construction][base-construction] has separate placement rules.

<a id="abstract-classes-methods"></a>

## 5.7 Abstract classes and methods

A *slot* is the place in a class’s dispatch table reserved for a particular method contract. An `abstract` method declares a slot without a body. Only an abstract class can introduce one. It can also have fields, constructors and methods with bodies.

An intermediate abstract class can leave an inherited slot open without redeclaring it. Each concrete descendant needs an implementation of every available abstract slot in every configuration where the class exists. An inherited override or sealed implementation satisfies the requirement.

**INVALID EXAMPLE:** An abstract class cannot be instantiated.

```camp
abstract class Shape { abstract int area(); }

export int main()
{
    Shape* s = stackalloc Shape();
    return 0;
}
```

This also rules out `new` and direct construction, even if the abstract class has no abstract methods. Constructing the base portion of a concrete object is allowed. The [next example](#virtual-methods) constructs a concrete descendant.

<a id="virtual-methods"></a>

## 5.8 Virtual methods

A `virtual` method introduces a [slot](#abstract-classes-methods) and supplies its first implementation. It must have a body and belong to a virtual or abstract class. An `abstract` method leaves the implementation to a descendant. Only instance methods participate. A static method, constructor or [extension method][extension-declaration-limits] cannot introduce or override a slot. [Destructors][inherited-lifecycle-behavior] have their own rules.

The receiver’s static type determines which declarations the caller can use. Camp selects the member, including any [overload][overload-selectors], and binds arguments and [defaults][default-arguments] against that declaration. For a virtual call, the actual object then selects the closest implementation of that slot.

```camp
abstract class Shape
{
    abstract int area();
    int twice() => this.area() * 2;
}

sealed class Square: Shape
{
    override int area() => 4;
}

export int main()
{
    Square* s = stackalloc Square();
    Shape* baseShape = s;
    return baseShape.twice();
}
```

This returns `8`. The ordinary method `twice` runs on the square. Its call to `area` reaches `Square.area`.

<a id="class-dispatch-tables"></a>

### 5.8.1 Class dispatch tables

Each participating class has a virtual method table, or *vtable*. The class that introduces virtual dispatch supplies one field named `_vt` in the object layout. Descendants reuse it. [Shadow classes](#shadow-inheritance-dispatch) keep it in their attachment. Each participating class has its own table layout and table value, even when it inherits the field.

A derived table preserves the inherited slots, replaces their implementations where overridden and includes any new slots. A [conditional member][requirements-dispatch] contributes a slot only where available. Its condition never adds a second table pointer.

Construction sets up dispatch for the class being built before the first constructor body runs. A virtual call from a base constructor can therefore reach a derived method before the derived constructor has initialized its fields.

```camp
extern escaped void* malloc(nuint size);

virtual class Base
{
    int seen;
    Base() { this.seen = this.value(); }
    virtual int value() => 3;
}

virtual class Middle: Base
{
    sealed int value() => base.value() + 1;
}

sealed class Leaf: Middle { }

export int main()
{
    Base* b = stackalloc Leaf();
    return b.seen;
}
```

This returns `4`. While constructing `Leaf`, the call in `Base()` reaches `Middle.value`. Its call to `base.value()` runs the base body directly and returns `3`. Calling `this.value()` there would dispatch back to `Middle.value`.

The following names belong to different declarations in this example.

| Name | What it identifies |
|---|---|
| `_vt` | The field in the object. A `Leaf` uses the field inherited from `Base`. |
| `value` | The slot introduced in the base table. The derived tables keep that slot. |
| `Base_value` | The dispatch entry. The call to `this.value()` in `Base()` uses this entry to select the body. |
| `Base__value` | The private body of `Base.value`. The call to `base.value()` selects it directly. |
| `Middle__value` | The private body selected by the tables for `Middle` and `Leaf`. |

For a method with a body, prefix the concrete method name with an extra underscore before combining it with the implementing class’s [native name][native-symbols-default-naming]. This gives `_value` within the name `Middle__value`. The rule applies to the initial virtual body, an override and a sealed implementation. An abstract declaration has a dispatch entry but no body. Inheriting a body creates no new implementation name on `Leaf`.

The class table type and the variable holding the table also need distinct names. For example, a native representation can use `_Base` and `_Base__vt` for those two declarations. They stay inside the module. The [collision rules][generated-name-reservations] apply to the table declarations, body names and any adapters as well as to the dispatch entry.

A class can also have [interface tables][interface-tables]. An interface identifies a separate set of slots. When a virtual method implements an interface member, the [interface entry follows class dispatch][interactions-virtual-methods]. The declaration that first implements the member carries the interface marker. Its overrides must omit it.

<a id="dispatch-lookup"></a>

#### Direct access to generated dispatch names

**Open design question.** Camp has **not yet specified** the full set of reserved dispatch names. It also remains open which generated declarations code in the defining module may read, call or modify directly. Native declarations still have to avoid collisions. A name in the native layout alone does not grant access from Camp.

**Current Fresh implementation (non-normative, subject to change).** Fresh keeps the class table and its type private. Camp code cannot name `_Base` or `_Base__vt`, access the class field `_vt` or call the generated body as `b._value()`. For a class `Counter` implementing `IValue`, Fresh does allow code to read and assign the interface field `_vt_IValue`. That field holds a pointer. Assigning it changes which table the object uses, without writing to the table itself.

Fresh also keeps the witness pointer `Counter_IValue`, the backing tables and the adapters out of direct lookup. Use the [generated accessor][class-implementations] `c.getIValue()` for an interface view of the object and [`vtableof(Counter: IValue)`][typed-witnesses] for a witness that accepts a concrete receiver. These operations do not depend on direct access to the generated storage.

<a id="virtual-call-abi"></a>

### 5.8.2 Passing arguments and results through a slot

Each virtual or abstract method has a dispatch entry point on the class that introduces the slot. An ordinary call targets that entry point even when the caller knows the concrete class. The entry point reads the object’s table and calls the selected implementation through the slot. A [`base` call](#inherited-members) goes directly to the implementation.

The slot keeps the introducing method’s calling contract. It receives the receiver and every native component of each argument. Addresses for additional result components follow the arguments. The implementation receives the same object, viewed as the class that implements the method.

```camp
virtual class View
{
    virtual scoped(items) int[] select(const int[] items) => items;
}

sealed class Tail: View
{
    override scoped(items) int[] select(const int[] items) => items[1..];
}

export int main()
{
    fixed int[3] numbers = { 3, 5, 7 };
    View* v = stackalloc Tail();
    int[] rest = v.select(numbers[..]);
    return rest[0] + (int)rest.length;
}
```

This returns `7`. The call through `View` supplies the receiver, the pointer to the first integer, the length `3` and the address where the result length will go, in that order. The override returns a pointer to the second integer and writes `2` to the result length. The caller reads `5` through the returned pointer. See [expanded parameters and results][expanded-parameters-results] for other component layouts.

A [function pointer or delegate][function-method-references] bound to a virtual method targets the same dispatch entry point. In the [shape example](#virtual-methods), binding `delegate int() f = baseShape.area;` and calling `f()` gives `4`. Binding `s.area` has the same effect.

For a [prepared call][prepared-calls-through-callable-values], the statically selected declaration determines whether omitting the buffer requests preparation. The sizing and writing calls use the same receiver and slot. Camp evaluates the receiver, table and required capabilities once. A concrete implementation cannot turn a call through an ordinary declaration into a prepared call. For an async method, [`@awaitwith`][awaitwith-resumeasync] stays with the parameter of the implementation that runs the body.

<a id="published-class-methods"></a>

### 5.8.3 Virtual methods across modules

A class’s [published API][exported-type-relationships] omits `virtual` and `abstract` on the class. A visible virtual or abstract method appears once, as an ordinary method on the class that first declares it. An override has no separate entry.

For example, if a library exports the two classes and the `area` method from the [shape example](#virtual-methods), the caller sees `area` on `Shape`. A call on a `Square` still reaches the override. Camp and native callers use the declaring method’s entry point. The library never exports the class table. The caller neither reads that table nor overrides the library’s slot.

An imported abstract class cannot be constructed or used as a base, even for a [shadow class](#shadow-classes). The absence of the `abstract` keyword in the published declaration does not grant either operation.

Only the root exposes the hierarchy’s destructor entry point. A consumer deleting an owned derived instance calls the root’s `destroy` operation. The library runs the appropriate [destructor chain][inherited-lifecycle-behavior] and releases the allocation once. Override bodies and the mechanism used to dispatch destruction stay inside the library. See [native lifecycle boundaries][native-lifecycle-boundaries].

<a id="overrides"></a>

## 5.9 Overrides

Use `override` to replace an inherited virtual implementation or fill an abstract slot. Use `sealed` in its place to do the same and prevent further replacement. Neither modifier can introduce a slot or replace an ordinary method. Look through intermediate classes to the nearest implementation. A sealed implementation remains final even across a class that simply inherits it. The same rule applies to virtual destructors.

**INVALID:** In the [constructor example](#class-dispatch-tables), adding `override int value() => 5;` to `Leaf` tries to replace the method sealed by `Middle`.

The declaration that introduces the slot determines visibility for the entire chain. Writing `internal`, `public` or `export` on an override or sealed implementation is an error. A derived class can call an override body directly with `base` only within the same module, and only in the same file for a file-private slot.

Match the [signature exactly][override-compatibility], including receiver, parameter modes, result, constness dependencies, calling convention and [overload family shape][overload-family-shape]. An override can [promise more about lifetimes][override-compatibility]. The variance allowed for callable conversions does not apply here.

Defaults can be omitted or repeated with text identical to the inherited defaults. Calls through the base use its declaration. An override must cover the [availability of the slot][requirements-dispatch]. A broader implementation fills only the existing slot and cannot be used as an independent method outside it.

<a id="virtual-generic-bases"></a>

### 5.9.1 Overrides of generic base methods

A virtual, abstract, overriding or sealed method can use its class’s type parameters. It cannot declare its own. Substitute the [class arguments][type-substitution] through each intermediate base before checking the override, including arguments with an [integer representation][integer-carriers].

```camp
abstract class Reader<T> { abstract int read(T* value); }
abstract class Middle<U>: Reader<U> { }

sealed class IntReader: Middle<int>
{
    override int read(int* value) => *value;
}

export int main()
{
    int n = 7;
    Reader<int>* r = stackalloc IntReader();
    return r.read(&n);
}
```

This returns `7`. At `IntReader`, the inherited `T*` has become `int*` through `Middle<int>`. The table retains the type parameters and contract of `Reader<T>`. At the [native boundary][generic-calling-conventions], the slot accepts the erased pointer as `void*`. The implementation expects `int*`. A typed adapter receives the slot’s arguments, passes the same address as an `int*` and delivers the method’s result in the slot’s representation.

**INVALID:** Changing the override’s parameter to `short* value` leaves the abstract `read(int*)` slot unimplemented.

<a id="receiver-relative-types"></a>

## 5.10 Receiver-relative types

The result `this` promises [the receiver itself][receivers-this]. Use it as the entire result of a receiver-bearing method. Lifecycle declarations cannot use it. A direct call or bound reference preserves the static receiver’s qualification, address domain and lifetime. An unbound reference keeps the declared receiver representation.

`classtype` names the class relative to the call. An instance call uses the receiver’s static class. A static call uses the class qualifying the method. In a sealed class only the enclosing class can apply.

```camp
class Base
{
    classtype* self() { return (classtype*)this; }
}

class Derived: Base { int n; }

export int main()
{
    Derived* d = stackalloc Derived();
    Derived* same = d.self();
    same.n = 3;
    return d.n;
}
```

This returns `3`. The inherited method’s result is `Derived*` at this call. Through a `Base*` receiver the static result would be `Base*`.

Inside a class, use `classtype` in method signatures, locals and casts, including composed types. It cannot declare fields, globals, aliases, newtypes or interface members. Virtual, abstract, overriding and sealed signatures allow it only in the return or a direct output. Inputs and nested callable, iterator and async positions could otherwise require a base caller to provide a derived value.

A relative value can widen to the enclosing class. The reverse requires an explicit cast allowed by the [conversion rules][class-interface-conversions], except when returning `this`. A copy keeps the relative identity. A conversion to the ordinary base type loses it. Both arms of a conditional must qualify. A call on an ordinary base receiver cannot restore it.

The same static rebinding applies to a direct `out` parameter. Native signatures substitute the enclosing class throughout, including inside nested callable types where permitted. A virtual slot uses the concrete ABI type of the class that introduced it. Override matching compares the source `classtype` contract, even though the override binds it to a different enclosing class. [Source metadata][metadata-identity-source-representation] preserves the relative spelling. The special [type-name default][type-name-capabilities] uses this distinction.

<a id="extern-classes"></a>

## 5.11 Extern classes

An `extern class` describes an object whose representation and ownership are supplied externally. It cannot declare instance fields or participate directly in Camp’s virtual hierarchy. Its declaration cannot be `virtual`, `abstract` or `sealed`. Its constructors and destructors must themselves be `extern`. An extern class can derive only from another extern class.

Listing an interface on an extern class promises a [native accessor][class-implementations] for that interface and its bases. The native implementation supplies the interface views. Camp cannot add table pointers to the external layout.

Within one module, a non-extern class can extend an extern base without shadow data under these restrictions.

- Declare the derived class `escaped`, whether or not the extern base explicitly says `escaped`.
- Do not declare the derived class virtual or abstract, add virtual members, implement interfaces, add instance fields or declare a destructor.

Creating such an object uses the extern base’s creation operation. `new` calls it once, with the arguments of `base(...)`, and uses the object it returns; Camp allocates nothing of its own. The arguments of `base(...)` cannot use `this`, since no object exists yet. The constructor bodies then run, base first. If the operation returns null, the result is null and no constructor body runs. `delete` calls the extern base’s destructor, and is an error when that base declares none.

This permits methods on the existing representation without requiring space in the foreign object. Across a module boundary only a [shadow class](#shadow-classes) can extend a class. Ordinary derivation would need access to the base’s private layout and initialization and destruction helpers. Consumers use the published [creation and destruction contract][native-lifecycle-boundaries].

<a id="shadow-classes"></a>

## 5.12 Shadow classes

A `shadow class` adds state and behavior to an object without changing the object’s physical layout. The object keeps its address. A separate allocation, called the *shadow data* or *attachment*, holds the additional state. A library can therefore pass the original object to a callback and the callback can still work with the added state.

Write `shadow` before `class` and name a direct base. The shadow class can be ordinary, virtual or abstract, declare fields and implement interfaces. It cannot be sealed or declare a destructor. Create an instance with [`new` or the corresponding creation operation][heap-allocation-new]. Direct destination construction and `stackalloc` are errors.

The shadow class is implicitly [escaped](#escaped-class-receivers). This applies to its receiver and to the storage in the attachment. A constructor or method can use a scoped argument during a call, but cannot keep it in a shadow field unless it meets the [retention requirements][fields-containing-objects].

Within a module, a direct non-shadow base must be non-virtual and non-abstract. When the nearest non-shadow base belongs to the same module, the shadow class must be file-private or `internal`. Descendants still obey the [base visibility limit](#base-classes). An [imported base](#shadow-module-layers) has a different visible surface.

Diagnose an invalid shadow modifier or base at the declaration, an incompatible hook at its attribute or signature and an inaccessible field at the access. A missing constructor argument belongs at the construction call.

The shadow pointer and `this` denote the original object. An [upcast to a visible base][class-interface-conversions] preserves the pointer value. There is no checked downcast that establishes whether an arbitrary base object has the expected attachment. Finding a non-null opaque pointer cannot establish its type.

Base methods remain callable. Access to non-shadow instance fields through a shadow receiver is an error, even in a descendant. A pointer typed as the ordinary base retains ordinary field access. Inherited shadow fields remain accessible.

<a id="shadow-storage-base-hooks"></a>

## 5.13 Shadow storage and base hooks

The base must offer a way to store and retrieve the attachment pointer. The [attributes][built-in-attributes] identify the two hooks, so their names can vary. Each hook must have exactly one eligible match after ordinary lookup and overload filtering. Instance methods, extern methods and visible [instance extensions][extension-methods], including extensions declared by the consumer, can qualify.

Start at the nearest base seen as non-shadow. A hook’s receiver must be that base or one of its ancestors declared in the same module as that base. Ignore candidates on other receivers. This keeps a [downstream attachment](#shadow-module-layers) from overwriting a pointer already in use.

| Hook | Required contract |
|---|---|
| `@getshadow` | Callable through a const receiver. No ordinary arguments. Returns `escaped void*`. |
| `@setshadow` | Callable through a mutable receiver. Returns `void` and takes one `escaped void*` value. |

Neither hook accepts optional or output parameters. Any [target type specifier][type-specifiers] must allow the attachment pointer to pass through both hooks in its original address domain. A typed pointer cannot take the place of `void*`. A missing or ambiguous hook is an error. A missing hook diagnostic identifies the required base.

Here the host reserves one field for the opaque pointer.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

class Host
{
    escaped void* data;
    Host() {}

    @getshadow
    escaped void* getShadow(const this) => this.data;

    @setshadow
    void setShadow(escaped void* value) { this.data = value; }
}
```

`Host` only stores and returns the pointer. Camp supplies the typed view of the attachment. [Construction][base-construction] creates the first non-shadow base once, allocates and zeroes the most-derived shadow data in the selected [allocation context][allocation-contexts-within] and installs it through the setter before any shadow constructor body runs. The base shadow constructor initializes its part first. No intermediate constructor replaces the attachment.

The [constructor selected from source arguments][constructors] stays selected when an argument expands into several native components. Only arguments intended for the base go to its creation operation. A supplied allocator reaches the constructor once. The hooks have no responsibility for allocating or releasing the attachment.

Each evaluated shadow field access calls the getter once. Two separate reads make two calls, even in the same method. Entering a method alone makes no call. Dispatch and interface conversion can also need the attachment. A const receiver gives a read-only view of the shadow data, even though the getter returns an opaque pointer. A null attachment is invalid instance state. Camp does not guarantee a null check at each access.

<a id="shadow-inheritance-dispatch"></a>

## 5.14 Shadow inheritance and dispatch

Within one module, all shadow classes in the chain share one attachment. A derived layout begins with the complete base shadow layout. This lets a base method find its fields at the same offsets in every descendant. A descendant of a virtual or abstract shadow must be virtual or abstract, even if it inherits every implementation.

The following declarations complete the [`Host` example](#shadow-storage-base-hooks).

```camp
interface Score { int score(); }

virtual shadow class Counter: Host, Score
{
    int count;
    Counter(int n) { this.count = n; }
    virtual int score(): Score => this.count;
    void release() { delete shadow; }
}

virtual shadow class Bonus: Counter
{
    int extra;
    Bonus(int n, int extra) { base(n); this.extra = extra; }
    override int score() => base.score() + this.extra;
    void detach() { delete shadow; }
}

export int main()
{
    Bonus* b = new Bonus(3, 4);
    Counter* c = b;
    Score* s = b;
    int total = c.score() + s.score();
    b.detach();
    delete b;
    return total;
}
```

This returns `14`. The `Host` object holds one pointer to the attachment. The attachment contains the inherited `count`, the added `extra`, the class table pointer, the `Score` slot and a pointer back to the object. The two calls reach the same override by different routes.

For example, a native layout can name the attachment `Bonus_ShadowData`, its back-pointer `__shadow_this` and the two dispatch fields `_vt` and `_vt_Score`. The attachment type and back-pointer names are private implementation details. The dispatch fields follow the [class](#class-dispatch-tables) and [interface][class-implementations] rules. A generated attachment or helper must have a distinct name in its own scope.

| Call | How it reaches the implementation |
|---|---|
| `c.score()` | Virtual dispatch reads the class table from the active attachment. Its `Counter.score` slot selects `Bonus.score` on the original object. |
| `s.score()` | The [interface pointer][interface-pointers] points into the attachment. The interface entry recovers the containing data and its stored object pointer. It invokes `Counter.score` on that object, which dispatches to `Bonus.score`. |

In each call, `base.score()` reads `count` from the inherited prefix and the override adds `extra`. Both field reads use the ordinary shadow getter. The original object is still the receiver throughout.

**INVALID:** Reading `b.data` would access a non-shadow field through a shadow receiver. With `Host* h = b;`, the expression `h.data` is valid here because the definition of `Host` is visible.

The [`delete shadow;` statement][shadow-destruction] in `detach` releases the whole attachment, including the inherited prefix. The interface pointer becomes invalid when either the attachment or the object ceases to exist. The final `delete b` releases the host. In general the base’s lifecycle protocol determines when to release the attachment and who clears the stored pointer. Deleting the host alone does not guarantee either action.

<a id="shadow-module-layers"></a>

### 5.14.1 Shadow classes across modules

Both static and shared references present an exported shadow class as an ordinary extern class, even when its hooks are exported. The [published class](#published-class-methods) also hides virtual and abstract modifiers. An imported concrete class can support a new shadow hierarchy even if its own methods dispatch virtually inside the library. The consumer cannot override those hidden slots. An imported abstract class cannot serve as a base.

The shared prefix ends at the module boundary. The producer creates its object and installs any attachment it owns. A downstream shadow class installs a separate block through its own eligible hooks. It cannot extend the producer’s block or reuse the hooks that already hold it.

| Module | Declarations | Where the state lives |
|---|---|---|
| A | An ordinary host with hooks | The host provides a place for the first attachment pointer. |
| B | A shadow over A’s host and a second shadow derived from it | The two shadows share one block. B can offer another hook pair for downstream use. |
| C | A shadow over B’s exported descendant | C needs hooks on the imported descendant or an ancestor declared in B. Extensions in C can supply them. A’s hooks are ineligible. |

Releasing C’s block leaves B’s block and the host intact. Each layer follows its own cleanup protocol. See [exported type relationships][exported-type-relationships] for the consumer’s view. [Source metadata][metadata-identity-source-representation] can retain the original shadow declaration. The attachment type, table fields and dispatch helpers are private [generated declarations][generated-declarations].

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[awaitwith-resumeasync]: 4-05-asynchronous-functions.md#awaitwith-resumeasync
[base-construction]: 3-06-construction-allocation-destruction.md#base-construction
[built-in-attributes]: 5-01-attributes-documentation-testing.md#built-in-attributes
[class-implementations]: 3-08-interfaces-dynamic-dispatch.md#class-implementations
[class-interface-conversions]: 2-03-conversions-casts.md#class-interface-conversions
[construction-destination-storage]: 3-06-construction-allocation-destruction.md#construction-destination-storage
[constructors]: 3-06-construction-allocation-destruction.md#constructors
[copyable-non-copyable-types]: 2-01-types-values-storage.md#copyable-non-copyable-types
[default-arguments]: 3-01-functions-parameters-calls.md#default-arguments
[escaped-types]: 3-04-lifetimes-escaping-values.md#escaped-types
[expanded-parameters-results]: 5-03-native-interoperability.md#expanded-parameters-results
[exported-type-relationships]: 5-02-exported-apis-module-compatibility.md#exported-type-relationships
[extension-declaration-limits]: 3-02-members-methods-properties.md#extension-declaration-limits
[extension-methods]: 3-02-members-methods-properties.md#extension-methods
[fields-containing-objects]: 3-04-lifetimes-escaping-values.md#fields-containing-objects
[function-method-references]: 4-02-callables-lambdas-captures.md#function-method-references
[generated-declarations]: 5-02-exported-apis-module-compatibility.md#generated-declarations
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[generic-calling-conventions]: 5-03-native-interoperability.md#generic-calling-conventions
[heap-allocation-new]: 3-06-construction-allocation-destruction.md#heap-allocation-new
[hidden-representation-details]: 5-02-exported-apis-module-compatibility.md#hidden-representation-details
[inherited-lifecycle-behavior]: 3-06-construction-allocation-destruction.md#inherited-lifecycle-behavior
[integer-carriers]: 4-01-generics-representations-capabilities.md#integer-carriers
[interactions-virtual-methods]: 3-08-interfaces-dynamic-dispatch.md#interactions-virtual-methods
[interface-pointers]: 3-08-interfaces-dynamic-dispatch.md#interface-pointers
[interface-tables]: 3-08-interfaces-dynamic-dispatch.md#interface-tables
[member-lookup]: 3-02-members-methods-properties.md#member-lookup
[member-visibility]: 1-02-names-namespaces-visibility.md#member-visibility
[metadata-identity-source-representation]: 5-02-exported-apis-module-compatibility.md#metadata-identity-source-representation
[native-lifecycle-boundaries]: 5-03-native-interoperability.md#native-lifecycle-boundaries
[native-symbols-default-naming]: 5-03-native-interoperability.md#native-symbols-default-naming
[overload-family-shape]: 3-01-functions-parameters-calls.md#overload-family-shape
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[override-compatibility]: 3-03-constness-signature-compatibility.md#override-compatibility
[passing-outputs]: 3-01-functions-parameters-calls.md#passing-outputs
[prepared-calls-through-callable-values]: 4-03-prepared-results-string-interpolation.md#prepared-calls-through-callable-values
[receiver-constness]: 3-03-constness-signature-compatibility.md#receiver-constness
[receivers-this]: 3-02-members-methods-properties.md#receivers-this
[requirements-dispatch]: 1-03-configuration-availability.md#requirements-dispatch
[shadow-destruction]: 3-06-construction-allocation-destruction.md#shadow-destruction
[static-classes]: 3-02-members-methods-properties.md#static-classes
[struct-implementations]: 3-08-interfaces-dynamic-dispatch.md#struct-implementations
[type-name-capabilities]: 4-01-generics-representations-capabilities.md#type-name-capabilities
[type-specifiers]: 5-03-native-interoperability.md#type-specifiers
[type-substitution]: 4-01-generics-representations-capabilities.md#type-substitution
[typed-witnesses]: 3-08-interfaces-dynamic-dispatch.md#typed-witnesses

<!-- /references -->
