<a id="errors-cleanup"></a>

# 7. Errors and cleanup

This section describes how functions report errors, how callers handle them and when cleanup runs as control leaves a scope.

See [Statements and control flow][statements-control-flow] for the ways control can leave a block.

## Contents

- [7.1 Error channels and `thrown`](#error-channels-thrown)
- [7.2 Throwing an error](#throwing-an-error)
- [7.3 Successful completion and error values](#successful-completion-error-values)
- [7.4 Catch arguments](#catch-arguments)
- [7.5 Implicit error propagation](#implicit-error-propagation)
- [7.6 Error conversion](#error-conversion)
- [7.7 `try` and `catch`](#try-catch)
- [7.8 Handler scope](#handler-scope)
- [7.9 `finally` statements and blocks](#finally-statements-blocks)
- [7.10 Cleanup order](#cleanup-order)
- [7.11 Cleanup during control transfers](#cleanup-during-control-transfers)
- [7.12 Cleanup during error propagation](#cleanup-during-error-propagation)
- [7.13 Errors during construction](#errors-during-construction)
- [7.14 Cleanup across suspension](#cleanup-across-suspension)

<a id="error-channels-thrown"></a>

## 7.1 Error channels and `thrown`

A `thrown` parameter lets a function report an error separately from its ordinary result and outputs. It follows ordinary and allocator parameters and precedes [generic capabilities][capability-forwarding-retention].

By convention, write `thrown` followed by the error type and omit the name. In a function declaration, `thrown int` gives the parameter the name `error`. An explicit name such as `thrown int problem` gives it the name `problem` instead.

```camp
int read(int n, thrown int)
{
    if (n < 0) throw 7;
    return n;
}

export int main()
{
    read(-1, catch auto fault);
    return fault;
}
```

This returns `7`. The caller chooses the name `fault` for its own variable, independently of the parameter’s name in `read`. It could instead let the error [propagate](#implicit-error-propagation).

**INVALID:** Declaring a local `int error = 4;` inside `read` conflicts with the implicit parameter name. Naming the parameter `problem` leaves `error` available for the local.

A callable value keeps the error channel in its signature. In a [callable type][parameter-declarations], an unnamed parameter follows the positional naming rule. See [asynchronous error propagation][asynchronous-error-propagation] and [errors during iteration][errors-during-iteration] for how callers receive errors in those cases. An error slot cannot use ordinary return or [output variance][input-output-variance].

<a id="throwing-an-error"></a>

## 7.2 Throwing an error

`throw` evaluates its operand and transfers the error to a compatible handler or the function’s error channel. The thrown value must convert to the destination type and outlive the activation it leaves. The remaining statements on that path do not run. Pending [cleanup](#cleanup-during-error-propagation) can still run.

A handler can handle one error and throw a different one. The new transfer looks outside that handler for its destination.

<a id="successful-completion-error-values"></a>

## 7.3 Successful completion and error values

The default value of the error channel reports success. On a normal return or fall-through, Camp clears the channel to that value unless the body takes responsibility for it.

```camp
int read(thrown int) => 5;

export int main()
{
    int fault = 9;
    int value = read(catch fault);
    return value + fault;
}
```

This returns `5`. The successful call clears `fault`.

If the body directly assigns its own error parameter or passes it directly as a `catch` argument, **the entire body** manages the final value. A path with no write preserves what the caller or body left there. Automatic writes for a `throw` or implicit propagation do not change the rule for success paths.

```camp
int read(bool set, thrown int)
{
    if (set) error = 4;
    return 2;
}

export int main()
{
    int fault = 9;
    read(false, catch fault);
    return fault;
}
```

This returns `9`. The assignment to the implicit parameter `error` disables automatic clearing even on the path that skips the assignment. Changing the call to `read(true, catch fault)` sets `fault` to `4`. With `thrown int problem`, the assignment would be `problem = 4;` and the call would stay the same.

<a id="catch-arguments"></a>

## 7.4 Catch arguments

A `catch` argument gives the call a destination for the error. Use writable storage or declare a local with `catch auto fault`. The inferred type is the callee’s error type. An [intentional discard][intentional-discard] uses `catch _`. Receiving the error explicitly lets execution continue at the call site. Check it before relying on a success result.

Use `catch` even if the declaration names the parameter. An ordinary named argument cannot fill that slot. A second supply is an error. Bind it at the declared position without shifting any later capability arguments.

<a id="implicit-error-propagation"></a>

## 7.5 Implicit error propagation

Omit the `catch` argument to use an enclosing compatible handler or forward to the current function’s error channel. A throwing call needs a destination. Check each call’s error before continuing with further operands or arguments. A handler usable by one call need not accept the next call’s error type.

```camp
int fail(thrown int) { throw 7; }
int relay(thrown int) { return fail(); }

export int main()
{
    relay(catch auto fault);
    return fault;
}
```

This returns `7`. The failing call leaves `relay` without returning a success value. For an expanded result, collect all components and the error at the call. Propagate the error before forwarding the result.

The check remains part of the call inside a cast, a selected conditional arm or a short-circuit expression. A skipped call produces no error. An error in a loop condition leaves through its error destination before the body runs.

<a id="error-conversion"></a>

## 7.6 Error conversion

Check conversion **from** the callee’s error type **to** the destination. The destination must accept every possible error value. Evaluate its address once. If the storage types differ, receive the error in its own type, then convert and assign it. A conversion between values does not justify passing a differently sized pointer. An async call performs the conversion after resumption.

**INVALID EXAMPLE:** A Boolean destination cannot receive every `int` error.

```camp
int fail(thrown int) { throw 1; }

export int main()
{
    bool fault = false;
    fail(catch fault);
    return 0;
}
```

Use `int fault = 0;` or declare the destination in the call.

<a id="try-catch"></a>

## 7.7 `try` and `catch`

A `try` protects a sequence of statements. On success, execution skips its handlers. An error transfers to a matching `catch` clause. A `throw` uses the first handler that accepts its value. A handler can finish normally, return or transfer another error. The associated `finally` runs when leaving the protected operation, including its handler.

```camp
int fail(thrown int) { throw 4; }

export int main()
{
    int n = 0;
    try
    {
        fail();
        n = 1;
    }
    catch (int fault)
    {
        n = fault;
    }
    finally
    {
        n += 2;
    }
    return n;
}
```

This returns `6`. The failing call skips `n = 1`. The handler records `4` before cleanup adds `2`.

<a id="handler-scope"></a>

## 7.8 Handler scope

A handler’s variable is visible in that handler and its nested bodies. It is unavailable in the protected body, sibling handlers, the associated `finally` and subsequent code. Separate handlers can reuse a name. A caught pointer carries an escaped lifetime because the throwing activation can already have ended. [Ownership][destruction-delete] still governs deletion.

**INVALID EXAMPLE:** The return reads `fault` after leaving the handler.

```camp
int fail(thrown int) { throw 1; }

export int main()
{
    try { fail(); }
    catch (int fault) { }
    return fault;
}
```

Declare a result before the `try`, initialize it to zero, assign `fault` to it inside the handler and return that result.

<a id="finally-statements-blocks"></a>

## 7.9 `finally` statements and blocks

A `finally` following a `try` and its handlers belongs to that operation. A standalone `finally` registers work for the rest of the enclosing scope. A value can also register its own cleanup with `finally delete` or `finally` followed by a cleanup method call.

Evaluate the value once when execution reaches it. A skipped conditional or short-circuit operand registers no cleanup. Neither does an acquisition that fails before producing the value. Each active cleanup runs once.

```camp
int total;
struct Charge
{
    int amount;
    void add(int extra) { total = this.amount + extra; }
}

export int main()
{
    Charge c = { 3 };
    int extra = 1;
    {
        Charge saved = c finally add(extra);
        extra = 4;
    }
    return total;
}
```

This returns `7`. The cleanup keeps the receiver and evaluates `extra` at cleanup time. The method must exist, accept the supplied arguments and return `void`. For a struct declaration ending in `finally delete` the cleanup destroys the declared variable itself. For a captured pointer, test for null at cleanup before accessing the destructor or allocator.

<a id="cleanup-order"></a>

## 7.10 Cleanup order

Leave inner scopes before outer ones. Within the same scope run the most recently registered cleanup first.

```camp
int trace;
void record(int n) { trace = 10 * trace + n; }

export int main()
{
    {
        finally { record(1); }
        finally { record(2); }
        record(3);
    }
    return trace;
}
```

This returns `321`. The ordinary statement runs before either cleanup. The second registration runs before the first.

<a id="cleanup-during-control-transfers"></a>

## 7.11 Cleanup during control transfers

A `return` computes its result before leaving. Preserve that value, including any expanded components, while running pending cleanup. A `break` or `continue` runs cleanup for the scopes it leaves before resuming at its destination. A cleanup in a surrounding scope that remains active stays pending.

```camp
int trace;
int work()
{
    try { trace = 1; return trace; }
    finally { trace = 2; }
}

export int main()
{
    int value = work();
    return 10 * value + trace;
}
```

This returns `12`. The caller receives `1` and sees the completed write of `2`.

A source [`goto`][labels-goto] is a low-level branch. It can bypass a `finally` when it jumps out of the protected region. Do not rely on structured cleanup for that transfer. An implementation may warn about it.

<a id="cleanup-during-error-propagation"></a>

## 7.12 Cleanup during error propagation

On the way to a handler, run all cleanup for the inner scopes and protected regions being exited, from the inside out. Defer the destination region’s own `finally` until its handler completes. This applies to a direct throw, an implicitly propagated call error and an error thrown from an inner handler.

```camp
int trace;
int fail(thrown int) { throw 7; }

export int main()
{
    try
    {
        try { fail(); }
        finally { trace = trace * 10 + 1; }
    }
    catch (int fault) { trace = trace * 10 + 2; }
    finally { trace = trace * 10 + 3; }
    return trace;
}
```

This returns `123`. The inner cleanup runs before the outer handler. The outer cleanup follows it.

<a id="errors-during-construction"></a>

## 7.13 Errors during construction

Constructors of structs, classes, interfaces and extern types cannot declare `thrown`. A call used to acquire a resource or compute a constructor argument can still propagate an error. If it fails, no cleanup is registered for an unproduced value. Previously registered cleanups still run for the scopes being left. In a loop only successful acquisitions create that obligation.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* p);

int released;
class Item
{
    Item() { }
    ~Item() { released++; }
}

Item* acquire(bool fail, thrown int)
{
    if (fail) throw 7;
    return new Item();
}

export int main()
{
    try
    {
        Item* a = acquire(false) finally delete;
        Item* b = acquire(true) finally delete;
    }
    catch (int fault) { return released; }
    return 0;
}
```

This returns `1`. The first acquisition completes. The second throws before it produces an object. The first object is destroyed before the handler reads `released`.

An [allocation failure][allocation-destruction-failures] can leave no object to destroy. A generated cleanup path must distinguish initialized storage from a destination that was only reserved.

<a id="cleanup-across-suspension"></a>

## 7.14 Cleanup across suspension

Pending resources and cleanup state needed after suspension must survive in the [async state][state-storage-across-suspension] or [iterator state][state-lifetime]. Keep the captured values, active registrations, allocator context and any pending transfer together. Completion or early exit runs the cleanup still owed.

A saved cleanup cannot extend a stack allocation’s lifetime. Reject a deferred read, destructor call or allocator use that could occur after its storage expired. Never destroy uninitialized storage on a resumed or skipped path. See [suspension boundaries][suspension-lifetime-boundaries].

<!-- references -->

[allocation-destruction-failures]: 3-06-construction-allocation-destruction.md#allocation-destruction-failures
[asynchronous-error-propagation]: 4-05-asynchronous-functions.md#asynchronous-error-propagation
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[destruction-delete]: 3-06-construction-allocation-destruction.md#destruction-delete
[errors-during-iteration]: 4-04-iterators-generators.md#errors-during-iteration
[input-output-variance]: 3-03-constness-signature-compatibility.md#input-output-variance
[intentional-discard]: 2-05-statements-control-flow.md#intentional-discard
[labels-goto]: 2-05-statements-control-flow.md#labels-goto
[parameter-declarations]: 3-01-functions-parameters-calls.md#parameter-declarations
[state-lifetime]: 4-04-iterators-generators.md#state-lifetime
[state-storage-across-suspension]: 4-05-asynchronous-functions.md#state-storage-across-suspension
[statements-control-flow]: 2-05-statements-control-flow.md#statements-control-flow
[suspension-lifetime-boundaries]: 3-04-lifetimes-escaping-values.md#suspension-lifetime-boundaries

<!-- /references -->
