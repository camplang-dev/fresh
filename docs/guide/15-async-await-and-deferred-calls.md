+++
nav_title = "15. Async And Await"
+++

# Async, Await, And Deferred Calls

Camp async code is meant to look like the code you wanted to write anyway:
start an operation, wait for its result, handle failure, and continue. The
interesting Camp part is not that `await` exists. It is that async remains a
plain callback-shaped API at the ABI boundary, and the source code says which
ordinary value is responsible for resuming the suspended function.

That makes async useful in the places Camp cares about: native libraries,
device APIs, UI loops, background workers, stream adapters, and callback-heavy
C code. You can write readable sequential source without pretending there is a
hidden task runtime underneath.

## A Small Awaited Function

Let's get the least asynchronous example imaginable out of the way first.

```camp
class InlineResumer
{
	void resumeAsync(escaped once void() continuation)
	{
		continuation();
	}
}

InlineResumer inlineLoop;

@noawait async int readAsync(int value) { return value + 1; }

async int calculateAsync(@awaitwith InlineResumer* resumer)
{
    int result = await readAsync(4);
    return result;
}

export int main()
{
    Console.writeLine("before");
    calculateAsync(&inlineLoop, (int value) => { Console.writeLine(value); });
    Console.writeLine("after");
    return 0;
}
```

You get `before`, `5`, `after`. Where was the wait?

`readAsync` has an async signature, but `@noawait` says that its body
never suspends. It can deliver the answer right away. And when our
`InlineResumer` gets the "keep going" callback, it calls it right away
too. By the time `main` gets to its next line, the whole job is done.

The one unfamiliar piece is `@awaitwith InlineResumer* resumer`. It tells
`calculateAsync` who gets to decide when to pick up after an `await`.
Change that one policy and we can change the order of the output.

## The Shape Of An Async API

The first program gives us both ways to call an async function. Inside
`calculateAsync` we wrote `await readAsync(4)` and got an ordinary `int`.
Inside `main` we passed a function to receive the result. Under the hood
both calls use a final callback.

- The async function can return to its caller before the work is done.
- Success values are delivered to the completion callback.
- Failure values travel through the completion callback's `thrown` slot.
- `await` supplies a completion and arranges to resume the current function.

At a native boundary the last two arguments are the completion function
pointer and then its context. When the operation calls that function the
context comes *first*. We'll see the C side in Chapter 17.

## Async Functions As Values

An async function reference is an `async` callable value. In the body of
`calculateAsync` you can replace the two lines with these three:

```camp
async int(int value) read = readAsync;
int result = await read(4);
return result;
```

You can store the value in a local, global or field and pass it to another
function. Inside an async function, `await read(4)` produces `5`; an explicit
completion callback receives the same result. `@noawait` describes the body and
keeps the callable type async.

A reference such as `reader.readAsync` carries `reader` as its context, like a
bound delegate. A free or static function has an empty context. An async
callable newtype can name the same shape and uses the ordinary explicit newtype
conversion rules.

## Resuming In The Right Place

An async function that suspends has to resume somewhere. Camp does not assume
there is one global answer. A UI handler might resume on a UI thread; a server
request might resume on a worker pool; an embedded driver might resume from a
device event queue.

Here is a queue with room for exactly one continuation. Start a fresh
file. We'll use `Loop` and the global `loop` in several examples.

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

async int calculateAsync(@awaitwith Loop* resumer)
{
    int result = await addOneAsync(4);
    return result;
}

export int main()
{
    Console.writeLine("before");
    calculateAsync(&loop, (int value) => { Console.writeLine(value); });
    Console.writeLine("after");
    loop.run();
    return 0;
}
```

Now it's `before`, `after`, `5`. The addition was just as quick. What's
waiting is the rest of `calculateAsync`. `run` takes the continuation
out of the queue *before* calling it. That's important. The very next
thing a resumed function does might be to await something else.

This little loop only works if there's one pending operation when you
call `run`. A second arrival would overwrite the first. A real UI loop
could put each continuation on its event queue, then run it on the UI
thread before touching the document view. The view would have to live
until the update ran.

`@awaitwith` does not change how callers pass the parameter. It says the body
uses that parameter to resume after `await`.

An instance method can use its receiver instead. Here's a separate
program in which `this` is the resumer:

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

Here `this` is the resumer. That is a good fit when an object owns the
scheduling policy for its own async methods.

## What A Resumer Provides

A resumer provides one compatible `resumeAsync` method. In both examples
the continuation is `escaped` because the resumer may store it for later.

Camp also accepts an async `resumeAsync` with no ordinary parameters:

```camp
class AsyncResumer
{
	@noawait
	async void resumeAsync()
	{
		return;
	}
}
```

That works because an async `void` method already has a final `once void()`
completion callback. As a resumer surface, it must stay parameterless and
non-throwing.

## Awaitable Result Shapes

`await` works with a final completion callback whose shape is simple enough to
turn back into a source result:

| Completion callback shape | `await` result |
|---|---|
| no ordinary success parameter | `void` |
| one ordinary success parameter | that parameter's type |
| one `thrown` parameter | rethrown unless the await site catches it |
| multiple ordinary success parameters | not awaitable |

Here are some possible library declarations, using `IoError` from `Std`:

```camp
extern async void flushAsync(thrown IoError);
extern async int countBytesAsync(const char[] path, thrown IoError);
```

This shape is not awaitable because it has two success values:

```camp
extern void readHeaderAsync(
	const char[] path,
	escaped once void(string title, string author, thrown IoError) complete);
