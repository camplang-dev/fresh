<a id="generics-representations-capabilities"></a>

# 1. Generics, representations and capabilities

This section describes how generic declarations use type arguments, how Camp represents generic values and which operations require capabilities.

See [Generic call inference][generic-call-inference] for how Camp infers type arguments at a call site.

## Contents

- [1.1 Generic declarations](#generic-declarations)
  - [1.1.1 Classes and structs](#generic-class-struct-members)
  - [1.1.2 Interfaces and their implementations](#generic-interface-implementations)
- [1.2 Type parameters and arguments](#type-parameters-arguments)
- [1.3 Type argument eligibility](#type-argument-eligibility)
- [1.4 Representation selection](#representation-selection)
- [1.5 Void and integer representations](#void-integer-representations)
- [1.6 Type substitution](#type-substitution)
- [1.7 Generic inference](#generic-inference)
- [1.8 Erased storage with `void<V>`](#erased-storage-void-v)
- [1.9 Integer carriers](#integer-carriers)
- [1.10 Copying and placement](#copying-placement)
- [1.11 Size capabilities](#size-capabilities)
- [1.12 Type-name capabilities](#type-name-capabilities)
- [1.13 Interface witness capabilities](#interface-witness-capabilities)
- [1.14 Capability forwarding and retention](#capability-forwarding-retention)
- [1.15 Generic local storage](#generic-local-storage)
- [1.16 References to generic functions and methods](#generic-ascription)
  - [1.16.1 Constructed callable newtypes](#constructed-callable-newtypes)
- [1.17 Generic results and calling contracts](#generic-results-calling-contracts)

<a id="generic-declarations"></a>

## 1.1 Generic declarations

A generic declaration gives names to types that its users will supply. Write the type parameters after the name of the type, function or method. The declaration fixes how each parameter is represented and which operations the body can use. All applications of the declaration share that contract.

```camp
enum Stage: byte { Ready, Running, Done }
struct Pair<T: int> { T first; T second; }

T pick<T: int>(Pair<T>* pair, bool left)
{
    return left ? pair.first : pair.second;
}

export int main()
{
    Pair<Stage> p = { Stage.Ready, Stage.Done };
    Stage result = pick<Stage>(&p, false);
    return result == Stage.Done ? 0 : 1;
}
```

This returns `0`. The struct and the function each declare a parameter called `T`. The call chooses `Stage` for the function, so its first argument must point to a `Pair<Stage>`. Each field occupies an `int` slot. Reading the selected value gives a `Stage`, which the caller can compare with `Stage.Done`.

Each declaration uses its own type arguments to determine a different part of the program.

| Declaration | What the arguments select |
|---|---|
| Class or struct | The types of fields, constructor parameters and members, including any implemented interfaces |
| Interface | A particular contract that an implementation must satisfy |
| Callable newtype | A distinct [callable type](#constructed-callable-newtypes) with the substituted signature |
| Function or method | The signature for a call or [reference](#generic-ascription), including its capability requirements |

<a id="generic-class-struct-members"></a>

### 1.1.1 Classes and structs

A class or struct can use a parameter without knowing the size of the argument. For example, a `Box<T>` can store a pointer to a `T`. Storing a `T` directly would require a [fixed representation](#representation-selection).

```camp
class Box<T>
{
    T* item;
    Box(unscoped T* item) { this.item = item; }
    T* get() => this.item;
}

export int main()
{
    int n = 7;
    Box<int>* box = stackalloc Box(&n);
    return *box.get();
}
```

This returns `7`. The constructor argument `&n` supplies the missing type argument to `stackalloc Box(&n)`. The resulting `Box<int>` has an `int*` field and `get` returns an `int*`. The [`unscoped` parameter][parameters-receivers] allows the box to retain the pointer. Here `n` lives as long as the box.

A constructor call can infer type arguments from its inputs for either a class or a struct. This applies to direct construction, `new` and `stackalloc`. A type written on its own, such as the type of `box`, needs all its arguments. An empty argument list cannot establish a missing type argument.

A generic struct can also hold a view. Reading the view’s length needs no element size. Reading an element does.

```camp
struct Slice<T>
{
    T[] items;
    T first(sizeof(T)) => this.items[0];
}

export int main()
{
    int[] numbers = { 7, 9 };
    Slice<int> s = { numbers };
    return s.first();
}
```

This returns `7`. The call supplies `sizeof(int)` to `first`. Struct methods request the capabilities they use on each call. A class can instead [retain capabilities](#capability-forwarding-retention) supplied to its constructor.

<a id="generic-interface-implementations"></a>

### 1.1.2 Interfaces and their implementations

A generic type can implement an interface in terms of its own parameters. Name the constructed interface in the type’s interface list. A method that supplies an interface slot names the contract it implements after its parameter list. An interface method can introduce further type parameters.

```camp
interface Source<T: int>
{
    T read<U>(U* key);
}

struct Cell<T: int>: Source<T>
{
    T item;
    T read<V>(V* key): Source<T> => this.item;
}

enum Stage: byte { Ready, Done }

export int main()
{
    Cell<Stage> cell = { Stage.Done };
    Source<Stage>* source = &cell;
    int key = 1;
    return source.read<int>(&key) == Stage.Done ? 0 : 1;
}
```

This returns `0`. Constructing `Cell<Stage>` fixes the implemented interface as `Source<Stage>`. Calling `read<int>` selects `int` for the key. The result is still a `Stage`. The names `U` and `V` can differ because both denote the first type parameter of the method.

**INVALID:** Replacing the implementation with `T read(int* key): Source<T> => this.item;` handles only one key type. The interface promises the operation for every permitted key type, even if this client uses only `int`.

Match the number and representations of the method’s parameters, the substituted signature and all capability slots. A method cannot change the interface’s arguments. See [constructed generic interfaces][constructed-generic-interfaces] for inherited contracts and [witnesses](#interface-witness-capabilities) for invoking the implementation through another generic parameter.

<a id="type-parameters-arguments"></a>

## 1.2 Type parameters and arguments

A type parameter belongs to the declaration that introduces it. Its position in that declaration identifies it even when another declaration uses the same spelling. When matching methods on constructed types, first apply the owner’s arguments. Match the methods’ own parameters by position. The distinction survives in inherited members, nested signatures and generated functions.

A *type argument* supplies a type for a parameter. A type such as `Pair<Stage>` is a *constructed type*. Supply the arguments when naming a constructed type. For a function or constructor call, [inference](#generic-inference) can supply arguments the caller leaves out. A static member belongs to its constructed context. It cannot obtain missing arguments or instance capabilities from an unrelated scope.

The argument, its storage and its read type play different roles. `Pair<Stage>` and `Pair<byte>` have the same field widths. They remain different types, even though `Stage` itself has `byte` as its underlying type.

<a id="type-argument-eligibility"></a>

## 1.3 Type argument eligibility

Check each argument against its parameter when constructing a type or specializing a function, whether the argument was written or inferred. Use the selected target’s widths and pointer domains. An argument must satisfy the representation even when the body never reads it.

- A parameter with no representation written can accept copyable and non-copyable types, including classes, structs, pointers, views, optionals and other [expanded values][expanded-values]. It can even accept an [opaque view][opaque-arrays]. No-value `void`, a namespace and an open generic definition cannot serve as arguments.
- An integer representation accepts a fitting integer, Boolean, character, floating-point type, eligible enumeration or scalar newtype over an eligible type. The entire type must fit, even when a particular value would fit in fewer bits. Direct aggregates, expanded values and raw function pointers are ineligible. A newtype cannot hide an ineligible category.
- A data pointer, including a string or interface instance pointer, needs reversible transport in its own target domain. Portable code uses a fitting `nint` or `nuint`. An implementation may reject a fixed-width carrier even when it is wide enough. Broader support is **not yet specified**.

**INVALID EXAMPLE:** The `long` argument is wider than the storage declared for `T`.

```camp
struct Slot<T: int> { T item; }
export int main() => (int)sizeof(Slot<long>);
```

Using `Slot<byte>` gives a valid type. The field still occupies an `int` and the size of this struct is four bytes.

<a id="representation-selection"></a>

## 1.4 Representation selection

Omitting the representation, as in `<T>`, selects *void representation*. The size of a value can vary with the argument. To select fixed storage, write a colon and one of `byte`, `ushort`, `short`, `uint`, `int`, `ulong`, `long`, `nuint` or `nint`. An alias must resolve to a permitted representation. This choice works the same way for types and functions.

An explicit `void`, a pointer type and a requirement such as copyability or interface conformance are invalid in the representation position. A colon inside [`vtableof`](#interface-witness-capabilities) identifies an interface for dispatch.

A generic body is checked for all arguments the declaration admits. A particular application cannot authorize an operation that the body could not otherwise perform.

<a id="void-integer-representations"></a>

## 1.5 Void and integer representations

| Operation on a parameter `T` | Void representation | Integer representation |
|---|---|---|
| Hold a pointer or view | Permitted without knowing the element size | Permitted with the declared stride |
| Pass `T` by value as an input | Invalid | Pass the carrier |
| Copy a value, use `in T` or `out T`, or index a view | Requires checked [size](#size-capabilities) | Layout and copying are intrinsic |
| Store a field of type `T` | Invalid | Uses the carrier |
| Declare a local of type `T` | [Explicit stack storage](#generic-local-storage) and size required | Ordinary local |
| Return `T` | [Caller-provided storage](#generic-results-calling-contracts) | Return the carrier |

Neither choice supplies a type name, an interface implementation, a constructor or a destructor. Check each operation independently. Neither permits an optional payload written `T?`. A whole optional can itself be the argument of a void-represented parameter.

<a id="type-substitution"></a>

## 1.6 Type substitution

Let `A` be the argument for `T` and `R` its declared representation, using `void` for omission. A position that stores or transports `T` uses `R<A>`. A position that names an argument of another type uses `A` and lets that declaration choose its own storage. Apply the distinction at every level, including inside callable signatures.

| Occurrence | Substitution for `T: int` with argument `Stage` |
|---|---|
| `T` as a field | `int<Stage>` |
| `T*` | `int<Stage>*` |
| `T[]` | `int<Stage>[]` |
| `Pair<T>*` | `Pair<Stage>*` |

When substituting into a represented position, replace any existing outer representation. For example, passing a value carried as `int<Stage>` into a `long` representation gives `long<Stage>`. Keep the identity of the payload, including any newtype and all annotations inside its own argument list. Recheck eligibility for the destination.

Forwarding the same abstract parameter with the same representation preserves its storage. A change of representation requires proof that **every** possible argument fits and can be transported. If encoding needs the actual width, signedness or category and the caller lacks it, the transfer is an error. A permitted value conversion does not change a pointer’s stride or resize output storage.

<a id="generic-inference"></a>

## 1.7 Generic inference

[Generic call inference][generic-call-inference] starts with the owner’s arguments and any explicit leading method arguments fixed. Match the supplied arguments to their parameters, including named arguments, before choosing the remaining types.

1. Collect exact bounds from typed outputs, including declarations at the call. An untyped discard supplies none. An output fixes the destination even when written after the inputs. Other inputs must convert to that type.
2. For repeated top-level value or `in` positions without a fixed type, choose the [best common type][best-common-type] of the inputs together. A fitting literal can adapt in either order. A `byte` and `300` give `int`. Independently typed `int` and `uint` conflict. Pointers can acquire `const` or meet at a common base under the ordinary rules. Their lifetimes must agree.
3. For a lone occurrence or a nested pattern, use the first structural match. Remove the qualifiers the pattern itself adds. Matching `const T*` to `const int*` gives `int`. A later disagreement is an error at that argument. Nested storage cannot widen through pointer covariance.
4. Substitute the chosen arguments. Check eligibility, conversions, lifetimes and capabilities. An `in` conversion to a wider type uses storage of the **converted** type.

A top-level [qualifier][qualifier-declarations] on an explicit type argument is an error. Value inference drops top-level `const` and `volatile` but keeps inner qualifiers. Inference preserves newtype identity and never retries with the underlying type. A target fixed independently can allow an ordinary conversion.

Bare `null`, untyped `default` and an empty or otherwise untyped brace list supply no type. An inferable positional list can supply an array type. Structural callable parameters supply no bound. Matching through a derived type’s base or implemented interface supplies none either. A constructed nominal callable can expose its arguments through its declared represented slots. Outside a configuration guard, [selected alternatives][configuration-bound-types] must agree on the inferred binding and every reachable application must be valid.

```camp
int width<T>(in T a, in T b, sizeof(T)) => (int)sizeof(T);

export int main()
{
    byte n = 3;
    return width(n, 300) + width(300, n);
}
```

This returns `8`. The literal `300` forces the common type to `int` in both calls. The `byte` value is converted before its address is passed. Each call measures a four-byte integer.

A missing bound or failure to find a common type is an error at the called name. Diagnose a failed conversion to an established type at the argument.

<a id="erased-storage-void-v"></a>

## 1.8 Erased storage with `void<V>`

For a value type `V`, `void<V>` describes one object containing the whole value. If `V` is an array view, the object holds both the elements pointer and the length. A pointer to the elements component alone cannot stand for that object. `V` cannot be no-value `void` or another bare erased annotation.

Camp retains `V` for lookup, type checking and lifetime analysis. Reading the object produces `V` and a write stores `V`. Its address has type `void<V>*`. A pointer to such storage remains distinct from a distributed pointer even inside a generic argument. At the [native boundary][generic-calling-conventions] the pointer erases to a void pointer. An [API view][visibility-referenced-types] can hide an inaccessible annotation without changing the producer’s type.

Erased storage can occur behind pointers at any depth, as a dynamic array element, as an `in` or `out` slot, as a result and in an explicit `stackalloc` local. A pointer to it can be a type argument. A bare annotation cannot be an ordinary local, field, by-value input or type argument, fixed array element or optional payload. These restrictions apply before substitution. `void<int?>` holds an entire optional in one object. See [arrays of erased values][arrays-erased-values] for stride and access.

```camp
T keep<T>(in T value, sizeof(T)) => value;

export int main()
{
    int? x = 7;
    int? y = keep<int?>(x);
    return y.specified ? y.value : 0;
}
```

This returns `7`. The argument for `T` is `int?`. Both the input and the result use one object holding the integer and its presence flag. The ordinary read restores both components.

<a id="integer-carriers"></a>

## 1.9 Integer carriers

An integer *carrier* stores a payload in a slot of the declared integer type. A carrier can be a local, global, field, argument, result, array element or pointer target. It can itself be a type argument. Its address preserves the carrier annotation. An ordinary value read gives the payload. A carrier cannot be an optional payload, an overload selector or a method receiver.

A handle or identifier can keep its own type in a container that reserves an integer slot for each entry.

```camp
newtype Ticket: ushort;
struct Slot<T: int> { T item; }

export int main()
{
    Ticket ticket = (Ticket)42;
    Slot<Ticket> slot = { ticket };
    Ticket saved = slot.item;
    return (int)saved;
}
```

This returns `42`. The field has represented type `int<Ticket>`. Reading it supplies a `Ticket`, so the function needs a cast to return the number. The same container can hold an enumeration without losing the distinction between that enumeration and its underlying integer.

Encoding places the payload in the low bits and initializes **all** bits. Signed integers sign-extend. Unsigned integers, characters and Booleans zero-extend regardless of the target’s plain character signedness. Enumerations and value newtypes follow the underlying category. Floating-point values keep their exact bits, with zeros above them. Data pointers use reversible target transport. `default` zeros the carrier. Copying like carriers preserves every bit. A permitted change decodes the payload and encodes it again.

```camp
bool same<T: int>(T a, T b) => a == b;
export int main() => same<float>(0.0f, -0.0f) ? 1 : 0;
```

This returns `0`. The two floating-point zeros have different sign bits. Equality of two carriers requires the same representation and payload and compares **every stored bit**, including unused bits. Identical NaN encodings compare equal. Inequality inverts the result. Comparing a carrier with an ordinary value uses its read value.

An open integer parameter supports assignment, `default` and equality or inequality. Its representation grants no arithmetic, ordering, shifts or bitwise operations. In particular, a compound assignment or increment cannot operate on floating-point or pointer bits as an integer. Read a concrete payload into an ordinary local to compute with it.

**INVALID EXAMPLE:** The representation does not guarantee that adding two payloads is meaningful.

```camp
T add<T: int>(T a, T b) => a + b;
```

A function taking and returning ordinary `int` values can use this expression.

<a id="copying-placement"></a>

## 1.10 Copying and placement

**INVALID EXAMPLE:** Even with size available, an unknown-size input cannot be passed by value.

```camp
void take<T>(T value, sizeof(T)) { }
```

An input reference makes the declaration valid.

```camp
void take<T>(in T value, sizeof(T)) { }
```

An erased `in` or `out` parameter receives one storage address. Existing erased objects and ordinary single-object values can supply the address directly. For a [distributed argument][expanded-values], the caller packs the components into one temporary. It preserves an optional’s presence flag or sets it on a lift to present. It copies outputs back to their component locations immediately after the call, before continuing the enclosing expression. The locations need not be adjacent. A copy duplicates the components, leaving their referents shared.

Only a **bare** erased parameter uses the whole-object rule. A parameter written `T[]` still receives the elements and count separately. A following size capability occupies its own slot. In an interface call the dispatch context comes before these source arguments, including any input references.

An integer carrier’s pointer, array and output require exactly the represented storage. An `in` argument can use a temporary encoded in the destination carrier. A plain payload array cannot supply carrier elements through a stride conversion. See [annotated storage conversions][annotated-storage-conversions].

Permission to copy does not allow a function to modify read-only storage, let a borrowed address escape, transfer ownership or run a constructor or destructor. A `thrown` slot must also satisfy the [error channel rules][error-channels-thrown].

<a id="size-capabilities"></a>

## 1.11 Size capabilities

A `sizeof(T)` parameter supplies checked size and permission to copy. The argument must be [copyable][copyable-non-copyable-types] even if the body never uses the parameter. A class, fixed struct or fixed array value cannot satisfy it. A pointer to one can. The size covers the entire represented object, including all components of an expanded value.

```camp
enum Stage: byte { Ready, Done }
int width<T: int>(sizeof(T)) => (int)sizeof(T);
export int main() => width<Stage>();
```

This returns `4`. The integer representation supplies its own size even though the enumeration uses `byte`. An explicit slot for that size remains part of the signature.

For void representation the operation must have access to the exact capability. Indexing, taking an element address, slicing, allocating, enumerating, copying, zero filling and computing byte extents all need the element’s size where they depend on its stride. Even a zero count cannot supply the missing proof. Storage must be aligned as for an array of that element type.

A byte count, the size of a pointer or the size of an array view cannot supply the element capability. Knowing the layout of a `void[]` value lets a function copy the view. Its individual elements still have no known stride. Missing evidence is an error at the operation requiring it, whether or not anything calls the function.

**INVALID EXAMPLE:** The body needs the stride of `T` to read the element and permission to copy it into the result.

```camp
T first<T>(T[] items) => items[0];
export int main()
{
    int[] a = { 4 };
    return first(a);
}
```

Adding `sizeof(T)` makes both operations valid. With the same caller, this definition returns `4`.

```camp
T first<T>(T[] items, sizeof(T)) => items[0];
```

The caller supplies the size of an integer. A witness alone could authorize a method call on an element pointer, but could not locate the element in the array.

<a id="type-name-capabilities"></a>

## 1.12 Type-name capabilities

A `typenameof(T)` parameter lets the body use the [source name of the argument][requesting-type-name]. It accepts a type operand. A value, member or string containing the same text cannot supply the capability.

```camp
string label<T>(typenameof(T)) => typenameof(T);
string forward<U>(typenameof(U)) => label<U>();
export int main() => forward<int>()[0];
```

This returns `73`, the code for the first character of `Int`. The outer call supplies the name for `int`. The inner call forwards it for the same argument under a different parameter name.

Name evidence covers the requested type expression. Evidence for `T` alone cannot establish the name of `T*`, `T[]` or a qualified variant. A known annotation names its payload with the ordinary rules for surrounding type forms. Native symbol overrides do not change the name. Names need not uniquely identify types and give no layout or dispatch information.

<a id="interface-witness-capabilities"></a>

## 1.13 Interface witness capabilities

A parameter `vtableof(T: I)` supplies a [typed witness][typed-witnesses] for interface `I`. It requires void representation and a direct implementing class or struct. A pointer to the implementer, an interface instance and an integer carrier do not qualify. The witness selects operations and the caller supplies the object separately.

```camp
interface Reading { int read(); }
struct Meter: Reading
{
    int value;
    int read(): Reading => this.value;
}

int sample<T>(T* source, vtableof(T: Reading)) => source.read();

export int main()
{
    Meter m = { 6 };
    return sample<Meter>(&m);
}
```

This returns `6`. The call supplies the implementation table for `Meter` and passes the address of `m`. The receiver slot for an ordinary witness method takes a `T*`. The body can call `read` without knowing the size of `Meter`.

A witness fixes the exact constructed interface. It also supplies its inherited slots. Each type parameter can have at most one witness, even if a second request names the same interface. Different parameters can have separate witnesses. Only a copyable implementing struct can satisfy both a size and a witness requirement for the same direct type.

[Constructed interfaces][constructed-generic-interfaces] keep their owner arguments fixed during lookup. A method call cannot infer another construction. Forward the nominal owner arguments, even when a method uses an integer carrier for one of them. A witness slot and an ordinary interface table slot can share a native layout while requiring different source receivers. The latter takes the interface pointer.

The [interface’s lifecycle slots][interface-constructors-destructors] need the corresponding allocator contract. A constructor slot has no instance receiver and returns an escaped `T*`. Destruction through a witness requires the destroy slot and an escaped instance. It uses the retained or explicit allocator. Conformance alone grants no ability to allocate, construct or destroy an arbitrary `T`.

<a id="capability-forwarding-retention"></a>

## 1.14 Capability forwarding and retention

A [capability argument][capability-arguments] supplies the exact operation and substituted operand required by its slot. Positional arguments fill slots in declaration order, skipping the thrown parameter. Named arguments select their named slots. The caller can write the expression, forward a capability by name or omit it when the compiler can supply it. The generated names have the forms `sizeof_T`, `typenameof_T` and `vtableof_T_I`, with concrete fragments for concrete operands.

Substitute arguments simultaneously. If a function with parameters `T` and `U` forwards them in reverse order, the first callee slot for size receives the size of `U`. Equal byte counts, matching text and raw table addresses cannot replace evidence. Check every required slot even when unused. A concrete argument can supply its own evidence if eligible. A call on an abstract argument needs evidence available to the caller.

- A generic class retains its constructor’s requested capabilities for instance operations. Apply owner substitution before forwarding to a base constructor, including an implicit call. Equivalent retained requirements after substitution can share storage. Distinct operands stay separate even when their names coincide. An instance method cannot add or replace a retained owner witness.
- A generic struct receives capabilities per call. Neither aggregate initialization nor a field with a matching name and type creates evidence. A method’s own requests stay local to that method.
- [Capturing lambdas][capturing-variables] and [generators][iterator-state] preserve the evidence needed when they run. A [prepared call][evaluation-order] reuses the same evidence for both invocations. An [async frame][state-storage-across-suspension] preserves the capabilities needed after a suspension. An instance method can also reach evidence retained by its class through the saved receiver.

```camp
class Label<T>
{
    Label(sizeof(T), typenameof(T)) { }
    int width() => (int)sizeof(T);
    string name() => typenameof(T);
}

export int main()
{
    Label<int>* label = stackalloc Label<int>();
    return label.width() == 4 && label.name()[0] == 'I' ? 0 : 1;
}
```

This returns `0`. The constructor receives `sizeof_T` and `typenameof_T`. The class retains them in fields named `_sizeof_T` and `_typenameof_T`. The methods use `sizeof(T)` and `typenameof(T)` without asking their callers to supply the information again.

The same distinction applies to a witness. For `vtableof(T: I)`, the parameter is `vtableof_T_I` and the retained field is `_vtableof_T_I`. The field preserves both operands. Retained evidence stays out of ordinary Camp field lookup. Use the capability expression in the method body. An ordinary field of the same storage type cannot supply that evidence. These [generated fields][generated-name-reservations] belong to the class layout and add no arguments to the type’s identity.

<a id="generic-local-storage"></a>

## 1.15 Generic local storage

An exact void-represented local requires `stackalloc T` and checked size, including when initialized to `default` or assigned later. Neither a plain `T` declaration nor `auto` can request unknown-size storage. The rule also applies to a [`foreach` target][enumeration-foreach]. A pointer or view has its own known representation. Integer-represented values use ordinary locals and reject this form of `stackalloc`.

```camp
void swap<T>(T[] items, sizeof(T))
{
    stackalloc T saved = items[0];
    items[0] = items[1];
    items[1] = saved;
}

export int main()
{
    int[] items = { 2, 9 };
    swap(items);
    return items[0];
}
```

This returns `9`. The temporary holds one complete element. Initializing it, assigning to an element and reading it back all use the same size.

The slot is allocated once on function entry or on entry to each resume activation. A loop reuses its address but evaluates the initializer on each visit. After `yield` or `await` the local is unassigned until written again. See [suspension lifetime boundaries][suspension-lifetime-boundaries]. The declaration also accepts an explicit erased annotation. [Allocating an array with `stackalloc`][dynamic-stack-allocation-stackalloc] is a separate expression.

<a id="generic-ascription"></a>

## 1.16 References to generic functions and methods

A call can infer missing type arguments. A [function or method reference][function-method-references] must supply every type argument declared by the function or method, even an unused one. Write the arguments after the name and omit the call parentheses. A receiver supplies the owner’s arguments separately.

Without a visible callable newtype [ascription][callable-compatibility-ascription], a reference has the anonymous callable type obtained by substituting the arguments into the signature. For ordinary synchronous operations, a receiverless function supplies a `fn` and a bound instance method supplies a `delegate`.

```camp
T echo<T>(in T item, sizeof(T)) => item;
export int main()
{
    fn void<int>(in void<int> item, sizeof(int)) f = echo<int>;
    return f(9);
}
```

This returns `9`. The call reads an `int`. The function pointer still describes a whole erased result and an exact size capability. Replacing the result with an ordinary `int` would change how the caller receives it.

```camp
struct Matches<T: int>
{
    T expected;
    bool accepts(T value) => value == this.expected;
}

enum Stage: byte { Ready, Done }

export int main()
{
    Matches<Stage> filter = { Stage.Done };
    delegate bool(int<Stage> value) test = filter.accepts;
    return test(Stage.Done) ? 0 : 1;
}
```

This returns `0`. Binding `filter.accepts` saves the receiver. Its owner supplies `Stage` for `T`. The anonymous delegate’s input is `int<Stage>`, so the call encodes `Stage.Done` in an `int` slot.

<a id="constructed-callable-newtypes"></a>

### 1.16.1 Constructed callable newtypes

A [callable newtype][callable-newtypes] can declare its own type parameters. An ascription after the parameter list names the constructed type that a matching declaration supplies when referenced.

```camp
enum Stage: byte { Ready, Done }
newtype Check<T: int>: fn bool(T value);
bool isDefault<U: int>(U value): Check<U> => value == default;

export int main()
{
    Check<Stage> test = isDefault<Stage>;
    return test(Stage.Ready) && !test(Stage.Done) ? 0 : 1;
}
```

This returns `0`. The ascription `: Check<U>` uses the function’s type argument as the newtype’s type argument. Selecting `isDefault<Stage>` produces a `Check<Stage>`. The type argument is fixed before `test` is called. The caller cannot select a new one at each invocation.

**INVALID:** Assigning `isDefault<Stage>` to a `Check<byte>` variable would change the nominal argument, even though both signatures use `int` slots.

A bound method can use its owner’s argument to select a delegate newtype. Compare the anonymous `delegate` above with this declaration.

```camp
newtype Check<U: int>: delegate bool(U value);

struct Matches<T: int>
{
    T expected;
    bool accepts(T value): Check<T> => value == this.expected;
}

enum Stage: byte { Ready, Done }

export int main()
{
    Matches<Stage> filter = { Stage.Done };
    Check<Stage> test = filter.accepts;
    return test(Stage.Done) ? 0 : 1;
}
```

This also returns `0`. Here `filter.accepts` already has type `Check<Stage>` because the method names `Check<T>`. The value keeps its receiver. An interface implementation marker alone would give the method no callable newtype identity.

The ascription can use an owner argument, a method argument or a concrete type. It must hold for every permitted construction. See [callable compatibility and ascription][callable-compatibility-ascription] for the full matching rules.

When matching signatures, compare parameter modes, the receiver and its constness, dependencies, availability, calling convention, specifiers and capability positions. A nonexpanded erased input reference can match the corresponding ordinary input where the [conversion rules][callable-conversions] permit it. Distributed inputs cannot replace whole expanded storage. Carrier identity and erased results remain significant even inside nested signatures. A bound receiver can supply retained evidence for the body but cannot remove a declared slot. A receiverless function pointer cannot capture instance evidence.

<a id="generic-results-calling-contracts"></a>

## 1.17 Generic results and calling contracts

A direct void-represented result uses caller storage for **every** argument, even a scalar. The caller provides suitably sized and aligned storage. The native function returns `void` and receives one writable result pointer last, after the expanded arguments and any allocator, error and capability slots. A delegate argument contributes both call and context before that pointer. Defaults do not displace it. A written trailing `out` has a different source contract.

```camp
scoped T choose<T>(bool left, in T a, in T b, sizeof(T)) => left ? a : b;

export int main()
{
    int[] a = { 2 };
    int[] b = { 5, 8 };
    auto result = choose(false, a, b);
    return result[1];
}
```

This returns `8`. The two inputs each carry one complete view. The conditional chooses a storage address and the function copies that object into the caller’s slot. The result reads as an ordinary `int[]`, so `result[1]` selects the second element of `b`. The bare `scoped` covers the choice of inputs.

Declaring a result or forwarding its destination without copying needs no size parameter by itself. Materializing a copy needs the relevant evidence. A caller across a native boundary must still know the storage size or receive it separately. A callee that allocates its own object can return a pointer.

A result **written** as `T[]` follows the [array result convention][expanded-parameters-results] even when an argument is erased. It returns the elements pointer and supplies the length separately. In either case evaluate a [`within` allocator][allocation-contexts-within] once, perform the call once and extract the complete result, including any presence flag, before restoring the enclosing allocator. Overrides and interface implementations that use another native return convention need [an adapter][virtual-generic-bases] preserving the original slot.

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[annotated-storage-conversions]: 2-03-conversions-casts.md#annotated-storage-conversions
[arrays-erased-values]: 2-04-arrays-fixed-storage-slices.md#arrays-erased-values
[best-common-type]: 2-02-expressions-operators-inference.md#best-common-type
[callable-compatibility-ascription]: 4-02-callables-lambdas-captures.md#callable-compatibility-ascription
[callable-conversions]: 2-03-conversions-casts.md#callable-conversions
[callable-newtypes]: 4-02-callables-lambdas-captures.md#callable-newtypes
[capability-arguments]: 3-01-functions-parameters-calls.md#capability-arguments
[capturing-variables]: 4-02-callables-lambdas-captures.md#capturing-variables
[configuration-bound-types]: 1-03-configuration-availability.md#configuration-bound-types
[constructed-generic-interfaces]: 3-08-interfaces-dynamic-dispatch.md#constructed-generic-interfaces
[copyable-non-copyable-types]: 2-01-types-values-storage.md#copyable-non-copyable-types
[dynamic-stack-allocation-stackalloc]: 3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc
[enumeration-foreach]: 4-04-iterators-generators.md#enumeration-foreach
[error-channels-thrown]: 3-07-errors-cleanup.md#error-channels-thrown
[evaluation-order]: 4-03-prepared-results-string-interpolation.md#evaluation-order
[expanded-parameters-results]: 5-03-native-interoperability.md#expanded-parameters-results
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[function-method-references]: 4-02-callables-lambdas-captures.md#function-method-references
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[generic-call-inference]: 3-01-functions-parameters-calls.md#generic-call-inference
[generic-calling-conventions]: 5-03-native-interoperability.md#generic-calling-conventions
[interface-constructors-destructors]: 3-08-interfaces-dynamic-dispatch.md#interface-constructors-destructors
[iterator-state]: 4-04-iterators-generators.md#iterator-state
[opaque-arrays]: 2-04-arrays-fixed-storage-slices.md#opaque-arrays
[parameters-receivers]: 3-04-lifetimes-escaping-values.md#parameters-receivers
[qualifier-declarations]: 3-03-constness-signature-compatibility.md#qualifier-declarations
[requesting-type-name]: 2-02-expressions-operators-inference.md#requesting-type-name
[state-storage-across-suspension]: 4-05-asynchronous-functions.md#state-storage-across-suspension
[suspension-lifetime-boundaries]: 3-04-lifetimes-escaping-values.md#suspension-lifetime-boundaries
[typed-witnesses]: 3-08-interfaces-dynamic-dispatch.md#typed-witnesses
[virtual-generic-bases]: 3-05-structs-classes-inheritance.md#virtual-generic-bases
[visibility-referenced-types]: 5-02-exported-apis-module-compatibility.md#visibility-referenced-types

<!-- /references -->
