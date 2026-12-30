<a id="statements-control-flow"></a>

# 5. Statements and control flow

This section describes how Camp executes statements, introduces local names and transfers control between parts of a function.

See [Lexical scope][lexical-scope] for the scope of local names.

## Contents

- [5.1 Blocks and local declarations](#blocks-local-declarations)
- [5.2 Expression statements](#expression-statements)
- [5.3 Definite assignment](#definite-assignment)
  - [5.3.1 Calls that might not run](#conditional-output-assignment)
  - [5.3.2 Assignment across suspension](#assignment-across-suspension)
- [5.4 Conditions](#conditions)
- [5.5 `if` and `else`](#if-else)
- [5.6 `switch` and case selection](#switch-case-selection)
- [5.7 `while` and `do` loops](#while-do-loops)
- [5.8 `for` loops](#for-loops)
- [5.9 `foreach` statements](#foreach-statements)
- [5.10 `break` and `continue`](#break-continue)
- [5.11 `return`](#return)
- [5.12 Labels and `goto`](#labels-goto)
- [5.13 Intentional discard](#intentional-discard)
- [5.14 Reachability and completion](#reachability-completion)

<a id="blocks-local-declarations"></a>

## 5.1 Blocks and local declarations

A block groups statements between braces. Execution proceeds in source order until a statement transfers control. Each time execution reaches a local declaration, it evaluates the initializer if there is one. This includes each pass through a loop body.

```camp
export int main()
{
    int n = 4;
    int m = n;
    {
        int other = n + 1;
        m = other;
    }
    int other = 3;
    return m + other;
}
```

This returns `8`. The first `other` belongs to the inner block and supplies `5` to `m`. Its scope ends at the closing brace. The second `other` introduces a new local.

A name comes into scope at its declaration. An earlier use cannot refer to a later local. It is an error to redeclare a visible local or parameter, including inside a nested block. A declaration introduced by a call has [scope determined by its enclosing statement][output-variable-declarations]. A visible name can still be [unassigned](#definite-assignment).

<a id="expression-statements"></a>

## 5.2 Expression statements

An expression followed by a semicolon evaluates the expression and leaves its result unused. Calls, assignments and updates keep their effects. A semicolon alone is an empty statement.

```camp
export int main()
{
    int n = 1;
    n + 4;
    return n;
}
```

This returns `1`. Computing `n + 4` never writes to `n`. To change the local, use an [assignment][assignment-compound-assignment]. To make a deliberate decision to ignore a result visible, use a [discard](#intentional-discard).

<a id="definite-assignment"></a>

## 5.3 Definite assignment

Before reading a local, every path reaching the read must have assigned it. A declaration with an initializer supplies the first value. Assignment to the whole local can supply it later. A compound assignment or update must read the previous value first.

**INVALID EXAMPLE:** The local `x` is read before it is assigned.

```camp
export int main()
{
    int x;
    return x;
}
```

Writing `int x = 0;` instead gives `0`. [Fresh fixed arrays][array-initialization] have their own initialization rule.

<a id="conditional-output-assignment"></a>

### 5.3.1 Calls that might not run

An output variable is assigned on paths where the call completed and supplied the output. A call in the left operand of `&&` or `||` or in the condition of `?:` always runs when that expression is reached. A call on the right or in an arm can be skipped.

```camp
bool read(out int x)
{
    x = 7;
    return true;
}

export int main()
{
    bool ready = true;
    if (ready && read(out int x)) return x;
    return 0;
}
```

This returns `7`. Reaching `return x;` requires both operands to be true, so the call has assigned `x`.

**INVALID:** Replace `&&` above with `||`. The first operand alone can make the condition true, so the same `return x;` now reads an unassigned local. With `||` the **false** branch establishes that the right operand ran.

Apply this reasoning through nested tests, conditional arms, later operands and subsequent arguments of the same call. A test proving assignment inside a branch need not prove it after the statement. An unconditional output call in a switch selector establishes assignment in every section and after the switch.

<a id="assignment-across-suspension"></a>

### 5.3.2 Assignment across suspension

A generic `stackalloc` local or loop variable whose storage is allocated on each resumption becomes unassigned after `yield` or `await`. Assign it again before a read, argument, index, member access or another yield. The next `foreach` iteration assigns its variable before entering the body.

<a id="conditions"></a>

## 5.4 Conditions

A condition must supply `bool` through ordinary [implicit conversion][implicit-conversions]. Integers, pointers, enums, optionals and raw carriers have no implicit truth test. Test the property you mean, such as a nonzero count, a non-null address or the `.specified` flag.

**INVALID EXAMPLE:** The `if` condition supplies an integer instead of a Boolean.

```camp
export int main()
{
    int n = 3;
    if (n) return 7;
    return 0;
}
```

Write `if (n != 0) return 7;` to make this program return `7`.

The same Boolean requirement applies to `if`, `while`, `do`, the test in `for` and the first operand of [the conditional expression][conditional-expressions].

If evaluating a loop condition propagates an error, control goes to the active compatible handler or the function’s [error channel][error-channels-thrown]. No next iteration starts. The transfer preserves the error and runs cleanup for exited scopes once.

<a id="if-else"></a>

## 5.5 `if` and `else`

`if` evaluates its condition once and executes its following statement when true. An optional `else` supplies the statement for the false branch. A block counts as one statement.

```camp
export int main()
{
    int x = 0;
    if (true)
        for (int i = 0; i < 3; i++)
            if (i == 1) x += 4;
            else x++;
    return x;
}
```

This returns `6`. The `else` belongs to the test of `i`. Iterations zero and two each add one. Iteration one adds four.

An `else` attaches to the nearest unmatched `if` in the preceding statement, even through an unbraced loop or nested conditional. It cannot reach inside a completed block or across the closing `while` condition of a `do` loop. A detached or second `else` is an error at that keyword.

<a id="switch-case-selection"></a>

## 5.6 `switch` and case selection

A `switch` evaluates its selector once. The selector must be numeric, an enum or a newtype with a numeric representation. Each `case` must be a constant convertible to the comparison type. An enum selector supplies [member context][enum-member-inference] for the labels.

Control enters at the matching label, or at `default` if no case matches. With no match and no default, execution continues after the switch. Once a section starts, reaching the next label continues into that section without another test.

```camp
export int main()
{
    int x = 0;
    switch (1)
    {
        case 1: x = 3;
        case 2: x += 4; break;
        default: x = 9;
    }
    return x;
}
```

This returns `7`. Execution starts at `case 1`, sets `x` to `3` and falls through to add `4`. The `break` leaves the switch before `default`.

A switch can have one `default`, and each `case` needs a value of its own. Labels whose values depend on the target are not compared. If two of them are equal, the first one is selected.

**INVALID EXAMPLE:** The second case repeats the value of `1 + 1`.

```camp
export int main()
{
    switch (2)
    {
        case 1 + 1: return 3;
        case 2: return 4;
        default: return 0;
    }
}
```

The later `case 2` repeats the value of `1 + 1`. Changing it to `case 5` removes the error and gives `3`. Nested switches have independent sets of values.

Sections share one switch block. A local declared in an earlier section can be visible but unassigned when control enters at a later label. Repeating the same declaration in a second section is an error. A name declared inside the switch block is unavailable after it. Braces can give individual sections separate scopes.

<a id="while-do-loops"></a>

## 5.7 `while` and `do` loops

`while` tests its condition before each iteration. If the first test fails, the body never runs. `do` executes the body first and tests the condition at the closing `while`. A true result repeats the body.

```camp
export int main()
{
    int x = 0;
    while (x > 0) x++;
    do { x++; } while (x < 0);
    return x;
}
```

This returns `1`. The first loop skips the increment. The second performs it once before its condition fails.

<a id="for-loops"></a>

## 5.8 `for` loops

A `for` loop has three clauses. The initializer runs once. The condition runs before each iteration. The increment runs after each completed iteration, including one that reaches `continue`, before the next test.

```camp
export int main()
{
    int s = 0;
    for (int i = 0; i < 4; i++)
    {
        if (i == 2) continue;
        s += i;
    }
    return s;
}
```

This returns `4`. The loop adds zero, one and three. Skipping the addition for two still advances `i`.

Keep both separating semicolons when omitting clauses. An absent initializer or increment does nothing. An absent condition permits another iteration. A local declared in the initializer is visible in the condition, increment and body. Its scope ends with the loop, so a following loop can reuse the name. The loop keeps its enclosing function’s return, iterator and allocation context.

<a id="foreach-statements"></a>

## 5.9 `foreach` statements

`foreach` obtains the sequence and assigns the loop variable for each successive element before executing the body. With an array it visits elements in increasing index order. An empty view performs no iterations. A change to a fixed-array element before its turn is visible when that element is read.

```camp
export int main()
{
    fixed int[3] a = { 1, 2, 3 };
    int sum = 0;
    foreach (int x in a) sum += x;
    return sum;
}
```

This returns `6`. Each iteration supplies the next integer to `x`. A copyable element is read by value. The loop variable accepts the same elements as an initialized local of its type. To narrow an element, use `auto` or the element's type and write the cast in the body. In a list written in the statement, each item initializes the variable. Writing the loop variable alone does not write the array element. A loop variable inferred with [`auto`][local-type-inference-auto] drops top-level qualifiers on the element it copies. For example, iterating over `const int[]` gives the loop body a writable `int` copy.

The loop variable can have an explicit type or use `auto` when ordinary local storage suffices. If the size of a generic element type `T` is known only at run time, write [`stackalloc T`][named-stack-storage] for the loop variable. `auto` cannot infer that storage. After a yield, a read of that item requires [another assignment](#assignment-across-suspension). See [iterator enumeration][enumeration-foreach] for advancing and releasing iterator state.

<a id="break-continue"></a>

## 5.10 `break` and `continue`

`break` leaves the nearest enclosing loop or switch. `continue` starts the continuation of the nearest enclosing loop, even from a switch inside that loop.

| Loop | Where `continue` goes |
|---|---|
| `while` | The condition |
| `do` | The closing condition |
| `for` | The increment, then the condition |
| `foreach` | The next advance |

```camp
export int main()
{
    int n = 0;
    for (;;)
    {
        n++;
        if (n == 3) break;
    }
    return n;
}
```

This returns `3`. The loop has no condition, so `break` supplies the exit.

Both transfers run [cleanup for the scopes they leave][cleanup-during-control-transfers]. A loop or switch outside a lambda cannot supply a target inside it. Without an eligible target the transfer is an error at the keyword.

<a id="return"></a>

## 5.11 `return`

`return` completes the current function or lambda. In an ordinary value-returning function it must supply an expression convertible to the declared result. A `void` function can use `return;` or reach the end of its body. Supplying a value to a `void` return or omitting one where a value is required is an error.

```camp
void set(out int x)
{
    x = 6;
    return;
}

export int main()
{
    set(out auto result);
    return result;
}
```

This returns `6`. The function `set` writes its output before the bare return. The caller reads that output and returns it as a value.

Evaluate the return expression and establish the result before running pending cleanup on the way out. A returned pointer or view must satisfy the [result lifetime][returned-values-output-parameters]. A successful return from a function with an error channel supplies the [success value][successful-completion-error-values]. A propagated error follows a separate path.

See [return types and values][return-types-return-values] for result storage, [iterator completion][yield-yield-break] for ending a sequence and [asynchronous completion][completion-cleanup] for delivery to a callback.

<a id="labels-goto"></a>

## 5.12 Labels and `goto`

A label names a point in the current function. `goto` transfers directly to that point, forward or backward. A duplicate label or a jump to a missing label is an error. Labels inside another function and implementation-generated labels are unavailable.

```camp
export int main()
{
    int x = 0;
    again:
    x++;
    if (x < 3) goto again;
    return x;
}
```

This returns `3`. The jump resumes at the increment, so the initialization of `x` runs only once.

A source `goto` can bypass a pending [`finally`][finally-statements-blocks] when it leaves the protected region. An implementation may warn about such a jump. It must not silently insert the structured cleanup used by `return`, `break` and `continue`.

<a id="intentional-discard"></a>

## 5.13 Intentional discard

`_` is a write-only destination. Each use has fresh storage, with no name available for a later read or exposed in module metadata. Reading `_` or declaring an ordinary local that conflicts with the discard is an error. The value must still be assignable to the required slot.

```camp
bool read(out int x)
{
    x = 7;
    return true;
}

export int main()
{
    _ = read(out _);
    return 0;
}
```

This returns `0`. The call runs. The two discards independently receive the output integer and the Boolean result.

**INVALID:** Substituting `out default` for `out _` is an error. A default value cannot receive a write. Parentheses make no difference, whether the output is a scalar, aggregate or pointer.

If an output parameter is an [overload selector][overload-selectors], a typed discard such as `out bool _` supplies the selector type. An untyped `out _` cannot choose among those overloads.

<a id="reachability-completion"></a>

## 5.14 Reachability and completion

An ordinary function that promises a value must not be able to reach the end of its body without providing one. A path that propagates an error does not complete successfully. A branch that returns does not contribute an unassigned path to a later read.

**INVALID EXAMPLE:** The function can reach its end without returning a value when `n` is zero.

```camp
int sign(int n)
{
    if (n < 0) return -1;
    if (n > 0) return 1;
}

export int main() => sign(0);
```

When `n` is zero both tests fail. Adding `return 0;` after the second test covers that path and the program returns `0`.

[Declaration requirements][declaration-requirements] can rule out paths. For a function requiring `A || B`, where `A` and `B` are configuration flags, terminating branches for `if (configured(A))` and `else if (configured(B))` cover every available configuration. A single test of `A` without such a guarantee cannot establish completion for all configurations.

Check transfers, assignment and completion in the source body, including paths through cleanup and the restrictions of constructors, iterators and asynchronous functions. An implementation’s internal control flow cannot make a missing source return valid.

<!-- references -->

[array-initialization]: 2-04-arrays-fixed-storage-slices.md#array-initialization
[assignment-compound-assignment]: 2-02-expressions-operators-inference.md#assignment-compound-assignment
[cleanup-during-control-transfers]: 3-07-errors-cleanup.md#cleanup-during-control-transfers
[completion-cleanup]: 4-05-asynchronous-functions.md#completion-cleanup
[conditional-expressions]: 2-02-expressions-operators-inference.md#conditional-expressions
[declaration-requirements]: 1-03-configuration-availability.md#declaration-requirements
[enum-member-inference]: 2-02-expressions-operators-inference.md#enum-member-inference
[enumeration-foreach]: 4-04-iterators-generators.md#enumeration-foreach
[error-channels-thrown]: 3-07-errors-cleanup.md#error-channels-thrown
[finally-statements-blocks]: 3-07-errors-cleanup.md#finally-statements-blocks
[implicit-conversions]: 2-03-conversions-casts.md#implicit-conversions
[lexical-scope]: 1-02-names-namespaces-visibility.md#lexical-scope
[local-type-inference-auto]: 2-02-expressions-operators-inference.md#local-type-inference-auto
[named-stack-storage]: 3-06-construction-allocation-destruction.md#named-stack-storage
[output-variable-declarations]: 3-01-functions-parameters-calls.md#output-variable-declarations
[overload-selectors]: 3-01-functions-parameters-calls.md#overload-selectors
[return-types-return-values]: 3-01-functions-parameters-calls.md#return-types-return-values
[returned-values-output-parameters]: 3-04-lifetimes-escaping-values.md#returned-values-output-parameters
[successful-completion-error-values]: 3-07-errors-cleanup.md#successful-completion-error-values
[yield-yield-break]: 4-04-iterators-generators.md#yield-yield-break

<!-- /references -->
