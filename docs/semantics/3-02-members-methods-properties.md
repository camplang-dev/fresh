<a id="members-methods-properties"></a>

# 2. Members, methods and properties

This section describes how Camp finds members and how method calls, property access and indexed operations use them.

See [Assignment and compound assignment][assignment-compound-assignment] for the operators used in property updates.

## Contents

- [2.1 Instance and static members](#instance-static-members)
- [2.2 Receivers and `this`](#receivers-this)
- [2.3 Member lookup](#member-lookup)
- [2.4 Static extension methods](#methods-declared-outside-type)
  - [2.4.1 What can be declared outside the type?](#extension-declaration-limits)
- [2.5 Instance extension methods](#extension-methods)
- [2.6 Static classes](#static-classes)
- [2.7 Getter and setter recognition](#getter-setter-recognition)
- [2.8 Property access](#property-access)
- [2.9 Property assignment and updates](#property-assignment)
- [2.10 Indexed properties](#indexed-properties)
- [2.11 Index-aware parameters](#index-aware-parameters)
- [2.12 Range-aware parameters](#range-aware-parameters)
- [2.13 Overloaded accessors](#overloaded-accessors)

<a id="instance-static-members"></a>

## 2.1 Instance and static members

An instance field belongs to an object. An instance method operates on a receiver. Name the receiver explicitly, including inside another method of the same type. For example, `this.n` selects the current object’s field. A bare `n` must resolve by ordinary name lookup.

Qualify static fields, methods and inline constants with their type. The same rule applies inside the type, in an externally declared method and in another constant initializer. Static methods have no receiver and cannot declare `this`.

<a id="receivers-this"></a>

## 2.2 Receivers and `this`

The expression to the left of the dot supplies the receiver. A method can access a field through a value or a pointer using the same `.` spelling. A method operating on an addressable struct can update the original struct. A by-value function parameter instead has its own copy.

An ordinary instance method with an omitted receiver takes mutable `this`. A [getter](#getter-setter-recognition) has a different default. An explicit `this` or `const this` selects the required access. In an [escaped class][escaped-class-receivers], the receiver also has an escaped lifetime by default. [Receiver constness][receiver-constness] and [lifetime][parameters-receivers] still apply when a method is called through a property or captured as a callable.

A direct call to `getLength`, `getInterface` or `Length` on a null `List` or `Map` receiver traps. Accessor syntax supplies no null guard.

A method returning plain `this` promises to return its receiver. A chain of these calls keeps the receiver’s static type, including a derived type when the method was declared on a base. Return `this`, optionally parenthesized, or another such chain starting on `this`. Returning an alias, an unrelated pointer or a conditional expression is an error.

An instance extension can make the same promise. Static methods, free functions without a receiver, interface declarations and callable newtypes cannot. Do not add a pointer, array or qualifier to the result spelling. See also [`classtype`][receiver-relative-types].

<a id="member-lookup"></a>

## 2.3 Member lookup

In `x.Value`, the meaning of `x` determines where Camp looks for `Value`. A local or parameter named `x` can supply a receiver even if a type has the same name. An instance field or property with that name does not hide the type in a static access. Access through a generic type requires the appropriate type arguments and capabilities.

A visible member with the written name, including an [inherited member][inherited-members], takes precedence over a property of that name.

```camp
struct Meter
{
    int Value;
    int getValue() => 9;
}

export int main()
{
    Meter m = { 3 };
    return m.Value;
}
```

This returns `3`. The field `Value` wins even though `getValue` would return `9`.

The same precedence applies to assignment, updates, indexing and calls. If the selected member cannot support the operation, the operation fails. Camp does not retry it as a property. A callable newtype has its own members and extensions.

An ordinary field on a fully visible non-extern class needs no separate [visibility modifier][member-visibility] for access from another file. Writing still requires mutable access.

For a [configured receiver][configuration-bound-operations], a field must be accessible in every reachable alternative with compatible types, qualifiers and lifetimes. Its offset can vary. A write must work in every alternative. A property or a varying nominal identity requires a narrower configuration.

<a id="methods-declared-outside-type"></a>

## 2.4 Static extension methods

A static extension method belongs to an owner named in a declaration outside the type. The declaration appears at file scope and includes `static`. The call uses the owner’s name and supplies all ordinary arguments explicitly. There is no receiver.

```camp
struct Point { int x; }
static int Point.twice(int x) => x * 2;

export int main()
{
    Point p = { 3 };
    return Point.twice(p.x);
}
```

This returns `6`. The method receives the coordinate `p.x`. It has no `this` parameter.

**INVALID:** Removing `static` from `Point.twice` leaves an owner-qualified declaration without the required modifier. An [instance extension](#extension-methods) declares its receiver in the parameter list.

The owner can be a visible class, struct, newtype, [static class](#static-classes) or primitive type other than `void` or `untyped`. A namespace qualifier is allowed. An alias, enumeration, interface or constructed type cannot serve as the owner in the declaration.

For a generic owner, the declaration uses the owner’s name without a type argument list. The method’s own type parameters cannot reuse the owner’s parameter names. The call supplies any type arguments needed to identify the constructed owner.

<a id="extension-declaration-limits"></a>

### 2.4.1 What can be declared outside the type?

Both static and instance extensions can provide ordinary methods and [property accessors](#getter-setter-recognition). An extension has its own [visibility][member-visibility]. It cannot change the object’s layout, construction or dispatch.

- A field declared outside its owner must be static. An [inline constant][inline-constants] can also be declared outside its owner. A `const` field and every member of a static class require explicit `static`.
- [Constructors][constructors] and [destructors][destructors] belong inside the type declaration.
- Neither kind of extension can be `virtual`, `abstract`, `override` or `sealed`. An extension cannot add or replace a [virtual method][virtual-methods].
- An extension cannot carry an [interface implementation marker][explicit-implementation-ascription] on behalf of the extended type. An interface can separately name a receiver function as a [default implementation][required-defaulted-optional-members].

<a id="extension-methods"></a>

## 2.5 Instance extension methods

An instance extension is a file-scope function whose first parameter is named `this`. The type of that parameter determines which values can be receivers. The declaration has no owner prefix and no `static` modifier. It shares the [limits on declarations outside the type](#extension-declaration-limits) with static extensions.

```camp
struct Point { int x; }
int twice(in Point this) => this.x * 2;

export int main()
{
    Point p = { 3 };
    return p.twice();
}
```

This returns `6`. The expression `p` supplies the `in Point` argument. The remaining arguments follow the [ordinary call rules][positional-named-arguments].

**INVALID:** `twice(p)` requires an ordinary free function named `twice`. Declaring the extension alone provides only the member spelling.

The extension must be visible at the call. Importing its declaring namespace can make it available. Receiver functions in the root `Std` namespace are available without a separate import of that namespace. Two declarations claiming the same [member symbol][symbol-lookup-collisions] conflict.

Extensions can also operate on primitive types, pointers, array views, optionals and delegates. The receiver participates in [generic inference][generic-call-inference]. For a pointer receiver Camp can take the address of suitable storage, including a view stored in a local or field.

A fixed array or an [annotated erased or carrier type][annotated-storage-conversions] cannot serve as the declared receiver type. A pointer through erased storage still allows the payload’s own methods.

<a id="static-classes"></a>

## 2.6 Static classes

A `static class` groups members under a name. Use the container as the immediate target of member access, with a namespace qualifier if needed. A reference to a static method denotes the function itself and captures no object.

```camp
static class Limits
{
    static inline int HIGH = 8;
    static int getTop() => Limits.HIGH;
}

export int main() => Limits.Top;
```

This returns `8`. Even inside `getTop`, the constant needs its owner.

**INVALID:** Replacing `Limits.HIGH` with `HIGH` leaves the name unresolved.

Put visibility on the members. The container takes no visibility modifier or type parameters. It can have attributes and documentation. Every member must explicitly be static, including fields, constants, accessors and functions declared outside the container. It cannot have instance storage, constructors, destructors, receivers, virtual, abstract, override or sealed members, bases or implemented interfaces.

The container has no value, layout or independent ABI symbol. It cannot be used as a type, including in pointers, calls through callable types, generic arguments, construction, allocation, inheritance, `classtype` or [type queries][type-value-inspection]. Its name prefixes its members’ default symbols. A member can have its own [symbol override][explicit-symbol-names].

<a id="getter-setter-recognition"></a>

## 2.7 Getter and setter recognition

A method named `getValue` with a non-`void` result can supply the property `Value`. A method named `setValue` must return `void` and have a value parameter. Accessors remain methods. An unsuitable shape or an incompatible receiver is an error at the property use even when the method has a valid declaration.

A getter with no written receiver takes `const this`, including when called directly. An explicit mutable receiver requires mutable access in either spelling. A static getter has no receiver.

A [prepared method][prepared-result-declarations] needs explicit call syntax. This applies even when the prepared argument can be omitted and the method looks like an accessor. Diagnose the use at the access and identify the candidate. Such a method has no property or indexer metadata. Its getter receiver convention still applies.

<a id="property-access"></a>

## 2.8 Property access

Reading `c.Value` calls `c.getValue()`. Writing the property calls the setter. Either can exist alone. Access keeps the method’s receiver, substitutions, allocator, error propagation, lifetime and [dependent constness][dependent-constness-constof]. This also applies to extensions, static access, interface calls and virtual dispatch.

A property introduces no field. [Published declarations][metadata-identity-source-representation] describe the underlying method, its accessor kind, property name, index names and setter value name. The property name omits the accessor prefix and any recognized async suffix.

<a id="property-assignment"></a>

## 2.9 Property assignment and updates

A simple assignment requires a setter. Evaluate the receiver, any indices and the assigned expression once. Execute the setter and produce the value passed to it, even if the setter stores a different value. There is no getter call for this assignment.

```camp
struct Counter
{
    int n;
    int getValue() => this.n;
    void setValue(int value) { this.n = value; }
}

export int main()
{
    Counter c = default;
    c.Value = 2;
    int old = c.Value++;
    return old * 10 + c.Value;
}
```

This returns `23`. The setter first receives `2`. The postfix update reads `2`, writes `3` and produces the old value `2`.

A compound assignment or update requires both accessors. Save the receiver and indices, including all their components. Read once before evaluating the right operand, compute the new value and call the setter once. A compound assignment or prefix update produces the new value. A postfix update produces the old one. A skipped branch does none of this work.

**INVALID:** Removing `setValue` leaves the first assignment without a setter. A readable property alone cannot be updated.

<a id="indexed-properties"></a>
<a id="nameless-indexers"></a>

## 2.10 Indexed properties

An indexed getter takes index arguments. In a setter the last ordinary parameter receives the assigned value and the earlier ordinary parameters receive indices. Exclude the receiver, allocator, capabilities, outputs and error parameter when counting these positions. A multi-component value still counts once.

```camp
struct Row
{
    int getItem(int i) => i + 1;
}

export int main()
{
    Row r = default;
    return r.Item[3];
}
```

This returns `4`. The access calls `r.getItem(3)`. An indexed property needs a name. Bare `get` and `set` are ordinary methods. A method named `get` can be called as `r.get(3)`, but it does not change the meaning of `r[3]`.

If `getItems()` takes no indices and returns an array view, `holder.Items[0]` instead calls the getter once and indexes its result. A slice or update uses the same view. Writing one of its elements changes the backing storage, so the property itself needs no setter.

**History (non-normative).** Earlier versions of Camp used `r.[3]` for a nameless property backed by `get` and `set`. The dot distinguished property access from `r[3]`, which [indexes the pointed-to storage][indexing] when `r` is a pointer. The named form `r.Item[3]` makes the same distinction using ordinary member syntax. Camp no longer accepts `r.[3]`.

<a id="index-aware-parameters"></a>

## 2.11 Index-aware parameters

Mark an integral parameter `@index` to accept ordinary indices and [from-end indices][from-end-indexes], including a `^` default. For `^n`, pass the receiver’s length minus `n`. Use a fixed extent, `.length`, `.Length` or an accessible `getLength()`. A missing length is an error at the expression or default that needs it. A plain pointer provides no length.

If the setter’s value parameter has `@index`, the right side of an assignment can use `^n`. Resolve it against the same receiver used for the setter. The assignment produces the resolved index.

<a id="range-aware-parameters"></a>

## 2.12 Range-aware parameters

Mark the first of two consecutive integral parameters `@range`. A single range supplies a start and a count. Resolve omitted bounds, from-end bounds, clamping and reversed ranges as for [slicing][ranges-slicing]. Only a count paired with a preceding `@range` parameter can use a from-end default for the count.

```camp
nuint span(const int[] this, @range nuint start, nuint count) => count;
nuint index(const int[] this, @index nuint i) => i;

export int main()
{
    int[] a = { 1, 2, 3 };
    return (int)(a.index(^1) + a.span(1..));
}
```

This returns `4`. The resolved index is `2`. The range starts at `1` and supplies a count of `2`.

**INVALID:** Removing `@range` leaves `1..` without a range-aware parameter. A missing or nonintegral count is an error on the declaration.

Neither attribute supplies the [element size][size-capabilities] needed for generic address calculations.

<a id="overloaded-accessors"></a>

## 2.13 Overloaded accessors

A family of setters can select an entry by the assigned value. Resolve any preceding `@index` or `@range` arguments first so that the selector occupies the correct position. All entries must agree on those parameters. An indexed getter can likewise select by an independent argument, such as a fallback value.

```camp
struct Cell
{
    int n;
    void setValue(overload int x) { this.n = x; }
    void setValue(overload bool x) { this.n = x ? 1 : 0; }
}

export int main()
{
    Cell c = default;
    c.Value = 3;
    c.ValueBool = true;
    return c.n;
}
```

This returns `1`. The first assignment selects `setValueInt`. The second names the Boolean property directly. The concrete property name comes from the concrete callable name.

If the assigned expression needs a target type, use a cast or the concrete spelling. Bare `null`, `default`, a target-dependent initializer or an untyped lambda cannot select an entry. Diagnose that failure at the assigned expression. See [overload selectors][overload-selectors].

<!-- references -->

[annotated-storage-conversions]: 2-03-conversions-casts.md#annotated-storage-conversions
[assignment-compound-assignment]: 2-02-expressions-operators-inference.md#assignment-compound-assignment
[configuration-bound-operations]: 1-03-configuration-availability.md#configuration-bound-operations
[constructors]: 3-06-construction-allocation-destruction.md#constructors
[dependent-constness-constof]: 3-03-constness-signature-compatibility.md#dependent-constness-constof
[destructors]: 3-06-construction-allocation-destruction.md#destructors
[escaped-class-receivers]: 3-05-structs-classes-inheritance.md#escaped-class-receivers
[explicit-implementation-ascription]: 3-08-interfaces-dynamic-dispatch.md#explicit-implementation-ascription
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[from-end-indexes]: 2-04-arrays-fixed-storage-slices.md#from-end-indexes
[generic-call-inference]: 3-01-functions-parameters-calls.md#generic-call-inference
[indexing]: 2-04-arrays-fixed-storage-slices.md#indexing
[inherited-members]: 3-05-structs-classes-inheritance.md#inherited-members
[inline-constants]: 2-02-expressions-operators-inference.md#inline-constants
[member-visibility]: 1-02-names-namespaces-visibility.md#member-visibility
[metadata-identity-source-representation]: 5-02-exported-apis-module-compatibility.md#metadata-identity-source-representation
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[parameters-receivers]: 3-04-lifetimes-escaping-values.md#parameters-receivers
[positional-named-arguments]: 3-01-functions-parameters-calls.md#positional-named-arguments
[prepared-result-declarations]: 4-03-prepared-results-string-interpolation.md#prepared-result-declarations
[ranges-slicing]: 2-04-arrays-fixed-storage-slices.md#ranges-slicing
[receiver-constness]: 3-03-constness-signature-compatibility.md#receiver-constness
[receiver-relative-types]: 3-05-structs-classes-inheritance.md#receiver-relative-types
[required-defaulted-optional-members]: 3-08-interfaces-dynamic-dispatch.md#required-defaulted-optional-members
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[symbol-lookup-collisions]: 5-03-native-interoperability.md#symbol-lookup-collisions
[type-value-inspection]: 2-02-expressions-operators-inference.md#type-value-inspection
[virtual-methods]: 3-05-structs-classes-inheritance.md#virtual-methods

<!-- /references -->
