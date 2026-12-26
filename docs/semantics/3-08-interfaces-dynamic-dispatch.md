<a id="interfaces-dynamic-dispatch"></a>

# 8. Interfaces and dynamic dispatch

This section describes how types implement interfaces and how Camp selects an implementation for an interface call.

See [Virtual methods][virtual-methods] for dispatch through a base class.

## Contents

- [8.1 Interface declarations](#interface-declarations)
- [8.2 Interface inheritance](#interface-inheritance)
- [8.3 Required, defaulted and optional members](#required-defaulted-optional-members)
- [8.4 Explicit implementation and ascription](#explicit-implementation-ascription)
- [8.5 Struct implementations](#struct-implementations)
- [8.6 Class implementations](#class-implementations)
- [8.7 Interface constructors and destructors](#interface-constructors-destructors)
- [8.8 Interface pointers](#interface-pointers)
- [8.9 Interface conversions](#interface-conversions)
- [8.10 Dynamic dispatch](#dynamic-dispatch)
- [8.11 Interface tables](#interface-tables)
- [8.12 Constructed generic interfaces](#constructed-generic-interfaces)
- [8.13 Typed witnesses](#typed-witnesses)
- [8.14 Interactions with virtual methods](#interactions-virtual-methods)

<a id="interface-declarations"></a>

## 8.1 Interface declarations

An interface names a contract that a struct or class can implement. Each method declares a *slot*, a place in that contract for a callable implementation. The interface also includes its inherited slots and any declared [lifecycle operations](#interface-constructors-destructors).

A method’s contract includes the receiver, parameter modes, result, error channel, generic parameters, capability arguments, calling convention, qualifiers and lifetimes. An [overload family][overload-families] contributes concrete entries. Preserve its selector and the parameters preceding it.

```camp
interface Counter { int read(); }

struct Item: Counter
{
    int value;
    int read(): Counter { return this.value; }
}

export int main()
{
    Item item = { 7 };
    Counter* view = item;
    return view.read();
}
```

This returns `7`. The type lists `Counter` and the method identifies the slot it implements. The call uses the original `item`.

<a id="interface-inheritance"></a>

## 8.2 Interface inheritance

An interface can inherit only from interfaces. List each direct base once. A second occurrence is an error there. Inherited slots retain their declaring interface and relative order. A diamond that reaches the same declaration by two paths does not create two obligations.

A derived interface cannot redeclare an inherited ordinary name, duplicate an inherited overload entry or change an ordinary method to a family or the reverse. Diagnose this at the declaration. Two unrelated bases can independently supply the same name. Resolve that ambiguity at the use, for example through the intended base interface. A member that an interface declares also cannot have the name of one of its direct base interfaces.

A pointer to an interface converts to its first base, and on through first bases, without a call. Every other base needs an accessor that the derived interface declares, such as `scoped Writer* getWriter();`. Its name is `get` followed by the base’s name and its result is `scoped`. The conversion calls it, except that a null pointer stays null. Without the accessor the conversion is an error. A class that implements the interface gets the accessor generated and cannot write it. A struct writes it like any other member.

```camp
interface Reader { int read(); }
interface Writer { int write(); }

interface Stream: Reader, Writer
{
    scoped Writer* getWriter();
}

class Log: Stream
{
    int read(): Reader => 1;
    int write(): Writer => 2;
}

export int main()
{
    Log* log = stackalloc Log();
    Stream* both = log;
    Reader* input = both;
    Writer* output = both;
    return input.read() * 10 + output.write();
}
```

This returns `12`.

An escaped interface can inherit ordinary interfaces. Inheriting an escaped interface requires declaring the derived interface [escaped][escaped-types] too.

<a id="required-defaulted-optional-members"></a>

## 8.3 Required, defaulted and optional members

| Interface declaration | What fills the slot |
|---|---|
| Method without an initializer | A compatible explicit or inherited implementation is required. |
| Method with a function initializer | A compatible implementation takes precedence. Otherwise use the named default. |
| Method initialized with `null` or `default` | The slot can remain empty. |

A default names a visible free function, receiver extension or static method of a struct, class or static class. A qualified owner is allowed. Check the target with the declaring interface receiver added to the signature. A body, lambda or delegate value cannot serve as this initializer. Selection occurs when establishing the implementation.

```camp
interface Sink
{
    int write(int n);
    int twice(int n) = twiceDefault;
    void extra(int n) = null;
}

int twiceDefault(Sink* this, int n) => this.write(n) + this.write(n);

struct Plain: Sink
{
    int write(int n): Sink => n;
}

export int main()
{
    Plain p = default;
    Sink* s = p;
    if (s.extra.call != null) s.extra(1);
    return s.twice(3);
}
```

This returns `6`. The default calls `Plain.write` twice. The optional method is absent. Test the [call pointer][delegates] before invoking an optional method. An ordinary call does not insert a check for an empty slot.

<a id="explicit-implementation-ascription"></a>

## 8.4 Explicit implementation and ascription

An implementation marker after the parameter list identifies the contract. Write `: Counter` for the corresponding method name or `: Counter.read` to name the member explicitly. The latter lets a differently named method fill the slot. An unambiguous inherited member can be identified through the derived interface.

**INVALID EXAMPLE:** The method has the right name and signature but lacks the implementation marker.

```camp
interface Sink { void write(int n); }
struct Plain: Sink { void write(int n) { } }

export int main() => 0;
```

Write `void write(int n): Sink { }`. A marker naming an unimplemented interface, an ambiguous slot or a slot already filled by another method is also an error. Identify the affected requirement and candidate at the declaration.

Use [signature compatibility][signature-compatibility] after substitution. An omitted calling convention can inherit the slot’s convention. Explicit [`_targetcall`][calling-convention-specifiers], even through an alias, selects the target default and must match. A broader implementing type conforms only where the interface is available. Every required method needs an implementation [at least as available][requirements-dispatch] as the slot and valid signature types throughout that region.

<a id="struct-implementations"></a>

## 8.5 Struct implementations

A struct supplies compatible methods on its own storage. Converting an addressable mutable struct or mutable struct pointer to an interface creates a temporary with two fields. `_vt` points to the interface table. `ctx` points to the original struct. For a struct lvalue, use its address. For a struct pointer, use the pointer value itself. The interface pointer addresses `_vt` in the temporary. Keep both the temporary and the struct alive throughout use.

```camp
interface Increment { void step(); }
struct Count: Increment
{
    int n;
    void step(): Increment { this.n++; }
}

export int main()
{
    Count c = default;
    Increment* p = c;
    p.step();
    return c.n;
}
```

This returns `1`. The write reaches `c.n` through `ctx`. The temporary holds no copy of `c` and adds no fields to `Count`.

A struct cannot implement an escaped interface directly or through inheritance, even if an individual struct lives in global or heap storage. It can implement an ordinary interface with individually restricted receivers. A manually maintained slot and accessor with sufficiently durable storage can supply a view. They do not confer conformance, an implicit conversion or generic evidence.

<a id="class-implementations"></a>

## 8.6 Class implementations

When a class implements `Reader`, Camp supplies an accessor named `getReader`. The ordinary class layout reserves a table-pointer field named `_vt_Reader`. The accessor returns a view pointing to that field. A class implementing several interfaces needs a separate slot for each distinct view. The [class dispatch field][class-dispatch-tables] `_vt` serves a different purpose.

These generated names use only the interface’s own name, so the interfaces of one class or struct, their base interfaces included, need distinct names. `Audio::Reader` and `Files::Reader` on one type are an error. An interface that is reached twice is fine, and so is a base class whose name matches an interface’s.

Whether Camp code may [read or replace the table pointer directly][dispatch-lookup] remains an open design question. The accessor is available independently of that decision.

```camp
extern escaped void* malloc(nuint size);

interface Reader { int read(); }

class Meter: Reader
{
    int read(): Reader => 7;
}

export int main()
{
    Meter* m = stackalloc Meter();
    Reader* view = m.getReader();
    return view.read();
}
```

This returns `7`. Writing `Reader* view = m;` obtains the same view here. The explicit call uses a generated Camp method. Its default native name is `Meter_getReader`. The [witness][native-dispatch-names] for `Meter` and `Reader` has a separate name, `Meter_Reader`.

An inherited implementation uses its owning base’s storage. Restating the same interface or adding a more derived interface reuses shared slots and accessors. A derived class cannot fill an optional slot that the base left empty once the base established its interface layout.

An extern class listing an interface relies on a native accessor for it and the corresponding base interfaces. The native side supplies those views. Listing the interface does not generate default implementations or table storage in the external object.

An escaped interface requires an escaped receiver for every member and for obtaining the view. An ordinary interface can specify `escaped this` on individual members. An ordinary class must state that requirement explicitly when implementing such a member. An escaped class can rely on its implicit receiver lifetime. An implementation cannot explicitly strengthen an ordinary receiver to `escaped this`. These restrictions also apply to [bound references][bound-receivers] and direct calls.

<a id="interface-constructors-destructors"></a>

## 8.7 Interface constructors and destructors

An interface constructor requires construction through that contract. Only structs and sealed classes can implement a constructor-bearing interface. A non-sealed class cannot commit future derived objects to the same allocation and construction procedure. An interface destructor requires a matching destruction operation with no result. Neither lifecycle declaration takes a method initializer.

Match the presence of `within` exactly. A [retained allocator][retained-allocators] satisfies a parameterless destruction contract. An implicit allocator policy cannot repair a mismatched slot.

With construction evidence for type parameter `T`, `new T(...)` uses the concrete creation operation, including its allocator and failure behavior. The witness constructor has no receiver and returns an escaped `T*` even where a native table represents the result as `void*`. A requested interface result needs an actual interface conversion. The evidence alone cannot support `stackalloc T`.

A witness destructor receives the concrete `T*`. An interface destruction entry must recover that receiver from its interface context. Use the owning destruction operation, including the correct allocator and a single release. An [interface pointer](#interface-pointers) alone authorizes neither direct lifecycle calls nor deletion. Generic use needs the applicable evidence and escaped ownership.

<a id="interface-pointers"></a>

## 8.8 Interface pointers

An interface pointer addresses an instance’s table-pointer slot. It can differ from the object address even for a sealed class. The slot provides a way to recover the instance for calls. A pointer into a class object shares its lifetime. An ordinary view of a scoped receiver remains scoped.

For a [shadow class][shadow-classes], the slot is in the attachment. Dispatch recovers the containing data and its stored object pointer. The implementation runs on that object and uses the normal field hooks. Losing either the object or the attachment, including through `delete shadow`, invalidates the view.

<a id="interface-conversions"></a>

## 8.9 Interface conversions

A mutable class pointer converts implicitly to an implemented interface. A null class pointer converts to a null view without invoking an accessor, including in the corresponding explicit conversion. Assigning to an interface field performs the same conversion as initializing a local or supplying an argument.

Keep the concrete owner of a fresh allocation before converting it implicitly. Direct implicit conversion from `new` is an error even under parentheses, a concrete pointer cast, `within`, a conditional, an optional or an array initializer. An explicit interface cast requests the view but does not transfer release authority.

A mutable struct lvalue or pointer can provide the [temporary view](#struct-implementations). A struct temporary, a const struct lvalue or a pointer to a const struct or class cannot implicitly provide an interface pointer. A method’s `const this` contract does not change the view conversion. An escaped view needs an escaped source.

Widening to an exact base interface selects its actual base view. Narrowing and unrelated interface casts do not perform dynamic lookup. See [class and interface conversions][class-interface-conversions] for the explicit cast rules and pointer depth.

<a id="dynamic-dispatch"></a>

## 8.10 Dynamic dispatch

Evaluate the receiver once. A call through an interface pointer selects the entry from the instance’s table and supplies the instance context. Preserve the interface declaration’s argument names, [defaults][default-arguments], capabilities, expanded values and error behavior. An `escaped this` slot needs an escaped receiver even if the remaining slots accept scoped views.

A bound reference reads the selected entry at reference formation and keeps its receiver. A reference cannot bypass dispatch just because a concrete implementation is visible. Apply the same rules to constructed interface values in fields, including inherited fields, as to locals.

<a id="interface-tables"></a>

## 8.11 Interface tables

A table preserves the interface’s slot order and base layouts in the [selected configuration][availability-generated-declarations]. Base tables are embedded in declaration order. Project the actual base subtable when needed. Relabeling the entire derived table can select the wrong entry. Preserve the declaring receiver for inherited defaults and the appropriate indirect representation for struct views.

For each slot use the compatible concrete or inherited implementation, then a declared default, then an empty optional entry. If none applies, the implementation is incomplete. Validate each function’s full contract before erasing representation details. An ordinary unbound interface entry has an explicit interface pointer as its first argument. An instance call supplies it automatically. For a call with an [erased result][generic-results-calling-contracts], the receiver comes first, followed by the declared argument components and then the result storage.

The same native layout can hold different entries for interface calls and [witness calls](#typed-witnesses). An adapter is needed when finding the real receiver requires an address adjustment. Different pointer spellings alone do not require one.

In the [`Sink` example](#required-defaulted-optional-members), `s.twice(3)` calls the default with a `Sink*`. The call `vtableof(Plain: Sink).twice(&p, 3)` also returns `6`. Its [witness adapter][native-dispatch-names] receives a `Plain*` and constructs a temporary view for the default.

<a id="constructed-generic-interfaces"></a>

## 8.12 Constructed generic interfaces

See [generic interface implementations][generic-interface-implementations] for a struct that fixes the interface’s type argument while leaving a method generic.

The type arguments are part of an interface’s identity. An implementation of `Check<byte>` must name that construction in its marker. A second construction of the same interface anywhere in the hierarchy is an error. A method’s own type parameter cannot change which interface the owner implements.

Follow the declaring interface through each constructed base. Substitute its owner arguments independently of method inference. For an integer-represented parameter the owner can supply an annotated carrier such as `int<byte>`. The interface identity still uses `byte`. A closed reference must resolve all owner arguments.

For a generic method match type parameters by position, allowing renaming. Require the same arity, including unused parameters, the same representations even under pointers, the same capability kinds, operands and order, and a compatible substituted signature. A concrete specialization cannot fill a generic slot. Diagnose the differing part of the method. Conversions and witnesses must preserve the exact construction, including on a base interface.

<a id="typed-witnesses"></a>

## 8.13 Typed witnesses

A *witness* supplies evidence that a specific type implements a specific interface. For a type parameter `T` and interface `Counter`, `vtableof(T: Counter)` lets the function use that implementation while keeping a `T*` receiver.

```camp
interface Counter { int read(); }
struct Item: Counter
{
    int value;
    int read(): Counter => this.value;
}

int get<T>(T* value, vtableof(T: Counter)) => value.read();

export int main()
{
    Item item = default;
    item.value = 3;
    return get<Item>(&item);
}
```

This returns `3`. The call supplies evidence for `Item`. The pointer passed to `get` still points at the struct.

| Source of an ordinary method | Receiver |
|---|---|
| Bound interface method | Already supplied by the interface view |
| Unbound interface table entry | An explicit pointer to the declaring interface |
| Unbound witness entry | An explicit pointer to the implementing type |

A witness entry whose method takes [`const this`][receiver-constness] accepts a `const T*` receiver. Neither unbound entry accepts the other kind of receiver. A raw cast cannot establish the missing relationship. The witness retains both type identities through copies, forwarding and erased storage, even when different type parameters use the same representation. A witness can outlive an instance. It supplies neither an instance nor [size evidence][size-capabilities].

Prefer the concrete implementation when the receiver already matches. A default method needs an interface view. Adapt a class through its object slot or a struct through a temporary that lasts only for the call. The default cannot retain or return that temporary. See [generic interface capabilities][interface-witness-capabilities].

<a id="interactions-virtual-methods"></a>

## 8.14 Interactions with virtual methods

A class marks the method that first fills the slot. An override or sealing declaration inherits that implementation relationship and must omit the marker, even across intermediate classes. Repeating it is an error at the marker. The interface entry continues to use [virtual dispatch][virtual-methods] for a virtual implementation.

```camp
interface Counter { int next(); }

virtual class Shape: Counter
{
    virtual int area() => 1;
    int next(): Counter => this.area();
}

sealed class Square: Shape
{
    override int area() => 4;
}

export int main()
{
    Square* s = stackalloc Square();
    Counter* view = s;
    return view.next();
}
```

This returns `4`. The interface selects `Shape.next`. Its call to `area` uses the same object’s virtual table and reaches `Square.area`. The interface and class tables answer different questions.

```camp
interface Counter { int read(); }

virtual class Base: Counter
{
    virtual int read(): Counter => 1;
}

sealed class Child: Base
{
    override int read() => 8;
}

export int main()
{
    Child* c = stackalloc Child();
    Counter* view = c;
    return view.read();
}
```

This returns `8`. Here the implementing method itself is virtual. Only `Base.read` carries the interface marker. The inherited slot reaches `Child.read`.

<!-- references -->

[availability-generated-declarations]: 1-03-configuration-availability.md#availability-generated-declarations
[bound-receivers]: 4-02-callables-lambdas-captures.md#bound-receivers
[calling-convention-specifiers]: 5-03-native-interoperability.md#calling-convention-specifiers
[class-dispatch-tables]: 3-05-structs-classes-inheritance.md#class-dispatch-tables
[class-interface-conversions]: 2-03-conversions-casts.md#class-interface-conversions
[default-arguments]: 3-01-functions-parameters-calls.md#default-arguments
[delegates]: 4-02-callables-lambdas-captures.md#delegates
[dispatch-lookup]: 3-05-structs-classes-inheritance.md#dispatch-lookup
[escaped-types]: 3-04-lifetimes-escaping-values.md#escaped-types
[generic-interface-implementations]: 4-01-generics-representations-capabilities.md#generic-interface-implementations
[generic-results-calling-contracts]: 4-01-generics-representations-capabilities.md#generic-results-calling-contracts
[interface-witness-capabilities]: 4-01-generics-representations-capabilities.md#interface-witness-capabilities
[native-dispatch-names]: 5-03-native-interoperability.md#native-dispatch-names
[overload-families]: 3-01-functions-parameters-calls.md#overload-families
[receiver-constness]: 3-03-constness-signature-compatibility.md#receiver-constness
[requirements-dispatch]: 1-03-configuration-availability.md#requirements-dispatch
[retained-allocators]: 3-06-construction-allocation-destruction.md#retained-allocators
[shadow-classes]: 3-05-structs-classes-inheritance.md#shadow-classes
[signature-compatibility]: 3-03-constness-signature-compatibility.md#signature-compatibility
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[virtual-methods]: 3-05-structs-classes-inheritance.md#virtual-methods

<!-- /references -->