```

Use a named result instead:

```camp
struct HeaderInfo
{
	string title;
	string author;
}

extern async HeaderInfo readHeaderAsync(
	const char[] path,
	thrown IoError);
```

The rule is intentionally a little strict. It means the type of an `await`
expression is always obvious.

## Error Handling

Async error flow is ordinary Camp `thrown` flow. The error does not become a
runtime exception object. It is a typed slot in the async completion callback,
and `await` rethrows it into the resumed function.

Use `try` / `catch` when the whole awaited block has the same recovery
path. Keep `Loop` and `loop` from the queued example and replace the
rest of that program with this:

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

export int main()
{
    quotientAsync(&loop, 0, (int value) => { Console.writeLine(value); });
    loop.run();
    quotientAsync(&loop, 2, (int value) => { Console.writeLine(value); });
    loop.run();
    return 0;
}
```

The first call prints `-9`. It's the handler that produced that value.
`divideAsync` sent an error, and the handler didn't get to see it until
we ran the loop. The second call prints `21`.

You can also catch the error right at the call. Try this replacement
with the same `main`:

```camp
async int quotientAsync(@awaitwith Loop* resumer, int divisor)
{
    int fault = 0;
    int value = await divideAsync(42, divisor, catch fault);
    if (fault != 0) return -fault;
    return value;
}
```

Check `fault` before using `value`. If you want to let the caller decide
what to do, give `quotientAsync` a compatible `thrown` parameter and let
the error propagate. Its completion will then have an error slot too.

## Writing Async Bodies

A concrete async body must either have a selected resumer or promise that it
will not suspend:

```camp
@noawait
async int cachedAnswerAsync()
{
	return 42;
}
```

`@noawait` is a body promise. It does not change the callable shape. Callers
still see an async operation, but the implementation may not contain `await`.

## Lifetimes Across `await`

An async function that suspends becomes a state machine. Values used after an
`await` may have to live in the async frame, which means ordinary lifetime
rules still apply.

Keep `Loop`, `loop` and `addOneAsync`. This works because the borrowed
buffer is used before suspension. Only the integer needs to survive.

```camp
async int sizePlusOneAsync(scoped const byte[] packet, @awaitwith Loop* resumer)
{
    int size = (int)packet.length;
    int result = await addOneAsync(size);
    return result;
}
```

**INVALID EXAMPLE:** The borrowed view would have to survive the suspension.

```camp
async int sizeLaterAsync(scoped const byte[] packet, @awaitwith Loop* resumer)
{
    int result = await addOneAsync(0);
    return (int)packet.length + result;
}
```

The fix is not an async trick. It is the same ownership thinking you have used
throughout the guide: copy the packet into owned storage, require a longer-lived
owner, use an escaped value when the API truly stores it, or reorder the code
so the scoped value is consumed before suspension.

This same rule applies to pointers, array views, delegates, interface adapters,
generic values, and allocator values. If it must survive an `await`, the
signature must make that lifetime believable.

`stackalloc` storage is intentionally short-lived activation storage, so do not
carry a stackalloc-backed value across `await`. Use it before the suspension
point, or choose `new`/owned storage when the value must still exist after the
async function resumes.

## Cleanup In Async Code

Cleanup remains deterministic. `finally`, `finally delete`, and cleanup methods
still express who owns a value and how it is released.

Try the queued example again, keeping `Loop`, `loop` and `addOneAsync`:

```camp
async void workAsync(@awaitwith Loop* resumer)
{
    finally Console.writeLine("cleanup");
    Console.writeLine("starting");
    await addOneAsync(4);
    Console.writeLine("resumed");
}

export int main()
{
    workAsync(&loop, () => { Console.writeLine("complete"); });
    Console.writeLine("waiting");
    loop.run();
    return 0;
}
```

