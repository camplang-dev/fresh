<a id="configuration-availability"></a>

# 3. Configuration and availability

This section explains how flags select a configuration, how Camp checks that a declaration is available wherever it is used, and how those checks work across module boundaries.

## Contents

- [3.1 Configuration flags](#configuration-flags)
- [3.2 Flag declarations and values](#flag-declarations-values)
- [3.3 Configuration expressions](#configuration-expressions)
- [3.4 The `configured` expression](#configured-expression)
- [3.5 Declaration requirements](#declaration-requirements)
  - [3.5.1 Signatures and referenced types](#requirements-signatures)
  - [3.5.2 Interfaces and overrides](#requirements-dispatch)
- [3.6 File and block requirements](#file-block-requirements)
- [3.7 Combining requirements](#combining-requirements)
  - [3.7.1 Explicit and implicit requirements](#requirement-modes)
- [3.8 Availability within expressions and statements](#availability-within-expressions-statements)
  - [3.8.1 Using the surrounding requirement](#availability-alternatives)
  - [3.8.2 Selecting code](#availability-selected-code)
- [3.9 Conditional type and function aliases](#conditional-type-function-aliases)
  - [3.9.1 Resolving and checking arms](#alias-arm-availability)
  - [3.9.2 When more than one type remains possible](#configuration-bound-types)
  - [3.9.3 Operations before narrowing](#configuration-bound-operations)
  - [3.9.4 Calling a function alias](#configuration-function-aliases)
- [3.10 Configuration-dependent constants](#configuration-dependent-constants)
- [3.11 Requirements across module boundaries](#requirements-across-module-boundaries)
  - [3.11.1 Static dependencies](#configuration-static-dependencies)
  - [3.11.2 Shared libraries and executables](#configuration-binary-boundaries)
  - [3.11.3 Publishing and checking requirements](#configuration-published-requirements)
  - [3.11.4 How published conditions are simplified](#published-condition-form)
- [3.12 Availability of generated declarations](#availability-generated-declarations)

<a id="configuration-flags"></a>

## 3.1 Configuration flags

A *configuration* assigns a Boolean value to each named flag. A *requirement* is a condition that must hold for a declaration to be available. Camp parses the declarations together and checks a use against every configuration in which it can occur.

Suppose the module declares a flag called `FAST`.

```camp
requires (FAST)
int fastValue() => 7;

export int main()
{
    if (configured(FAST))
        return fastValue();
    return 2;
}
```

With `FAST` enabled the program returns `7`. Otherwise it returns `2`. The declaration of `fastValue` says when the function is available. The condition in `main` ensures that the call occurs only when the function is available.

Camp rejects the conditional directives `#if`, `#elif`, `#else` and `#endif`, and the directives `#define` and `#undef`.

**History (non-normative).** Camp used to discard inactive source before parsing it. With a feature switched off, the declarations for that feature disappeared from the library’s API description. Keeping each declaration together with its requirement lets one API describe both configurations, even when the consumer chooses a value later.

<a id="flag-declarations-values"></a>

## 3.2 Flag declarations and values

Declaring a flag gives it a default, called its *ambient value*. Configuring it selects a value that overrides the default. The distinction matters when the value is omitted.

| What the module does | Result |
|---|---|
| Declares a flag without giving a default | The default is `false`. |
| Leaves a declared flag unconfigured | The flag keeps its default. |
| Configures a flag without giving a value | The selected value is `true`. |

Who owns a flag determines who can select its value.

| Owner | How the value is determined |
|---|---|
| Target | The target, its bases and its variants supply [target flags][target-flags]. A module cannot override them, even when a variant made the selection. |
| Module | The declaring module or a module that can see the flag through a static dependency can configure it once for the entire [static dependency graph](#requirements-across-module-boundaries). |
| Compiler | `TEST_MODULE` tracks participation in tests and coverage. Manually selecting a flag cannot supply the test declarations, harness, discovery or coverage behavior of a test build. |

The compiler collects declarations and selections from the target, profile and module build inputs before analyzing the source. A build directive after the first source token is an error. Flag names follow the [identifier restrictions][tokens-identifiers-keywords], including reserved names. A declared flag’s name is written in `UPPER_SNAKE_CASE`: it starts with a capital letter and contains only capital letters, digits and underscores.

Defaults must be Boolean literals. A selection can also be a formula over visible flags. For example, given the flags `TRACE`, `DEBUG` and `QUIET`, selecting `TRACE` with the formula `DEBUG && !QUIET` makes it true exactly when `DEBUG` is true and `QUIET` is false. The order of declarations does not matter. The compiler resolves dependencies before applying the selections. An unknown flag, invalid formula or dependency cycle is an error even if a short circuit would skip it.

<a id="configuration-expressions"></a>

## 3.3 Configuration expressions

A configuration expression can contain declared flags, `true`, `false`, parentheses and four Boolean operators. For flags `A` and `B`,

- `!A` is true when `A` is false.
- `A && B` is true when both flags are true.
- `A || B` is true when at least one flag is true.
- `A ^ B` is true when exactly one of the two flags is true.

Parentheses group a condition. For example, with a third flag `C`, the expression `(A || B) && !C` always excludes `C`. The expression `(A ^ B) ^ C` is true when either one or all three flags are true.

The same forms apply to flag selections, module requirements, `requires` and the argument of `configured`. Ordinary variables, function calls, comparisons and arithmetic cannot appear in a flag formula.

**INVALID EXAMPLE:** The module declares `FAST`, but the query uses the unknown flag `FATS`.

```camp
export int main() => configured(false && FATS) ? 1 : 0;
```

Camp checks the name `FATS` even though the left operand already determines the result. Correcting it to `FAST` makes the program valid. It returns `0` for either value of the flag.

<a id="configured-expression"></a>

## 3.4 The `configured` expression

`configured` takes exactly one configuration expression and no type arguments. Its result is a `bool` that can appear wherever a Boolean value is allowed. It reports whether the expression is true, regardless of whether the values came from defaults or explicit selections.

A flag and an ordinary declaration can share a name. Suppose the module declares a flag named `FAST` with a default of `true`.

```camp
export int main()
{
    int FAST = 3;
    return configured(FAST) ? FAST : 0;
}
```

The program returns `3` with the default and `0` if the module selects `false`. Inside `configured`, the name `FAST` refers to the flag. In the true arm it refers to the local variable.

**INVALID:** Without the local or another ordinary declaration, the bare name in that arm would be an error.

In a condition, the query also supplies facts to the [expressions and statements](#availability-within-expressions-statements) it guards. A portable library can retain the query until the target is known. Native code uses the selected result.

**Rationale (non-normative).** A module can acquire new flags when it adds a dependency. Keeping flag lookup separate lets a library introduce a flag without changing what an existing variable name means.

<a id="declaration-requirements"></a>

## 3.5 Declaration requirements

Write `requires (condition)` before a declaration to limit where it is available. The declaration can assume its own requirement throughout its signature and body. A caller must establish the requirement wherever it uses the declaration. The [proof mode](#requirement-modes) determines how Camp handles a use it cannot prove. The parentheses after `requires` contain the flag formula itself. Nesting a `configured` call there is an error.

| Where | Rule |
|---|---|
| Top-level declarations | A requirement can guard functions, global variables, inline constants, aliases and type declarations, including newtypes, interfaces, enums, callable types and static classes. Public and exported declarations can carry requirements too. |
| Members | Fields, inline constants and methods can add requirements, including interface members, abstract and virtual methods and overrides. |
| Constructors and destructors | Both inherit the type’s availability. A separate requirement is an error. Guard platform-specific work inside the body. |
| Parameters, generic parameters and entries in a base list | A separate requirement is an error. Guard the declaration that introduces them. |
| Enum values | A separate requirement is an error. Guard the whole enum. |

**Rationale (non-normative).** A constructor can introduce fields, and a destructor determines what cleanup a caller needs when it deletes an object. Giving either one an independent requirement could leave the type available in a configuration that lacks part of its construction or cleanup. A check inside the body can vary the work while keeping those operations available with the type.

<a id="requirements-signatures"></a>

### 3.5.1 Signatures and referenced types

Using a guarded type in a function signature requires proof at the signature. The function does not automatically inherit the type’s requirement.

The module declares `FAST` and uses [explicit mode](#requirement-modes).

**INVALID EXAMPLE:** The parameter type `Buffer` requires `FAST`, but the function signature is unguarded.

```camp
requires (FAST)
struct Buffer { int size; }

int length(Buffer b) => configured(FAST) ? b.size : 0;

export int main() => 0;
```

The parameter `b` needs a type even when `length` would return `0`. The check in the body comes too late. Guarding the function covers both the parameter and the body.

```camp
requires (FAST)
struct Buffer { int size; }

requires (FAST)
int length(Buffer b) => b.size;

export int main() => 0;
```

This version returns `0` in either configuration. With `FAST` off, neither `Buffer` nor `length` is available.

Check parameter and result types, generic constraints and their interfaces, and the receiver of a method declared outside its type. A derived type must have its base wherever the derived type is available. A local type use, including a cast or a variable declared by an `out` argument, is checked where it appears.

The same principle applies to [native specifiers][specifier-aliases-defaults]. A declaration guarded by `OS_WINDOWS` can use a Windows-only specifier such as `_stdcall` in portable source. Only a target that selects that use needs a native spelling for it.

Requirements preserve ordinary [visibility][file-module-public-visibility], type checks and name rules. Even mutually exclusive conditions cannot excuse a duplicate declaration or an [ABI name collision][namespace-abi-collisions].

The module declares `FAST`.

**INVALID EXAMPLE:** The two declarations of `value` conflict even though their requirements are mutually exclusive.

```camp
requires (FAST)
int value() => 7;

requires (!FAST)
int value() => 2;

export int main() => 0;
```

Both functions declare the same name and signature in the same scope. Renaming the first function to `fastValue` removes the conflict. A [conditional alias](#conditional-type-function-aliases) can then select between distinct functions.

<a id="requirements-dispatch"></a>

### 3.5.2 Interfaces and overrides

A type can [implement an interface][interface-declarations] that is available in fewer configurations than the type. The conformance applies where both are available. Each required slot must have an implementation wherever that slot exists on the type. A concrete class must likewise cover every available abstract slot.

The declaration that introduces a slot determines when it exists. An implementation or override can be available more broadly than the slot. An implementation that is unavailable where the slot is required is an error.

The module declares `A` and `B`.

**INVALID EXAMPLE:** The override requires `B` in configurations where the base method requires only `A`.

```camp
virtual class Base
{
    requires (A)
    virtual int value() => 1;
}

sealed class Child: Base
{
    requires (A && B)
    override int value() => 2;
}

export int main() => 0;
```

When only `A` is true, the slot exists but the override is unavailable. Camp rejects the declaration even if the current build enables both flags. Changing the override’s requirement to `requires (A)` or removing it entirely makes the program valid. Both versions return `0`. An unguarded override still supplies no extra slot or ordinary method when `A` is false.

An implementing method can carry the same guard as the member it implements. It must still establish the availability of any interface or other type named in its signature. A call through the slot or to a guarded base implementation must establish the corresponding requirement.

<a id="file-block-requirements"></a>

## 3.6 File and block requirements

The form following the condition determines which declarations it covers. Suppose the module declares `A`, `B` and `C`.

- `requires (A);` in the [file prelude][source-files-file-prelude] applies to all top-level declarations in that file. It must precede the first declaration.
- `requires (B) { … }` applies to the declarations inside the braces. A group can also enclose members of a type.
- `requires (C)` immediately before a declaration applies to that declaration alone.

```camp
requires (A);

requires (B)
{
    requires (C)
    int value() => 5;
}

export int main() => configured(B && C) ? value() : 0;
```

The file requirement applies to both functions. The group adds `B` to `value`, and its own requirement adds `C`. The call therefore needs all three flags. Inside `main`, `A` is already known, so the condition need only check `B && C`. With `A` true, the program returns `5` if both are true and `0` otherwise. With `A` false this file supplies no entry point.

<a id="combining-requirements"></a>

## 3.7 Combining requirements

A member inherits its enclosing type’s requirement. File, group, enclosing declaration and individual requirements all combine with `&&`. An inner condition cannot replace an outer one.

To check a use, include the module’s written requirements and the facts established by the path to that use. The resulting conditions are the *proof context*. The use is proven if **every configuration allowed by the context also satisfies the requirement**.

For two flags `A` and `B`, `A && B` proves `A`, but `A || B` alone does not. A flag’s current value supplies no proof, even when it comes from a target or a default that nobody changed.

<a id="requirement-modes"></a>

### 3.7.1 Explicit and implicit requirements

In **explicit mode**, each unproven use is an error. Static and shared libraries default to this mode.

The module uses explicit mode and declares `A` with a default of `true`.

**INVALID EXAMPLE:** The call to `read` does not establish `A`. A true default is insufficient.

```camp
requires (A)
int read() => 7;

export int main() => read();
```

Camp rejects the call to `read` because nothing at the call site guarantees `A`. Replacing `read()` in `main` with `configured(A) ? read() : 0` proves the call and returns `7` with the given default.

In **implicit mode**, an unproven use adds a condition to the whole module. An unconditional call to `read` in the example above would require `A` for the entire module. A conditional call can impose a weaker requirement.

Suppose the module uses implicit mode and declares `A` and `B`.

```camp
requires (A)
int read() => 7;

export int main() => configured(B) ? read() : 0;
```

The call is safe whenever `B` is false or `A` is true. The module therefore requires `!B || A`.

| `B` | `A` | Result |
|---|---|---|
| False | Either | The program returns `0`. |
| True | True | The program returns `7`. |
| True | False | The configuration fails the module requirement. |

In general, if the proof context is `C` and the use requires `R`, an unproven use contributes `!C || R`. A proven use contributes nothing.

Executables and builds that produce only C default to implicit mode. Tests, coverage and tooling follow the kind of module being analyzed. A module can choose either mode independently of its allocation policy. The choice applies throughout the module.

Both modes apply to uses of declarations, aliases and specifiers. An unproven requirement mentioning `TEST_MODULE` is always an error. Neither mode relaxes checks on definitions, including declaration shape, layout, conformance, overrides and symbol collisions.

All computed conditions combine with the written module requirements using `&&`. An impossible module requirement is an error. When a configuration is selected, a false module requirement is an error and each use whose contribution is false is diagnosed too.

<a id="availability-within-expressions-statements"></a>

## 3.8 Availability within expressions and statements

A condition can establish a fact for the next operand as well as for the body of an `if` or a loop. Suppose the module declares `A`.

```camp
requires (A)
bool ready() => true;

export int main() => configured(A) && ready() ? 7 : 2;
```

The right operand of `&&` runs only when the left operand is true. That proves `A` at the call to `ready`. The program returns `7` with `A` enabled and `2` otherwise.

- When a conjunction succeeds, both operands have succeeded. An `if` or `while` body guarded by `configured(A) && ready()` can also assume `A`.
- The right operand of `||` runs only when the left operand is false. If the left operand tests `configured(!A)`, its failure proves `A` for the right operand.
- Negation exchanges the facts for success and failure. A failed disjunction proves both operands false. A successful disjunction alone does not say which operand succeeded.

The module uses explicit mode and declares `A` and `B`.

**INVALID EXAMPLE:** The guard permits a call to `read` when only `B` is true.

```camp
requires (A)
int read() => 7;

export int main() => configured(A || B) ? read() : 0;
```

The call would also run when only `B` is true. Changing the guard to `configured(A && B)` makes the call valid. It returns `7` with both flags enabled. The program returns `0` otherwise.

<a id="availability-alternatives"></a>

### 3.8.1 Using the surrounding requirement

Suppose the module declares `A` and `B`.

```camp
requires (A)
int a() => 3;

requires (B)
int b() => 4;

requires (A || B)
int pick() => configured(A) ? a() : b();

export int main() => configured(A || B) ? pick() : 0;
```

The program returns `3` when `A` is true, `4` when only `B` is true and `0` when neither is true. Inside `pick`, the requirement guarantees at least one flag. If `A` is false, `B` must be true. This proves the call to `b`. If the requirement allowed a third alternative, the same false arm would no longer prove `B`.

Flags have no built-in rule of mutual exclusion. For example, excluding Windows proves Linux only if the surrounding conditions leave Linux as the only alternative. Even when one particular target makes the choice obvious, the source still needs that proof.

An explicit `else` after a direct query has the same negative proof as the false arm of a conditional expression. That proof does not carry over to a statement following the `if`, even if the true branch returns.

The module declares `A` and uses explicit mode.

**INVALID EXAMPLE:** The call to `read` is outside the branch that would establish `A`.

```camp
requires (A)
int read() => 7;

export int main()
{
    if (configured(!A))
        return 0;
    return read();
}
```

The last statement is outside the guarded branches. Moving it into an explicit `else` puts the call where the failure of `!A` proves `A`.

```camp
requires (A)
int read() => 7;

export int main()
{
    if (configured(!A))
        return 0;
    else
        return read();
}
```

This version returns `7` with `A` enabled and `0` otherwise. Separately, return checking can use a function’s requirement to show that a chain of terminating branches covers every possible configuration.

<a id="availability-selected-code"></a>

### 3.8.2 Selecting code

Camp checks every reachable configuration before selecting code. An operation that fails for a possible alternative is an error even if the current target selects another one.

Once the configuration is known, Camp leaves out unavailable declarations and any branches or short-circuit operands that the configuration rules out. An omitted call creates no result storage or cleanup work. Any runtime part of the condition that still has to run keeps its effects exactly once. The surviving expressions keep their ordinary conversions. For example, a cast from a string literal to an array view still supplies both the characters and the length.

Suppose the module declares `FAST`.

```camp
int calls = 0;

bool check()
{
    calls++;
    return true;
}

export int main()
{
    if (check() && configured(FAST))
        return 9;
    return calls;
}
```

With `FAST` off, the body of the `if` cannot run. The call on the left still increments `calls` once, so the program returns `1`. With `FAST` on it returns `9`.

<a id="conditional-type-function-aliases"></a>

## 3.9 Conditional type and function aliases

A conditional alias gives one name to a choice of types or a choice of functions. Assume `A` and `B` are declared flags.

```camp
int first() => 1;
int second() => 2;
int other() => 3;

alias choose = configured(A): first, configured(B): second, other;

export int main() => choose();
```

The first matching arm wins. With both flags true the program returns `1`. With only `B` true it returns `2`. With neither true it returns `3`. The last arm must be an unguarded fallback.

<a id="alias-arm-availability"></a>

### 3.9.1 Resolving and checking arms

Each arm names a built-in type or a declaration, possibly qualified by namespace. A type and a function cannot be alternatives of the same alias. Member access, arbitrary expressions, generic declarations, specializations and compound types are invalid arms. Apply a pointer, qualifier or generic type constructor where the alias is used. A non-generic function can still have a constructed type in its signature.

Camp resolves every name at the alias declaration, following alias chains. An unknown name, cycle or invalid arm is an error even if the alias is unused or another arm always wins. A specifier alias must likewise name the right kind of specifier in every arm. A local at the call site cannot change the choice of function.

The module declares `FAST` with a default of `false`.

**INVALID EXAMPLE:** The alias names an unknown type, `Missing`, in an inactive arm.

```camp
alias Item = configured(FAST): Missing, int;

export int main() => 0;
```

The compiler must resolve `Missing` even though the alias is unused and the current configuration would select `int`. Replacing `Missing` with `short` makes the program valid. It returns `0`.

Availability is checked **at each use**. Even an ordinary alias for a guarded type requires the target’s guard. A guard on the alias adds to that obligation. The same rule applies to chains, qualified names and imported [specifier aliases][specifier-aliases-defaults].

For a conditional alias, each arm requires its own condition and the failure of all earlier conditions. For the function alias `choose` above, the three effective conditions are `A`, `!A && B` and `!A && !B`. Combine each with the proof context at the use. For each arm that remains possible, its effective condition together with the proof context must establish that its target is available. An unused alias imposes no such obligation.

Here the module declares `FAST` and uses explicit mode.

```camp
requires (FAST)
int fast() => 7;

int slow() => 2;
alias compute = configured(FAST): fast, slow;

export int main() => compute();
```

The call to `compute` needs no further guard. Its first arm can select `fast` only when that function is available. The program returns `7` with `FAST` enabled and `2` otherwise.

<a id="configuration-bound-types"></a>

### 3.9.2 When more than one type remains possible

Camp substitutes the flags that the module itself configures before classifying the alternatives, with a special rule for floating-point types below. A resolved choice follows ordinary alias rules. A flag that the module declares but doesn’t configure stays open, like a target fact, because a later build or run can still change its value. This applies to every kind of output. A type that still depends on the configuration is called a *bound type*. Its possible arms must belong to one row of this table.

| Family | Alternatives |
|---|---|
| Integer | Signed or unsigned integers, including `nint` and `nuint` |
| Floating point | `float`, `double` |
| Character | `char`, `wchar`, `uchar`, `achar` |
| String | `string`, `wstring`, `astring` |
| Fixed struct | Named fixed structs |
| Ordinary struct | Named ordinary structs |
| Function type | Named `fn` newtypes |
| Delegate type | Named `delegate` newtypes |

A guard that establishes one arm *narrows* the type. Ordinary operations on that arm become available, including inside a constructed type. Without narrowing, an operation must be valid in every reachable configuration.

```camp
alias Small = configured(OS_WINDOWS): short, long;
alias Wide = configured(OS_WINDOWS): int, long;

Wide widen(Small value) => value;

export int main() => (int)widen(6);
```

On Windows, `widen` converts `short` to `int`. Elsewhere it passes a `long` through unchanged. The program returns `6` in either case. There is no `long` to `int` conversion in `widen` because those two arms can never be selected together.

Compare types by the mapping from configurations to types for ordinary operations. Equivalent conditions give the same mapping. A constant mapping collapses to its single type. For interface implementations, overrides and callable ascriptions, the [source signature][signature-compatibility] must use the same configured alias even if two aliases always select the same carrier.

<a id="configuration-bound-operations"></a>

### 3.9.3 Operations before narrowing

- Storage, copies, assignment, arguments, returns, default and zero initialization, addresses, pointer formation, `sizeof` and equality must satisfy the ordinary rules in every arm. Fixed storage keeps its restrictions. An optional payload must be copyable in every arm. A by-value layout cycle in any reachable arm is an error.
- For [conversions][target-dependent-conversions], check the pairs that can occur together and apply the strictest result. A literal must fit every possible destination. A bound integer with mixed signedness needs narrowing or conversion to a fixed-width integer before operations that depend on signedness, such as division or ordering.
- Use designated initializers for common struct fields. Each field must be accessible and available in every arm with compatible types, qualifiers and lifetimes. A write needs writable storage in every arm. Offsets can differ. An indexed access likewise needs a valid element access in each arm.
- Narrow before positional initialization, construction, destruction or implicit cleanup, interface conversion, arm-dependent member or property access, overload selection, a target-typed lambda, calling a bound callable value or applying `typenameof` to a still-bound type. Method receivers and `overload` parameters need a stable type even inside a compound type.
- `auto` can preserve a bound type. Generic inference can use consistent evidence for that same type if it meets the representation and capability requirements. Narrow first when inference would have to choose among different types.

For a floating-point alias, use the possible arms of the original definition, accounting for literal true and false guards. A build selection alone cannot remove the alias’s precision or overload restrictions. A [floating literal][numeric-literals] rounds once to the lowest precision among those arms. For `float` and `double`, the `double` arm therefore receives the exact widening of the `float` value. An operation keeps the alias type only if each arm produces its own type. Widening to `double` is exact. Narrowing to `float` requires a cast.

<a id="configuration-function-aliases"></a>

### 3.9.4 Calling a function alias

A direct call before narrowing needs one shared signature. Parameter counts, order, modes, call shape, specifiers, qualifiers and lifetime contracts must agree. Each parameter and result needs a type that matches every arm **before** argument conversions. This can be an ordinary type or a type built from named aliases visible at the alias declaration.

A [positional call][positional-named-arguments] can supply arguments to differently named parameters. A named argument needs the same name in the same position. An omitted argument needs a common [default][default-arguments] with the same meaning at the call site. Defaults cannot reconcile different arities.

**INVALID EXAMPLE:** The named argument `x` does not match both alternatives of `step`.

```camp
int next(int x) => x + 1;
int previous(int y) => y - 1;
alias step = configured(OS_WINDOWS): next, previous;

export int main() => step(x: 5);
```

The name `x` works only for `next`. Even on Windows, the unguarded call must work for both alternatives. The positional call `step(5)` is valid. It returns `6` on Windows and `4` when the alias selects `previous`.

Camp checks the arguments against the shared signature and evaluates each once. After narrowing, the selected function’s own signature, names and defaults apply. Taking the alias as a value gives the same function that a direct call would select.

<a id="configuration-dependent-constants"></a>

## 3.10 Configuration-dependent constants

An [inline constant][inline-constants] can depend on a configuration query. Suppose the module declares `FAST`.

```camp
inline int ITEM_COUNT = configured(FAST) ? 8 : 4;

export int main() => ITEM_COUNT;
```

The program returns `8` with `FAST` enabled and `4` otherwise. While the choice remains open, Camp APIs and metadata keep the initializer as an expression, folding any parts that are already known. This also applies to static inline members and constants that depend on other constants. Native output uses the selected typed value.

Among string-valued attributes, only [`@symbol`][explicit-symbol-names] accepts a conditional string. Each condition must be a `configured` query and each final alternative a string literal. For example, `@symbol(configured(UNICODE) ? "openWide" : "openNarrow")` selects a native name. Camp checks the flag expressions in every arm and applies the ordinary native name rules to the selected symbol. A portable API can preserve a target-dependent choice for a function. A field or parameter name must be settled before target selection.

<a id="requirements-across-module-boundaries"></a>

## 3.11 Requirements across module boundaries

A module requirement applies to the whole module. A declaration requirement applies when the declaration is used. A consumer must satisfy the module requirement even if it never calls the particular function that caused it. Each use of a guarded declaration still needs its own proof.

A module can state requirements over its own flags, imported flags and target flags. It can assume its written requirements internally. In [implicit mode](#requirement-modes) the consumer adds any unproven requirements from its uses to its own module requirement. In explicit mode the consumer must establish those facts through its module, declarations or guarded uses.

<a id="configuration-static-dependencies"></a>

### 3.11.1 Static dependencies

A static reference brings in the declaring library’s flags and its selections. This includes indirect dependencies and the standard library. Removing an implicit reference leaves explicit and indirect references intact. The consumer can use the imported flags in formulas, requirements and queries without declaring them again.

For example, a library declares `FAST` with a default of `false` and publishes this function.

```camp
requires (FAST)
public int fastValue() => 7;
```

An executable references the library statically and uses explicit mode. It can use the imported flag directly.

```camp
export int main() => configured(FAST) ? fastValue() : 2;
```

The executable returns `2` by default and `7` if it selects `FAST`. Selecting `FAST` changes the value of the query in the executable and makes the function available in the library.

**INVALID:** Removing the guard leaves the call unproven in explicit mode.

Suppose `App` statically references `Drawing` and `Editor`, and both reference `Images` statically. A flag declared by `Images` reaches `App` once. If two different libraries declare the same flag, that is an error. A flag declared only by `Editor` does not become visible to `Drawing` merely because both are part of `App`.

If `Drawing` configures the flag from `Images`, the choice applies throughout this graph.

**INVALID:** A second selection by `Editor` or `App` is an error even if both selections match the default. The conflicting modules in this example are `Drawing` and whichever module made the second selection. A library available as source can be rebuilt with the selected values. A prebuilt static library with no source has fixed values that the consumer cannot change.

<a id="configuration-binary-boundaries"></a>

### 3.11.2 Shared libraries and executables

Each shared library or executable has its own static dependency graph. Target, profile and variant choices pass through shared references. Application selections for library flags stop at the shared boundary. In the [static dependency example](#configuration-static-dependencies), if `Editor` becomes a shared library, its copy of `Images` can use different values from the one linked into `App`.

At a binary boundary Camp substitutes the final library flag values into requirements, aliases, constants and attribute arguments. It removes declarations with false requirements and drops guards that become true. The consumer receives no library flags from inside the binary. Remaining target conditions, including variant flags, stay symbolic in the [Camp API][configuration-dependent-apis]. Those left in the module requirement are checked against the platform. The consumer does not state or prove them, even in explicit mode.

<a id="configuration-published-requirements"></a>

### 3.11.3 Publishing and checking requirements

The Camp API publishes the combined module requirement as a file requirement covering the header. Module metadata records the same condition. Each declaration retains its full effective requirement, including on exports. The compiler may check written requirements before analysis. It checks computed requirements after analysis.

Portable output can defer the check until target selection at loading or ahead-of-time compilation. A target-specific compiled interface adds every enabled target fact to its module requirement. Those facts count as proven inside the interface and its consumer must establish them. A portable interface adds no such facts automatically.

Both producer and consumer must satisfy the requirements when selecting a configuration. Native, test and coverage output need concrete choices. Passing an availability check cannot supply a symbol missing from a prebuilt native library. Such a mismatch can still fail at link time.

<a id="published-condition-form"></a>

### 3.11.4 How published conditions are simplified

Camp omits computed conditions already implied by the written module requirement. It simplifies stored and published expressions deterministically.

1. Fold constants and double negations. Keep this expression for comparison.
2. Expand exclusive-or and write the expression as groups joined by `&&`. Each group joins flags or negated flags with `||`.
3. Remove repetitions, always-true groups and groups that contain all the terms of a smaller group. A group containing just one term fixes that term’s value in the remaining groups. Repeat until nothing changes.
4. Sort terms by ordinal flag name, positive before negative. Sort groups by length and then by their sequence of terms.

For example, given flags `A` and `B`, `(A && A) && (!A || B)` simplifies to `A && B`. One copy of `A` is enough. With `A` required, `!A` cannot satisfy the last group, so `B` is required as well.

An empty collection of groups means true and needs no requirement. An empty group means false and gives `requires (false)`. Use the grouped form only if it has fewer flag occurrences than the folded expression. Otherwise flatten and order the operands of conjunctions and disjunctions in the folded expression, keeping its other structure, including a lone `^`.

<a id="availability-generated-declarations"></a>

## 3.12 Availability of generated declarations

Generated declarations inherit availability from the declarations or expressions that give rise to them. This covers lambda captures, iterator state, async frames, lifecycle helpers, dispatch tables and test code.

A guarded field contributes to the selected layout only when its requirement holds. Suppose the module declares `EXTRA`.

```camp
struct Packet
{
    int id;
    requires (EXTRA)
    int tag;
}

export int main()
{
    Packet p = default;
    p.id = 3;
    if (configured(EXTRA))
    {
        p.tag = 4;
        return p.id + p.tag;
    }
    return p.id;
}
```

With `EXTRA` off, `Packet` has only the `id` field and the program returns `3`. With `EXTRA` on, `Packet` also has a `tag` field and the program returns `7`. Generated initialization and cleanup must use the same set of fields as the selected layout.

A virtual table contains a slot only where its introducing method is available. Its storage and initialization depend on both the type and the slot. Portable descriptions retain these conditions. A table’s layout follows the selected configuration, as a struct’s fields do. An unavailable slot takes no place, so the slots after it move up. This applies to class tables and [interface tables][interface-tables] alike.

Test participation fixes `TEST_MODULE`. When preparing the portable view, a declaration survives that step if some assignment of the remaining flags can satisfy its requirement. Native generation, test discovery and coverage then use the selected configuration. Production code still cannot depend on test-only declarations.

<!-- references -->

[configuration-dependent-apis]: 5-02-exported-apis-module-compatibility.md#configuration-dependent-apis
[default-arguments]: 3-01-functions-parameters-calls.md#default-arguments
[explicit-symbol-names]: 5-03-native-interoperability.md#explicit-symbol-names
[file-module-public-visibility]: 1-02-names-namespaces-visibility.md#file-module-public-visibility
[inline-constants]: 2-02-expressions-operators-inference.md#inline-constants
[interface-declarations]: 3-08-interfaces-dynamic-dispatch.md#interface-declarations
[interface-tables]: 3-08-interfaces-dynamic-dispatch.md#interface-tables
[namespace-abi-collisions]: 1-02-names-namespaces-visibility.md#namespace-abi-collisions
[numeric-literals]: 2-02-expressions-operators-inference.md#numeric-literals
[positional-named-arguments]: 3-01-functions-parameters-calls.md#positional-named-arguments
[signature-compatibility]: 3-03-constness-signature-compatibility.md#signature-compatibility
[source-files-file-prelude]: 1-01-source-files-program-structure.md#source-files-file-prelude
[specifier-aliases-defaults]: 5-03-native-interoperability.md#specifier-aliases-defaults
[target-dependent-conversions]: 2-03-conversions-casts.md#target-dependent-conversions
[target-flags]: 1-04-target-flags.md#target-flags
[tokens-identifiers-keywords]: 1-01-source-files-program-structure.md#tokens-identifiers-keywords

<!-- /references -->
