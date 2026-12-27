<a id="lifetimes-escaping-values"></a>

# 4. Lifetimes and escaping values

This section describes how long a value remains valid and when a function can store, return or capture it.

See [Values and storage locations][values-storage-locations] for the distinction between a value and its storage.

## Contents

- [4.1 Storage duration and value lifetime](#storage-duration-value-lifetime)
- [4.2 Values that carry lifetime information](#values-that-carry-lifetime-information)
- [4.3 Scoped and escaped values](#scoped-escaped-values)
- [4.4 Unscoped values](#unscoped-values)
- [4.5 Lifetime anchors](#lifetime-anchors)
- [4.6 Default lifetime rules](#default-lifetime-rules)
- [4.7 Assignment and retention](#assignment-retention)
- [4.8 Fields and containing objects](#fields-containing-objects)
- [4.9 Parameters and receivers](#parameters-receivers)
- [4.10 Returned values and output parameters](#returned-values-output-parameters)
  - [4.10.1 Returning a borrowed input](#bare-scoped-results)
- [4.11 Lifetime relationships at calls](#lifetime-relationships-at-calls)
- [4.12 Escaped types](#escaped-types)
- [4.13 Captured values](#captured-values)
- [4.14 Suspension and lifetime boundaries](#suspension-lifetime-boundaries)
- [4.15 Explicit lifetime overrides](#explicit-lifetime-overrides)

<a id="storage-duration-value-lifetime"></a>

## 4.1 Storage duration and value lifetime

The lifetime of storage tells you how long its address remains valid. The lifetime of a value tells you how long you can keep using what it refers to. A local pointer variable lives in a block. It might point to a global, to another local or into an array supplied by the caller. Copying it changes none of those origins.

Check both the destination’s requirement and the value being stored. A local can hold an escaped string literal. Initializing an escaped field to `null` does not let the field retain a short-lived address later.

<a id="values-that-carry-lifetime-information"></a>

## 4.2 Values that carry lifetime information

Track pointers, strings, views, function and delegate values, iterators and any optional, aggregate, generic value or newtype that can retain such a reference. A plain function symbol has no local context. A delegate can depend on the storage of its captures. If an erased argument could contain a pointer, the absence of a known lifetime cannot establish that it may escape.

Taking an address ties it to the addressed storage. Even a fixed array of integers can lend such an address. A slice keeps the backing storage’s lifetime. Copying a view or a record containing that view does not copy its elements. A pointer-bearing `default` or `null` introduces no local dependency.

<a id="scoped-escaped-values"></a>

## 4.3 Scoped and escaped values

A *scoped* value borrows storage. A [named relationship](#lifetime-anchors) identifies which storage. An *escaped* value is independent of the current activation’s storage and can be kept in a location requiring that independence. Globals, function symbols, string literals and allocations with an escaping allocator contract can supply such values.

```camp
scoped(source) int* keep(int* source) => source;

export int main()
{
    int n = 7;
    return *keep(&n);
}
```

This returns `7`. The result borrows `n`. Its use ends while `n` is still live.

Escape describes where a reference can be kept. Ownership still determines who releases a resource. A reference to heap storage cannot be used after that storage is freed.

<a id="unscoped-values"></a>

## 4.4 Unscoped values

`unscoped(owner)` follows the contents retained by `owner`. The address of the owner and a pointer stored inside it can have different lifetimes. Reading a stored pointer can therefore produce a value that remains usable after the local containing the pointer goes away. Conversely, a long-lived object does not by itself prove that everything it holds is permanent.

```camp
struct Holder
{
    int* data;
    unscoped(this) int* read() => this.data;
}

export int main()
{
    int n = 6;
    Holder h = { &n };
    return *h.read();
}
```

This returns `6`. The method retrieves the pointer held in `h`. A method returning the address of the field itself would need to cover the receiver’s own storage with `scoped(this)`.

<a id="lifetime-anchors"></a>

## 4.5 Lifetime anchors

A lifetime anchor names an input in the current signature. A parameter, including an `in`, `out` or `within` parameter, can depend on ordinary inputs, input references or the available receiver `this`. An input reference can lend its address where the contract permits it. Outputs, error parameters and allocators cannot themselves serve as anchors. A thrown value cannot depend on storage in the activation it leaves.

Resolve each name at the annotation. Missing names, invalid sources and cycles are errors. This includes self-dependency. Report each participating annotation in a cycle. A chain that ends at an independent input is valid. [Constness anchors][constness-anchors] have further requirements.

<a id="default-lifetime-rules"></a>

## 4.6 Default lifetime rules

| Declaration without an explicit lifetime | What the caller can assume |
|---|---|
| Pointer-bearing input | Scoped to that input, unless its type requires escape. |
| Receiver | Scoped to the receiver, except for an escaped type. |
| Free function result or output | Independent of the ordinary inputs and their contents. The value may escape. |
| Method result or output | May depend on what the receiver retains, as for `unscoped(this)`. |
| Delegate or single-use callable result or output | May depend on the callable context. |
| Global, static field or pointer-bearing field of an escaped class | Requires an escaped value. |

A [function that can suspend][state-storage-across-suspension] differs for [parameters and receivers](#parameters-receivers): one with no written lifetime is `escaped`, apart from an `in` parameter.

A declaration makes the same promise without a body or across a module boundary. Local lifetimes follow assignments. An explicit lifetime on an ordinary local, `auto` local, loop variable, output declaration in a call or `catch` local is an error. Use a [lifetime assertion](#explicit-lifetime-overrides) when one is required.

<a id="assignment-retention"></a>

## 4.7 Assignment and retention

A stored value must remain valid for as long as the destination can retain it. Check the destination even when the write goes through an alias, an output, an initializer or a captured context. A local lending storage must enclose the destination’s lifetime. A parameter can outlive a local without outliving an unrelated parameter.

**INVALID EXAMPLE:** The global would retain an address that the caller only lent for the call.

```camp
int* saved;
void save(int* source) { saved = source; }

export int main() => 0;
```

Declare `save(escaped int* source)` if callers must supply a value safe to retain globally. This moves the check to each caller.

A [stack allocation][dynamic-stack-allocation-stackalloc] has a distinct origin. Live allocations in one uninterrupted activation share that lifetime. A stack-backed receiver can retain a reference into the same such storage when its relation permits it. Heap, escaped and unknown destinations cannot retain that reference. Preserve the origin across assignments, casts and branches. Do not switch a local between incompatible stack and other origins merely because the pointer types match.

After a branch, a loop, a `switch`, a `try` or a store through its address, a local pointer can hold one object or another. A store into a field through it must suit every object that it can hold, so where one of them is escaped, the stored value must be escaped. What is read through it lives as long as the shorter-lived object.

<a id="fields-containing-objects"></a>

## 4.8 Fields and containing objects

Only a pointer-bearing instance field can carry an explicit lifetime, and that annotation must be `escaped`. Ordinary struct fields follow their container’s storage unless the type requires escape. In an escaped object, including [shadow data][shadow-storage-base-hooks], check every retained constructor argument, initializer and later assignment for escape.

An aggregate copy retains the origins of its contents independently of the copy’s own address. Writing an inline field of an output must satisfy the output contract. A field shared across configurations needs the same lifetime relationship in each alternative. Check every reachable write.

<a id="parameters-receivers"></a>

## 4.9 Parameters and receivers

A plain input lends a value for the call. Keeping it in the receiver, an allocator field or an escaping closure requires a relationship that covers the destination. A scoped allocator does not by default satisfy a receiver-bound or escaped requirement.

A receiver declared `unscoped(destination) this` must outlive the named input `destination`. This lets the method place an interior view of the receiver there. Verify the relationship using the actual receiver and argument at the call.

Where there is a receiver, a bare `unscoped` on an input means exactly `unscoped(this)`. The argument must outlive the receiver, and the callable can keep it there. It asks nothing about the other inputs, so the value cannot be stored in what another parameter points at. This holds for instance methods, constructors, extension methods and interface methods, and for delegate and single-use callable types, whose context is the receiver. The two spellings are one contract, so either matches the other.

Without a receiver, as in a function or static method, a bare `unscoped` input must outlive the other pointer-bearing arguments of the call, and the function can store it in what they reach. Such a function converts to a delegate type only when that input is its only pointer-bearing parameter.

An [escaped class][escaped-class-receivers] gives its instance methods an escaped receiver by default. An escaped interface requires escaped receivers throughout. An individual method or ascribed callable can require `escaped this` even on an ordinary type. The requirement applies to a direct call too.

<a id="returned-values-output-parameters"></a>

## 4.10 Returned values and output parameters

Returning an input’s value, view or interior address requires coverage of that input. To return what an object holds, use a relationship to its contents. A method’s default result covers those contents. It does not cover an address into the receiver’s inline storage or a borrow from an unrelated argument.

A result or output whose type is a type parameter is included, since the type argument may hold a borrow: `T same<T>(in T a, sizeof(T)) => a;` writes `scoped(a)` on its result. `default` and `null` add no lifetime.

**INVALID EXAMPLE:** A plain function result promises independence from `source`.

```camp
int* keep(int* source) => source;

export int main()
{
    int n = 7;
    return *keep(&n);
}
```

Adding `scoped(source)` to the result gives the [earlier example](#scoped-escaped-values). No annotation makes a callee’s local array live in its caller.

Apply the same test to values assigned through outputs, forwarded output arguments and writes through pointers. Assigning a pointer parameter itself only changes the local copy. A result denoting the receiver itself, including a direct `out classtype*`, keeps the receiver’s lifetime.

For a data pointer or array view, `scoped` can also [determine the caller’s write access][return-values-output-parameters], both for a return value and for an `out` parameter.

<a id="bare-scoped-results"></a>

### 4.10.1 Returning a borrowed input

Bare `scoped` on a result promises to hand back something derived only from the receiver and pointer-bearing inputs. This includes their views, elements, pointees, retained contents and calls tied solely to them. A pointer held inside a by-value record can qualify. The address of the copy, its inline storage and the transport address of an `in` input cannot.

This promise also excludes an independent global, literal, allocation or escaped call result, even one that lives longer than every input. The caller can rely on the specified origin as well as the duration.

<a id="lifetime-relationships-at-calls"></a>

## 4.11 Lifetime relationships at calls

Substitute the actual argument and receiver lifetimes into the declared relationships for the call. Use the same information for returned values, output writes, errors, generic substitutions and [dependent constness][constness-at-call-site]. For a value receiver, check retention against its storage, independently of what happens to be stored there.

A bare scoped result is limited by the shortest-lived contributing storage. Inner locals constrain outer ones. Keep all unrelated parameter dependencies until a caller can account for each. Escaped inputs impose no shorter lifetime. If all contributors escape, so can the result. A read-only contributor can still restrict writes.

```camp
scoped int* pick(bool left, int* a, int* b) => left ? a : b;

export int main()
{
    int first = 3;
    int second = 8;
    return *pick(false, &first, &second);
}
```

This returns `8`. The declared relationship accounts for both pointers, regardless of which branch ran. The Boolean contributes no storage.

A plain function pointer has no receiver. For a delegate or single-use callable, `this` in the callable signature denotes the callable itself. A `scoped(this)` result borrows the context. A const receiver also affects the result’s access. A function without a context can satisfy a context-bound output promise without adding a dependency.

<a id="escaped-types"></a>

## 4.12 Escaped types

An escaped class or interface cannot rely on a local frame for its instance or table. Pointers to those types and escaped interface values require escape, including after generic substitution. A contract can restate `escaped`. It cannot weaken the requirement to `scoped` or `unscoped`.

An escaped class instance cannot occupy a local variable, a fixed local array, a generator local or a stack allocation. A local can hold a pointer to the instance. Only an escaped class may contain an escaped class by value, including as an inline array element. Pointer fields, escaped interface values and static fields do not embed an instance in the containing object.

A local interface value can copy existing table pointers or receive `default`. It cannot create an activation-local table for an escaped interface. Taking the address of the value also needs escaped storage.

<a id="captured-values"></a>

## 4.13 Captured values

A closure that takes local addresses depends on the block containing the lambda expression, even if the captured local was declared farther out. Keep the closure in that block or a nested one, or pass it as a scoped argument. Returning it or storing it in a field, global or outer local would let its context escape.

```camp
export int main()
{
    int n = 2;
    delegate int() read = () => n;
    n = 5;
    return read();
}
```

The closure reads the same local and returns `5`. A capture-free callable can escape. For a retained context every captured value must meet its storage requirement. An invocation can use a scoped input locally without retaining it in a longer-lived capture, including through fields, outputs or results. See [captured storage][scoped-escaped-captures].

<a id="suspension-lifetime-boundaries"></a>

## 4.14 Suspension and lifetime boundaries

An `await` or `yield` can end the activation that owns stack storage. Keeping a pointer in a saved frame does not keep that storage alive. Copy the needed value into independent storage before suspension or establish a fresh reference after resumption.

Named stack storage, including erased locals whose size is known only at run time, is recreated on resume. Assign before reading, passing, yielding, indexing or accessing a member. A new `foreach` iteration assigns its target first. A saved size capability cannot preserve the old address.

- [Async functions][state-storage-across-suspension] may read an `in` input only before the first suspension. Copy an independent value first if it is needed later. They must refresh scratch views and aliases after suspension. A path that never suspends can keep using them.
- [Struct generators][struct-generators] keep stack addresses in the current activation. Ordinary view locals need the author to reestablish valid backing after a yield even where the check for named stack storage does not apply.
- [Class generators][class-generators] keep both parts of a direct stack array in the activation. Reassign before reuse. Copying the address into an ordinary retained local is an error.

Neither generator may yield a view of this storage. An independent copy can be yielded. Saved heap references, cleanup captures and allocator contexts retain their own lifetime and destruction requirements through early exits.

<a id="explicit-lifetime-overrides"></a>

## 4.15 Explicit lifetime overrides

A lifetime cast such as `(scoped)`, `(unscoped(owner))` or `(escaped)` asserts a relationship. It may accompany a type conversion. The assertion does not move storage, extend a lifetime or arrange cleanup. The programmer must ensure that the asserted relationship holds. Changing a callable’s dependency requires [`unsafe`][lifetime-qualifier-casts].

A `void*` conversion preserves lifetime unless explicitly changed. A raw function pointer can erase signature information. Integer and `untyped` carriers remember no pointer lifetime, even in escaped storage. Recovery for an escaped store, result or deletion therefore needs evidence of escape, such as an explicit assertion. A pointer to an escaped type already carries that requirement.

<!-- references -->

[class-generators]: 4-04-iterators-generators.md#class-generators
[constness-anchors]: 3-03-constness-signature-compatibility.md#constness-anchors
[constness-at-call-site]: 3-03-constness-signature-compatibility.md#constness-at-call-site
[dynamic-stack-allocation-stackalloc]: 3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc
[escaped-class-receivers]: 3-05-structs-classes-inheritance.md#escaped-class-receivers
[lifetime-qualifier-casts]: 2-03-conversions-casts.md#lifetime-qualifier-casts
[return-values-output-parameters]: 3-03-constness-signature-compatibility.md#return-values-output-parameters
[scoped-escaped-captures]: 4-02-callables-lambdas-captures.md#scoped-escaped-captures
[shadow-storage-base-hooks]: 3-05-structs-classes-inheritance.md#shadow-storage-base-hooks
[state-storage-across-suspension]: 4-05-asynchronous-functions.md#state-storage-across-suspension
[struct-generators]: 4-04-iterators-generators.md#struct-generators
[values-storage-locations]: 2-01-types-values-storage.md#values-storage-locations

<!-- /references -->
