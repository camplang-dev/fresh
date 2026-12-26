<a id="callables-lambdas-captures"></a>

# 2. Callable values, lambdas and captures

This section describes how functions and lambdas become callable values, what they capture and how long their context remains valid.

See [Lifetimes and escaping values][lifetimes-escaping-values] for the rules that govern captured values.

## Contents

- [2.1 Callable types](#callable-types)
- [2.2 Function pointers](#function-pointers)
- [2.3 Delegates](#delegates)
- [2.4 Single-use callables](#single-use-callables)
- [2.5 Callable newtypes](#callable-newtypes)
- [2.6 Function and method references](#function-method-references)
- [2.7 Bound receivers](#bound-receivers)
- [2.8 Lambda expressions](#lambda-expressions)
- [2.9 Lambda target typing](#lambda-target-typing)
- [2.10 Capturing variables](#capturing-variables)
- [2.11 Scoped and escaped captures](#scoped-escaped-captures)
- [2.12 Context ownership and destruction](#context-ownership-destruction)
  - [2.12.1 Choosing an allocator](#delegate-allocation-context)
  - [2.12.2 Deleting a delegate value](#deleting-delegate-value)
  - [2.12.3 Releasing the current context with `delete delegate;`](#delete-delegate-statement)
  - [2.12.4 Single-use cleanup](#owning-once-contexts)
- [2.13 Partial application with `postpone`](#partial-application-postpone)
  - [2.13.1 Saved arguments and allocator lifetime](#postponed-context-lifetime)
- [2.14 Callable compatibility and ascription](#callable-compatibility-ascription)

<a id="callable-types"></a>

## 2.1 Callable types

A *callable value* saves an operation for a later call. Its type determines both how it can be called and what must stay alive until then.

| Kind | What the value carries | What a call does |
|---|---|---|
| `fn` | A function pointer | Calls the function |
| `delegate` | A call pointer and a context | Passes the context to the target |
| `once` | A call pointer and a context | Invokes a single-use operation |
| [`async`][asynchronous-callable-values] | A call pointer and a context | Starts an operation that reports completion through a callback |

An [iterator][iterator-values] also carries a context. Advancing an iterator has its own protocol. A [factory][iterator-factories] that takes arguments and returns an iterator is a separate callable.

The signature includes the result, ordered parameters and modes, any explicit `this`, dependencies, [calling convention][calling-convention-specifiers] and [type specifiers][type-specifiers]. The calling convention follows the kind. The carrier specifier follows the parameter list. The result and each parameter have their own type positions. Each specifier slot accepts at most one occurrence. A [qualifier on the callable][qualified-callable-storage] restricts storage of the value. A constant callable can still be invoked.

Calls use the [names][argument-name-source] and [defaults][default-arguments] on the visible signature. A structural callable type cannot declare defaults. Names survive assignment to a variable of the same declared type and inferred copies but do not distinguish structural types. Unnamed parameters take their position in the signature, starting at `arg0` for `fn`. A hidden `context` occupies position zero for context-bearing kinds. Written names still count. A collision with another name or expanded component is an error.

An [ascribed reference](#callable-compatibility-ascription) uses the newtype’s defaults when invoked through that type. Even a structural signature nested in a newtype cannot introduce its own defaults. [Caller information][caller-information-source-capture] is captured at invocation. A hidden context never shifts a source argument or supplies its text.

A top-level `const` or `volatile` on a parameter or result is an error, including in a callable type or an explicitly typed lambda parameter. A qualifier inside a pointer or view can still describe the data it reaches. See [qualifier placement][qualifier-declarations].

<a id="function-pointers"></a>

## 2.2 Function pointers

A typed `fn` has no hidden context. A matching function declaration, static method or capture-free lambda can supply it. The pointer itself is independent of the enclosing block. The arguments and result can still have lifetime relationships.

```camp
export int main()
{
    fn int(int) increment = value => value + 1;
    return increment(4) == 5 ? 0 : 1;
}
```

This returns `0`. The call supplies the only value `increment` needs and receives `5`.

A [raw `fn*`][callable-conversions] loses the signature. Recovering a typed function pointer requires an explicit assertion of the contract. A raw function pointer cannot store a receiver alongside the function.

<a id="delegates"></a>

## 2.3 Delegates

A delegate has two components, `call` and `context`. The first is an entry point. The second is a `void*` that can hold a receiver, an address of captured state, a user-supplied context or null. An ordinary call supplies this context before the visible arguments. An explicit call through `.call` must supply it.

```camp
int twice(int n) => n * 2;

export int main()
{
    delegate int(int) f = twice;
    return f(arg1: 3) + f.call(f.context, 4);
}
```

This returns `14`. The first call passes `3` to `twice` and the second passes `4`. The hidden context accounts for the argument name `arg1`. Since the declaration needs no receiver, Camp supplies an entry point that accepts a null context.

This adaptation applies to a known matching declaration in an initializer, assignment, argument or return. A value already stored as a `fn` cannot acquire a delegate context implicitly. A source pair must supply a compatible call pointer and context.

Copying a delegate copies both components. Copies refer to the same state. Passing, returning or storing a delegate, including in an optional, must preserve that pairing. See [callable representation][callable-interface-representation] for the native layout. See [deleting a delegate](#deleting-delegate-value) for when the owner can release that state.

Use `default` for an empty delegate. Its `.call` component can be checked for null. Comparing a complete delegate with `null` is an error. [Equality between delegates][expanded-equality] compares the context as well as the call pointer.

<a id="single-use-callables"></a>

## 2.4 Single-use callables

A `once` value has the two components of a delegate and permits a single invocation. This lets a caller hand over work that must run at most once, such as a completion callback.

```camp
int invoke(escaped once int() callback) => callback();
export int main()
{
    int value = 4;
    return invoke(() => value + 1) == 5 ? 0 : 1;
}
```

This returns `0`. The lambda captures `4` and `invoke` calls it once, obtaining `5`. The escaped lambda owns its generated context and releases it at invocation.

Copies of a `once` value share a single opportunity to invoke it. A copy neither duplicates the context nor prolongs its lifetime. A scoped lambda can borrow storage for one call. An escaped lambda created for a `once` target can own storage that the call releases. Passing an existing delegate to a `once` parameter does not transfer ownership of its context. See [context ownership and destruction](#context-ownership-destruction).

<a id="callable-newtypes"></a>

## 2.5 Callable newtypes

A callable newtype gives a name and a distinct identity to a complete callable signature. Write the name and any type parameters immediately after `newtype`, then a colon and the unqualified callable type. The declaration fixes the specifiers. A use of the name cannot add or repeat one. A declaration putting the callable kind before the name is an error.

```camp
newtype Mapper: delegate int(int value);
export int main()
{
    int offset = 4;
    Mapper add = (Mapper)((int value) => value + offset);
    Mapper twice = value => value * 2;
    return add(6) == 10 && twice(5) == 10 ? 0 : 1;
}
```

This returns `0`. The cast gives the first lambda its target. The declaration of `twice` gives the second lambda the same target directly. Both values can be called as `Mapper`.

A callable newtype can implicitly lose its name and keep its compatible structural type. This preserves all components and contracts. Members available through the named type do not follow the conversion. A matching existing structural value or declaration reference needs an explicit cast to acquire the name, unless the declaration already has the [ascription](#callable-compatibility-ascription).

Aliases retain identity. Different names introduced by `newtype` and constructions with different type arguments remain distinct even with identical storage. Changing identity requires an explicit conversion. These rules apply in arguments, assignments, results, aggregate fields, arrays and conditional expressions.

A context-free `fn` newtype can erase to `fn*` and requires an explicit cast back. A context-bearing type cannot pass through this single component intact.

<a id="function-method-references"></a>

## 2.6 Function and method references

Naming a function or method without call parentheses forms a reference, even when the operation takes no arguments. A selected [function alias][configuration-function-aliases] has the selected function’s identity. An [overload family][concrete-overload-names] needs a concrete entry before it can supply a value. An instance method, or an instance extension, needs a receiver, so it is named on a value, as in `counter.add`; naming it through its type, as in `Counter.add`, is invalid whether or not it is called.

```camp
class Counter
{
    int offset;
    int add(int value) => this.offset + value;
    static int twice(int value) => value * 2;
}
export int main()
{
    Counter* counter = stackalloc Counter();
    counter.offset = 7;
    delegate int(int) bound = counter.add;
    fn int(int) unbound = Counter.twice;
    return bound(2) == 9 && unbound(3) == 6 ? 0 : 1;
}
```

This returns `0`. The bound reference supplies `counter` and obtains `9`. The static method needs only its written argument and returns `6`.

A generic reference must supply all and only the method’s own type arguments, including unused ones. A target signature cannot infer missing arguments. Apply owner and method substitutions without capturing names from either scope, then check [eligibility][type-argument-eligibility]. A [visible ascription](#callable-compatibility-ascription) gives the reference its complete constructed newtype. Otherwise the reference has the substituted structural type. Direct calls still allow [inference][generic-inference].

<a id="bound-receivers"></a>

## 2.7 Bound receivers

Binding an instance method saves its receiver at reference formation. Reassigning the local that supplied a pointer does not retarget the delegate. The referenced object can still change. A call must preserve [virtual][virtual-call-abi] or [interface dispatch][dynamic-dispatch], including when the implementation is visible at the binding site.

A bound reference borrows the receiver’s storage, even for a local struct containing no pointers. Copies preserve the borrowing relationship. A target requiring `escaped this` needs an escaped receiver. A target with `const this` requires a method callable through a read-only receiver.

If a receiver is already split into [components][expanded-values], a scoped binding can put the components together in temporary storage. The delegate points at that storage. Its entry point recovers the typed components and passes them to the method before the written arguments. An escaped binding, including `escaped this`, cannot rely on this temporary. It requires suitable escaped storage.

For a result that depends on receiver access, direct invocation uses the known receiver view. Local copies preserve it. Joining writable and read-only views gives read-only access. Reading a delegate from a parameter, field or call result leaves the hidden receiver’s access unknown. Extracting `.call` or building an explicit pair for a `const this` target also loses that knowledge. Treat its contribution as read-only and preserve [dependencies on ordinary parameters][constness-at-call-site].

<a id="lambda-expressions"></a>

## 2.8 Lambda expressions

A lambda supplies parameters and a body at the point where a callable is needed. An expression body supplies its result directly. A block can contain statements and return a result. Empty parentheses declare no parameters.

```camp
export int main()
{
    int offset = 3;
    auto add = (int value) => value + offset;
    delegate int(int) twice = value => value * 2;
    return add(2) == 5 && twice(3) == 6 ? 0 : 1;
}
```

This returns `0`. The first lambda declares the type of `value` and captures `offset`. The second gets the parameter type from the declaration of `twice`. Both produce an `int`.

A lambda parameter can reuse an enclosing parameter or local name. A local declared inside the lambda cannot reuse a visible local or parameter name, including a parameter of the lambda.

The name `_context` is reserved for compiler-managed storage in a lambda body. Source code cannot read, assign, pass, take the address of or delete a variable of that name there, including one from an enclosing scope. The [native name rules][reserved-native-names] also exclude a leading underscore on an ordinary local or parameter, even an unused one.

The function that runs a lambda and any type used to hold its captures are private to the implementation. Refer to the lambda through its callable value. A compiler can generate similar [private helpers][generated-name-reservations] for a bound receiver or a postponed call. Their internal names give the program no additional way to call the function or reach the saved variables.

**History (non-normative).** Why reserve `_context`? A capturing lambda can be implemented as a function with a hidden first parameter. Camp used `_context` for that parameter and rewrote references to captured variables as accesses through it. A local with the same name could collide with the generated parameter. Camp kept the hidden storage private and gave an owning lambda a separate way to [release its context](#delete-delegate-statement).

<a id="lambda-target-typing"></a>

## 2.9 Lambda target typing

A fixed target supplies missing parameter types, the callable kind, any nominal identity and the result contract. The lambda must satisfy the target’s capture and receiver rules. Each return undergoes the ordinary conversion to the expected result. For instance, returning class generator state under an iterator target exposes the iterator protocol to the caller.

**INVALID EXAMPLE:** The declaration gives `value` no type and `auto` supplies no callable target.

```camp
export int main()
{
    auto add = value => value + 1;
    return add(2);
}
```

Writing the parameter type supplies the missing information.

```camp
export int main()
{
    auto add = (int value) => value + 1;
    return add(2);
}
```

This returns `3`. An independently inferred lambda still has to satisfy any target it is later assigned to. An untyped lambda cannot select an overload on its own.

A target can come from an argument, a return, a cast or a typed destination, including a field or an element in a context with a known type. A target-typed lambda inherits [dependent qualifiers][dependent-constness-constof]. Match anchors to its own parameters by position. A captured outer variable cannot be a parameter anchor. An [async target][asynchronous-callable-values] also determines the completion parameter.

<a id="capturing-variables"></a>

## 2.10 Capturing variables

A *capture* lets the body use a local, parameter or `this` from the surrounding code. The callable needs a context to find those values when it runs.

**INVALID EXAMPLE:** This lambda needs storage for `offset` and a `fn` cannot carry it.

```camp
export int main()
{
    int offset = 3;
    fn int(int) add = value => value + offset;
    return add(2);
}
```

A delegate can keep access to the local.

```camp
export int main()
{
    int offset = 10;
    delegate int(int) add = value => value + offset;
    offset = 20;
    return add(1) == 21 ? 0 : 1;
}
```

This returns `0`. The later assignment changes the value the scoped lambda reads. The call adds `20` to `1`.

A captured expanded value retains all its components and their lifetime relationships. A lambda that uses or forwards [generic capabilities][capability-forwarding-retention] captures each required size, name or witness once, as the corresponding natural size, string or table pointer. Class-retained evidence is reached through a captured `this`. A lambda with only these implicit captures still needs a context.

A scoped argument supplied when the lambda runs may be used in that invocation’s locals. It cannot be saved into a longer-lived capture, including indirectly through a field, output or returned value.

<a id="scoped-escaped-captures"></a>

## 2.11 Scoped and escaped captures

A scoped capturing lambda can refer to existing local storage. Its generated context lives in the innermost block containing the lambda expression, even when every captured variable was declared farther out. Copies can stay in locals in that block or nested blocks, or pass as scoped arguments. Returning the context or saving it in a field, global or outer local is an error. A capture-free lambda has no such block dependency.

**INVALID EXAMPLE:** The returned operation would need a context in the completed call to `make`.

```camp
delegate int() make()
{
    int value = 3;
    return () => value;
}
export int main() { return 0; }
```

An escaped context can outlive the call.

```camp
escaped delegate int() make()
{
    int value = 3;
    return new delegate () => { finally delete delegate; return value; };
}
export int main()
{
    auto callback = make();
    return callback() == 3 ? 0 : 1;
}
```

This returns `0`. The allocated context holds a copy of `value`. The lambda obtains `3` before its [`finally delete delegate;`](#delete-delegate-statement) releases that context.

An escaped capture stores values by copy or uses storage with a sufficient escaped lifetime. Copying a pointer, array view or bound delegate does not extend the life of its referent. For the same reason, a lambda cannot return a protocol pointing into its own local [struct iterator state][struct-generators].

<a id="context-ownership-destruction"></a>

## 2.12 Context ownership and destruction

A callable can outlive the expression that created it. When its context owns allocated storage, someone must release that storage exactly once. Letting a variable go out of scope does not release it.

| How the context was created | Who releases it | Which allocator releases it |
|---|---|---|
| `new delegate` kept for repeated calls | The owner uses `delete f;` after the last call | The allocator active at deletion |
| `new delegate` that releases itself | Its body executes `delete delegate;` | The allocator retained at creation |
| Capturing lambda created for an escaped `once` target, or [`postpone`](#partial-application-postpone) with saved state | Generated cleanup after invocation | The allocator retained at creation |
| Owned work discarded before invocation | The owner deletes the unused callable | The allocator active at deletion |

A scoped capture borrows storage. A bound method can use an existing object as its context. Neither gives the caller an allocation to free. A callable with a null context needs no context cleanup.

<a id="delegate-allocation-context"></a>

### 2.12.1 Choosing an allocator

When a lambda needs an escaped context, it allocates through the [`within` context][allocation-contexts-within] active where the lambda is created. A `within` parameter supplies that context to the enclosing function. A `within (region)` expression or block selects one for the enclosed work. Under explicit allocation policy, `new delegate` needs such a selection, including `within (default)` when the default is intended.

An escaped context keeps the allocator needed by its body or cleanup. That allocator must outlive the context. Even a lambda that mentions no outer variables can need storage to retain an allocator used in its body. Calling it under a different allocator does not replace the saved one. The body can select another allocator explicitly for an operation of its own.

Which allocator a **scoped** lambda body inherits is **not yet specified**. Select the allocator explicitly inside the body for both allocation and deletion.

<a id="deleting-delegate-value"></a>

### 2.12.2 Deleting a delegate value

Use `delete f;` to release the owned context of an escaped delegate `f` without calling it. A null context makes this a no-op. Deleting a scoped or caller-scoped delegate is an error. The [ordinary deletion rules][destruction-delete] require the matching allocator at the point of deletion, including an explicit selection under explicit policy.

```camp
int addTwice(escaped Allocator* region)
{
    int offset = 3;
    auto add = within (region) new delegate (int n) => n + offset;
    int result = add(4) + add(5);
    within (region) delete add;
    return result;
}

export int main() => addTwice(null);
```

This returns `15`. Both calls use the same copy of `offset`. The two `within` selections use `region` for allocation and release. Here null selects the default allocator. After deletion, no copy of `add` can use that context again.

<a id="delete-delegate-statement"></a>

### 2.12.3 Releasing the current context with `delete delegate;`

The statement `delete delegate;` releases the generated context of the `new delegate` lambda executing it. It uses the allocator saved when the context was created. The statement has no variable operand. It cannot release an enclosing lambda’s context.

```camp
escaped delegate int() make(int n, within escaped allocator)
{
    return new delegate () =>
    {
        finally delete delegate;
        return n + 1;
    };
}

export int main()
{
    auto next = within (default) make(6);
    return next();
}
```

This returns `7`. The caller selects the allocator for `make`. The returned delegate keeps it after `make` returns. [`finally`][cleanup-order] lets the body read `n` and produce the result before freeing the context. The caller must neither invoke the delegate again nor delete it.

Finish every access to captured state before releasing it. Preserve any result or error that depends on that state first. A `void` body can end with `delete delegate;` directly. Use `finally delete delegate;` to cover multiple exits.

**INVALID EXAMPLE:** This lambda borrows `value`. It has no owned context to release.

```camp
export int main()
{
    int value = 3;
    delegate int() read = () => { finally delete delegate; return value; };
    return read();
}
```

Removing `finally delete delegate;` makes the call return `3`. Only the innermost lambda counts. A plain lambda nested inside a `new delegate` has no permission to release the outer context. The statement is also invalid in a direct function, an ordinary `fn` lambda or a plain lambda targeted at `once`.

<a id="owning-once-contexts"></a>

### 2.12.4 Single-use cleanup

A lambda created for an escaped `once` target automatically releases its own generated context after its body finishes, including on an early return or error. The result or error is saved before cleanup. A capture-free operation that needs no retained state has nothing to allocate or release.

```camp
escaped once int() next(int n, within escaped allocator)
{
    return () => n + 1;
}

export int main()
{
    auto work = within (default) next(6);
    return work();
}
```

This returns `7`. The `once` result type tells `next` to create single-use work. The lambda captures `n`, retains the allocator needed for cleanup and releases the context after producing `7`. No explicit deletion follows the call.

If the owner discards the work **without calling it**, the owner can instead delete the unused callable with the matching allocator. For example, replacing `return work();` above with `within (default) delete work;` followed by `return 0;` frees the context without running the body. This also applies to postponed work. A borrowed or imported `once` value follows its producer’s ownership contract. Its type alone gives the recipient no right to free the context.

<a id="partial-application-postpone"></a>

## 2.13 Partial application with `postpone`

`postpone` saves a target and the arguments supplied now in an escaped `once` value. Calling it later supplies the remaining arguments and invokes the target. An omitted ordinary parameter becomes an open slot even when the target declares a default.

```camp
int trace;
int step(int value) { trace = trace * 10 + value; return value; }
int add(int a, int b, int c) => a + b + c;
export int main()
{
    auto later = postpone add(step(1), step(2));
    if (trace != 12) return 1;
    if (later(3) != 6 || trace != 12) return 2;
    return 0;
}
```

This returns `0`. The two calls to `step` run immediately, left to right. The call to `later` supplies `c`, calls `add` with the saved values and returns `6` without repeating either step.

```camp
int add(int a, int b) => a + b;
export int main()
{
    int n = 2;
    auto later = postpone add(n);
    n = 9;
    return later(5);
}
```

This returns `7`. Postponement copied `2` before `n` changed.

```camp
int add(int a, int b = 1) => a + b;

export int main()
{
    auto later = within (default) postpone add(3);
    return add(3) + later(5);
}
```

This returns `12`. The ordinary call `add(3)` uses the default and returns `4`. The `within` expression selects the default allocator for the saved argument. The postponed call leaves `b` open and `later(5)` returns `8`.

**INVALID:** Calling `later()` here omits the required argument of the resulting `once` value.

<a id="postponed-context-lifetime"></a>

### 2.13.1 Saved arguments and allocator lifetime

Evaluate and save the receiver first, then the supplied arguments in source order. Expose the open slots in the target’s parameter order. Any saved receiver, pointer-bearing argument or supplied `out` or `catch` destination must have an escaped lifetime. An unsupported slot arrangement, including a named arrangement that cannot be implemented completely, requires a diagnostic before execution.

A postponed call that saves state allocates its context through the allocator active at the `postpone` expression. The allocator must be escaped, even if the programmer intends to call the result immediately. A free function with every argument open and no state to save needs no context allocation. The allocator used to hold saved arguments is separate from any `within` parameter of the target function.

```camp
int add(int n, int m) => n + m;

escaped once int(int) plus(int n, within escaped region)
{
    within (region)
    {
        return postpone add(n);
    }
}

export int main()
{
    auto later = within (default) plus(3);
    return later(5);
}
```

This returns `8`. The call to `plus` selects the default allocator. Its `within escaped region` parameter lets the postponed context retain that allocator after `plus` returns. The block makes the choice explicit. Invoking `later` supplies `5`, computes the sum and releases the context through the saved allocator. To discard an unused callable, follow the [single-use cleanup rules](#owning-once-contexts).

For an [async call][calling-an-asynchronous-function], a resumer parameter behaves like any other parameter. Invocation starts the operation. The completion can already be saved or be an open argument. Releasing the postponed context cannot invalidate state needed for later completion.

For [dependent access][constness-at-call-site], substitute saved inputs. A known read-only anchor makes the dependent view read-only. A known writable anchor drops out. Keep the open anchors and treat an unknown receiver conservatively. Saving a read-only argument for a dependent input requires at least one of its open contributors to be read-only unless a saved contributor already satisfies it.

All remaining conditions must hold at invocation. Copies and extracted call pointers preserve them. Conversion is valid only if the destination guarantees every source condition. A requirement on the left input alone implies a requirement on either left or right. The converse fails. These conditions can be tracked on a local value but cannot be exported as a new declaration contract.

<a id="callable-compatibility-ascription"></a>

## 2.14 Callable compatibility and ascription

An *ascription* names the contract a declaration implements. A callable newtype ascription gives a matching function or method that nominal type when referenced. An interface implementation alone gives no callable newtype identity.

```camp
newtype Reader: fn int(in void<int> value);
int read(in int value): Reader => value;

export int main()
{
    auto f = read;
    return f(11);
}
```

This returns `11`. The reference already has type `Reader`. The ordinary integer input and its erased annotation describe compatible single-object inputs.

**INVALID EXAMPLE:** Without the ascription the declaration reference cannot acquire `Reader` implicitly.

```camp
newtype Reader: fn int(in void<int> value);
int read(in int value) => value;

export int main()
{
    Reader f = read;
    return f(11);
}
```

Adding the ascription shown above supplies the missing identity. If an exported declaration’s ascription is private to its producer, an outside reference uses the structural signature with the same representation.

Check the natural reference against the required signature before applying an adapter.

1. Resolve the type, including [generic substitution][generic-ascription]. Check the kind, receiver presence, convention and target specifiers. A receiverless declaration cannot ascribe a receiver-bearing contract or vice versa. A later conversion of a known function to a delegate does not change this test.
2. Compare ordered slots, modes, results, error channel, capabilities and any [overload selector][overload-selectors]. Preserve each capability’s position, operation and operand. A plain count cannot stand for size evidence. Preserve any promised [prepared buffer][prepared-calls-through-callable-values]. A caller may discard the preparation guarantee. Adding it to an ordinary callable requires an explicit unsafe conversion.
3. Apply [signature compatibility][signature-compatibility] to input and output access, including the immediate constness inferred from `scoped` on pointer and view results and outputs. Preserve lifetime dependencies. Match anchors by parameter position, following the data or payload pointer of an expanded value. A length or presence flag never supplies the anchor. [Overrides][overrides] require exact agreement.
4. Apply the [storage conversion view][annotated-storage-conversions] recursively. Nonexpanded payloads and their erased annotations can match in input references, outputs, pointers and arrays. Whole expanded objects cannot replace distributed components. Integer carriers retain their identity. An erased result remains distinct from a payload result or trailing output even inside another signature.

Report a mismatch at the ascription, reference, cast or lambda introducing it. When the desired operation needs different components, a target-typed lambda can perform a real call and supply the required result. A cast cannot perform that work on each invocation.

At the [native boundary][callable-interface-representation], a named function keeps its own declaration. A checked reference can use the corresponding callable type when the native slot spellings differ but the calling contracts agree. In particular, a constructed generic callable retains the definition’s erased parameter widths and ordered capability slots. An integer payload is encoded for the slot on entry and decoded from a carrier result on read.

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[annotated-storage-conversions]: 2-03-conversions-casts.md#annotated-storage-conversions
[argument-name-source]: 3-01-functions-parameters-calls.md#argument-name-source
[asynchronous-callable-values]: 4-05-asynchronous-functions.md#asynchronous-callable-values
[callable-conversions]: 2-03-conversions-casts.md#callable-conversions
[callable-interface-representation]: 5-03-native-interoperability.md#callable-interface-representation
[caller-information-source-capture]: 3-01-functions-parameters-calls.md#caller-information-source-capture
[calling-an-asynchronous-function]: 4-05-asynchronous-functions.md#calling-an-asynchronous-function
[calling-convention-specifiers]: 5-03-native-interoperability.md#calling-convention-specifiers
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[cleanup-order]: 3-07-errors-cleanup.md#cleanup-order
[concrete-overload-names]: 3-01-functions-parameters-calls.md#concrete-overload-names
[configuration-function-aliases]: 1-03-configuration-availability.md#configuration-function-aliases
[constness-at-call-site]: 3-03-constness-signature-compatibility.md#constness-at-call-site
[default-arguments]: 3-01-functions-parameters-calls.md#default-arguments
[dependent-constness-constof]: 3-03-constness-signature-compatibility.md#dependent-constness-constof
[destruction-delete]: 3-06-construction-allocation-destruction.md#destruction-delete
[dynamic-dispatch]: 3-08-interfaces-dynamic-dispatch.md#dynamic-dispatch
[expanded-equality]: 2-02-expressions-operators-inference.md#expanded-equality
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[generic-ascription]: 4-01-generics-representations-capabilities.md#generic-ascription
[generic-inference]: 4-01-generics-representations-capabilities.md#generic-inference
[iterator-factories]: 4-04-iterators-generators.md#iterator-factories
[iterator-values]: 4-04-iterators-generators.md#iterator-values
[lifetimes-escaping-values]: 3-04-lifetimes-escaping-values.md#lifetimes-escaping-values
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[overrides]: 3-05-structs-classes-inheritance.md#overrides
[prepared-calls-through-callable-values]: 4-03-prepared-results-string-interpolation.md#prepared-calls-through-callable-values
[qualified-callable-storage]: 3-03-constness-signature-compatibility.md#qualified-callable-storage
[qualifier-declarations]: 3-03-constness-signature-compatibility.md#qualifier-declarations
[reserved-native-names]: 5-03-native-interoperability.md#reserved-native-names
[signature-compatibility]: 3-03-constness-signature-compatibility.md#signature-compatibility
[struct-generators]: 4-04-iterators-generators.md#struct-generators
[type-argument-eligibility]: 4-01-generics-representations-capabilities.md#type-argument-eligibility
[type-specifiers]: 5-03-native-interoperability.md#type-specifiers
[virtual-call-abi]: 3-05-structs-classes-inheritance.md#virtual-call-abi

<!-- /references -->
