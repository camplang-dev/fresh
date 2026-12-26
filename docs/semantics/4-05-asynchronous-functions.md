<a id="asynchronous-functions"></a>

# 5. Asynchronous functions

This section describes how asynchronous calls start, suspend, resume and report completion or failure.

See [Lowering an asynchronous method to Camp](#async-method-lowering) for the same method written with `await` and with explicit callbacks. [Cleanup across suspension][cleanup-across-suspension] explains how long the method’s scopes stay active.

## Contents

- [5.1 Asynchronous declarations](#asynchronous-declarations)
- [5.2 Completion callbacks](#completion-callbacks)
- [5.3 Calling an asynchronous function](#calling-an-asynchronous-function)
- [5.4 Awaiting a result](#awaiting-result)
- [5.5 Suspension and resumption](#suspension-resumption)
  - [5.5.1 Expression evaluation across an await](#await-expression-order)
- [5.6 Resumer selection](#resumer-selection)
- [5.7 `@awaitwith` and `resumeAsync`](#awaitwith-resumeasync)
- [5.8 Non-suspending asynchronous functions](#non-suspending-asynchronous-functions)
- [5.9 State and storage across suspension](#state-storage-across-suspension)
  - [5.9.1 Generic state](#async-generic-state)
- [5.10 Asynchronous error propagation](#asynchronous-error-propagation)
  - [5.10.1 Inspecting the error at the call](#async-catch-argument)
  - [5.10.2 Errors in a manual completion](#async-manual-errors)
- [5.11 Completion and cleanup](#completion-cleanup)
  - [5.11.1 Lowering an asynchronous method to Camp](#async-method-lowering)
- [5.12 Asynchronous callable values](#asynchronous-callable-values)

<a id="asynchronous-declarations"></a>

## 5.1 Asynchronous declarations

An `async` declaration describes the result of an operation that can finish after the call returns. The caller can supply a *completion*, a callable that receives the outcome, or use [`await`](#awaiting-result) inside another asynchronous function. The operation can also finish before control returns to the caller.

By convention, names of asynchronous functions and methods end in `Async`. The suffix tells callers to expect a completion or an await. The `async` declaration establishes the calling convention even when the name omits the suffix.

```camp
int observed;

@noawait async int answerAsync() { return 42; }

export int main()
{
    answerAsync((int value) => { observed = value; });
    return observed == 42 ? 0 : 1;
}
```

This returns `0`. The declaration promises an integer. The function delivers `42` to the lambda. [`@noawait`](#non-suspending-asynchronous-functions) tells the reader that this body cannot suspend.

A declaration can specify `void` or one success result and can have one [`thrown` parameter][error-channels-thrown]. An `out` parameter is an error. Use a struct to deliver several values together. An `in` parameter can be read only [before suspension](#state-storage-across-suspension).

A concrete async body needs a [resumer](#resumer-selection) unless it declares `@noawait`. Abstract methods, interface signatures and external declarations describe the call without choosing how the implementation resumes. The published signature keeps the async kind, ordinary inputs, result and error type. The generated state and callback functions are private to the implementation. The [generated names][generated-name-reservations] for a frame, its resume function and the callbacks for individual awaits must remain distinct. The completion pair occupies two native parameter positions even when the body needs no frame.

<a id="completion-callbacks"></a>

## 5.2 Completion callbacks

The completion is a [single-use callable][single-use-callables] returning `void`. It has no `out` parameter. It receives at most one ordinary success value followed by at most one `thrown` value. A success value with several native components still counts as one source parameter.

| Declared outcome | What the completion receives after its context |
|---|---|
| `void` | No arguments |
| `int` | An integer result |
| `void` with `thrown int` | The error value |
| `int` with `thrown int` | The result followed by the error value |

At the [native boundary][native-async-completion] the async operation returns `void`. It takes the receiver or callable context where required, then the ordinary inputs and supplied slots in their normal representation, then the completion’s call pointer and context. Invoking the completion passes **its own** context first. The error travels into the callback by value. The caller does not supply a writable error address to the operation for a later write.

An async result can depend on the access allowed by the receiver or an input. Resolve [dependent constness][constness-at-call-site] using those actual arguments **before** checking the completion or typing the awaited result. An unknown contributor permits only read-only access. A completion can explicitly accept a more restrictive read-only view. A nested ordinary callback has its own anchor scope, even if its parameters have the same names or positions.

<a id="calling-an-asynchronous-function"></a>

## 5.3 Calling an asynchronous function

A call without `await` supplies the completion positionally after the ordinary inputs and before the [compiler-supplied arguments][parameter-declarations]. The completion has no public parameter name. Lowering moves its two components to the end of the native call.

```camp
int observed;
@noawait async int readAsync(int n, within escaped Allocator* allocator)
{
    return n;
}

export int main()
{
    readAsync(5, (int n) => { observed = n; }, null);
    return observed;
}
```

This returns `5`. The lambda follows `5` in the source and `null` supplies the allocator. The native call passes the allocator before the completion pair.

**INVALID EXAMPLE:** A call without `await` must supply the completion even when the result is unused.

```camp
@noawait async int answerAsync() { return 42; }
export int main() { answerAsync(); return 0; }
```

The lambda in [Asynchronous declarations](#asynchronous-declarations) completes this call. A `void` operation likewise needs a completion, even if its callback takes no arguments and does nothing.

A manual call creates no suspension point in the caller. It does not use the caller’s resumer. The callee can still suspend and use its own resumer. The caller must keep everything the callback needs alive until delivery. A failure is delivered to the completion, as shown in [Asynchronous error propagation](#asynchronous-error-propagation).

<a id="awaiting-result"></a>

## 5.4 Awaiting a result

`await` supplies a completion on the caller’s behalf. Write the call without that argument. When the caller resumes, the expression yields the success value or follows the operation’s error path. A completion without an ordinary value makes the awaited expression `void`.

An await requires an async function body that permits suspension. It is an error inside any lambda, even one nested inside an async function. Its operand must be a call, or a chain ending in an awaitable call. A stored callable alone is insufficient. An ordinary function with a final [awaitable completion](#completion-callbacks) can also be awaited.

```camp
void readAsync(escaped once void(int value) done) { done(6); }

async int workAsync(@awaitwith Loop* resumer)
{
    int x = await readAsync();
    return x + 1;
}
```

Here `Loop` is the [resumer below](#suspension-resumption). The call supplies `6` to the generated completion. Once the loop runs the continuation, `workAsync` completes with `7`.

Awaitability of an ordinary callback API depends on its final parameter. For [metadata][metadata-identity-source-representation], an ordinary declaration with that signature is marked async when its visible name also ends in `Async`. The suffix alone cannot make an incompatible callback awaitable. A reference to an ordinary declaration keeps its ordinary callable kind.

An invalid operand is an error at the await. Check separately whether there is a call, whether its target is awaitable and whether the completion’s kind, result and slots are valid. A `void` await cannot initialize a local, even one declared with `auto`. A valued await must convert to the destination type.

<a id="suspension-resumption"></a>

## 5.5 Suspension and resumption

The *frame* holds the unfinished invocation. A *continuation* is the single-use operation that continues it from one suspension point. The awaited operation receives a completion. The resumer receives the continuation. The two can run at different times.

```camp
class Loop
{
    escaped once void() pending;

    void resumeAsync(escaped once void() continuation)
    {
        this.pending = continuation;
    }

    void run()
    {
        auto next = this.pending;
        this.pending = default;
        next();
    }
}

Loop loop;
@noawait async int addOneAsync(int value) { return value + 1; }
```

This resumer holds one pending continuation. Calling `run` removes it before invoking it, so a resumed operation can register the next continuation. The examples using this loop run one pending operation at a time.

```camp
int observed;

async int calculateAsync(@awaitwith Loop* resumer)
{
    int x = await addOneAsync(4);
    return x + 2;
}

export int main()
{
    observed = -1;
    calculateAsync(&loop, (int value) => { observed = value; });
    if (observed != -1) return 1;
    loop.run();
    return observed == 7 ? 0 : 2;
}
```

This returns `0`. `addOneAsync` completes immediately with `5`, but `observed` stays at `-1` until `loop.run()`. Only then does `calculateAsync` add `2` and deliver `7`.

At each await, the following order matters.

1. Evaluate the call’s receiver and arguments in source order. Establish a stable frame, save the position to resume and preserve every value, address and cleanup needed afterward.
2. Start the operation with a generated completion that can find the saved frame. If execution remains suspended, control returns to the caller.
3. On completion, save the outcome **before** asking the selected resumer to run the continuation.
4. When the continuation runs, resume at the saved position. Handle any error there. Continue until another suspension or an exit.

Both completion and resumption can happen inline. The first call can therefore still be active when the resumed function reaches another await or finishes. No caller can rely on a queue, a new thread or a delay.

<a id="await-expression-order"></a>

### 5.5.1 Expression evaluation across an await

An await inside an expression preserves [evaluation order][expression-evaluation-side-effects]. Save earlier operands, including receivers and arguments, without evaluating them again. Keep the original location for an addressable receiver. Materialize a value receiver that has no address, such as a struct result, in storage that survives until the call.

```camp
int trace;
int mark(int n) { trace = trace * 10 + n; return n; }

async int sumAsync(@awaitwith Loop* resumer)
{
    return mark(1) + await addOneAsync(mark(2)) + mark(3);
}
```

With `Loop` and `addOneAsync` above, starting `sumAsync` leaves `trace` at `12`. The continuation calls `mark(3)` once. The final trace is `123` and the result is `7`.

Assignment keeps the destination selected before suspension. An indexed destination keeps the evaluated index. A compound assignment also keeps the original value needed for the calculation.

```camp
int shared;
@noawait async int changeAsync()
{
    shared = 99;
    return 3;
}

async int updateAsync(@awaitwith Loop* resumer)
{
    shared = 5;
    shared += await changeAsync();
    return shared;
}
```

Using the same loop, `changeAsync` sets `shared` to `99` while the update is in progress. On resumption the addition uses the original `5` and the delivered `3`. The update stores `8`.

Short-circuit operators and conditional expressions suspend only in a branch that executes. A loop tests its condition anew on each visit. A `continue` still reaches the increment or condition required by that loop. Saving a temporary cannot extend the life of a stack-backed view or address used by a later operand.

<a id="resumer-selection"></a>

## 5.6 Resumer selection

An await-capable definition selects one resumer for its own suspension points.

1. Use the ordinary parameter marked `@awaitwith` if there is one.
2. Otherwise use the instance receiver `this`.

A free or static definition therefore needs a marked parameter. An instance method can use a marked parameter even when its receiver also provides `resumeAsync`. A marked but incompatible parameter is an error. There is no fallback to another receiver.

```camp
int observed;
class Worker
{
    int value;
    void resumeAsync(escaped once void() continuation) { continuation(); }
    async int calculateAsync() { int result = await addOneAsync(4); return this.value + result; }
}
@noawait async int addOneAsync(int value) { return value + 1; }
Worker worker;
export int main() { worker.value = 3; worker.calculateAsync((int value) => { observed = value; }); return observed == 8 ? 0 : 1; }
```

This returns `0`. The method selects `worker` itself. Its resumer invokes the continuation immediately. The resumed body adds `3` to `5`, so `observed` already holds `8` when the manual call returns.

The receiver or marked parameter must be available for the entire time the frame can use it. Selecting a resumer gives it control over when the continuation runs. It need not provide storage for the frame. The implementation must reject a resumer whose lifetime is too short, including one reached through a local alias.

<a id="awaitwith-resumeasync"></a>

## 5.7 `@awaitwith` and `resumeAsync`

`@awaitwith` marks one ordinary runtime parameter of a concrete async definition. This includes a virtual, overriding or sealed method with a Camp body. Keep the mark with the implementation that owns the body. The parameter remains an ordinary argument, including in [postponed calls][partial-application-postpone].

It is an error to mark several parameters, a non-async or bodyless declaration, an `out`, `thrown`, `within` or capability slot, an overload selector or the generated completion. The attribute does not participate in callable compatibility.

The selected pointer must give access to a resumer type. Use ordinary method lookup, including visible [instance extension methods][extension-methods]. Exactly one compatible `resumeAsync` must remain. The ordinary form returns `void` and accepts one escaped `once void()` continuation. Writing the escape requirement on the callable’s hidden receiver as `once void(escaped this)` gives the same contract.

**INVALID EXAMPLE:** The selected method takes an integer where it must accept a continuation.

```camp
class BadLoop { void resumeAsync(int value) { } }
async void workAsync(@awaitwith BadLoop* loop) { }
export int main() { return 0; }
```

A compatible method makes the definition valid.

```camp
class Loop { void resumeAsync(escaped once void() continuation) { continuation(); } }
async void workAsync(@awaitwith Loop* loop) { }
Loop loop;
export int main() { workAsync(&loop, () => { }); return 0; }
```

This returns `0`. Even a body that currently falls through without awaiting an operation needs a valid resumer unless it declares `@noawait`.

The second form is an async `void` method with no ordinary parameters and no thrown result. Its own completion serves as the continuation.

```camp
class Direct
{
    @noawait async void resumeAsync() { }
}

async int workAsync(@awaitwith Direct* resumer)
{
    return await addOneAsync(1);
}
```

With `addOneAsync` from [Suspension and resumption](#suspension-resumption), this delivers `2`. The empty `resumeAsync` body completes immediately, which invokes the continuation.

A missing, ambiguous or incompatible resumer is an error at the attribute, receiver or definition that selects it. Body-specific resumer information can be omitted from an external signature. The ordinary parameter remains visible.

<a id="non-suspending-asynchronous-functions"></a>

## 5.8 Non-suspending asynchronous functions

`@noawait` promises that the body cannot suspend. It removes the need for a resumer or frame solely on account of `async`. The callable type and completion protocol remain the same. Returning, falling through a `void` body and throwing all deliver an outcome through the completion.

**INVALID EXAMPLE:** The body promises not to suspend but contains an await of `addOneAsync`.

```camp
@noawait async int workAsync() { return await addOneAsync(1); }
```

This uses the declaration of `addOneAsync` in [Suspension and resumption](#suspension-resumption). Even an operand that itself has `@noawait` cannot appear under `await` in this body. The definition of `addOneAsync` shows a direct return that satisfies the promise.

Only a concrete async definition with a Camp body can carry `@noawait`. It is an error on an ordinary function, external declaration, interface signature, abstract declaration or callable newtype.

<a id="state-storage-across-suspension"></a>

## 5.9 State and storage across suspension

A frame retains the receiver, required inputs, locals and temporaries, saved continuation position, completion components, success and error storage, allocator and active cleanup state as needed. Whether a value must survive depends on control flow. A path that uses a borrow only before suspension can be valid even if another path suspends.

| Value | Rule across a possible suspension |
|---|---|
| `in` parameter, including an erased input | Consume it before suspension. A pointer-free copy made then can survive. |
| Scoped input view or local alias | A later read needs a fresh valid value. Escaped input can survive. |
| Named `stackalloc` local | Allocate once per activation before resume dispatch. The local is unassigned after each await. |
| Stack-backed pointer, view or alias | A saved pointer cannot keep its backing alive. Assign a fresh value before reading it. |
| Heap-backed pointer, including annotated erased storage | Preserve the allocation lifetime and cleanup contract. |
| [Prepared result][temporary-prepared-storage] or [interpolation][evaluation-lifetime-interpolated-values] | A scoped temporary cannot cross suspension. Allocated storage needs a safe allocator and cleanup. |

A function that can suspend keeps its parameters and receiver for later, so one with no written lifetime is `escaped`. An `in` parameter stays scoped. Write `scoped` to accept borrowed storage. It can then be read only before the first suspension.

The next two examples use `Loop` and `addOneAsync` from [Suspension and resumption](#suspension-resumption).

**INVALID EXAMPLE:** The address in `scratch` belongs to the activation that ends at the await.

```camp
async int workAsync(@awaitwith Loop* resumer)
{
    int[] scratch = stackalloc int[1];
    scratch[0] = 4;
    await addOneAsync(1);
    return scratch[0];
}
```

Copying the integer before suspension gives the frame an independent value.

```camp
async int workAsync(@awaitwith Loop* resumer)
{
    int[] scratch = stackalloc int[1];
    scratch[0] = 4;
    int saved = scratch[0];
    await addOneAsync(1);
    return saved;
}
```

This delivers `4` when the continuation runs. Copying the address of the first element would retain the original lifetime. A `@noawait` body can use stack scratch under the usual [stack allocation rules][dynamic-stack-allocation-stackalloc].

<a id="async-generic-state"></a>

### 5.9.1 Generic state

A generic operation keeps the [capabilities][capability-forwarding-retention] it needs after suspension. A method can also use the evidence retained by a generic class through the frame’s receiver.

```camp
async int measureAsync<T>(@awaitwith Loop* resumer, sizeof(T))
{
    int n = await addOneAsync(1);
    return n + (int)sizeof(T);
}
```

With the same `Loop` and `addOneAsync`, calling `measureAsync` for `int` delivers `6`. The awaited result is `2`. The saved size is four bytes and remains available on resumption.

Retain each operand’s identity and any constructed interface. A witness is a durable typed table pointer. An interface instance or a temporary struct interface carrier cannot replace it. An erased local can use retained size to obtain fresh storage on each activation. Retaining the size cannot preserve the old contents.

<a id="asynchronous-error-propagation"></a>

## 5.10 Asynchronous error propagation

A failure at an `await` follows the same [`try` and `catch` rules][try-catch] as a failure in an ordinary call. The usual way to handle the error locally is to put the await inside a `try`. Its handlers stay in scope across suspension. When execution resumes, an error transfers control to the matching handler before the body can use the success value.

This example uses `Loop` and `loop` from [Suspension and resumption](#suspension-resumption). The division reports error `9` through its [implicit error parameter][error-channels-thrown]. The caller handles that error by returning a negative number.

```camp
@noawait async int divideAsync(int n, int divisor, thrown int)
{
    if (divisor == 0) throw 9;
    return n / divisor;
}

async int quotientAsync(@awaitwith Loop* resumer, int divisor)
{
    try
    {
        int value = await divideAsync(42, divisor);
        return value;
    }
    catch (int fault)
    {
        return -fault;
    }
}

int observed;

export int main()
{
    quotientAsync(&loop, 0, (int value) => { observed = value; });
    if (observed != 0) return 1;
    loop.run();
    if (observed != -9) return 2;

    quotientAsync(&loop, 2, (int value) => { observed = value; });
    loop.run();
    return observed == 21 ? 0 : 3;
}
```

This returns `0`. Although `divideAsync` reports the error immediately, `quotientAsync` reaches its `catch` only when `loop.run()` runs the continuation. The handler returns `-9` as a successful result. On the second call, the division succeeds and the body returns `21` without entering the handler.

If the call has no `catch` argument and no enclosing handler accepts the error, [ordinary propagation][implicit-error-propagation] requires a compatible `thrown` parameter on the enclosing async function. Its completion then receives the error. A caller awaiting that function handles the error at its own await. For an expanded result or error, the completion preserves every component. Only the values belonging to the delivered outcome are usable.

<a id="async-catch-argument"></a>

### 5.10.1 Inspecting the error at the call

A [`catch` argument][catch-arguments] gives the error an explicit destination instead. This version of `quotientAsync` works with the same caller.

```camp
async int quotientAsync(@awaitwith Loop* resumer, int divisor)
{
    int fault = 0;
    int value = await divideAsync(42, divisor, catch fault);
    if (fault != 0) return -fault;
    return value;
}
```

The assignment to `fault` takes place on resumption. The [default error value][successful-completion-error-values] indicates success. The test ensures that the function uses `value` only on that path. The two calls still deliver `-9` and `21`.

<a id="async-manual-errors"></a>

### 5.10.2 Errors in a manual completion

A call without `await` delivers the error to its completion as an incoming value. A `try` around the manual call cannot catch that error, even when the completion runs immediately.

Use `divideAsync` from the first example with this separate caller.

```camp
int observed;
int fault;

export int main()
{
    divideAsync(42, 0, (int value, thrown int error) => {
        fault = error;
    });
    if (fault != 9) return 1;
    divideAsync(42, 2, (int value, thrown int error) => {
        fault = error;
        if (error == 0) observed = value;
    });
    return observed == 21 && fault == 0 ? 0 : 2;
}
```

This returns `0`. The first completion receives error `9`. The second receives `21` with error `0`. Neither call needs a resumer because `divideAsync` declares `@noawait` and the caller supplies the completion directly.

A lambda that writes the error parameter’s type must mark it `thrown`. A lambda that leaves the types implicit inherits the error slot from the call. A stored callable with a second ordinary input cannot receive the error in place of that slot. An ordinary throwing callable writes to an error destination, whereas this completion receives an error already produced.

<a id="completion-cleanup"></a>

## 5.11 Completion and cleanup

Suspending leaves the active scopes open. Completing the body preserves the outgoing result or error and runs [cleanup owed by those scopes][cleanup-across-suspension] before delivering the outcome. A `void` body that falls through must also complete.

```camp
int trace;

async void workAsync(@awaitwith Loop* resumer)
{
    finally { trace = trace * 10 + 2; }
    trace = 1;
    await addOneAsync(4);
    trace = trace * 10 + 3;
}

export int main()
{
    workAsync(&loop, () => { trace = trace * 10 + 4; });
    if (trace != 1) return 1;
    loop.run();
    return trace == 1324 ? 0 : 2;
}
```

With `Loop` and `addOneAsync` from [Suspension and resumption](#suspension-resumption), this returns `0`. The trace stays at `1` while suspended. The resumed body appends `3`, the pending `finally` appends `2` and the completion appends `4`.

A frame that requires allocation follows the [allocation context][allocation-contexts-within], including a selected `within` allocator and the ordinary fallback rules. It retains the information needed to release the frame through that allocator. An allocator that cannot outlive the work is an error. Generated frame allocation assumes success. There is no extra allocation-failure result, task object or implicit scheduling service.

Release owned contexts and frame storage after their final use, accounting for inline completion. A function ending in an await may pass its own completion directly when doing so preserves the success and error shapes, argument and capability order, lifetimes, cleanup and selected resumer behavior for any suspension. A pending `finally` or a required intervening conversion can prevent that shortcut.

<a id="async-method-lowering"></a>

### 5.11.1 Lowering an asynchronous method to Camp

An async method can be understood as an ordinary method that starts the work and a sequence of callbacks that finish it. Here `calculateAsync` reads the receiver once, awaits two increments and runs one cleanup. Use `Loop`, `loop` and `addOneAsync` from [Suspension and resumption](#suspension-resumption).

```camp
class Worker
{
    int offset;

    async int calculateAsync(@awaitwith escaped Loop* resumer, int n)
    {
        finally { cleanupCount++; }
        int saved = this.offset;
        int first = await addOneAsync(n);
        int second = await addOneAsync(first);
        return saved + second;
    }
}

int cleanupCount;
int observed;
Worker worker;

export int main()
{
    worker.offset = 3;
    worker.calculateAsync(&loop, 4, (int result) => {
        observed = cleanupCount == 1 ? result : -1;
    });
    if (cleanupCount != 0 || observed != 0) return 1;
    worker.offset = 20;
    loop.run();
    if (cleanupCount != 0 || observed != 0) return 2;
    loop.run();
    return observed == 9 && cleanupCount == 1 ? 0 : 3;
}
```

This returns `0`. The method saves `3` before suspending. Changing `worker.offset` to `20` cannot change that saved value. The two increments turn `4` into `6`, so the completion receives `9`. It would record `-1` if the cleanup had not already run exactly once.

Keep `Loop`, `loop`, the globals and `main`. Replace `addOneAsync` and `Worker` with the following ordinary Camp definitions. The completion that `async` adds to each call is now explicit. The class `Calculation` represents the generated frame for one invocation. Its name, fields and choice of a Boolean to distinguish the two awaits are illustrative. The compiler’s private helpers need no corresponding source declarations.

```camp
void addOneAsync(int n, escaped once void(int) done) { done(n + 1); }

class Worker
{
    int offset;

    void calculateAsync(escaped Loop* resumer, int n, escaped once void(int) done)
    {
        auto frame = new Calculation();
        frame.resumer = resumer;
        frame.done = done;
        frame.saved = this.offset;
        frame.awaitingSecond = false;
        addOneAsync(n, frame.receive);
    }
}

escaped class Calculation
{
    escaped Loop* resumer;
    escaped once void(int) done;
    int saved;
    int value;
    bool awaitingSecond;

    void receive(int result)
    {
        this.value = result;
        this.resumer.resumeAsync(this.resume);
    }

    void resume()
    {
        if (!this.awaitingSecond)
        {
            this.awaitingSecond = true;
            addOneAsync(this.value, this.receive);
            return;
        }

        finally delete this;
        int result = this.saved + this.value;
        cleanupCount++;
        auto complete = this.done;
        complete(result);
    }
}
```

This version also returns `0`. Each call to `addOneAsync` gets a [bound method][bound-receivers] as its completion. That method, `receive`, stores the answer in the frame and hands a different bound method, `resume`, to the loop. Both carry the same frame as their receiver. The two awaits can share `receive` because they run in sequence and deliver the same type. A compiler can also generate a separate completion for each await.

| When control returns to `main` | What happened | What remains |
|---|---|---|
| After `calculateAsync` | `receive` stored `5`. | The first continuation is pending. The frame holds `saved = 3` and `awaitingSecond = false`. |
| After the first `loop.run()` | `resume` selected the second await and started the next call. `receive` stored `6`. | The second continuation is pending. `awaitingSecond` is true and cleanup is still owed. |
| After the second `loop.run()` | `resume` computed `9`, ran the source `finally` and delivered the result. | The frame has been released. No continuation remains. |

The two cleanups have different jobs. The increment of `cleanupCount` belongs to the source method and precedes the caller’s completion. The lowered `finally delete this;` releases the frame when the final `resume` exits. With this loop, registering the deletion before the branch would free the frame on the first return, leaving the second continuation with a dangling receiver.

The order also works with an inline resumer. Each call sets the resume position before starting the operation. Once `receive` passes `this.resume` to the resumer, the entire method can finish and release the frame before `resumeAsync` returns. Neither `receive` nor the code that started the call reads the frame again.

<a id="asynchronous-callable-values"></a>

## 5.12 Asynchronous callable values

A reference to an async declaration has the corresponding structural `async` type, including a reference to a `@noawait` definition. A free or static reference has an empty context. A bound method saves its receiver under the [usual lifetime rules][bound-receivers]. The value can be stored, passed, awaited or called with a completion.

```camp
int observed;
@noawait async int addOneAsync(int value) { return value + 1; }
newtype Operation: async int(int value);

export int main()
{
    async int(int value) opAsync = addOneAsync;
    Operation namedAsync = (Operation)addOneAsync;
    opAsync(4, (int value) => { observed = value; });
    if (observed != 5) return 1;
    namedAsync(7, (int value) => { observed = value; });
    return observed == 8 ? 0 : 2;
}
```

This returns `0`. The structural value delivers `5`. The explicit conversion to the [callable newtype][callable-newtypes] gives the second value its nominal identity and it delivers `8`. Both calls use the same completion protocol.

An async-targeted lambda writes its completion parameter after the ordinary inputs and before any compiler-supplied tail. Inferred parameters retain the target’s lifetime requirements, including escaped allocators and completions. A capturing lambda must meet the [context lifetime and ownership rules][context-ownership-destruction]. The body invokes its completion and cannot itself contain `await`.

```camp
int observed;

escaped async int(int) makeMultiplier(int factor)
{
    return new delegate (value, complete) => {
        finally delete delegate;
        complete(value * factor);
    };
}

export int main()
{
    auto twiceAsync = makeMultiplier(2);
    twiceAsync(6, (int n) => { observed = n; });
    return observed;
}
```

This returns `12`. The ordinary function `makeMultiplier` returns an async callable, `twiceAsync`. The escaped operation keeps `factor`, receives `6` and calls its completion with their product. Its [self-deletion][context-ownership-destruction] releases the captured state on this invocation. The caller must not invoke this particular value again.

A lambda implementing a throwing async operation receives a completion that can accept the error by value. It may forward that completion to an async call with the same outcome contract. An ordinary written `once` type with a `thrown` output cannot express this incoming-error contract.

Copies preserve the operation’s own call pointer and context. The completion pair is supplied for each call. Extracting `.call` makes the context an explicit first argument. Dependencies on the original inputs shift past it and retain their original meaning. The generated completion’s payload still depends on the enclosing call’s inputs.

<!-- references -->

[allocation-contexts-within]: 3-06-construction-allocation-destruction.md#allocation-contexts-within
[bound-receivers]: 4-02-callables-lambdas-captures.md#bound-receivers
[callable-newtypes]: 4-02-callables-lambdas-captures.md#callable-newtypes
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[catch-arguments]: 3-07-errors-cleanup.md#catch-arguments
[cleanup-across-suspension]: 3-07-errors-cleanup.md#cleanup-across-suspension
[constness-at-call-site]: 3-03-constness-signature-compatibility.md#constness-at-call-site
[context-ownership-destruction]: 4-02-callables-lambdas-captures.md#context-ownership-destruction
[dynamic-stack-allocation-stackalloc]: 3-06-construction-allocation-destruction.md#dynamic-stack-allocation-stackalloc
[error-channels-thrown]: 3-07-errors-cleanup.md#error-channels-thrown
[evaluation-lifetime-interpolated-values]: 4-03-prepared-results-string-interpolation.md#evaluation-lifetime-interpolated-values
[expression-evaluation-side-effects]: 2-02-expressions-operators-inference.md#expression-evaluation-side-effects
[extension-methods]: 3-02-members-methods-properties.md#extension-methods
[generated-name-reservations]: 5-03-native-interoperability.md#generated-name-reservations
[implicit-error-propagation]: 3-07-errors-cleanup.md#implicit-error-propagation
[metadata-identity-source-representation]: 5-02-exported-apis-module-compatibility.md#metadata-identity-source-representation
[native-async-completion]: 5-03-native-interoperability.md#native-async-completion
[parameter-declarations]: 3-01-functions-parameters-calls.md#parameter-declarations
[partial-application-postpone]: 4-02-callables-lambdas-captures.md#partial-application-postpone
[single-use-callables]: 4-02-callables-lambdas-captures.md#single-use-callables
[successful-completion-error-values]: 3-07-errors-cleanup.md#successful-completion-error-values
[temporary-prepared-storage]: 4-03-prepared-results-string-interpolation.md#temporary-prepared-storage
[try-catch]: 3-07-errors-cleanup.md#try-catch

<!-- /references -->
