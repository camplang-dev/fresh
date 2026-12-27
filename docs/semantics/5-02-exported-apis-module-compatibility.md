<a id="exported-apis-module-compatibility"></a>

# 2. Exported APIs and module compatibility

A module can offer one set of declarations to code linked with it and a smaller set to clients of a shared library. This section explains how to select those declarations, what a consumer can see and which parts of the contract must survive separate compilation.

[Native interoperability][native-interoperability] describes the corresponding symbols and calling conventions.

## Contents

- [2.1 Public and exported surfaces](#public-exported-surfaces)
- [2.2 Direct exports](#direct-exports)
- [2.3 Export projections](#export-projections)
- [2.4 Projected names and members](#projected-names-members)
- [2.5 Exported type relationships](#exported-type-relationships)
  - [2.5.1 Imported classes](#imported-class-relationships)
- [2.6 Visibility of referenced types](#visibility-referenced-types)
  - [2.6.1 Exported signatures](#exported-signature-dependencies)
- [2.7 Hidden representation details](#hidden-representation-details)
- [2.8 Generic contracts across modules](#generic-contracts-across-modules)
- [2.9 Configuration-dependent APIs](#configuration-dependent-apis)
- [2.10 Preservation of defaults and attributes](#preservation-defaults-attributes)
- [2.11 Generated declarations](#generated-declarations)
  - [2.11.1 Generator state](#published-generator-state)
  - [2.11.2 Lifecycle signatures](#published-lifecycle-signatures)
- [2.12 Metadata identity and source representation](#metadata-identity-source-representation)
- [2.13 Compatibility between declarations and consumers](#compatibility-between-declarations-consumers)
  - [2.13.1 Following a projected call](#projected-call-lowering)
  - [2.13.2 Calling a private implementation through an exported interface](#published-interface-dispatch)

<a id="public-exported-surfaces"></a>

## 2.1 Public and exported surfaces

A Camp API gives another compilation the declarations it needs to check a program. The way a consumer references the provider determines which API it sees. An executable and a library using the same kind of reference see the same declarations.

| Where the reference occurs | Available declarations of the provider |
|---|---|
| Inside the provider | Original declarations under the ordinary [visibility rules][visibility-modifiers] |
| Through a static reference | `public` and directly exported declarations under their source names |
| Through a shared reference | The provider’s direct exports and the names and members selected by its export projections |

A project or package reference is static by default. It passes on the public interfaces of its static dependencies. This includes an indirectly referenced standard library. Omitting a module’s own implicit standard library reference does not hide an explicit or indirect one. [Native name conflicts][symbol-lookup-collisions] still apply.

A shared library can use those dependencies without publishing them. Even a direct export of a static dependency stays inside the absorbing library unless the library establishes its own external contract. The dependency’s declarations and flag settings do not become part of the shared library’s API, native exports or exported metadata.

A saved interface supplied for an existing native library passes through both static and shared references, including transitive paths. Its declarations still belong to their provider.

A shared library’s types are separate from the types of the programs that use it. To use an absorbed dependency’s type in its API, the library must publish the type with an [export projection](#export-projections). To a client the published type belongs to the library. If the client also references the dependency directly, it sees two distinct types. A value of one is not accepted where the other is expected, even if their names and layouts match.

A program cannot reference a shared library if one of the library’s exported declarations conflicts with a declaration of the program or of a module it links statically. The rules are those for two declarations in one module. Two types with the same qualified name conflict, for example, but members of one overload family do not. The error is reported at the reference to the library.

A type from another shared library still belongs to that library. A signature can refer to it without publishing it again.

**Rationale (non-normative).** Why have two surfaces? Several modules can cooperate to implement a library. Publishing every name they use to talk to one another would also commit clients to the library’s choice of dependencies.

<a id="direct-exports"></a>

## 2.2 Direct exports

A direct `export` declares the API at the point of definition. The declaration can have a Camp implementation or describe [external code][external-declarations]. Check the visibility of each member separately.

```camp
export struct Point
{
    int x;
    export int read() => this.x;
    public int doubled() => 2 * this.x;
}
```

A shared client can name `Point`, access `x` and call `read`. A static client can also call `doubled`. The field is part of the struct’s layout. The two methods have their own visibility.

An exported class can keep its constructors private and offer a factory. Its name alone grants no construction or destruction rights. See [lifecycle visibility][lifecycle-visibility].

<a id="export-projections"></a>

## 2.3 Export projections

An *export projection* publishes an existing `public` declaration without repeating its signature. Write `export` and the source name, qualified if necessary. An optional `as` gives the client a different name. The projection can appear in any source file of the module. Its own namespace determines the exported namespace.

```camp
namespace Example;

public int addOne(int value = 2) => value + 1;
export addOne as increment;
```

A shared client can use the following entry point.

```camp
export int main() => Example::increment();
```

This returns `3`. The default `2` is part of the projected signature. The producer and its static clients call `Example::addOne`. The projection creates no source alias for them.

**INVALID EXAMPLE:** This client has only a shared reference to the example above. The original name is absent from that API.

```camp
export int main() => Example::addOne();
```

Calling `Example::increment()` uses the published name. The same code with `Example::addOne()` is valid through a static reference.

A projection can select a class, struct, interface, enum, newtype, type alias, inline constant, function without a `this` parameter or [eligible type member](#projected-names-members). Struct fields and enum values accompany their types. Mutable globals and mutable static fields cannot be projected. A wrapper can expose operations on such storage.

A file-private, `internal` or already directly exported declaration of the projecting module cannot be a projection target. A source declaration can be projected only once in the same artifact. The projected name must also be free in the exported API.

**INVALID EXAMPLE:** Two different external names still select the same declaration twice.

```camp
public int work() => 1;
export work as first;
export work as second;
```

Removing the second projection leaves a single exported function named `first`. To expose a second operation with its own contract, declare a separate function.

<a id="projected-names-members"></a>

## 2.4 Projected names and members

For a type, write the selected members in braces, then any [interfaces](#exported-type-relationships) after a colon, then any type rename. Omitting the braces selects all eligible public members declared in the type. Empty braces select no callable or static members.

```camp
public struct Pair
{
    int x;
    int y;
    public int sum() => this.x + this.y;
}

export Pair {};
```

Both `x` and `y` remain accessible. The shared client cannot call `sum`. Omitting the braces would include it.

```camp
public class Box
{
    int hidden;
    public int getValue(int add = 3) => this.hidden + add;
    public int reset() => 0;
}

export Box { getValue as value } as PublicBox;
```

The external class is `PublicBox`. Clients can call `value` with an explicit argument or use its default of `3`. They cannot name `reset` or access `hidden`. The producer still calls `getValue`.

Select a public member by its source name, optionally followed by `as` and the new name. Write just the name, without its type, modifiers, calling convention or parameter list. A constructor uses the type’s original name and a destructor that name prefixed by `~`. To select one overload use its [concrete callable name][concrete-overload-names]. An ambiguous family name is an error.

A member list cannot select inherited members, compiler-generated helpers or members declared outside the type. Select a separately declared static extension on its own.

```camp
public struct Point { int x; }
public static int Point.scale() => 3;
export Point {};
export Point.scale as factor;
```

The projection of `Point` selects no methods. The last line separately publishes `factor`. Selecting a static member alone does not publish its owner. Any type required by the resulting signature must be [visible to the client](#visibility-referenced-types).

The projected namespace, type and member names determine the [default native names][native-symbols-default-naming]. For example, the default for `PublicBox.value` is `PublicBox_value`. An explicit [`@symbol`][explicit-symbol-names] on the source declaration takes precedence over the default. A projection has no separate symbol override. A forwarding entry that would claim an imported provider’s explicit symbol needs a wrapper with a distinct symbol.

<a id="exported-type-relationships"></a>

## 2.5 Exported type relationships

A class cannot have greater declared visibility than its base. The [visibility order][member-visibility] runs from file-private through `internal` and `public` to `export`. The projected view makes a separate choice. It retains a base relationship when both classes are exposed and omits the link when the base is hidden. Listing a base as a member or an implemented interface is an error.

A directly declared class or struct may implement a less-visible interface. A consumer sees that implementation only when it can see the interface: a static client sees `public` and `export` interfaces, and a shared client sees `export` interfaces. A constructed interface is visible only when its definition and type arguments are visible. An exposed method remains callable without exposing the hidden interface or permitting conversion to it.

A class projection exposes only the implemented interfaces it lists. Each must also be projected into the API. Selecting a method by name does not by itself authorize an interface conversion.

```camp
public interface Readable { int read(); }

public class Meter : Readable
{
    public int read(): Readable => 1;
}

export Readable;
export Meter { read }: Readable;
```

The client can call `read` on `Meter` and convert a `Meter*` to `Readable*`. The provider supplies the accessor for that conversion. A call through the resulting view uses the interface slot address. A [witness call][native-interface-receivers] uses the concrete pointer. Omitting the interface list leaves the conversion out of the projected contract.

An explicit interface list on a **struct projection** is an error. A **directly exported struct** retains its visible implemented interfaces. Consumers use these facts to check implementation markers, conversions and [typed witnesses][typed-witnesses]. A file-private implementation can be described as an external conformance declaration without becoming directly callable. Clients use the producer’s published adapters and tables. See [Calling a private implementation through an exported interface](#published-interface-dispatch).

<a id="imported-class-relationships"></a>

### 2.5.1 Imported classes

A consumer sees a class as an opaque `extern` class, even across a static reference. The API presents a visible virtual or abstract method once as a plain method of its declaring class. It omits the class’s `virtual` and `abstract` markers and the overrides. The provider still [dispatches the call][published-class-methods]. An imported abstract class cannot be constructed or extended.

Only a [shadow class][shadow-classes] can extend an eligible imported class. A producer’s own `shadow` marker disappears at both boundaries, even when it publishes hooks. A downstream layer installs a separate attachment through its own eligible hooks. It cannot reuse the producer’s occupied hooks or extend the existing block. The consumer can supply extension hooks on the imported class or an eligible ancestor from that class’s module. See [shadow module layers][shadow-module-layers].

<a id="visibility-referenced-types"></a>

## 2.6 Visibility of referenced types

A `public` function can accept or return a type that its static client cannot name. The type remains opaque to that client. The client can hold the result and pass it back through another visible function accepting the same type.

```camp
internal struct Hidden { int code; }
public Hidden issue() { Hidden h = { 7 }; return h; }
public int inspect(Hidden h) => h.code;
```

A static client of this module can use type inference.

```camp
export int main() { auto h = issue(); return inspect(h); }
```

This returns `7`. The value keeps its type. The client cannot spell `Hidden` or access its members. The same restriction applies to a file-private type.

**INVALID EXAMPLE:** This static client tries to read a field of the hidden type.

```camp
export int main() { auto h = issue(); return h.code; }
```

Passing `h` to `inspect` lets the defining module read the field. The client does not need a name for the type.

<a id="exported-signature-dependencies"></a>

### 2.6.1 Exported signatures

A shared API has a stricter rule. Each ordinary named type exposed by an export must be available to the shared client, directly or through a projection. A `public` declaration alone does not meet that requirement. A guard on the export does not relax it.

**INVALID EXAMPLE:** `read` exposes `Payload` through a pointer, but the shared API has no declaration of `Payload`.

```camp
public struct Payload { int value; }
public int read(Payload* p) => p.value;
export read;
```

Adding `export Payload;` makes the signature usable. A missing dependency is an error at the declaration, projection or selected member that exposes it. An exported signature cannot silently expose a hidden type absorbed from a static library.

When checking an exported declaration, trace the complete contract.

- Check the receiver, result, parameters, defaults, thrown error, allocation context, async resumer and any types inside a callable or nested generic argument.
- Check selected bases and interfaces in projections, witness operands and signatures, struct fields, enum carriers and newtype representations. A directly declared class or struct need not expose an implemented interface that the client cannot see, as described in [exported type relationships](#exported-type-relationships).
- Preserve the declarations needed to interpret lifetime and constness dependencies, conditional aliases and capabilities. A generated lifecycle entry with a visible allocator parameter needs an accessible `Allocator` type too.

The check stops at an externally representable built-in type or at a deliberately [hidden annotation](#hidden-representation-details). Pointer indirection alone does not hide an ordinary named type.

<a id="hidden-representation-details"></a>

## 2.7 Hidden representation details

An imported class supplies no instance layout. Its own fields and inherited fields are inaccessible. Taking its `sizeof` or allocating it with `stackalloc` is an error. A struct published by name exposes all the instance fields needed for its layout. A visible static member or method on either kind remains usable independently of field access.

An annotation on erased storage or an integer carrier does not by itself require the annotated type to be published. Retain the annotation when visible. When it is private, expose the underlying representation.

```camp
struct Detail { int value; }
enum Kind : int { Start, Stop }

export struct Record
{
    void<Detail>* data;
    int<Kind> code;
}
```

A shared client sees `void* data` and `int code`. The producer still knows the types `Detail` and `Kind`. The field representations stay the same.

In the following table `V` denotes a hidden payload type and `C` an eligible integer carrier.

| Producer declaration | Consumer contract |
|---|---|
| `C<V>` | `C`, including inside pointers, arrays, generic arguments and individual callable slots |
| `void<V>*` | Opaque pointer with the corresponding access qualifiers |
| `in void<V>` or `out void<V>` | Ordinary `const void*` input or writable `void*` output |
| `void<V>[]` parameter | Opaque elements pointer and a `nuint` element count, preserving element constness |
| `void<V>[]` result | Opaque elements pointer with a trailing `out nuint result_length` |
| `void<V>` result | `void` with a final writable `void* __result` after all inputs, allocator, error and capability parameters |

The last form requires suitable caller-owned storage. The API must specify how to size or obtain it. A hidden declaration supplies no usable size. A written [`void[]`][opaque-arrays] remains a counted opaque view in Camp. The split parameter above concerns a hidden annotation.

Hiding a type can change how the consumer spells a call. For a hidden `in void<V>` the consumer supplies a pointer to the input. For a hidden `void<V>` result it must supply the final address explicitly. In both cases the native call already needed that address. Hiding the annotation cannot remove a native argument or turn the operation into a call that discards the result.

A private [callable ascription][callable-compatibility-ascription] also drops out of the consumer view. A reference to the function then has its structural callable type. The producer retains the nominal type where visible. Neither projection changes the native calling convention.

<a id="generic-contracts-across-modules"></a>

## 2.8 Generic contracts across modules

Bind each generic parameter to its declaring type or function and its position. Reconstruct those bindings before interpreting the types that use them. Two unrelated parameters with the same name remain distinct. Preserve the declared [representation][representation-selection], including through aliases. Omitted representation means `void`.

```camp
public struct Box<T: nint> { T* value; }
export Box;
```

The projection publishes the generic definition with its `nint` representation. A projection names the definition without any argument list. Both an open parameter list and a constructed type are errors.

```camp
export T elementAt<T>(const T[] data, nuint index, sizeof(T)) => data[index];
```

The view supplies the element count. To locate `data[index]`, `elementAt` also needs the size of each element. The [size capability][size-capabilities] supplies that size and permits the function to copy the element into the result.

Every declared capability remains part of the published contract, even when the body never uses it. The client must satisfy `sizeof(T)` with a copyable type. Publishing only an unsigned integer parameter would lose that requirement.

Keep each capability’s kind, operand, position and relationship to its declaration. `typenameof` supplies the name of its operand. A [witness][interface-witness-capabilities] identifies both the target type and the exact interface construction. Constructor contracts identify the evidence an instance retains. A size capability has a natural unsigned carrier, a name capability a string and a witness a read-only table pointer. A returned delegate needs its callable contract without exposing the private fields that hold that evidence.

Preserve nested nominal arguments and visible annotations throughout substitution. A reference to a constructed callable newtype has the same identity across a module boundary as in its defining source. Preserve the [result form][callable-compatibility-ascription] at every level, including inside a returned callable. A result returned through erased storage must remain distinguishable from an ordinary return or a trailing `out` parameter. Parameter modes, access and lifetime dependencies, calling conventions and carrier specifiers also remain part of the contract.

<a id="configuration-dependent-apis"></a>

## 2.9 Configuration-dependent APIs

A portable Camp API retains all visible declarations across targets with their [effective requirements][configuration-published-requirements]. Include the combined module condition and the conditions on types, members, slots, aliases and generated contracts. A consumer must establish the same conditions at use.

```camp
requires (OS_WINDOWS)
export int windowsOnly() => 1;

export inline int LIMIT = configured(OS_WINDOWS) ? 8 : 4;
```

The API preserves the guard on `windowsOnly` and the choice in `LIMIT`. On Windows the constant is `8`. On other targets it is `4` and `windowsOnly` is unavailable. Selected native output, discovery and coverage use only the active declarations. An inactive import creates no native reference.

| Boundary | Treatment of configuration |
|---|---|
| Static reference | Pass on the module’s own flag declarations and the choices it makes, including for dependencies. Do not redeclare a dependency’s flags or attribute another module’s choices to this one. An interface for a prebuilt static artifact records the built values. |
| Shared library or executable | Substitute final library flag values throughout guards, aliases, constants and attributes. Drop false declarations and true guards. Preserve target and variant conditions. Publish no internal library flags. |
| Native header | Describe the selected ABI only. |

For a [conditional alias][conditional-type-function-aliases], keep surviving choices in order. Remove the alias if none survive. Otherwise restrict it to the targets where the original choice survives and make the last survivor the fallback. A function alias must carry its common signature, the original arm identities and the type mappings needed to interpret them, even when a mapping was local to the producer. The consumer can narrow the imported type with the same proof as in source.

Apply [test participation][production-test-declarations] separately. An API can retain an unavailable target alternative without publishing a production-ineligible test helper.

<a id="preservation-defaults-attributes"></a>

## 2.10 Preservation of defaults and attributes

Parameter names, order, modes and defaults belong to the callable contract. A client can bind named arguments and omit eligible arguments without the producer’s body. Ordinary constant expressions can be folded. Metadata records a known constant as a literal and keeps any remaining expression with its evaluable parts folded.

```camp
export int sample(int n = 1 + 2) => n;
export uint line(uint at = caller(sourceline)) => at;
```

Omitting `n` supplies `3`. Omitting `at` supplies the line of the **client’s** call. Preserve [`caller` and `sourceof`][caller-information-source-capture] as deferred expressions, including the selector or source argument name. Metadata distinguishes these forms from an ordinary default.

```camp
export scoped(source) int* borrow(const int* source) => source;
```

The API for `borrow` records both `scoped(source)` and the inferred `constof(source)`. A source declaration admits inference. A published signature states the resolved contract. An unqualified scoped pointer or view result in that signature is writable. The same [dependency rule][return-values-output-parameters] applies to `out` destinations. Record the dependency at each affected type level. Compare anchors by parameter position or receiver, independently of their spelling and list order. A consumer cannot drop all but the first contributor of a multi-input dependency.

Carry visible documentation and attributes to the selected declarations. Keep a parameter’s explicit native name separate from its Camp name. Retain `@index`, `@range` and selector positions. Represent a [prepared result][prepared-result-declarations] by its scalar result and the original mutable `prep` parameter with its default and position. In a view that expands the buffer, all its components retain the `prep` modifier. Omitting the buffer creates no additional declaration. Even a name resembling a getter or setter does not make a `prep` method a property.

Publish an [async declaration][asynchronous-declarations] with its result, error contract and ordinary resumer parameter. Source metadata can retain `@awaitwith` and `@noawait`. The external Camp declaration omits those body-specific attributes. Its native completion callback does not replace the Camp result in the API.

<a id="generated-declarations"></a>

## 2.11 Generated declarations

Publish a generated declaration when a consumer needs the contract it represents. An emitted native helper alone creates no Camp name. Leave closure environments, async frames, generic evidence storage, dispatch machinery, shadow attachments and hidden allocator fields private.

A [native name reservation][generated-name-reservations] can still affect a consumer. For example, a class’s interface accessor and a concrete witness pointer can both be required by the published contract. Preserve their [native names][native-dispatch-names] and the adapters needed to call through them. The consumer can use the interface without acquiring source access to a private implementing method or the table’s backing storage.

A [static class][static-classes] appears as a container for visible members and documentation. In a Camp interface the container is written `static class`, without a visibility modifier or `extern`. Its members carry their own visibility and external status. The container contributes a name prefix but no native type, receiver, instance layout, dispatch table or lifecycle entries.

<a id="published-generator-state"></a>

### 2.11.1 Generator state

```camp
export struct iter int count(int n)
{
    while (n > 0) { yield n; n--; }
}
```

A client of `count` needs space for the [struct generator][struct-generators] state and the operations that advance and destroy it. Preserve the exported state’s identity, layout, effective symbol and protocol. Any local that survives suspension in that layout must have an exportable type. Diagnose a hidden type at the local type or, for inferred storage, at the allocation that supplies it. A hidden annotated pointer can become `void*`. Producer code still owns its typed use and cleanup.

A temporary created for one resume does not enter that layout. A [class generator][class-generators] exposes an opaque state identity and the protocol instead. The exported struct layout check does not apply to a private generator or to opaque class state.

<a id="published-lifecycle-signatures"></a>

### 2.11.2 Lifecycle signatures

Publish only accessible construction and destruction operations. A constructor retaining `within this.allocator` appears externally with an ordinary `within allocator` parameter of type `Allocator*`. The field contributes to the provider’s layout but stays private and the retained destructor takes no allocator. Preserve an actual `within` slot wherever the published destruction contract requires one, including interface signatures. Clients use the [provider’s lifecycle contract][native-lifecycle-boundaries] without recomputing it under their own allocator policy. An imported hierarchy exposes destruction through the root alone. The client converts a derived pointer to that root and calls its owning destruction entry. The provider selects the destructor and releases the complete object. Neither the body of an override nor a storage-only teardown helper becomes another public operation.

<a id="metadata-identity-source-representation"></a>

## 2.12 Metadata identity and source representation

An API spelling must resolve to the original declaration in the consumer’s context. Group multiple namespaces in namespace blocks. Do not copy producer `using` declarations into the API. A simple name is sufficient only if it preserves identity, including through the implicit `Std` import. Qualify cross-namespace references and use `global::` where needed.

```camp
namespace Data { export struct Item { int code; } }
namespace View
{
    export int show(Data::Item item) => item.code;
}
```

`show` takes `Data::Item` even if another `Item` is visible to the client. A rename in an export projection must also reach references to the projected type in the other exported declarations.

Metadata distinguishes identity from spelling. An export view uses projected names, selected members and exposed relationships. A public view keeps source names and includes the statically available public contracts. A full source view can also describe private declarations, ascriptions and the original shadow or virtual declarations. An identity-only reference to an omitted declaration supplies no assurance about its members, generic parameters or attributes. A missing identity or an unresolvable reference is an error at the declaration or attribute that requires it. Diagnose a conflicting override or an invalid constant at its source.

| Declaration | Information preserved in the selected view |
|---|---|
| Type | Kind, visibility, external status, generic parameters, bases, implemented interfaces, visible layout, members, lifecycle, attributes and effective symbols |
| Enum, newtype or constant | Enum carrier and every member’s value, including implicit values, underlying newtype, or typed constant value and any residual expression |
| Function or method | Source name, concrete callable identity, result, receiver, ordered parameters, modifiers, defaults, requirements, conventions, implementations and visible ascriptions |
| Property | Underlying function, accessor kind, concrete property name, index and value parameter names, selector position and index or range attributes |
| Callable newtype | Name-first declaration, complete underlying signature, receiver, lifetime, error and capability contracts and callable kind |

```camp
export void write(int id, overload int value) {}
export void write(int id, overload bool value) {}
```

A call uses `write`. The two concrete identities are `writeInt` and `writeBool`. The selector belongs to the second parameter. The native symbol cannot replace that information.

[Expanded values][expanded-values] retain their source types. Preserve array extents, brace initializers and relative `classtype` spelling. A callable newtype preserves its outer kind, any explicit `this`, defaults, source capture and convention specifiers. An iterator factory has a callable signature returning an iterator. An iterator newtype has only the iterator protocol. A [callable conversion][callable-conversions] exposes the destination’s contract. No synthetic property field, result overload, temporary, discard or label becomes an API declaration.

For an ordinary callback function, the metadata indication of async use requires both a visible name ending in `Async` and an [awaitable completion][awaiting-result] as the last parameter. That `once void` callback has at most one ordinary success value, at most one thrown slot and no `out` slot. A matching callback without the suffix remains an ordinary callback API in metadata.

<a id="compatibility-between-declarations-consumers"></a>

## 2.13 Compatibility between declarations and consumers

A separately compiled caller must be able to make the same binding, conversion and availability decisions as a caller with access to the same declarations in source. The provider and caller must also agree on the selected [native call shape][expanded-parameters-results]. These are separate checks.

- Renaming a parameter can invalidate named calls. Changing a default can change what newly compiled callers pass while an existing caller still supplies its old argument.
- Changing the namespace or projection name can change the default native symbol. A forwarding function must preserve the receiver, expanded components, allocator, error, capability and completion slots and the target convention.
- Adding a lifecycle allocator parameter can leave the symbol unchanged while changing every call to it. Changing a representation, witness receiver or result mechanism can likewise invalidate existing calls.
- Matching pointer widths alone cannot establish compatibility between two callable declarations or between a witness and an instance table.

Rebuild the producer and affected consumers together when changing a callable newtype, generic representation, capability contract or native layout. A saved interface and its binary must describe the same configuration. Proving a requirement cannot supply a missing native symbol. A mismatch can still fail when the program links.

<a id="projected-call-lowering"></a>

### 2.13.1 Following a projected call

A producer can publish a function under a different name while keeping its parameters, default and result dependency.

```camp
public scoped(items) int[] rest(int[] items, int start = 1)
{
    return items[start..];
}

export rest as tail;
```

A shared client calls `tail`. The source name `rest` remains available inside the provider and through a static reference.

```camp
export int main()
{
    int[] items = { 3, 5, 7 };
    int[] part = tail(items);
    return part[0] + (int)part.length;
}
```

This returns `7`. The view starts at `5` and contains two elements. The call depends on three different parts of the contract.

| At this boundary | What the caller needs |
|---|---|
| Published Camp declaration | `tail` takes one view and a parameter `start` with default `1`. The result borrows from `items`. |
| Native entry | The entry `tail` receives the elements pointer, count `3`, start `1` and a writable address for the returned count. |
| Return to the client | The entry returns the pointer to the second element and writes `2` to the count destination. The client uses them together as `part`. |

The caller supplies the default before [expanding the arguments][native-argument-order]. If the producer forwards the call to `rest`, the forwarder passes on the supplied start and both components of the input. It must also deliver both parts of the [result][native-result-order]. Changing the default in a later API cannot change the value passed by a client compiled against this one.

<a id="published-interface-dispatch"></a>

### 2.13.2 Calling a private implementation through an exported interface

The following provider exports both the struct and its interface. The implementation of `read` has no visibility modifier.

```camp
export interface Readable { int read(); }
export struct Meter : Readable
{
    int value;
    int read(): Readable => this.value;
}
```

The shared client uses the exported relationship twice. It converts a struct pointer to an interface view and supplies evidence for a generic call.

```camp
int viaWitness<T>(T* p, vtableof(T: Readable)) => p.read();

export int main()
{
    Meter m = default;
    m.value = 7;
    Readable* view = &m;
    return view.read() + viaWitness<Meter>(&m);
}
```

This returns `14`. The first call uses the interface view. The second uses the concrete address and a witness for `Meter: Readable`. Neither call requires direct access to `Meter.read`. The provider supplies the [table entries and adapters][native-interface-receivers] for the two receiver forms. The client must be able to use them even when the provider makes neither call itself.

**INVALID:** Replacing the return expression in this client with `m.read()` tries to call the private implementation directly. Calling `view.read()` uses the exported interface contract.

<!-- references -->

[asynchronous-declarations]: 4-05-asynchronous-functions.md#asynchronous-declarations
[awaiting-result]: 4-05-asynchronous-functions.md#awaiting-result
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[callable-conversions]: 2-03-conversions-casts.md#callable-conversions
[caller-information-source-capture]: 3-01-functions-parameters-calls.md#caller-information-source-capture
[class-generators]: 4-04-iterators-generators.md#class-generators
[concrete-overload-names]: 3-01-functions-parameters-calls.md#concrete-overload-names
[conditional-type-function-aliases]: 1-03-configuration-availability.md#conditional-type-function-aliases
[configuration-published-requirements]: 1-03-configuration-availability.md#configuration-published-requirements
[expanded-parameters-results]: 5-03-native-interoperability.md#expanded-parameters-results
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[external-declarations]: 5-03-native-interoperability.md#external-declarations
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[interface-witness-capabilities]: 4-01-generics-representations-capabilities.md#interface-witness-capabilities
[lifecycle-visibility]: 1-02-names-namespaces-visibility.md#lifecycle-visibility
[member-visibility]: 1-02-names-namespaces-visibility.md#member-visibility
[native-argument-order]: 5-03-native-interoperability.md#native-argument-order
[native-dispatch-names]: 5-03-native-interoperability.md#native-dispatch-names
[native-interface-receivers]: 5-03-native-interoperability.md#native-interface-receivers
[native-interoperability]: 5-03-native-interoperability.md#native-interoperability
[native-lifecycle-boundaries]: 5-03-native-interoperability.md#native-lifecycle-boundaries
[native-result-order]: 5-03-native-interoperability.md#native-result-order
[native-symbols-default-naming]: 5-03-native-interoperability.md#native-symbols-default-naming
[opaque-arrays]: 2-04-arrays-fixed-storage-slices.md#opaque-arrays
[prepared-result-declarations]: 4-03-prepared-results-string-interpolation.md#prepared-result-declarations
[production-test-declarations]: 5-01-attributes-documentation-testing.md#production-test-declarations
[published-class-methods]: 3-05-structs-classes-inheritance.md#published-class-methods
[representation-selection]: 4-01-generics-representations-capabilities.md#representation-selection
[return-values-output-parameters]: 3-03-constness-signature-compatibility.md#return-values-output-parameters
[shadow-classes]: 3-05-structs-classes-inheritance.md#shadow-classes
[shadow-module-layers]: 3-05-structs-classes-inheritance.md#shadow-module-layers
[size-capabilities]: 4-01-generics-representations-capabilities.md#size-capabilities
[static-classes]: 3-02-members-methods-properties.md#static-classes
[struct-generators]: 4-04-iterators-generators.md#struct-generators
[symbol-lookup-collisions]: 5-03-native-interoperability.md#symbol-lookup-collisions
[typed-witnesses]: 3-08-interfaces-dynamic-dispatch.md#typed-witnesses
[visibility-modifiers]: 1-02-names-namespaces-visibility.md#visibility-modifiers

<!-- /references -->
