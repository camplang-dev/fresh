<a id="iterators-generators"></a>

# 4. Iterators and generators

A generator is shorthand for a state type, a factory and three operations on that state. Calling the factory saves the inputs. Each `yield` supplies a value and saves the place to resume. A `foreach` loop advances the state and arranges to destroy it on exit.

The [struct example](#struct-generator-lowering) and [class example](#class-generator-lowering) show how to express both sides of the loop in ordinary Camp. Each version has the same observable behavior. The examples choose their own field names and ways to record the resume position. The [generated symbols](#generator-symbols) follow fixed rules.

See [`foreach` statements][foreach-statements] for the loop syntax.

## Contents

- [4.1 Iterator values](#iterator-values)
- [4.2 Iterator state and generated symbols](#iterator-state)
  - [4.2.1 Generated names](#generator-symbols)
- [4.3 Advancing an iterator](#advancing-an-iterator)
- [4.4 Current values and completion](#current-values-completion)
- [4.5 Iterator factories](#iterator-factories)
- [4.6 Struct generators](#struct-generators)
  - [4.6.1 Lowering a struct generator to Camp](#struct-generator-lowering)
  - [4.6.2 Calling through the iterator value](#iterator-adapter-example)
- [4.7 Class generators](#class-generators)
  - [4.7.1 Lowering a class generator to Camp](#class-generator-lowering)
- [4.8 `yield` and `yield break`](#yield-yield-break)
- [4.9 Enumeration with `foreach`](#enumeration-foreach)
- [4.10 Errors during iteration](#errors-during-iteration)
- [4.11 State lifetime](#state-lifetime)
- [4.12 Early termination and cleanup](#early-termination-cleanup)
- [4.13 Iterator newtypes](#iterator-newtypes)

<a id="iterator-values"></a>

## 4.1 Iterator values

An iterator produces one value at a time. An `iter int` value gives its consumer two operations. The consumer can ask for the next integer or release the iterator. It needs no knowledge of the code that produces the integers.

Three kinds of value take part in iteration.

| Value | What it represents | When it is used |
|---|---|---|
| A generator’s state | One execution, including its saved position and data | From creation until destruction |
| An iterator such as `iter int` | A call pointer and the context for that execution | To advance or destroy the state through a common interface |
| A [factory](#iterator-factories) | An operation that creates an iterator | Once for each iterator requested |

The iterator type specifies exactly one yielded type. The parenthesized result list can also declare a single trailing [`thrown` result](#errors-during-iteration). A view with several components still counts as one value. To yield several independent values together, group them in a struct. The result list cannot declare inputs or output parameters.

The [parameter naming rule][parameter-declarations] also applies to the protocol’s result slots. The context occupies position zero. An unnamed yielded slot takes `arg1` and an unnamed following error slot takes `arg2`. Names written in the result list stay with the protocol.

A `struct iter` or `class iter` declaration is a *generator*. Calling it creates concrete state. [`auto`][local-type-inference-auto] infers that state type or a pointer to it. A conversion to `iter` gives access to the same execution. Copying the call pointer and context does not create a second execution.

<a id="iterator-state"></a>

## 4.2 Iterator state and generated symbols

Calling a generator saves its arguments and any instance receiver. Execution of the body starts on the first advance. Each call to `next` runs from the saved position until the next `yield` or the end of the sequence. Between calls the state holds everything needed to continue.

| Declaration | Result of the generator call | Where the state lives |
|---|---|---|
| [`struct iter`](#struct-generators) | A fixed struct | In storage supplied by the caller |
| [`class iter`](#class-generators) | A pointer to an escaped class | In a separate allocation |

The generator’s input list cannot contain `in`, `out` or `thrown` parameters. A failure during iteration belongs in the iterator’s result list. An ordinary function returning an iterator has its own parameter rules.

The state records where to resume, the parameters, the receiver, surviving locals and the work still owed on exit. This includes active cleanup registrations, their captures, allocator contexts, pending transfers and nested loop state. Values stored in several components must survive together. Each advance has fresh [activation storage](#state-lifetime) for data whose lifetime ends at the next suspension.

An instance generator retains the original receiver by address. Member lookup through `this` still uses the source receiver’s type.

```camp
struct Counter
{
    int n;
    struct iter int nextTwo()
    {
        yield this.n;
        this.n++;
        yield this.n;
    }
}

export int main()
{
    Counter c = { 1 };
    auto state = c.nextTwo() finally delete;
    int n = 0;
    state.next(&n);
    c.n = 6;
    state.next(&n);
    return n + c.n;
}
```

This returns `14`. The first advance yields `1`. The second sees the caller’s change to `6` and increments the same field. Both `n` and `c.n` are then `7`.

<a id="generator-symbols"></a>

### 4.2.1 Generated names

For a free generator, append `Iter` to its Camp name in the same namespace. For a generator declared inside a type, put the owner’s name and an underscore first. The state type in the example above is `Counter_nextTwoIter`. The same rule applies inside a static class.

For the native names, start with the factory’s [effective native symbol][native-symbols-default-naming]. This already includes any namespace or owner prefix, or the complete override from [`@symbol`][explicit-symbol-names]. Append `Iter` to form the state symbol, then append `_next`, `_destroy` or `_op_iter` to that symbol. Both generator kinds follow this rule.

| Native name | `struct iter` named `pair` | `pair` with `@symbol("sample_pair")` | `class iter` named `down` |
|---|---|---|---|
| Factory | `pair` | `sample_pair` | `down` |
| State type | `pairIter` | `sample_pairIter` | `downIter` |
| Advance | `pairIter_next` | `sample_pairIter_next` | `downIter_next` |
| Destroy | `pairIter_destroy` | `sample_pairIter_destroy` | `downIter_destroy` |
| Adapter for `iter` values | `pairIter_op_iter` | `sample_pairIter_op_iter` | `downIter_op_iter` |

With or without the override, Camp code calls `pair` and names the state `pairIter`. The generated type and helper names participate in the ordinary [collision checks][symbol-lookup-collisions]. A second declaration of `pairIter` in the same namespace is an error.

The [published API][published-generator-state] determines which declarations a client can see. The names above do not by themselves give a client access to a private generator.

<a id="advancing-an-iterator"></a>

## 4.3 Advancing an iterator

The generated `next` method takes a pointer to storage for the current value and returns a Boolean. A successful advance writes one value and returns `true`. The next advance continues just after the corresponding `yield`. An advance returning `false` leaves the current value unchanged.

```camp
struct iter int numbers(int first)
{
    yield first;
    yield first + 1;
}
export int main()
{
    numbersIter state = numbers(3) finally delete;
    int current = 0;
    int sum = 0;
    while (state.next(&current)) sum += current;
    return sum == 7 ? 0 : 1;
}
```

This returns `0`. The first two calls write `3` and `4`. The third reaches the end of the body. The [trailing cleanup][finally-statements-blocks] applies to `state` itself.

Converting state to `iter int` pairs the address of the generated `op_iter` adapter with the address of the state. The consumer calls the iterator value directly, passing the current address. The adapter receives the saved context first, then the current-value destination and any error destination. With a non-null current address it calls `next` on the same state. With a null current address it calls `destroy` and returns `false`. For a class this last call also frees the state. See [the explicit pair](#iterator-adapter-example) and [early termination](#early-termination-cleanup).

<a id="current-values-completion"></a>

## 4.4 Current values and completion

The consumer supplies writable storage for the complete value. Ordinary [expanded values][expanded-values] use a destination for each component. For an array view the producer writes the elements pointer and the length.

```camp
struct iter byte[] chunks()
{
    fixed byte[3] first = { 1, 2, 3 };
    fixed byte[2] second = { 4, 5 };
    yield first[..];
    yield second[..];
}
export int main()
{
    int length = 0;
    foreach (byte[] chunk in chunks()) length += (int)chunk.length;
    return length == 5 ? 0 : 1;
}
```

This returns `0`. The two views have lengths `3` and `2`. Their backing arrays are part of the suspended generator’s state. The loop can read each view while the state is alive.

A bare void-represented [generic result][generic-results-calling-contracts] instead has one whole storage slot. For an array argument that object contains both pointer and length. For an optional it includes the presence flag. A generator that passes such a value on to its own consumer must preserve the entire object. The original declaration determines which convention applies.

Falling off the end or executing `yield break` finishes the sequence. Further advances of live, finished state return `false`.

```camp
struct iter int one() { yield 4; }

export int main()
{
    auto state = one();
    int n = 0;
    if (!state.next(&n) || n != 4) return 1;
    n = 9;
    if (state.next(&n) || n != 9) return 2;
    state.destroy();
    return state.next(&n) ? 3 : 0;
}
```

This returns `0`. The unsuccessful advance preserves `9`. The fixed struct still exists after `destroy` and stays finished. A destroyed class state has been freed and cannot be queried.

<a id="iterator-factories"></a>

## 4.5 Iterator factories

Write the outer callable kind to describe a factory. For example, `fn iter int(int first)` accepts an integer when creating an iterator. A `delegate` factory can also carry a bound receiver. The iterator takes no further factory inputs on advance. A parameter list after an iterator type cannot stand for an implicit factory.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* ptr);

newtype Factory: fn iter int(int first);

class iter int pair(int n)
{
    yield n;
    yield n + 1;
}

iter int start(int n): Factory => pair(n);

export int main()
{
    Factory make = start;
    iter int a = make(3);
    iter int b = make(8);
    int x = 0;
    int y = 0;
    a(&x);
    b(&y);
    a(&x);
    a(null);
    b(null);
    return x + y;
}
```

This returns `12`. The call to `make(3)` starts one sequence and `make(8)` starts another. Advancing `a` twice and `b` once gives `4` and `8`. Each null call releases just that iterator.

The factory uses its own context only at creation. It can save information in the new state subject to that state’s lifetime rules. At the [native boundary][expanded-parameters-results], a delegate factory receives its context first. The factory takes its inputs and a final `void **result_context` destination for the new iterator’s context. It returns the iterator’s advance pointer. The `result_` prefix distinguishes returned components from inputs. Advancing the result uses the **returned** context.

A factory’s own `thrown` parameter reports failure to create an iterator. A `thrown` slot in the returned iterator reports failure on an advance. Handling one does not handle the other.

<a id="struct-generators"></a>

## 4.6 Struct generators

A struct generator constructs its [fixed state][fixed-structs] directly in the destination. That storage can be a local or a field of a fixed struct. A field declaration can name the generated state type. Check the lifetimes of any saved views against the destination, including a field initialized in place.

A lifted local is a local stored in the state so that later advances can use it. In a struct generator it keeps its original lifetime relationships. It can copy a retained parameter or a view into that parameter even after a yield. The iterator cannot keep temporary array backing beyond the backing storage’s lifetime.

Converting state to `iter` borrows the address of the struct, even when it contains only integers. A temporary state can support a borrow only within the activation that holds it. A local can support one only while its storage is live.

**INVALID EXAMPLE:** The returned iterator would point into the temporary state created inside `bad`.

```camp
struct iter int count(int n)
{
    yield n;
}
iter int bad() => count(2);
```

The caller can instead keep the concrete state. With the same `count` declaration, replace `bad` with this entry point.

```camp
export int main()
{
    int sum = 0;
    foreach (int n in count(2)) sum += n;
    return sum;
}
```

This returns `2`. The loop keeps the state alive and destroys it when it finishes. Returning concrete state into caller storage transfers responsibility for that state and must respect the restriction on copying a fixed struct. Passing a borrowed view through a local or [lambda][scoped-escaped-captures] cannot extend the borrow.

An exported struct generator exposes the layout of its state. Each retained local must have a type the module can expose. An inaccessible local type is an error at that type, or at the allocated type for `auto`. A pointer annotated with a private payload can appear as `void*` in the [published view][visibility-referenced-types]. The state layout restriction does not apply to private generators or to class generators.

<a id="struct-generator-lowering"></a>

### 4.6.1 Lowering a struct generator to Camp

This generator has two places where it can suspend. The loop consumes both values.

```camp
struct iter int pair(int first)
{
    yield first;
    yield first + 1;
}

export int main()
{
    int sum = 0;
    foreach (int value in pair(3)) sum += value;
    return sum;
}
```

This returns `7`. The loop calls `pair` once. The first advance yields `3`, the second yields `4` and the third reports completion.

Here is the same program with the state and the loop written out. A generated factory can construct a fresh fixed struct directly as its result. An ordinary function cannot return a fixed struct by value, so this version uses an [`out` parameter][passing-outputs] to initialize the same destination. The destructor performs the work of `destroy`.

```camp
fixed struct pairIter
{
    int first;
    int position;

    bool next(int* current)
    {
        if (current == null || this.position >= 2)
        {
            this.position = 3;
            return false;
        }

        if (this.position == 0)
        {
            this.position = 1;
            *current = this.first;
            return true;
        }

        this.position = 2;
        *current = this.first + 1;
        return true;
    }

    ~pairIter() { this.next(null); }

    static bool op_iter(void* context, int* current)
    {
        pairIter* state = (pairIter*)context;
        return state.next(current);
    }
}

void pair(int first, out pairIter state)
{
    state = { first, 0 };
}

export int main()
{
    pair(3, out pairIter state);
    finally delete state;
    int sum = 0;
    int value = 0;
    while (state.next(&value)) sum += value;
    return sum;
}
```

This also returns `7`. The `position` field records which statement to execute next. Each `yield` becomes a change of position, a write through `current` and a `return true;`. A subsequent call starts at the top of `next` and uses `position` to continue where the generator left off.

| Position on entry | Action with a non-null destination | Next position |
|---|---|---|
| `0`, before the first yield | Write `first` and return `true` | `1` |
| `1`, after the first yield | Write `first + 1` and return `true` | `2` |
| `2`, after the second yield | Reach the end and return `false` | `3` |
| `3`, finished | Return `false` without writing | `3` |

A null destination finishes the state from any position. This body has no pending cleanup, so `destroy` only needs to call `next(null)`. The loop’s `finally delete state;` runs that operation on exit. The storage stays with the caller.

<a id="iterator-adapter-example"></a>

### 4.6.2 Calling through the iterator value

The loop above knows the state type. A consumer that knows only `iter int` needs an entry point and the state address. Replace `main` in the lowered program with the following code to see the pair explicitly.

```camp
export int main()
{
    pair(3, out pairIter state);
    iter int values = { pairIter.op_iter, &state };
    int sum = 0;
    int value = 0;
    while (values(&value)) sum += value;
    values(null);
    return sum;
}
```

This returns `7` again. Calling `values(&value)` passes `&state` and `&value` to `pairIter.op_iter`. The adapter recovers the typed pointer and calls `next`. In this struct the entire destruction operation is `next(null)`, so the adapter can forward a null pointer too. The final `values(null)` performs the same cleanup as deleting the struct in the preceding loop. Use one cleanup path for the execution, even if several copies of the pair refer to it.

<a id="class-generators"></a>

## 4.7 Class generators

A class generator allocates an [escaped class][escaped-class-receivers]. Its result is an escaped pointer wherever that pointer is declared. A function can return an iterator over this state when its contract allows it.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* ptr);
int trace;
class iter int numbers()
{
    finally trace = trace * 10 + 2;
    yield 1;
    yield 2;
}
export int main()
{
    numbersIter* state = numbers();
    int current = 0;
    state.next(&current);
    trace = current;
    delete state;
    return trace == 12 ? 0 : 1;
}
```

This returns `0`. The first advance writes `1`. Deleting the state runs the pending cleanup, which changes `trace` to `12`, then frees the allocation. The second yield never runs.

The factory uses the default allocator unless the generator declares a [`within` parameter][allocator-arguments]. A declared allocator must be escaped. The state keeps it and uses it on destruction, regardless of the allocator in effect at that later point.

The storage of an escaped class has consequences at both the call and the declaration.

- Every pointer-bearing parameter implicitly requires an escaped argument. This includes views and aggregates containing pointers. The instance receiver always requires escape, whatever its type. An explicit `escaped` is optional. The same requirements apply across module boundaries and appear in the published contract.
- Parameters and ordinary locals are fields. An initializer or assignment storing a scoped address in such a field is an error. Reads, addresses of those fields, views into lifted fixed arrays and addresses of retained receiver fields carry escaped lifetimes. A local of escaped class type must be allocated and held by pointer.
- A pointer-bearing yielded value must be escaped. A loop source spanning a yield and a cleanup capture needed after a possible yield must also be safe to retain. An inner iterator cannot borrow scratch storage across suspension.
- Each local has one slot for the execution. Re-entering a block reuses the slot. A saved pointer into the state can therefore see later changes. Its validity ends when the state is destroyed, even though it is escaped.

A local declared directly from `stackalloc` has the shorter [activation lifetime](#state-lifetime).

<a id="class-generator-lowering"></a>

### 4.7.1 Lowering a class generator to Camp

Here the generator suspends inside a loop. The consumer stops after the second value. The counter `closed` makes it possible to see when the generator’s `finally` runs.

```camp
int closed;

class iter int down(int n, within escaped allocator)
{
    finally closed++;
    while (n > 0)
    {
        yield n;
        n--;
    }
}

export int main()
{
    int sum = 0;
    downIter* state = within (default) down(3);
    foreach (int value in state)
    {
        sum += value;
        if (value == 2) break;
    }
    return sum * 10 + closed;
}
```

This returns `51`. The consumer adds `3` and `2`. Leaving the loop destroys the suspended state and increments `closed` once, before the return expression reads it.

The following program expresses the same behavior with an escaped class. The constructor saves the argument and [retains the allocator][retained-allocators]. The destructor closes the sequence. An ordinary owning `delete` also releases the class storage, which is why the adapter has a separate path for a null destination.

```camp
int closed;

escaped class downIter
{
    int n;
    bool started;
    bool finished;

    downIter(int n, within this.allocator) { this.n = n; }

    bool next(int* current)
    {
        if (this.finished) return false;
        if (current != null)
        {
            if (this.started) this.n--;
            this.started = true;
            if (this.n > 0)
            {
                *current = this.n;
                return true;
            }
        }
        this.finished = true;
        if (this.started) closed++;
        return false;
    }

    ~downIter() { this.next(null); }

    static bool op_iter(void* context, int* current)
    {
        downIter* state = (downIter*)context;
        if (current != null) return state.next(current);
        delete state;
        return false;
    }
}

downIter* down(int n, within escaped allocator) => new downIter(n);

export int main()
{
    int sum = 0;
    {
        downIter* state = within (default) down(3) finally delete;
        int value = 0;
        while (state.next(&value))
        {
            sum += value;
            if (value == 2) break;
        }
    }
    return sum * 10 + closed;
}
```

This also returns `51`. The extra block in `main` ends at the point where `foreach` would release the state. Moving that cleanup to the end of the function would let the return expression read `closed` too early.

- **Creation.** `down(3)` saves `3`. The body has not started, so deleting the state now frees it without incrementing `closed`.
- **First advance.** Setting `started` records that the body has entered the scope of the `finally`. The loop tests `n` and yields `3`. It has not yet reached `n--`.
- **Resumption.** The next advance executes `n--` before repeating the loop test. It yields `2`. Every suspension in this loop resumes at the same statement, so one flag is enough to distinguish the first entry from a resumption.
- **Early exit.** The consumer breaks. The destructor calls `next(null)`. That call skips the decrement and loop body, marks the state finished and runs the pending increment. Deletion then frees the state through the saved allocator.

If the consumer runs to exhaustion, the call that finds `n` equal to zero performs the increment. The `finished` check prevents the destructor from repeating it. Even an initially empty sequence registers the cleanup if the consumer requests a first value. See [early termination and cleanup](#early-termination-cleanup) for bodies with more than one pending action.

<a id="yield-yield-break"></a>

## 4.8 `yield` and `yield break`

A generator body must contain at least one `yield` or `yield break` statement. A `yield` evaluates its expression, records the position to resume, writes the current value and returns `true`. The surrounding scopes remain open. `yield break` leaves the body, runs pending cleanup and returns `false`.

**INVALID EXAMPLE:** A generator cannot end its sequence with `return`.

```camp
struct iter int numbers()
{
    yield 1;
    return;
}
export int main() { return 0; }
```

Use `yield break` to finish at that point.

```camp
int trace;
struct iter int numbers()
{
    finally trace = trace * 10 + 3;
    yield 1;
    yield break;
}
export int main()
{
    foreach (int value in numbers()) trace = trace * 10 + value;
    return trace == 13 ? 0 : 1;
}
```

This returns `0`. The loop receives `1` before the cleanup appends `3` to the trace. An ordinary function returning an iterator, such as `start` in [Iterator factories](#iterator-factories), uses ordinary return rules.

Neither form of `yield` is permitted inside a generator’s `finally` statement or block, even in nested control flow.

**Rationale (non-normative)**

Destruction can enter cleanup after the consumer has stopped requesting values. A yield there would need another advance to finish the very cleanup the consumer has already requested.

<a id="enumeration-foreach"></a>

## 4.9 Enumeration with `foreach`

A [`foreach` loop][foreach-statements] evaluates its source once. It advances a state variable, field or array element in place. For a call that creates state, the loop holds the result in a hidden local. Each successful advance supplies the loop variable before the body runs. A `continue` goes to the next advance. Leaving the loop destroys the iterator, including on a transfer out of the body.

```camp
struct iter T each<T>(const T[] values, sizeof(T))
{
    foreach (stackalloc T item in values) yield item;
}
export int main()
{
    int[] values = { 2, 3 };
    int sum = 0;
    foreach (int value in each<int>(values)) sum += value;
    return sum == 5 ? 0 : 1;
}
```

This returns `0`. The generator reads `2` and `3` in order. Each inner iteration assigns `item` before the body yields it. The consumer receives two ordinary integers.

An exact void-represented loop variable needs [`stackalloc T`][generic-local-storage] and checked size. A generator preserves the size, name and witness capabilities used during advancement. When a bare erased element requires size for the generated protocol, the generator acquires that implicit size and saves it in the state. Integer representations have a known stride and use ordinary lifted locals. The state uses the [retained capability names][capability-forwarding-retention] `_sizeof_T`, `_typenameof_T` and `_vtableof_T_I` for the corresponding evidence. These fields belong to the state, separate from the factory’s parameters.

The same `each` generator also works when a single element has several components. Use this entry point in place of the preceding one.

```camp
export int main()
{
    void<int?>[] values = stackalloc void<int?>[3];
    values[0] = 2;
    values[1] = default;
    values[2] = 3;
    int sum = 0;
    foreach (int? value in each<int?>(values))
        if (value.specified) sum += value.value;
    return sum == 5 ? 0 : 1;
}
```

This returns `0`. The middle object is absent. The generator copies the presence flag with each integer through its single erased current slot, so the loop sums only `2` and `3`.

The loop destroys the state it advanced. A class pointer and all iterator views into that state become unusable at loop exit. The same rule applies when the loop consumes an [iterator newtype](#iterator-newtypes).

<a id="errors-during-iteration"></a>

## 4.10 Errors during iteration

A generator can declare one trailing `thrown` slot **in the result list**. An unhandled error ends the sequence. A matching `catch` inside the generator can handle the error and allow iteration to continue.

**INVALID EXAMPLE:** The generator throws without declaring an error result.

```camp
enum Fault { OK = 0, FAILED = 1 }
struct iter int numbers()
{
    yield 1;
    throw Fault.FAILED;
}
export int main() { return 0; }
```

Declare the error alongside the yielded type and handle it at the advance.

```camp
enum Fault { OK = 0, FAILED = 1 }
struct iter(int value, thrown Fault) numbers()
{
    yield 1;
    throw Fault.FAILED;
}
export int main()
{
    numbersIter state = numbers() finally delete;
    int current = 0;
    Fault error = Fault.OK;
    bool first = state.next(&current, catch error);
    bool second = state.next(&current, catch error);
    if (!first || second || current != 1 || error != Fault.FAILED) return 1;
    if (state.next(&current, catch error)) return 2;
    return error == Fault.FAILED && current == 1 ? 0 : 3;
}
```

This returns `0`. The second advance fails, leaves `current` at `1` and writes `Fault.FAILED` to `error`. The third advance finds the state finished and leaves both destinations untouched. A missing thrown result is diagnosed once at the generator name, even with several throw sites.

| Advance of a throwing iterator | Return | Current destination | Error destination |
|---|---|---|---|
| Yields a value | `true` | Receives the value | Cleared to default |
| Reaches normal completion | `false` | Unchanged | Cleared to default |
| Exits with an unhandled error | `false` | Unchanged | Receives the error |
| Was already finished | `false` | Unchanged | Unchanged |

A manual advance without a [`catch` argument][catch-arguments] and a `foreach` consuming a throwing iterator need an enclosing compatible handler or an error channel in the running function. An escaping error runs pending cleanup. Destruction exposes no error argument.

<a id="state-lifetime"></a>

## 4.11 State lifetime

An *activation* is one execution of the advance operation up to suspension or exit. A pointer saved in the state cannot keep an activation’s stack storage alive.

**INVALID EXAMPLE:** The view yielded by `scratch` refers to storage that expires as the advance returns.

```camp
struct iter const char[] scratch()
{
    char[] text = stackalloc char[4];
    yield text;
}
export int main() { return 0; }
```

A fixed array in the iterator state survives the suspension.

```camp
struct iter const char[] scratch()
{
    fixed char[4] text = { 'a', 'b', 'c', 'd' };
    yield text[..];
}
export int main()
{
    foreach (const char[] text in scratch()) return text.length == 4 ? 0 : 1;
    return 1;
}
```

This returns `0`. The consumer reads the length before leaving the loop and destroying the state.

| Storage | Effect of a yield |
|---|---|
| Named `stackalloc` storage, including erased locals and iteration targets | A new activation has fresh storage. Assign again before every read. |
| Pointer or view initialized from a stack allocation in a struct generator | Its slot can survive without the named-local assignment check. Its backing expires. Neither the view nor an alias may be yielded. |
| Direct stack allocation in a class generator | The local, including both components of an array view, is unassigned after resumption. Saving an alias into an ordinary field is an error. |
| Independent scalar or pointer-free copy | The copy can survive. Taking an address instead keeps the original lifetime. |

Diagnose each read of unassigned [activation storage][assignment-across-suspension]. Passing its address as a current destination to another iterator also counts. An assignment after the last suspension in a loop can cover the next loop-head read. A pending cleanup cannot rely on a stack value that expires at a later yield.

A scoped lambda stored in the iterator can survive a yield if it captures only the iterator state, including lifted locals. Its context lives in the state and holds the state pointer by value. Copies remain tied to that state and cannot be yielded or stored outside it. A lambda borrowing activation storage keeps the shorter lifetime.

<a id="early-termination-cleanup"></a>

## 4.12 Early termination and cleanup

A consumer that stops requesting values must still release the iterator. `foreach` does this on every exit. A manual consumer can arrange [cleanup][cleanup-across-suspension] on the state or call an iterator value with a null current pointer.

```camp
int trace;
struct iter int numbers()
{
    finally trace = trace * 10 + 3;
    yield 1;
    yield 2;
}
export int main()
{
    foreach (int value in numbers())
    {
        trace = value;
        break;
    }
    return trace == 13 ? 0 : 1;
}
```

This returns `0`. The `break` stops the loop at the first value. Destruction runs the registered `finally` and changes `trace` from `1` to `13`. It never evaluates the second yield.

The generated `destroy` operation uses the null-current path of `next`, discarding any error destination. Its effect depends on the saved position.

- Before the first advance, mark the execution finished. No body cleanup has been registered.
- At a yield, resume at the saved point and immediately leave the body with `false`. Run every pending cleanup newest first. This includes `finally`, `finally delete`, `try`/`finally` and destruction of inner `foreach` iterators at any depth.
- After completion, run no body cleanup again. Normal exhaustion, `yield break` and unhandled errors already unwound the active scopes.

Class destruction then frees the state through its retained allocator, even when the body never started or had already finished. Exhausting a sequence manually does not perform that final release. A second destruction through a freed pointer is invalid.

<a id="iterator-newtypes"></a>

## 4.13 Iterator newtypes

An iterator newtype gives the protocol a nominal identity. It preserves the call pointer, context, current and error slots, cleanup behavior and lifetime. No new state is allocated by the identity change.

```camp
extern escaped void* malloc(nuint size);
extern void free(void* ptr);
newtype Numbers: iter int;
class iter int numbers()
{
    yield 2;
    yield 3;
}
export int main()
{
    iter int source = numbers();
    Numbers values = (Numbers)source;
    int sum = 0;
    foreach (int value in values) sum += value;
    return sum == 5 ? 0 : 1;
}
```

This returns `0`. The declaration of `source` obtains the iterator over the class state. The cast gives that iterator the name `Numbers`. The loop receives `2` and `3` and destroys the shared state. The original `source` no longer denotes live state.

A named iterator has no per-advance input list. Use a [factory](#iterator-factories) when arguments determine which sequence to create. Use a [callable][callable-types] with explicit parameters for an operation that takes new inputs on every call.

<!-- references -->

[allocator-arguments]: 3-01-functions-parameters-calls.md#allocator-arguments
[assignment-across-suspension]: 2-05-statements-control-flow.md#assignment-across-suspension
[callable-types]: 4-02-callables-lambdas-captures.md#callable-types
[capability-forwarding-retention]: 4-01-generics-representations-capabilities.md#capability-forwarding-retention
[catch-arguments]: 3-07-errors-cleanup.md#catch-arguments
[cleanup-across-suspension]: 3-07-errors-cleanup.md#cleanup-across-suspension
[escaped-class-receivers]: 3-05-structs-classes-inheritance.md#escaped-class-receivers
[expanded-parameters-results]: 5-03-native-interoperability.md#expanded-parameters-results
[expanded-values]: 2-01-types-values-storage.md#expanded-values
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[finally-statements-blocks]: 3-07-errors-cleanup.md#finally-statements-blocks
[fixed-structs]: 3-05-structs-classes-inheritance.md#fixed-structs
[foreach-statements]: 2-05-statements-control-flow.md#foreach-statements
[generic-local-storage]: 4-01-generics-representations-capabilities.md#generic-local-storage
[generic-results-calling-contracts]: 4-01-generics-representations-capabilities.md#generic-results-calling-contracts
[local-type-inference-auto]: 2-02-expressions-operators-inference.md#local-type-inference-auto
[native-symbols-default-naming]: 5-03-native-interoperability.md#native-symbols-default-naming
[parameter-declarations]: 3-01-functions-parameters-calls.md#parameter-declarations
[passing-outputs]: 3-01-functions-parameters-calls.md#passing-outputs
[published-generator-state]: 5-02-exported-apis-module-compatibility.md#published-generator-state
[retained-allocators]: 3-06-construction-allocation-destruction.md#retained-allocators
[scoped-escaped-captures]: 4-02-callables-lambdas-captures.md#scoped-escaped-captures
[symbol-lookup-collisions]: 5-03-native-interoperability.md#symbol-lookup-collisions
[visibility-referenced-types]: 5-02-exported-apis-module-compatibility.md#visibility-referenced-types

<!-- /references -->