You'll see `starting`, `waiting`, `resumed`, `cleanup`, `complete`.
Suspending leaves the scope open. The async frame carries the cleanup
obligation until the function completes or unwinds. If a later await
fails, an earlier `finally` still has work to do.

Generated async frames use ordinary allocation rules. The selected resumer
decides how continuation is invoked; it does not magically own the frame or
free application resources.

## Manual Async Calls

`await` is the comfortable surface, but the callback shape is still available
when you need it. Here is a manual call to our original `readAsync`:

```camp
void printWhenReady()
{
    readAsync(4, (int value) => { Console.writeLine(value); });
}
```

That completion lambda is a `once` callback: the async operation must call it
exactly one time. If the async operation also reports errors, the manual
completion surface has to account for the thrown slot too. Manual calls are
useful at interop boundaries, for adapters, or when you are implementing the
async layer itself. Ordinary application code should usually prefer `await`.

When a concrete async body calls another async function manually, that manual
call does not suspend the caller. It is just a callback call. Use `await` when
the current function should pause and resume afterward.

## `once` And Completion Ownership

`once` means you may call a value *at most once*. An async operation
has an additional obligation. It owes its caller a completion, including
when it fails. Just throwing the callback away would leave somebody
waiting forever.

That distinction matters in async code:

- an async completion callback is `once` because the operation completes once;
- a resumer continuation is `once` because the suspended function resumes once;
- an escaped `once` lambda generated by the compiler may own and clean up its
  captured context;
- an arbitrary `once` value received from someone else does not become
  self-deleting merely because the type says `once`.

Most code only needs the first two ideas. The ownership detail becomes
important when writing low-level adapters, native callback bridges, or
libraries that store completions.

## `postpone`

`postpone` captures a call for later invocation. It is useful when a callback
or one-shot adapter should remember some arguments now and receive the rest
later.

```camp
int add(int left, int right) => left + right;

void calculateLater()
{
	auto addTen = postpone add(10);
	int result = addTen(7);
}
```

The postponed value is `once`-shaped. Calling `addTen(7)` invokes the original
function as `add(10, 7)` and consumes the postponed operation.
The invocation frees the context that holds the saved arguments. If we
own it and change our minds before the call, we have to release it ourselves.
Here's an alternative to `calculateLater`:

```camp
void cancelCalculation()
{
    auto addTen = within (default) postpone add(10);
    within (default) delete addTen;
}
```

Use the same allocator for both. Don't delete the work after calling it.
Captured receivers and pointer-bearing arguments must be escaped, as
must an allocator retained for deferred allocation or cleanup.

Receiver calls work the same way:

```camp
class StatusBar
{
	void showMessage(const char[] message)
	{
		Console.writeLine(message);
	}
}

void showSavedMessage(escaped StatusBar* status)
{
	auto showSaved = postpone status.showMessage("Saved");
	showSaved();
}
```

Only supplied argument slots are captured. A parameter marked `@awaitwith` is
an ordinary parameter for `postpone`: supply it if you want it captured, or
leave it open if the returned callable should receive it later.

Postponing a call also remembers whether you supplied a read-only view.
If the result depends on that argument through `constof`, waiting until
later to ask for it doesn't buy you write access.

Use `postpone` when you really want deferred invocation. Use `await` when you
want to wait for async work and then continue in source order.

## What Async Does Not Add

Camp async is intentionally small. The language does not add:

- a built-in task object;
- a hidden global event loop;
- runtime exception handling;
- automatic lifetime extension for values used after suspension.

Libraries can build task abstractions, event loops, request schedulers, and UI
dispatchers on top of the callback shape. Camp's job is to make that shape
readable in source and predictable at the ABI boundary.

## Designing Async APIs

Good Camp async APIs usually follow a few habits:

- Return one success value, or make a named result struct.
- Use a `thrown` slot for failure that should propagate through `await`.
- Put `@awaitwith` on concrete bodies that need an explicit resumer.
- Let an instance method use `this` as the resumer when the object owns the
  scheduling policy.
- Keep borrowed pointers, array views, delegates, and interface adapters on the
  correct side of suspension points.
- Use manual callbacks for interop and low-level adapters.
- Use `postpone` for explicit one-shot deferred calls, not as a replacement for
  ordinary `await`.

The source should make the async story visible: what starts, what completes,
what can fail, what resumes, and what must stay alive while the operation is in
flight.
