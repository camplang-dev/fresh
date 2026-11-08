# Async and await in beta: staged plan (B7.14 and golden group 22)

Status: approved by the owner 2026-11-06 (Q1 to Q12, the shared suspension contract and golden IDs 22-1-31 to
22-1-43; 22-1-46 to 22-1-48 approved 2026-11-07). Stage 0 is under way; nothing is implemented. Section 7 shows each decision. Progress is tracked by the checkboxes in
section 5, with no tickets, as for lambdas. Move this file to `tmp/` when B7.14 closes.

## 1. Summary

Beta parses `async`, `await` and `postpone` and does almost nothing else with them. An async declaration has no
completion parameter, so even a `@noawait` function cannot be called. `await` and `postpone` bind with no
meaning, and nothing lowers.

The plan builds async in eleven stages: declarations first, then the callable surface, await typing, the frame,
cleanup, lifetimes, tail forwarding, `postpone`, composition and closure. It reuses three things already built
rather than porting the bootstrap's design:

- **Callable surface.** An async declaration gets a real, generated completion parameter in its signature. Manual
  calls, async callable values, interface slots and the C ABI then go through existing call machinery.
- **State machine.** The frame reuses the generator state machine from B7.13: expansion-seeded state fields, lifted
  locals, `SUSPEND`/`RESUME` statements, resume dispatch and B7.11 cleanup. A frame is a heap state with the
  `class iter` lifetime model (section 3, "Shared suspension contract"): async differs only where it has no
  destroy path, is owned by the callee, and starts running during the call.
- **Generated callables.** Completion and continuation callbacks are hidden generated callables, like lambdas
  (B7.12 D1). `postpone` is a synthesized owning `once` lambda.

WIR and Waystone need nothing new. Async lowers to ordinary calls, function addresses and delegate calls.

Group 22 today has 30 empty placeholders and one passing CST golden. Their purposes are conceptual. Section 6 maps
them to stages and proposes 13 additions, which need owner approval. Probing the bootstrap found seven defects,
filed as BUG-509 to BUG-515 (section 8), and it rejects all `stackalloc` in async bodies, which the docs and the
shared contract allow. It cannot be the oracle for `await` inside
an `if`, `await` inside an expression, extension resumers, custom frame allocators, suspension lifetimes, or
interface async calls.

## 2. Where beta stands today

| Layer | State | Evidence |
|---|---|---|
| Parser | `async` declarator, `async` callable types, `async iter`, `await`/`postpone` prefix expressions | `camp_parser_expressions.camp:84`, golden 22-2-01 |
| Callable types | `SemanticTypeKind.ASYNC` exists and expands to function plus context components like a delegate. It has no completion slot | `camp_type_bind.camp:1256`, `camp_abi_components.camp:126` |
| Signatures | `SemanticCallableFlags.ASYNC` is set. No completion parameter, so `answer(complete, null)` on `@noawait async int answer()` fails with "No declaration named 'answer' accepts these arguments" | `camp_signature_bind.camp:4205`, probe `tmp/p102/beta` |
| Attributes | `@noawait` and `@awaitwith` are not read. `@noawait` on a non-async function is accepted silently | probe |
| Body binder | `summary.asyncBody`. `INVALID_AWAIT` outside async and inside lambdas. The stackalloc-after-suspension check already counts `await`. Return and result checks skip async bodies | `camp_body_bind.camp:108`, `:474`, `:4851`, `:5686` |
| Lifetime pass | Skips async bodies entirely | `camp_lifetime_bind.camp:2898` |
| `await` / `postpone` | Bound as untyped unary expressions. A comment says they are "not modeled yet" | `camp_body_bind.camp:1749` |
| Lowering | Placeholders only: `LoweringValueCategory.ASYNC_STATE`, `LoweringScalarKind.AWAIT`, `MAY_SUSPEND` | `camp_lowering_types.camp:184`, `:278`, `:368` |
| Metadata | No async flag or attributes on declarations. Only the callable type kind is projected | `camp_metadata_erased_projection.camp:255` |

What already exists and is reused:

- **Generator machinery (B7.13):**
  - `predeclareIteratorStates` and `ITERATOR_FIELD` seeds;
  - `completeIteratorLayouts`;
  - the lifted-local hook in `semanticExecutableAppendValue`;
  - `SemanticGeneratorRole` and `semanticGeneratorStoreState` / `semanticGeneratorStateTest`;
  - `SUSPEND`/`RESUME` statements, with `finally` semantics settled (a suspension runs no cleanup; a resume clears
    pending exits);
  - `class iter` heap state through a retained `within` allocator.
- **Lambda machinery (B7.12):**
  - hidden generated callables (`appendLambdaSeeds`, `IMPLEMENTATION_LOWERING`, `LOWERING_MAP_ONLY`,
    `LoweringBodyKind.LAMBDA`);
  - escaped and owning-`once` contexts;
  - `delete delegate`;
  - captured capability evidence.
- **Error machinery:** thrown slots on callable types (`thrownParameters`), `catch` arguments, and B7.11
  cleanup/unwind records.

## 3. Language contract

Sources: `dev/docs/language/15-async-await-and-deferred-calls.md` (L15), `semantics/08-async-resumption-lowering.md`
(S08), `semantics/07` "Async Callable Values", and the `semantics/05` suspension rules. Oracle: the bootstrap's
fixtures (`tests/StdRun/async_*`, `postpone_*`, `tests/Diagnostics/async_*`, `postpone_once_invalid`,
`lambda_escaped_async_callable*`, `tests/CEmit/async_*`) and the probes in `beta/tmp/p102`.

### Surface and ABI

- `async T f(params, thrown E error)` has the ABI `void f(params, once void(T value, thrown E error) complete)`. The
  `thrown` slot moves into the completion. `async void` has no value slot. A trailing `within` and capability
  slots keep their ABI position before the completion (bootstrap C: `addOne(int value, Resumer *resumer, void
  (*complete)(void *, int), void *complete_context)`).
- Source metadata, API headers and diagnostics show `async T f(...)`. Generated frames, completion and
  continuation callbacks are never source API.
- An `out` parameter on an async declaration is an error. A completion may have at most one success value.
- A call without `await` must supply the completion, either as the final argument (a lambda, a `once` value, or
  split as function plus context, as the bootstrap fixtures do with `complete, null`) or by awaiting. Otherwise it
  is an error at the call.
- Async callable types (`async int(int)`) are context-carrying, with the completion as their final parameter. The
  only lambda that fills one is a `new delegate` lambda with an explicit completion parameter. There are no async
  lambdas (owner, 2026-11-04).

### Await

- `await` is valid only directly in an async body. The bootstrap message "await may be used only inside an async
  function or async lambda" names async lambdas, which do not exist. Beta keeps its own wording.
- The operand is a call whose final parameter is a `once` callback. That means any async declaration, async
  callable value or postponed async value. It also means an ordinary function whose last parameter is
  `escaped once void(...) complete` (bootstrap: `await loop.delayAsync(seconds)`, `await resumer.tickAsync()`).
- The completion must return void and be `once`. It may have no `out` slot, at most one `thrown` slot and at most
  one success slot. Each failure has its own bootstrap message (`async_await_stage6_invalid`).
- The result is the success slot's type, or `void`. A `thrown` slot rethrows into the resumed body unless the await
  site has a `catch` argument (`await failAsync(r, catch auto err)`).
- **Resumer selection:** the single ordinary parameter marked `@awaitwith`, otherwise the receiver `this`. An
  awaiting free or static function with neither is an error at its name. The resumer type must have exactly one
  compatible `resumeAsync`:
  - `void resumeAsync(escaped once void() continuation)`;
  - the callable-this spelling `once void(escaped this)`;
  - `async void resumeAsync()`, which has no ordinary or thrown parameters.

  Missing and ambiguous resumers have their own messages.
- **`@noawait` and `@awaitwith` placement:**
  - `@noawait` belongs only on a concrete async definition with a body, and that body may not contain `await`.
  - `@awaitwith` belongs on exactly one ordinary runtime parameter of a concrete async definition. It is invalid
    on `out`, `thrown`, `within` and capability parameters.
  - Each misplacement has its own message (`async_resumption_stage1_invalid`).

### Execution

- **Inline completion.** The frame is stable before the awaited call: state and live values are stored first,
  because completion and the resumer may both run inline.
- **Completion path.** The completion callback stores result and error in the frame, then calls
  `resumer.resumeAsync` with a continuation bound to the frame. The continuation re-enters the body at the next
  state.
- **Return and throw** complete through the completion. A failing `await` with no `catch` completes with the
  error and a default result.
- **`@noawait`** builds no frame and needs no resumer. A body with no `await` that is not `@noawait` still needs a
  resumer (`async_stage34_scheduler_invalid` line 1). Owner check in Q12.
- **Tail await.** `return await g(...)` forwards the caller's completion directly when result shape, thrown shape,
  capability order and lifetimes match and no cleanup is pending. The resumer is not invoked on that path
  (bootstrap `async_tail_await_runtime`).
- **Frame storage** uses the async function's `within` allocator when it has one. The bootstrap otherwise uses
  `malloc` (Q5). An unscoped retained `within` allocator is an error ("may not retain an unscoped within
  allocator across suspension").
- **Cleanup** stays deterministic across suspension: `finally`, `finally delete` and destructor paths run exactly
  once on every terminal path.

### Shared suspension contract

Decided by the owner on 2026-11-06. An async frame, a `struct iter` state and a `class iter` state are three
flavors of one lifted-state model, so the same rule is implemented once and parameterized by suspension kind (D3).
The sources are `semantics/05` "Async And Iterator Frames" and "Generic Boundaries", S08, and
`semantics/06` "Erased Generic Value Storage".

| Aspect | `struct iter` | `class iter` | Async frame |
|---|---|---|---|
| Owner and visibility | Caller-owned struct, visible | Escaped class owned by the consumer, visible. Ends by `delete` or `next(null)` | Hidden state owned by the callee, freed at the terminal step. No handle, no destroy path, no cancellation |
| When the body starts | First `next` | First `next` | During the call: the first segment runs synchronously up to the first `await` |
| Parameters and receiver | Keep their declared lifetime facts | Every pointer-bearing parameter and the receiver is implicitly escaped (exported contract). A scoped argument is rejected | Same implicit escaped contract for a suspending body. A written `scoped` stays scoped: valid before the first possible suspension, an error when read after an `await` (flow-checked, following branches and loops) |
| Locals | Fields keep their facts | Non-`stackalloc` locals are escaped storage; storing a non-escaped value is an error | A value read after an `await` must carry the same escaped facts. A local that never spans an `await` is ordinary |
| By-value local of an escaped class | Rejected | Rejected | Rejected in any async body that contains an `await` |
| `stackalloc` local | Scratch, exempt from the resume-assignment check | Unassigned after each `yield`; an alias of its backing memory is a field and is rejected | Same as `class iter`: unassigned after each `await`, alias of backing memory rejected (owner ruling, replaces the `struct iter` grouping in `semantics/05`) |
| Exact erased `T` local | Rejected at the declaration | Rejected at the declaration | Rejected at the declaration in any async body that contains an `await`. Use `stackalloc T` or a heap `void<V>*` |
| Capability evidence (`sizeof`, `typenameof`, `vtableof`) | Retained in the state | Retained in the state | Retained in the frame |
| `within` allocator | n/a | Retained, must be escaped; `destroy` frees through it | Retained, must be escaped (an unscoped retained allocator is an error); the frame is freed through it at the terminal step |
| Scoped lambda in a local | Survives a `yield` when its only capture is the state, including lifted locals | Same | Same: survives an `await` when its only capture is the frame, including lifted locals. A lambda that borrows resume-local storage is rejected |
| `finally`, `finally delete` | Spans a suspension, runs once | Same. `destroy` also runs the cleanups the last suspension leaves pending | Spans a suspension, runs once at the terminal step. There is no early-exit path |
| Errors | `thrown` slot after `current` | Same | `thrown` slot moves into the completion |

Rules that apply to all three keep one diagnostic family, with "yield" or "await" in the message. Rules marked
"same" must be implemented by calling the generator's code with a suspension-kind argument, not by copying it.

### Lifetimes across await

- A value read after an `await` lives in the frame (see the table). A written `scoped` parameter read after an
  `await` is an error (L15 `sendLaterAsync`). Read only before the suspension, it is fine (`sendNowAsync`).
- L15's examples read unannotated pointer parameters (`DocumentView* view`) after `await`. Under the shared
  contract those parameters, and the receiver of a suspending async body, are implicitly escaped as in a
  `class iter`. The contract is part of the exported declaration (Q3, decided).
- Named `stackalloc` storage is per resume activation and follows the `class iter` rule (Q4, decided). Beta
  already has the unassigned-after-`await` check. The bootstrap rejects every `stackalloc` in an async body,
  `@noawait` included.
- A prepared temporary, borrowed receiver or captured argument that would cross a suspension without a valid frame
  lifetime is an error (S08 "State Machine Frames").

### `postpone`

- `postpone call(args)` builds an owning `once` callable. The receiver and supplied arguments are evaluated and
  captured immediately. Omitted slots become the callable's parameters in canonical source order. The context is
  released after the invocation.
- An `@awaitwith` parameter is an ordinary slot here. For an async target the result is async-shaped, so
  `await later()` works (bootstrap `postpone_async_await_runtime`).
- The operand must be a call ("postpone must be followed directly by a method-call expression"). A named argument
  is rejected ("Named postponed call slots are not implemented yet; use positional arguments for now.").

### Not in the language

- Async iterators, `async iter` generators and `await foreach` are `proposals/pending/003`, not current
  language. The bootstrap rejects `yield` in `async iter` ("Yield statements may only appear in iterator
  functions").
- There is no cancellation, task object or event loop (L15 "What Async Does Not Add").

B7.14 as written asks for async generators, cancellation and async iteration. See Q1.

## 4. Design

### D1. The completion is a generated parameter of the signature

When binding an `ASYNC` callable, append one parameter `complete` of type `once void(T value, thrown E error)`,
flagged `GENERATED_COMPLETION`. Remove the source `thrown` parameter from the ABI parameter list; it becomes the
completion's thrown slot. Keep the source shape on the descriptor for metadata, diagnostics and API headers.
Applying the same rule to an `async` callable type gives the invocation shape of async callable values,
`new delegate` lambdas and interface slots.

Why a real parameter: every consumer then works unchanged:

- overload resolution of manual calls;
- the C/WIR ABI (`complete` and `complete_context` components);
- virtual and interface dispatch;
- `postpone`;
- the `fn, null` split form.

`await` becomes "supply this one parameter implicitly". The cost is that every source-shape consumer must skip a
flagged parameter: metadata, API, hover and the "parameter count" diagnostics. Spike: the `fn, null` split
argument form. Beta may not accept it today for an ordinary `once` parameter. If not, goldens use lambdas and
`once` values.

### D2. Await is a call with a known completion slot

Bind `await call` by resolving the call as if its final completion argument were present (overload resolution
skips the slot), then validating the slot's shape (section 3, Await). Record an await site:

- source ordinal;
- the call;
- the success type;
- the thrown type;
- the `catch` target.

The `await` expression takes the success type. Collect sites in source order before any lowering mutates the
body (S08 "Await Site Collection"); the ordinal is the state number and the name stem.

### D3. The frame is a heap generator state

Seed a frame type `f_asyncFrame` per suspending async definition, next to `predeclareIteratorStates`, with:

- `__state`;
- `__complete` (function and context components);
- the receiver;
- each parameter;
- the retained allocator;
- one `__resultN` / `__errorN` pair per await site.

Lifted locals are seeded and typed by the generalized `completeIteratorLayouts`. Generalize `ITERATOR_FIELD` to a
state-field helper kind (or add `ASYNC_FIELD`). The lifting classification is the generator's: parameters, the
receiver, ordinary locals and hidden temporaries that span an `await` are lifted; named `stackalloc` locals are not.

The frame is also seeded with the retained `sizeof`, `typenameof` and `vtableof` capability evidence of a generic
async body, as a generator state retains it.

A `@noawait` body, or a body whose only `await` is a forwarded tail await, gets no frame (bootstrap
`async_noawait_no_frame`).

**One lifted-state layer.** Introduce a suspension kind (`STRUCT_YIELD`, `CLASS_YIELD`, `AWAIT`) that the generator
code takes where it now assumes a yield. It selects the frame flavor and the messages. The shared layer covers
seeding, lifted-local classification, the escaped-storage and by-value-escaped-class checks, the erased-local check
at the declaration, the retained allocator, scoped-lambda capture of the state, and cleanup spans. Iterator-only
parts stay iterator-only: `destroy`, `next(null)`, the consumer-visible handle and `yield break`. Async-only parts:
`ENTRY`, `COMPLETE_N`, the terminal order (D5) and the completion. Before Stage 4, list which generator functions
need the new parameter; adding it must not change any group 23 output.

### D4. Four generated bodies, one semantic pass

Async lowering produces four generated bodies:

| Role | Body | Notes |
|---|---|---|
| `ENTRY` | The declaration's own symbol | Allocates the frame through the allocator (Q5), zeroes it, stores completion, receiver and arguments, calls `RESUME`, returns |
| `RESUME` | Hidden callable `f_asyncResume(void* frame)` | The body. Opens with `switch (__state)`. Each `await` stores the next state, calls the operation with completion `(f_asyncCompleteN, frame)`, then `SUSPEND`s (returns). The `RESUME` label reads `__resultN` / `__errorN` |
| `COMPLETE_N` | One hidden callable per await site | Stores result and error into the frame, then calls the resumer's `resumeAsync` with continuation `(f_asyncResume, frame)` |
| `FINISH` | Inlined at each terminal point | See D5 |

Both resumer shapes have the same ABI, `resumeAsync(receiver, fn, ctx)`, because `async void resumeAsync()`
completes through a `once void()`. So `COMPLETE_N` does not care which shape was selected.

Executable roles extend `SemanticGeneratorRole`, or a parallel `SemanticAsyncRole`. Lowering gets
`LoweringBodyKind.ASYNC_RESUME` and `ASYNC_COMPLETE`, queued after the owner like lambda bodies. The helper symbols
follow lambda D1: hidden, owner-ordinal identity, `camp.wir-map` origin at the await or declaration.

### D5. Terminal order

The bootstrap invokes the completion, then frees the frame. I recommend the reverse:

1. compute the result and error into activation locals;
2. run pending cleanups (B7.11, newest first);
3. copy the completion out of the frame;
4. free the frame through the retained allocator;
5. invoke the completion as the last act.

This order means:

- nothing can touch the frame after the caller resumes;
- a resumer or completion that deletes the allocator is safe;
- cleanups never run after the caller has observed completion.

It is observable with a logging allocator (22-1-08), so it is Q6.

### D6. Control flow across await reuses the generator rules

`SUSPEND` runs no `finally` and `RESUME` clears pending exits, so an `await` inside `if`, loops, `switch`,
`foreach` or `try`/`catch` needs no new machinery. The bootstrap handles `while`, `for`, `foreach` and `try`/`catch`
but fails on `await` inside `if` and on `await` inside an expression (`tmp/p102/a1_if`, `a3_subexpr`). An `await`
inside a `finally` block mirrors `SEMANTIC_YIELD_IN_FINALLY` (Q7).

`await` inside a larger expression (`1 + await f()`, a condition, a call argument) is lowered by rewriting the expression
into frame temporaries and ordinary control flow, in evaluation order (D6a). Stage 5 does the statement forms (declaration,
assignment, expression statement, `return`); every other position is Stage 9b (Q8, as amended 2026-11-07).

### D6a. `await` in any expression position (Q8, amended 2026-11-07)

**Rule (owner, 2026-11-07).** Whether an `await` is legal depends only on the *scope* that encloses it, never on the shape
of the expression around it. An `await` is legal anywhere in the body of an async function, in every statement that
contains an expression, and illegal only where the scope forbids it: inside a `finally` block (Q7), in a lambda or nested
function that is not itself async, and outside an async function. No operator, operand, call argument, condition or
perceived impurity may make an expression position illegal. The interim rule shipped in Stage 9a (a stable prefix, no
conditional evaluation, no loop condition) was wrong and is removed by 9b.

**Semantics.** An expression that contains an `await` evaluates exactly as it would without the suspension:

- Operands evaluate left to right, as the language orders them without `await`. Everything evaluated before the `await`
  (names, member and element reads, calls, `new`, assignments, `++`/`--`, address-of, earlier awaits) is evaluated before it
  and its value is kept across the suspension, never re-evaluated afterward. A name or element is read at its place in the
  order, not after the resume.
- Short-circuit operators short-circuit the await itself: in `a && await b()`, `b()` is not called, and nothing is awaited,
  when `a` is false; `||` likewise when `a` is true; (`??` is not a Camp operator). In
  `c ? await x() : await y()` the condition is evaluated once and exactly one arm is called and awaited, never both.
- A condition that contains an `await` (`if`, `while`, `do`, `for`, `switch`, `?:`, `assert`-style checks) awaits every time the
  condition is evaluated: each iteration of a loop, and again after `continue`. `break`, `continue`, `goto`, `return`,
  `throw`, `try`/`catch`/`finally` and cleanup order behave as for the same statement with no `await`.
- Awaits keep the completion order of D2 and the site numbering of Stage 3 (`semanticAwaitSiteOrdinal`).

**Lowering (rewrite, then the existing frame machinery).** The rewrite happens once, on the bound body, for exactly the
expressions that contain an `await`; every other expression lowers as it does today.

1. Walk the expression in evaluation order. Each already-evaluated operand that an `await` follows is stored in a frame
   temporary (a field of the frame, like a local) at the point where it is evaluated. For an lvalue target (`a[i] = await f()`,
   `x += await f()`, `p.field = await f()`, `g(out v, await f())`) the address or the receiver and index are stored, and
   the value of a compound read is taken at its place in the order.
2. `&&`, `||` and `?:` become branches on the stored left operand: the right operand or the chosen arm is
   evaluated, and awaited if it holds an `await`, only on the branch that evaluates it. Both arms of `?:` write the same result
   temporary.
3. A loop condition that holds an `await` becomes a condition re-evaluated at the head of every iteration (`while`/`for`) or
   after the body (`do`), with `continue` still jumping to the increment/condition and `break` leaving the loop.
4. A switch, `throw`, `return`, declaration initializer, assignment, expression statement, `foreach` collection, `for`
   header, `using`/`finally delete` initializer and interpolated string or initializer list that holds an `await` are handled by
   the same walk; none needs its own rule.
5. A temporary is a frame local for every purpose in D7: lifetimes, `stackalloc` aliasing (Q4), scoped captures (Q3) and
   the exact-erased-`T` and by-value-escaped-class rejections apply to a temporary exactly as to a declared local.
   A temporary that owns a resource is destroyed on every path the frame leaves, including an awaited error rethrown into
   the body (D5).

**Open design items for 9b (settle with probes against the bootstrap before lowering):** ownership of a temporary that
holds a `new` result when a later await in the same expression fails; the order of `catch auto` arguments relative to other
operands; `out`/`in` slots whose address is taken before the `await`.

### D7. Lifetimes are the generator rules applied at each await

Run the lifetime pass over async bodies; remove the exit at `camp_lifetime_bind.camp:2898`. Use the shared contract
table, through the same suspension-kind parameter as D3:

- a value read after an `await` is treated as a field of the frame: a scoped value, a prep temporary or a scoped
  allocator that reaches such a read is an error at the read, with an async-specific message naming the `await` as
  related;
- pointer-bearing parameters and the receiver of a suspending body are implicitly escaped, and a written `scoped`
  one is flow-checked (Q3);
- `stackalloc` locals follow the `class iter` rule (Q4);
- a by-value escaped-class local or an exact erased `T` local in an async body that contains an `await` is rejected at
  the declaration;
- a scoped lambda stored in a local survives an `await` when it captures only the frame.

### D8. `postpone` is a synthesized owning `once` lambda

`postpone target(args)`:

1. evaluates the receiver and supplied arguments into an owning `once` context, using the B7.12 Stage 5 path and
   its allocator rule;
2. synthesizes a hidden callable whose parameters are the omitted slots in canonical order, which calls the
   target;
3. releases the context after the call.

For an async target, the open completion slot is the last parameter, so the value is async-shaped and awaitable.
There is no new lowering beyond the hidden callable.

### D9. What not to copy from the bootstrap

- Lowering async in the C emitter, statement by statement. It has no executable IR, so every unhandled statement
  kind is an "unsupported async frame statement".
- The `malloc` fallback, if Q5 rules it out under the explicit-within policy.
- Completing before freeing (D5), if Q6 agrees.

## 5. Stages

Each stage ends with a local commit and these checks:

- the stage's module tests and the group 22 suite;
- `tmp/p88/all.sh` against its baseline, then only targeted reruns after a fix;
- no Windows or WSL sweep unless asked.

Goldens run through `dev/bin/campc` first. Where the bootstrap cannot be the oracle (section 8), the expectation
comes from the docs and needs owner confirmation before it is adopted.

### [x] Stage 0: rulings, bootstrap bugs, baseline

Done 2026-11-06.

- Owner decisions: Q1 to Q12, the shared suspension contract and golden IDs 22-1-31 to 22-1-43 (section 7).
- Bootstrap bugs BUG-509 to BUG-515 were filed and fixed. The Release bootstrap was rebuilt on macOS at dev
  `f4916867` (`dotnet build src/campc -c Release`, 18 s), and every `tmp/p102` repro now behaves per the docs. The
  rebuild turned up two more, filed as BUG-516 and BUG-517 (section 8). They are not part of this plan's work. Until
  they are fixed, call `within` async functions with a non-null context in goldens, and avoid `stackalloc` in any
  bootstrap oracle probe.
- A `class iter` with no `within` parameter uses the default allocator in both compilers (bootstrap C: `malloc`;
  beta probe `tmp/p102/beta` returns 6). Q5's default-allocator fallback matches it.
- Beta CLI rebuilt (`camp-cli.campbuild`, 23 s). Baseline: `tmp/p88/all.sh` at `f4916867`, 44 summaries and no
  failures, saved as `tmp/p102/all_f4916867.log` (about 5 min after a bootstrap rebuild). Skips are the empty
  placeholders (group 22: 1 passed, 30 skipped).
- B7.14 reworded in `journals/plans/B7-*.md` per Q1 (beta commit `4b1435b5`).
- Open: the dev docs edits the rulings need (the docs owner's job, not this plan's): `semantics/05` Generic
  Boundaries no longer groups async with `struct iter` for stackalloc, and the async rows of the shared contract go
  into `semantics/05` "Async And Iterator Frames" and S08.

### [x] Stage 1: declarations, attributes and resumer selection

Semantic only. Done 2026-11-06.

- Read `@noawait` and `@awaitwith` into signature flags. Add the placement diagnostics (section 3), with the
  bootstrap's text, codes in `SemanticBodyDiagnosticCode` / signature diagnostics, and `camp_service_diagnostics`.
- Reject `out` parameters on async declarations, and an unscoped retained `within`.
- Resumer selection and validation: explicit or receiver; both compatible shapes; missing, incompatible and
  multiple; required for any suspending free or static async. Store the selected `resumeAsync` symbol on the
  signature for lowering.
- `@noawait` body: reject `await`.

Goldens: **22-1-04**, **22-1-11**, **22-1-12**, **22-1-15**, **22-1-17**, **22-1-20**, **22-1-21**, and the `out`
half of **22-1-03**. Expect 22-1-21 to be hard to construct: Camp has no plain overloading ("Duplicate method name"
in `tmp/p102/b6_ambig`). Find a real ambiguity, such as an overload family or an interface plus a class member,
before writing it. 22-1-22 waits for Q2.

Results:

- New file `camp_async_declaration_bind.camp` (`validateSemanticAsyncDeclaration`, run beside the other per-signature
  validators). `SemanticCallableFlags.NOAWAIT`, `SemanticAttributeDescriptor.span`, and the selected resumer on the
  signature (`asyncResumerParameter`, 1-based, zero for the receiver; `asyncResumeMember`).
- Twelve signature codes and one body code (`NOAWAIT_AWAIT`), each with its own message. Extern, interface and abstract
  declarations share one "not concrete" message per attribute, not the bootstrap's pair.
- Resumer lookup walks the resumer's class chain and also accepts receiver functions (extension methods), so 22-1-21 is
  constructible now: a method plus a receiver function for one class is the ambiguity. Overrides count once. The
  extension half of 22-1-22 (execution) still waits for Stage 9.
- Callable types record no `this` slot, so `once void(escaped this)` is recognized from the written source text of
  the parameter. Revisit if Stage 4 needs the distinction in the type.
- Found and fixed: `await` in a bare expression-bodied lambda inside an async function was silently accepted
  (`bodyLambdaFrameAt` excludes a span equal to the lambda body).
- Fixture `semanticsExecutableDemandModel` declared an async method in a class with no resumer; it now has one.
- Bootstrap bugs filed: BUG-518 (callable-this parameter type emits `_THIS`), BUG-519 (virtual method with an
  `escaped once` parameter produces a mismatched vtable slot). Both are C emission only; beta's selection accepts both
  spellings and the override case.
- Beta gap not fixed: `@attribute within Allocator* a` does not parse in beta (the bootstrap parses it), so
  `@awaitwith` on a `within` parameter is not in 22-1-15.
- Audit of `asyncBody` exceptions: `camp_body_bind.camp` skips result conversion for an expression-bodied async
  (Stage 3 and 5), skips the missing-return check (Stage 5), and `bindSemanticLifetimes` skips the whole lifetime pass
  (Stage 6). `validateSemanticSuspendedStackalloc` already counts `await` but exempts async under the `struct iter`
  grouping instead of the `class iter` rule (Stage 6, Q4). The incremental hash only records the flag.
- Goldens activated, same lines as the bootstrap (columns too): 22-1-03 (`out` half; the multiple-result half waits for
  Stage 3), 04, 11, 12, 15, 17, 20, 21. The unscoped retained `within` rejection (`ASYNC_UNSCOPED_WITHIN`) is
  implemented but has no golden: it needs a new ID (22-1-44 asyncUnscopedWithinRejected, proposed, awaiting approval).
- Regression: `tmp/p88/all.sh` identical to the baseline except group 22 (9 passed, 22 skipped).

### [ ] Stage 2: async callable surface and `@noawait` execution

Part 1 done 2026-11-06 (beta `7aa72732`, local). Part 2 (the `thrown` completion) done 2026-11-07; the callable-value shape moves to Stage 9.

- D1: generated completion parameter in signatures, ABI expansion, the async callable type's invocation shape, and
  interface/virtual slots.
- Hide the parameter from metadata, API and source-shape diagnostics. Add a unit test proving it is absent from
  lookup and metadata (source can't observe this).
- Manual calls: explicit completion as lambda, `once` value, or split form (spike). "Async calls must use await or
  provide an explicit completion callback as the final argument."
- `@noawait` lowering: `return` and `throw` call the completion directly. No frame, no resumer.

Goldens: **22-1-01** (`@noawait` and manual completion, including expanded results such as arrays, optionals and
delegates), **22-1-13**, **22-1-23**, plus the proposed **22-1-31**.

Exit gate: if the generated parameter disturbs more source-shape consumers than expected, revisit D1 here, while it
is still cheap.

Results (part 1):

- **Generated parameter.** `bindSemanticAsyncCompletionParameter` (camp_async_declaration_bind.camp) adds `__complete`, a
  `once` callable that takes the success value (none for a void result), flagged `SemanticParameterFlags.GENERATED_COMPLETION`
  and escaped. It has a `default` initializer, so overload resolution accepts a call without it (that is the D2 "skip the slot"
  for Stage 3). Its span is empty: a span over the member made the lambda-parameter check think every name in the body was
  already declared.
- **Position.** The completion goes after the written value parameters and before the first `within`, `thrown` or
  capability slot, as the return `prep` buffer does. After a `within` it collided with the within argument's ordinal in
  `semanticExecutableAppendCall` (value ordinals against declaration indexes) and crashed at run time. This differs from the
  bootstrap's C order (`value, allocator, complete, context`) and is not observable from source.
- **Call result.** `SemanticSignatureDescriptor.asyncCallType` (void) makes `getCallResultType()` void and
  `completesThroughCallback()` true. The ABI expansion gives an async callable no result, and a call value in the executable
  body is void. Expression typing in `camp_expression_bind` still gives a call of an async callable its success type, because
  `await f()` takes it from there. Stage 3 makes a manual call void and an awaited call the success type.
- **Execution.** A body of an async callable with no `await` (a `@noawait` body or an await-free one) declares a hidden
  `_asyncResult` local, wraps its statements in a `try`, and its `finally` calls the completion with the stored result.
  `return x;` stores and leaves, so the completion runs after every cleanup and on every way out (D5 order), with no lowering
  change. Bodies with `await` are untouched until Stage 4.
- **Hidden.** `getSourceParameterCount()` and the metadata source projection skip the parameter (ordinals shift), the
  callable flag word drops `NOAWAIT` (it has no room; the attribute row carries it). Test `serviceAsyncCompletionHidden`.
- **Diagnostic.** `SEMANTIC_ASYNC_CALL_REQUIRES_COMPLETION`, reported at the call's argument list as the bootstrap does,
  unless the call is the operand of `await` or `postpone`.
- **Spike result.** The split form `f(args, completeFunction, null)` is not accepted by beta, and the bootstrap accepts it only
  for async calls. The goldens use lambdas and `once` values.
- **Exit gate.** Cleared: besides the span and ordinal problems above, only metadata and the call-result type needed changes.
  Interface and virtual dispatch of async methods work with no extra code (probe `tmp/p103/g37.camp`, awaited form is Stage 9).
- **Goldens.** 22-1-01, 22-1-13, 22-1-23 and 22-1-31 pass; 22-1-13 and 22-1-23 and the int, void, struct and control-flow parts
  of 22-1-01 print what the bootstrap prints. The optional, array and delegate results of 22-1-01 are docs-derived.
  22-1-31 covers functions and methods; the callable-value case moves to Stage 9 with 22-1-41.
- **Regression.** `tmp/p88/all.sh` matches the baseline except group 22 (13 passed) and the new service test.
- **Bootstrap bugs filed.** BUG-520 (a manual call of an async function with a `thrown` slot cannot take a lambda
  completion), BUG-521 (array and optional results), BUG-522 (delegate results), BUG-523 (`@noawait` rejected on an
  override). Beta accepts `@noawait` on an override.

Open for part 2 (owner decision **Q13**): the `thrown` slot of the completion. S08 and L15 write the completion as
`once void(T value, thrown E error)`, and the L15 lambda example calls `complete(value + amount, CalcError.ERR_NONE)`, so the
error is a by-value argument of the completion, and a manual call of the async function does not throw. The bootstrap's C is
`void (*)(void *context, int value, int error)`. In an ordinary callable a `thrown` slot is written by the callee and the
call must catch it, and beta cannot lower a callable type with a `thrown` slot at all (`once void(int, thrown int)` gives
"Unsupported type for the current lowering target"). So `thrown` means two things in a callable type. Today beta keeps the
source `thrown` parameter on the async callable (the call needs `catch`, the error goes through it, and the completion is
called with the default value), which is neither the docs nor the bootstrap.

**Q13 decided (owner, 2026-11-06).** The thrown error is a by-value argument of the completion, as S08 and L15 write it.
A manual call of an async function does not throw and needs no `catch`. A function that is resumed with an error resumes at
its own `catch` handler or `finally` block and rethrows from there, so the error reaches its own completion only if no
handler consumes it. The docs should lay this out (docs owner's edit; the bootstrap does not get every case right).
Part 2 of Stage 2 implements it: drop the source `thrown` parameter from async signatures, record the thrown type on the
signature (`generatorThrownType` mechanism), give the completion a by-value error component, seed a hidden `__thrown` local
and pass it to the completion in the `finally` (D5 order). Thrown goldens go through `await` (Stage 3+).

Bootstrap probes of the error flow (`tmp/p105`, 2026-11-06): resume at `catch` after a suspension, `finally` running before
the rethrow into the caller's completion, `catch` then `throw`, no `try` (error reaches the completion), a catch
argument, an error in a loop, a void async callee, and `finally delete` of an owned local all behave per the docs.
Filed: BUG-524 (a `catch` argument on a manual call under `within` drops the allocator argument), BUG-525 (a tail
`return await` inside `try`/`catch` bypasses the handler), BUG-526 (a tail `return await` forwards the completion when the
`thrown` shapes differ). Not filed, same class as the existing unsupported constructs: `t = await f()` (assignment form),
`return await f()` with a pending `finally` or `finally delete`, `await` in an `if`, and `await` in a `finally` with an
error in flight; the oracle covers only declaration and expression-statement awaits there.

Results (part 2, 2026-11-07, after the bootstrap rebuild at dev `2e5bd4e0` that fixed BUG-518..526):

- **Thrown slot.** `retireSemanticAsyncThrownParameter` (camp_async_declaration_bind.camp) runs after the Stage 1 validator. The
  written `thrown` parameter is removed from the signature (`SemanticSignatureSet.removeParameter`, which also shifts the later
  ordinals) and its type is kept as `SemanticSignatureDescriptor.asyncThrownType`. The generated completion becomes
  `once void(T value, E error)`, with the error an ordinary by-value component, not a `thrown` component: this lowers as
  `void (*)(void *, T, E)`, the bootstrap's C. A call of the async function does not throw.
- **Lambdas.** A completion lambda written `(int value, thrown int error) => ...` is accepted because the lambda takes every
  parameter flag from its target, and `error` reads as a value. A callable *value* typed `once void(int, thrown int)` is a
  different type and is rejected with the ordinary shape diagnostic (the bootstrap miscompiles it); that is the Stage 9
  callable-value shape.
- **Body.** `bodySignatureHandlesThrown` accepts `asyncThrownType`. The executable layer seeds a hidden `__thrown` local
  (`state.generatorThrown`, so `throw`, uncaught calls and error checks reuse the generator machinery), and the completion
  `finally` passes `_asyncResult` and `__thrown`, after every cleanup (D5).
- **Goldens.** 22-1-02 activated (throw, catch, catch then rethrow after `finally`, void async function, propagation from an
  ordinary call). Bootstrap prints the same except the propagation case (BUG-527, filed). With the fixed bootstrap 22-1-01,
  22-1-13 and 22-1-23 print the same as beta, so 22-1-01's optional, array and delegate cases now have an oracle.
  Service test `serviceAsyncThrownIsCompletionArgument` covers the signature contract.
- **Regression.** `tmp/p88/all.sh` matches the baseline; group 22 has 15 passed, 18 skipped.
- **For later stages.** Stage 3 must let `await f(catch auto err)` bind the catch argument to `asyncThrownType`, since the
  signature has no `thrown` parameter any more. Stage 10 must show the retired `thrown` slot in metadata, API and hover
  (today the source row is gone). The error across an `await` (resume at `catch`/`finally`, rethrow into the function's own
  completion) is Stage 5; the bootstrap behaves per the docs for it (probes `tmp/p105/t1..t5`, `u1b`, `u3`).

### [x] Stage 3: await typing (done 2026-11-07)

Semantic only.

- D2: awaitable resolution for async declarations, async callable values and ordinary functions with a final
  `once` callback. Result typing; `auto` from `await`. Remove the "not modeled yet" exception at
  `camp_body_bind.camp:1749`.
- Shape diagnostics with the bootstrap's text: missing callback, not `once`, non-void, `out`, two thrown, two
  results.
- `thrown` propagation rules at the site: an uncaught error needs the async body's own `thrown` slot (reuse
  UNHANDLED_THROWN_ERROR); `catch` arguments.
- Await-site collection and ordinals.

Goldens: proposed **22-1-32**, plus the multi-result half of **22-1-03**.

**Results (2026-11-07).**

- **Shape resolver.** `camp_await_bind.camp`: `semanticAwaitableShape` gives the problem, the success type and the error type of a
  callee. An async callable takes them from its signature (`resultType`, `asyncThrownType`); any other callee is awaitable
  when its last value parameter is a `once` callable that returns void, has no `out` slot, at most one `thrown` slot and at most
  one other value. Seven new body diagnostics (`AWAIT_NOT_CALL`, `AWAIT_MISSING_CALLBACK`, `AWAIT_CALLBACK_NOT_ONCE`,
  `AWAIT_CALLBACK_RETURNS`, `AWAIT_CALLBACK_OUT`, `AWAIT_CALLBACK_TWO_THROWN`, `AWAIT_CALLBACK_TWO_VALUES`) are reported at the
  await, on the same lines as the bootstrap. They only report at a valid site, so an `await` in a lambda or a `@noawait` body
  gives its existing error alone.
- **Resolution.** An awaited call resolves with the arguments written; if that finds no callee it resolves again with one
  typeless trailing argument for the completion, so an ordinary function whose callback has no default matches
  (`await loop.delayAsync(1)`). Known gap: an awaited ordinary function declared on a *base class* is only found by the first
  attempt. Overloaded names get the result type but not the shape diagnostics (those run for a single named candidate).
- **Typing.** `await` takes the success type, or void; a call that supplies its completion has type void (`asyncCallType`); a
  call that omits it keeps the success type so its use adds no second error. `auto x = await voidCall()` reports
  `AUTO_TYPE_NOT_INFERRED`. A wrong shape keeps the operand's type so nothing cascades.
- **Errors.** `bodyCallErrorSlot`: the awaited callee's completion error when it has one, else the callee's own `thrown`
  parameter. An uncaught error at the site is `UNHANDLED_THROWN_ERROR` unless the await has a `catch` argument, a `try` handles
  it or the async body's `asyncThrownType` accepts it. `catch auto err` takes the completion's error type and
  `validateSemanticCatchTarget` checks a written target against it. The bootstrap rejects `catch` on an ordinary callback's
  error ("too many arguments") and reports no unhandled error for it; beta follows the docs there (no golden).
- **Await sites.** `SemanticBodySummary.awaitSiteCount` counts the valid sites of an async body, and
  `semanticAwaitSiteOrdinal(tree, body, awaited)` numbers them in completion order (an inner `await` first). Stage 4 uses the
  ordinal as the state number. Test: `semanticsAwaitSitesAreNumberedInCompletionOrder`.
- **Goldens.** 22-1-32 awaitableShapeRejected (new, approved ID). The multi-result half of 22-1-03 cannot share its file: a
  body error is not reported beside a declaration error. 22-1-32 holds the two-success-values case instead.
- **Regression.** Group 22: 16 passed, 18 skipped; semantics 40 passed; the rest matches the baseline.
- **Not done here (by plan).** Awaiting an async callable *value* (Stage 9); lowering of any await (Stage 4).

### [x] Stage 4: frame and resumption for straight-line code and loops (done 2026-11-07)

Start with a spike: one frame field written in `ENTRY` and read in `RESUME` after an inline round trip through the
Waystone verifier, plus `COMPLETE_N` taking a function address of a hidden body.

- The suspension-kind parameter on the generator code (D3), with group 23 unchanged.
- D3 frame seeding and layout, on both pipelines (the seeding sites in the lambda plan section 9).
- D4 bodies: `ENTRY`, `RESUME` dispatch, `COMPLETE_N`, both resumer shapes, and a receiver resumer.
- D5 terminal order, and frame free through the retained allocator.
- Await statement forms (declaration, assignment, expression statement) in straight-line code, `while`, `for` and
  `do`.
- Demand: walk the hidden bodies so callees used only after an `await` are lowered (lambda plan section 9,
  "Demand").

Goldens: **22-1-05**, **22-1-06**, **22-1-07**, **22-1-08**, **22-1-14**, **22-1-16**, **22-1-18**, **22-1-19**.

**Results (2026-11-07).**

- **Frame.** An async member whose body (outside lambdas) has an await and is not `@noawait` gets a class state `<fn>Frame`
  (`ASYNC_STATE`) built like a class iter state: `__state`, `__this`, `allocator`, params, lifted locals, plus `__complete`
  and per-site `__result_N` / `__error_N` typed from the `complete_N` signature. Members: `resume` (`ASYNC_RESUME`) and hidden
  `complete_N` per site. `semanticGeneratorStateKind` decides from `semanticAsyncAwaitSites` (syntax only, completion order).
- **Bodies.** `ENTRY` is the declaration (allocate frame through the default or retained `within` allocator, store, call
  `resume`). `RESUME` dispatches on `__state` with a try around the body whose finally copies `__complete`, frees the frame
  through the retained allocator, then calls the completion (D5). `COMPLETE_N` stores value and error and calls the resumer's
  `resumeAsync` with `BOUND_METHOD(resume, frame)`; the resumer is the `@awaitwith` parameter's field or `__this`; both the
  ordinary and the async-void shapes work.
- **Await lowering.** Store the state number, call the awaited function with `BOUND_METHOD(complete_N, frame)` as its
  completion, `SUSPEND` (no value), `RESUME`, read `__result_N`. `SUSPEND` with no value lowers to a plain return.
- **Positions.** Only whole declaration initializers, the right side of an assignment statement, a `return`/`await` statement,
  an expression statement and an expression body are lowered; anything else was the located error `AWAIT_POSITION`
  (`SEMANTIC_AWAIT_POSITION`). General positions are Stage 9b (Q8, D6a). The internal test
  `semanticsAwaitSitesAreNumberedInCompletionOrder` now expects that error for its nested awaits and counts sites on a flat body.
- **Goldens.** 22-1-05, 06, 07, 08, 14, 16, 18, 19 pass (group 22: 24 passed, 10 skipped). Against the bootstrap: 06, 14, 16,
  18, 19 match exactly; 05 and 07 match on variants without the forms the bootstrap cannot compile (assignment, `return await`
  of an ordinary callee, `do` with an await); 08 differs only by the D5 order (Q6: the frame is freed before the completion).
- **Bootstrap bugs filed.** BUG-528 (async void with an await never calls its completion), BUG-529 (interface-typed `within`
  ignored for the frame), BUG-530 (`return await` of an ordinary callback after another await emits undeclared names).
- **Not done here (by plan).** Errors and rethrow at await sites, cleanup and control flow across await (Stage 5); tail
  forwarding (Stage 7; `return await` uses the ordinary frame path); overloaded-name, interface, virtual and generic async
  awaits (Stage 9). An overloaded-name call gets no `complete_N` signature.
- **Regression.** Full sweep: only group 22 changed (16 to 24 passed); semantics 40 passed, service 65.

### [x] Stage 5: control flow, errors and cleanup across await (done 2026-11-07)

- `await` in `if`/`else`, `switch`, `foreach` (array and iterator sources), nested loops, `break`/`continue` after a
  resume, and labels/`goto` around an await.
- Errors: rethrow into the body; `catch` argument; `try`/`catch` around an await; `throw` after an await; return
  from inside nested blocks.
- Cleanup: `finally` and `finally delete` spanning an await. `within` blocks spanning an await keep their allocator
  in the frame (as phase 4 of the iterator plan did).
- `await` in a `finally` block: diagnose or support (Q7).

Goldens: **22-1-02**, plus proposed **22-1-33**, **22-1-34** and, by Q7, **22-1-35**.

**Results (2026-11-07).**

- **Error delivery.** The completion of an async callee passes its error as a plain last component, which no `thrown` marks,
  so `complete_N` now names that parameter `error` without the `THROWN` flag (`bindSemanticAwaitCompletion`); an ordinary
  callback's `thrown` slot keeps the flag. `semanticAsyncLowerComplete` stores any parameter named `error` into `__error_N`
  (before this, both components went to `__result_N`). After `RESUME`, `semanticAsyncLowerAwaitError` stores `__error_N` into
  the destination and checks it like the error of an ordinary call: a `catch` argument of the await takes it, otherwise the
  nearest handler, otherwise the function's own `__thrown` slot (the completion). A `catch` argument is never passed to
  the call; it is a declaration (`catch auto e`, `catch int e`), a discard or a local of the same or a wider type. A `catch`
  target that is not a local of the function is not supported yet.
- **Typing pass.** The body of an async function that awaits is typed as an ordinary body before the frame is laid out; it now
  gets a `__thrown` local like the real pass, so an ordinary call that propagates an error no longer fails that pass (the
  failure was silent and left the `__result_N` fields untyped).
- **Within.** The `allocator` field of the frame is the ambient context of `resume`, so `new` in a function with a `within`
  parameter allocates through it after every resume. A `within (x) { ... }` block that spans an await already worked.
- **Await in `finally`** (Q7): `AWAIT_IN_FINALLY` / `SEMANTIC_AWAIT_IN_FINALLY`, located at the await, mirroring
  `YIELD_IN_FINALLY`. The bootstrap accepts it.
- **Checks.** An async function with a result now gets the missing-return check, and an expression-bodied one the result
  conversion check (both were skipped for every async body).
- **Control flow** needed no new lowering: `if`/`else`, `switch`, `while`, `for`, `foreach` over arrays and iterators, `break`,
  `continue`, `goto` and nested returns resume correctly through the generator machinery.
- **Goldens.** 22-1-02 (extended: error across an await and the `catch` argument forms), 22-1-33, 22-1-34, 22-1-35 pass
  (group 22: 27 passed, 10 skipped). Against the bootstrap: 02 and the loops/foreach/ordinary-callback part of 33 match;
  34 matches apart from the D5 order (Q6); the bootstrap cannot lower `if`, `switch` or `goto` in an async frame, so those
  were checked by hand. `async void` with an await is not in the goldens (BUG-528).
- **Beta bug found, not fixed.** A callable local named `next` in one function (`auto next = this.first; next();`) makes a
  `struct iter` in the same file fail to bind (its parameters stop resolving). Reproduced without async; the goldens avoid
  the name.
- **Regression.** Full sweep: only group 22 changed (24 to 27 passed); semantics 40 passed.

### [x] Stage 6: lifetimes across suspension (done 2026-11-07)

- D7: lifetime pass over async bodies; reads after an await; prep temporaries; scoped allocator retention; resumer
  lifetime; the implicit escaped contract (Q3).
- The shared contract rows: `stackalloc` as in `class iter` (Q4; beta's unassigned-after-await check already
  exists and gains the alias rule), by-value escaped-class locals, exact erased `T` locals at the declaration, and a
  scoped lambda capturing only the frame.

Goldens: **22-1-09**, **22-1-10**, and proposed **22-1-36** and **22-1-43**.

**Results (2026-11-07).**

- **The lifetime pass ran on no async body before this stage** (`bindSemanticLifetimes` returned at once for them), so
  even `return` of a local view and by-value escaped-class locals went unchecked. It now runs on every async body.
- **Suspends flag.** `SemanticCallableFlags.SUSPENDS` (set in `signatureCallableFlags` from the declaration syntax, with
  `semanticMemberAwaitSites`) marks an async whose body awaits. `semanticSignatureKeepsArguments` is true for it and for a
  `class iter` factory, and drives the exported contract (`semanticParameterEscaped`, implicit escaped receiver) and the call
  site: a scoped argument, resumer, completion or receiver passed to a suspending async is rejected; an async that never
  suspends keeps the ordinary scoped contract.
- **Inside a suspending body.** Parameters and the receiver carry escaped facts (Q3); a parameter written `scoped` stays
  scoped and a read after an await is `SEMANTIC_LIFETIME_SCOPED_ACROSS_AWAIT`. A local that is read after an await (checked
  with the stackalloc read-after-suspension flow, now counting await expressions and loops) cannot be stored a value that lasts
  one resume (`SEMANTIC_LIFETIME_ASYNC_LOCAL`); a `foreach` with an await in its body rejects a scratch source
  (`SEMANTIC_LIFETIME_ASYNC_FOREACH`); stackalloc arrays and pointers are unassigned after an await, and a `finally` capture
  that an await can follow is checked, as for a `class iter`. A scoped lambda that captures stackalloc storage is scratch; one
  that captures lifted locals survives the await. The async codes are new rather than reusing the `class iter` ones, whose
  text names the iterator; shared logic takes the suspension kind.
- **Already general:** by-value escaped-class locals (`ESCAPED_FRAME_STORAGE`), exact erased `T` locals
  (`ERASED_LOCAL_REQUIRES_STACKALLOC`).
- **Goldens.** 22-1-09, 10, 36, 43 pass (group 22: 32 passed, 8 skipped). 43 matches the bootstrap exactly; 09, 10 and 36 are
  docs-derived where the bootstrap differs: it treats an unannotated parameter as scoped (Q3 differs by decision), reports an
  alias at its read, and accepts an array-literal local, a finally capture and a scratch foreach source. 22-1-33's array-literal
  `foreach` source became a view of a `fixed` buffer, the same output, because the literal is rightly rejected now.
- **Bootstrap bug filed:** BUG-531 (a scalar copied from stackalloc scratch is treated as stack-backed after an await).
- **Regression.** Full sweep: only group 22 changed (28 to 32 passed).
- **Not done.** The ordinary `return` path of a suspending async keeps the ordinary rules (a returned view of a local is
  rejected); no golden covers it. Metadata for the implicit contract is Stage 10.

### [x] Stage 7: tail await forwarding (done 2026-11-07)

- Detect `return await g(...)` with a matching result, thrown slot, capability order and lifetimes, and no pending
  cleanup, enclosing `try`, `within` block or retained allocator obligation. Pass the caller's completion through.
  A body whose only awaits are forwarded gets no frame.
- Otherwise use the ordinary frame path, and prove it with a cleanup-observing case.

Goldens: **22-1-24**, **22-1-25**.

**Results (2026-11-07).**

- **Two-part test.** `semanticAwaitIsTail` (syntax, `camp_await_bind.camp`) accepts an `await` that is the whole operand of
  a `return` or the whole expression body, with no enclosing `try`/`catch`/`finally`/`foreach`/`within` or lambda, no
  `within` in the operand, and no `finally` or `finally delete` written before it. `semanticAsyncForwardable` (executable
  binder) then needs the callee's completion type to be *the same type* as the function's own completion, which covers
  result shape, error type and capability slots at once, and no `catch` argument. An unequal type (a different error, or a
  result that needs a conversion) takes the ordinary frame path.
- **A function forwards only when every one of its awaits does** (`semanticAsyncForwardOnly`). Expansion decides the frame
  from syntax before signatures are bound, so the frame type, `resume` and the `complete_N` members are still declared;
  for a forward-only function the entry runs as an ordinary function (the role becomes `NONE`) and `resume` and
  `complete_N` are left empty. No frame is allocated and the resumer is never called. A body with one real await and a tail
  await keeps the ordinary path for both.
- **Lowering.** The plain async path (`semanticAsyncSeedCompletion`) now also accepts a body with forwarded awaits. The
  tail `return await g(...)` makes the call with the function's own `__complete` as the completion
  (`semanticAsyncLowerForward`), sets a hidden `__forwarded` local and returns; the `finally` that completes the body is
  guarded by `__forwarded == 0`, so a completion that was handed on is not called twice, while an error raised before the call
  still completes the function. Ordinary `return value` beside it completes directly as before.
- **`return await` of a void callee in `async void`** was rejected as a value returned from a void function; it is accepted
  now (`bodyReturnsVoidAwait`), as in the bootstrap fixture.
- **`SUSPENDS` is unchanged:** a forward-only function still counts as awaiting for the Stage 6 contract, because the
  forwarded callee may suspend with the function's arguments.
- **Goldens.** 22-1-24 matches the bootstrap (apart from the `thrown` completion lambda it cannot write); 22-1-25 is
  docs-derived (the bootstrap cannot lower it). Group 22: 34 passed, 6 skipped.
- **Observed, not fixed:** a global class variable declared by value (`Resumer resumer;`) traps when a field is read in
  `main` of a beta-built program (status 10); the goldens use `new`. Not an async issue and not investigated.
- **Not done.** Forwarding from inside a frame body (a body that also awaits into a local) and forwarding across a
  `catch` argument are left to the ordinary path.

### [x] Stage 8: `postpone` (done 2026-11-07)

- D8 for functions, methods (receiver captured), async targets and `@awaitwith` slots.
- Diagnostics: non-call operand; named slot.
- Evaluation at postpone time; release after invocation.

Goldens: **22-1-26**, **22-1-27** (by Q9), **22-1-28**, **22-1-29**, **22-1-30**.

**Results (2026-11-07).**

- **A `postpone` is a generated owning `once` callable.** Expansion seeds one hidden symbol per `postpone` expression beside
  the lambda seeds (`appendLambdaSeeds`). `bindSemanticPostpones` (`camp_postpone_bind.camp`) runs after the body nodes are
  bound: it resolves nothing itself, but takes the call's selected callee and builds the callable type
  `once R(open value slots)` (`semanticPostponeCallable`), appends the hidden lambda signature with the open slots as its
  parameters (`__open<N>`), and keeps one capture record per receiver and per written argument (`__postponed<N>`, typed as the
  parameter it fills) with an info record `heldEscaped` + `owning`. Everything after that is the B7.12 lambda path: the
  creation site is a `LAMBDA` value with a heap context allocated through the allocator active where the `postpone` is
  written (Q10), and the thunk frees the context after its call.
- **Resolution leaves slots open.** A call that matches no overload with the arguments written is retried with 1 to 8 typeless
  trailing slots (the way the awaited completion is), and the "needs more arguments" check is waived for a postponed call, so
  `postpone add(5)` selects `add(int, int)` and `postpone add3(1)` selects `add3(int, int = 10, int = 100)` with the
  defaulted slots open (Q9). An async target keeps its generated completion as the last open slot.
- **The thunk re-lowers the call itself.** The body of the hidden callable is the postponed expression, whose operand is the
  call; `semanticExecutableAppendCall` reads the receiver and the written arguments from the capture locals and the slots
  after them from the callable's own parameters (`state.postponedCall`). Everything else about the call (hidden `within`,
  completion and resumer slots, conversions) is the ordinary call lowering.
- **Lifetimes.** A `postpone` expression is `ESCAPED`, so it can be returned, stored, passed to an `escaped once` and
  deleted. A pointer-bearing receiver or argument that is not escaped is `POSTPONE_ESCAPED_CAPTURE` (the escaped-lambda
  rule: `this` of a method needs `escaped this`).
- **Diagnostics.** `POSTPONE_NOT_CALL`, `POSTPONE_NAMED_SLOT`, `POSTPONE_UNSUPPORTED_SLOT` (an `out` or `catch` argument, a
  callee with `in`/`out`/`thrown`/`prep` slots, capability evidence, generic callees, a method called without a written
  receiver) and `POSTPONE_ESCAPED_CAPTURE`.
- **Goldens.** 22-1-27 and 22-1-29 match the bootstrap; 22-1-26 matches it except the receiver line (BUG-532); 22-1-28 is
  docs-derived (the bootstrap does not use the `within` allocator for the context); 22-1-30 is beta's own diagnostics. Group
  22: 39 passed, 1 skipped; the full sweep differs from the Stage 7 baseline only by that line.
- **Bootstrap bugs recorded:** BUG-532 (receiver read at invocation, not captured) and BUG-533 (a postponed callable that
  outlives its function reads lost captures). A1 (arguments evaluated at invocation) is fixed in the rebuilt bootstrap.
- **Not done, deliberately.** `await later()` on a postponed value is Stage 9 (22-1-41); 22-1-29 invokes the callable by hand
  with a completion. Generic callees, implicit-receiver method calls and `in`/`out`/`thrown` slots are diagnosed, not lowered.
- **Observed, not fixed:** a lambda literal passed as an argument to a call made through a callable value (`f((int v) => ...)`)
  fails in beta with a bare "Parser resource limit reached" / "semantic analysis failed"; the goldens assign the completion to a
  `once` local first (as 22-1-23 does). Not postpone-specific and not yet filed.

### [x] Stage 9: composition (9a done 2026-11-07, beta 8ddfd9d3; 9b done 2026-11-07)

- Async interface, virtual and abstract methods awaited through the interface and the base (the bootstrap emits
  invalid C).
- Async properties (`box.Value()`, bootstrap `async_noawait_runtime`).
- Generic async bodies retaining `sizeof`, `typenameof` and `vtableof` evidence in the frame (bootstrap
  `async_phase11_integration_runtime`), and `stackalloc T` across an await (B7.14 "erased-local lifetime"). The
  erased-local rejection itself is Stage 6.
- `new delegate` lambdas filling `escaped async` (`lambda_escaped_async_callable`, its `_invalid` twin).
- `await` on async callable values and on postponed async values.
- Extension resumers (Q2).
- **9b:** `await` in every expression position, in evaluation order and with short-circuiting (Q8 as amended 2026-11-07, D6a).
  Not done in 9a: the interim rule below is replaced.

Goldens: **22-1-22**, plus **22-1-37** to **22-1-42** (9a; 22-1-42 is rewritten by 9b), and **22-1-46** to **22-1-48** (9b); 22-1-35 gained an `await` nested in an expression within `finally`.

**Results (2026-11-07).**

- **Async callable types are stored expanded.** `async R(P, thrown E)` is bound (`semanticExpandAsyncCallable`, camp_type_bind) to
  kind ASYNC, related type void, components P plus a completion `once void(R?, E?)` after the last value component; the `thrown`
  slot is removed. Bit `SEMANTIC_ASYNC_COMPLETION_ERROR` (0x80000000) in the thrown mask records that the completion carries
  an error (`asyncCompletionHasError()`), so rebuilds keep it. `semanticAwaitableShapeOfCallable` reads the shape of such a
  value; a lambda for an ASYNC target takes one parameter per component, the completion included. A named function does not
  convert to an async value (as in the bootstrap); only lambdas do.
- **Await through a callable value.** Typing (`expressionAwaitedValueCalleeType`), validation (`validateSemanticCallableValueCall`)
  and lowering (`semanticAsyncOperandShape`, the awaited-completion argument in `semanticExecutableAppendIndirectCall`) accept
  a call through a local or parameter. `catch` arguments are excluded from the argument count. An awaited error with no
  catch is checked against the enclosing handlers or thrown slot.
- **Async properties.** `await box.Value` resolves the getter with one extra argument for the completion; the generated
  completion parameter is not counted when classifying a property accessor. Lowered as a direct call.
- **Flag fix.** `signatureDeclarationHasModifier` looks only at the declarator's own modifiers, so an `async` callable type
  in a parameter or result no longer marks the function async.
- **Generic frames.** The frame is a plain class; `scalarLoadPersistedClassCapability` falls back to the receiver's class
  (`scalarThisClass`), so frame members read the `_sizeof_T`, `_typenameof_T` and `_vtableof_T_I` fields.
- **Q8 positions (interim, superseded by 9b).** 9a accepts an `await` inside a larger expression only when the statement is
  an expression statement, declaration, `return`, `throw`, `if`, `switch` or `await` statement, every operand before it is a
  literal, name, `this` or earlier await, it is evaluated unconditionally and it is not in a loop condition, lambda or
  `finally` (`semanticAwaitInStableExpression`, which hoists the await ahead of its statement). Anything else is
  `AWAIT_POSITION`. **The owner ruled on 2026-11-07 that this is wrong:** legality may depend only on the enclosing scope,
  and evaluation order and short-circuiting must be respected (D6a). The hoisting is also not a valid lowering for
  conditional or repeated evaluation. 9b removes `semanticAwaitInStableExpression` and the expression-shape part of
  `AWAIT_POSITION` (the diagnostic stays for scope: `finally`, non-async lambda).
- **Goldens.** 22-1-22 and 22-1-37 match the bootstrap; 22-1-38 matches it except the witness call (BUG-535); 22-1-39 is
  the bootstrap's `lambda_escaped_async_callable` with a `within` allocator and releases added; 22-1-40 is beta's own
  diagnostics; 22-1-41 and 22-1-42 are docs-derived; 22-1-42 covers only the interim positions and is revised by 9b. The internal unit test
  for await sites now expects the nested form to bind.
- **Bootstrap bugs recorded:** BUG-534 (`@awaitwith` on virtual/override methods), BUG-535 (vtableof witness in a frame).
- **Not done.** Await through a member or field callee (`obj.cb()`), tail forwarding through a value callee and
  `in T value` erased parameters in a suspending frame. Awaits in loop conditions, behind earlier calls or under
  `&&`/`||`/`?:` are **required** (D6a) and are the work of 9b; they are not a decision to leave undone. 22-1-46
  awaitPositionRejected is withdrawn.
- **Observed, not fixed (beta):** `IWork* work = new Impl();` traps (assign through a class-typed local first); a parameter
  `within escaped Counter*` together with `new delegate` traps; a lambda literal passed to a call through a callable value
  fails with "Parser resource limit reached"; a global by-value class variable traps; `catch` after a lambda completion
  is "Unsupported method body syntax"; `delete` of an escaped delegate needs `within (allocator)` to release through it.

#### Stage 9b: `await` in every expression position (owner ruling 2026-11-07, DONE 2026-11-07)

1. File the bootstrap bug (await in any larger expression is not lowered; short-circuit and conditional evaluation
   included) and wait for the fix, per the owner. Probes `tmp/p111/f1`..`f6`, `sc1`, `sc2`.
2. Remove `semanticAwaitInStableExpression` and the expression-shape tests in `semanticAsyncAwaitPositionSupported`
   (camp_await_bind.camp). Keep `AWAIT_POSITION` only for scope reasons (`finally`, non-async lambda); reword its message.
3. Implement D6a in the async body lowering: a rewrite pass producing frame temporaries and branches for `&&`, `||`, `?:`,
   loop-condition re-evaluation, lvalue targets and call arguments, then the existing ENTRY/RESUME machinery.
4. Settle the open design items in D6a with bootstrap probes (temporary ownership on an awaited error, `catch auto`
   ordering, `out` address stability).
5. Goldens: rewrite 22-1-42 (O) to the D6a coverage; the old rejected-position cases disappear, and a diagnostic golden
   for the remaining scope rule is already 22-1-35 (`finally`) plus a non-async-lambda case to add there if the owner
   approves. Update the unit test `semanticsAwaitSitesAreNumberedInCompletionOrder` if site numbering changes.
6. Group 22 and the full sweep; checklist and plan; local commit.


**Results of 9b (2026-11-07).**

- **Design.** Syntax-only analysis in `camp_await_spill.camp` decides which operands must be kept across a later `await`
  of the same expression: binary operands, call arguments (not `out`/`catch`), index operands, cast operands, value-prefix
  operands and a call-result receiver with a member call. An operand needs a spill only if an await follows it inside its
  innermost scope (an await operand, an arm of `?:`, the right-operand region of `&&`/`||`, else the statement), so
  conditionally evaluated operands are never evaluated early. Expansion seeds a frame field keyed at the operand's own span
  (`appendAsyncSpillFields`); the lowering stores the operand into the hidden local and reads it back
  (`semanticAsyncSpillOperand`). The result of `&&`, `||` and `?:` that holds an await is a hidden local keyed at the operator
  token.
- **Branching.** `a && R` / `a || R` store `a`, then an `IF` holds R in its own block; `c ? x : y` lowers the condition and an
  `IF` with an arm per block; a statement-level conditional has no temporary.
- **Loops.** `while`/`for` with an awaiting condition become `WHILE(true)`/`FOR(true)` with the condition evaluated inside the
  body block followed by `IF(c){body} else {BREAK}`; `do`-`while` runs the body first through a first-pass flag; the `for`
  increment is lowered into its own block; `continue` returns to the top of the pass.
- **Removed.** `semanticAwaitInStableExpression` and the other interim position tests, and the `AWAIT_POSITION` diagnostic
  (scope rules stay with the existing `finally` and non-async lambda diagnostics). Unary `await`/`postpone` detection uses
  the node's own prefix only.
- **Bootstrap.** BUG-534, 535 and 536 are fixed in dev (release build at bfa9595f). 22-1-46 and 22-1-47 match it exactly;
  22-1-48 differs only in the frame-release/completion order (Q6); 22-1-42 matches except a struct-valued call result as a
  receiver across an await, recorded as **BUG-537**.
- **Known limits.** A plain place read in a compound assignment (`x += await f()`) is not separately spilled (aliasing edge
  case, untested). Ownership of a `new` temporary on a later failing await and `out`/`ref` address stability follow ordinary
  semantics. Await through a member/field callee, `in T value` erased parameters in a frame and tail forwarding through value
  callees remain unsupported (9a).

Stage 9 is complete. Stage 10 is next.

### [x] Stage 10: metadata, API and closure (done 2026-11-07)

- Metadata: async flag, `@awaitwith`/`@noawait` attributes, the async callable newtype kind, and no generated
  declarations (S08 "Metadata And API"). API header shows the source async shape. Golden **24-2-08-apiAsyncSurface**
  (group 24 placeholder) and unit tests at the metadata layer.
- `camp.wir-map` origins for the hidden bodies, frame and helpers.
- One `camp-cli` build/run case through B7.9 (an export async function called through its C ABI), as B7.14 asks.
- Remove or use the `ASYNC_STATE`/`AWAIT` placeholders.
- Update CHECKLIST (purposes rewritten from the conceptual stubs), B7.14 criteria and B0. Commit with trailer
  `Beta-Stage: B7.14`. Run `all.sh`. A Windows and Linux sweep is the owner's call.

**Results (2026-11-07).**

- **Frames are hidden, as D1 says.** Until now the frame class, its fields and `resume` were ordinary declaration
  expansions: source could write `totalFrame*`, and metadata listed the frame with its `create`, `destroy`, `op_initnew`
  and `op_delete`. The frame type is now ABI-only (no Camp lookup) and the frame, its fields, `resume` and its lifecycle
  members are `LOWERING_MAP_ONLY` (`campExpansionStateSerialization`, `campExpansionAsyncFrameOwner`; the lifecycle seed
  copies the serialization of a hidden owner). The members keep their lookup so lowering can find them by name; they are
  reachable only through the unnameable frame. Native names still take part in collision checks.
- **Metadata of a function that awaits could not be emitted at all.** `SemanticCallableFlags.SUSPENDS` (131072) leaked into
  the 16-bit callable flag word and the frame's callables and fields had no declaration rows. The projection now masks
  `SUSPENDS` with `NOAWAIT`, skips the callables of hidden symbols (`campMetadataSignatureHidden`) and the fields of hidden
  types.
- **The retired `thrown` slot is back in the source shape.** The signature keeps the written parameter
  (`asyncThrownParameter`); the metadata projection inserts it at its written position, flagged `THROWN`, and counts it in
  the callable's parameter count. The signature itself still has no `thrown` parameter.
- **Two Stage 2 bugs found by the module suites that `all.sh` does not run (camp-metadata, camp-packages, camp-build,
  camp-target, camp-workspace, camp-expansion).** (1) `bindSemanticAsyncCompletionParameter` was called with
  `parameterOrdinal++` for every callable with a compiler slot, so a non-async `find(..., within allocator)` got a gap in its
  parameter ordinals and the erased projection failed (`metadataErasedViewerShapes`); the ordinal now advances only when the
  completion is added. (2) `GENERATED_COMPLETION` (1024) shared a bit with the metadata `escaped` parameter flag; it is now
  4096, above what metadata can store. `tmp/p112/all10.sh` runs every module and every group.
- **Placeholders.** `LoweringValueCategory.ASYNC_STATE` and `LoweringOpcode.AWAIT` are removed; async frames lower through the
  shared suspension machinery. The lowering model test counts follow.
- **Tests.** `metadataAsyncSurfaceProjection` (callable and parameter rows with the `thrown` slot, `@noawait` and
  `@awaitwith` attribute rows, no `__complete` and no frame declarations, the async callable kind), `serviceAsyncFrameHidden`
  (hidden completion callbacks and frame symbols trace to the async declaration, no lookup, not in JSON),
  `cliBuildRunAsyncProject` (build and run through the installed commands: exit 25), and golden **24-2-08-apiAsyncSurface**
  (a producer project with an exported function, method, `thrown` function, `@noawait` function and callable value, awaited
  from a consumer project).
- **Bootstrap.** BUG-538 (recorded, dev `e1d57572`): the generated API of an async function with `@awaitwith` is rejected by
  its own consumers, so 24-2-08 has no bootstrap oracle; its output was derived by hand and checked against the language
  rules. BUG-537 (struct-valued call result as a receiver across an await) is also open.
- **Observed, not fixed (beta).** An imported function that has a `within` parameter and returns a callable value
  (`escaped delegate int() make(int start, within Pool pool)`, async or not) fails lowering with `INVALID_REFERENCE`
  (bare `make(3);` in the consumer); a local function does not. The golden avoids it by using the default allocator.

## 6. Golden map

### Existing placeholders

| Golden | Kind | Stage | Bootstrap oracle |
|---|---|---|---|
| 22-1-01 asyncCompletionResult | O | 2, 4 | `async_frame_runtime`, `async_noawait_runtime`; expanded results: no fixture, probe first |
| 22-1-02 asyncCompletionError | O | 5 | `async_phase11_integration_runtime`, `tmp/p102/a2_try`, `a7_throw` |
| 22-1-03 asyncInvalidOutputs | E | 1, 3 | `async_resumption_stage1_invalid` line 25, `async_stage12_invalid` line 8, `async_await_stage12_invalid` |
| 22-1-04 awaitOutsideAsync | E | 1 | `async_await_stage12_invalid` line 19 (beta has its own wording); add a sync lambda; an async-owner lambda has no oracle (section 8, A5) |
| 22-1-05 awaitedCallContinuation | O | 4 | `async_frame_runtime`, `async_update_ops_runtime` |
| 22-1-06 inlineAsyncCompletion | O | 4 | `async_frame_runtime` (inline resumer) |
| 22-1-07 delayedAsyncCompletion | O | 4 | `tmp/p102/a6_deferred` (resumer stores the continuation, run later) |
| 22-1-08 asyncFrameAllocator | O | 4 | none: the bootstrap ignores a custom `within` allocator (A2); docs-derived |
| 22-1-09 asyncSuspendedLifetime | E | 6 | none: the bootstrap accepts L15's error case (A3); docs-derived |
| 22-1-10 asyncPrepLifetime | E | 6 | none known; probe in Stage 6 |
| 22-1-11 noawaitBodyRestriction | E | 1 | `async_resumption_stage1_noawait_body_invalid` |
| 22-1-12 noawaitPlacement | E | 1 | `async_resumption_stage1_invalid` lines 1-12 |
| 22-1-13 noawaitNoResumer | O | 2 | `async_noawait_runtime` |
| 22-1-14 awaitwithParameter | O | 4 | `async_frame_runtime` |
| 22-1-15 awaitwithInvalidPlacement | E | 1 | `async_resumption_stage1_invalid` lines 15-25 |
| 22-1-16 receiverResumerDefault | O | 4 | `async_tail_await_runtime` (`ReceiverBox`) |
| 22-1-17 freeAsyncResumerRequired | E | 1 | `async_stage34_scheduler_invalid` line 1, `tmp/p102/c3_noresumer` |
| 22-1-18 resumeAsyncOrdinaryShape | O | 4 | `async_frame_runtime`; callable-this spelling: probe |
| 22-1-19 resumeAsyncAsyncShape | O | 4 | `tmp/p102/b5_asyncresumer` (prints 11 and 2) |
| 22-1-20 resumerSignatureRejected | E | 1 | `async_stage34_scheduler_invalid` lines 9-32 |
| 22-1-21 resumerAmbiguity | E | 1 | message exists; construction unknown (Stage 1 note) |
| 22-1-22 resumerExtensionLookup | O | 9 | none: the bootstrap ignores extension methods (A4); Q2 |
| 22-1-23 manualAsyncCompletion | O | 2 | `async_manual_completion_lambda`, `tmp/p102/c5_manual` |
| 22-1-24 tailAwaitResult | O | 7 | `async_tail_await_runtime` (done) |
| 22-1-25 tailAwaitCleanup | O | 7 | none: the bootstrap's forwarding never checks cleanup; docs-derived |
| 22-1-26 postponeCaptureOnce | O | 8 (done) | `postpone_once_runtime`; evaluation time has no oracle (A1) |
| 22-1-27 postponeDefaultArguments | O | 8 (done) | `tmp/p102/c1_postpone`: the bootstrap leaves defaulted slots open (Q9) |
| 22-1-28 postponeContextRelease | O | 8 (done) | none observable in the bootstrap; logging allocator, docs-derived |
| 22-1-29 postponeAwaitwithArgument | O | 8 (done) | `postpone_async_await_runtime`, `tmp/p102/c2_postpone_await` |
| 22-1-30 postponeUnsupportedNamedForm | E | 8 (done) | `postpone_once_invalid` |

### Proposed additions (need approval)

The placeholders cover declarations, resumers and `postpone` well, and execution thinly. They have no home for
await shape errors, control flow, cleanup, interfaces, generics or async callable values.

| Golden | Kind | Stage | Covers |
|---|---|---|---|
| 22-1-31 asyncCallRequiresCompletion | E | 2 | Async call with neither `await` nor completion (`async_call_requires_completion`); on a function, a method and a callable value |
| 22-1-32 awaitableShapeRejected | E | 3 | Missing callback, not `once`, non-void, `out`, two thrown, two results (`async_await_stage6_invalid`) |
| 22-1-33 awaitControlFlow | O | 5 | Await in `if`/`else`, `switch`, `foreach`, `do`, nested loops; `break`/`continue` after resume; ordinary functions with a final `once` callback (`async_await_instance_while_runtime`) |
| 22-1-34 awaitCleanupAndErrors | O | 5 | `try`/`catch`/`finally` and `finally delete` spanning an await, `within` blocks, catch arguments, throw after resume; each cleanup once |
| 22-1-35 awaitInFinallyRejected | E | 5 | By Q7 |
| 22-1-36 asyncFrameStorageRules | E | 6 | Shared contract: `stackalloc` unassigned after `await` and alias rejected, exact erased `T` local, by-value escaped-class local (`async_stage8_invalid` against `semantics/05`) |
| 22-1-37 asyncInterfaceDispatch | O | 9 | Interface, virtual and abstract async methods awaited through interface and base |
| 22-1-38 asyncGenericFrame | O | 9 | Generic async retaining capabilities and `stackalloc T` across awaits |
| 22-1-39 escapedAsyncLambda | O | 9 | `new delegate` lambda filling `escaped async`, with thrown slot (`lambda_escaped_async_callable`) |
| 22-1-40 escapedAsyncLambdaInvalid | E | 9 | `lambda_escaped_async_callable_invalid` |
| 22-1-41 awaitCallableValues | O | 9 | Await on async delegate values, postponed async values and async properties |
| 22-1-42 awaitExpressionPositions | O | 9b (done) | By Q8 (amended 2026-11-07): `await` in every expression position with evaluation order: initializer, argument, operands after calls, `&&`/`||` short-circuit (the right await does not run), `?:` awaits only the chosen arm, conditions of `if`/`while`/`do`/`for`/`switch` awaited on every evaluation, `throw`, compound assignment, indexing. Logging callees prove the order. Bootstrap agrees except a struct-valued call result used as a receiver across an await (BUG-537) |
| 22-1-46 awaitShortCircuit | O | 9b (done) | **Approved 2026-11-07.** `&&`, `||` skip the awaited right side when the left decides; `?:` awaits only the chosen arm; logging callees prove the skipped awaits never run |
| 22-1-47 awaitConditionEvaluation | O | 9b (done) | **Approved 2026-11-07.** `await` in the condition of `if`/`else if`, `while`, `do`, `for` (condition and increment) and `switch` is awaited on every evaluation; `break`/`continue` across resumes |
| 22-1-48 awaitExpressionTemporaries | O | 9b (done) | **Approved 2026-11-07.** Values kept across a suspension mid-expression (a `new` result, an earlier operand), an awaited error rethrown mid-expression with temporary cleanup order, `catch auto` inside an expression. Bootstrap agrees except the frame-release/completion order (Q6) |
| 22-1-43 asyncFrameLambdaCapture | O | 6 | Shared contract: a scoped lambda in a local that captures only the frame survives an `await`; one borrowing resume-local storage is rejected (compare `class iter`, 23-1-35 to 23-1-37) |

With all additions, group 22 has 43 entries in 22-1 (30 now) plus 22-2-01. Prefer extending an existing golden where
a case fits; the numbers above stay reserved until each is written.

## 7. Owner decisions needed

The owner accepted every recommendation below on 2026-11-06 ("Do"). Each row shows the decision. No question is open; Stage 4 still waits on the `class iter` no-`within` check (Stage 0).

| # | Question | Decision (recommendation) |
|---|---|---|
| Q1 | B7.14 names async generators, cancellation and async iteration. These are not current language (`proposals/pending/003`; L15 "no task object"). In scope? | **Decided 2026-11-06:** Out. Reword B7.14 in Stage 0. Keep the `async iter` grammar golden and add a clear "not supported" diagnostic for a yield in `async iter` |
| Q2 | Extension resumers: S08 says out-of-scope receiver methods are candidates; the bootstrap ignores them. Which is right? | **Decided 2026-11-06:** Docs: file the bootstrap bug, activate 22-1-22 |
| Q3 | Do pointer parameters and the receiver of a suspending async body take the `class iter` implicit escaped contract, as L15's examples need? | **Decided 2026-11-06: yes.** A written `scoped` stays scoped and is an error only when read after an await |
| Q4 | Stackalloc in async bodies: the bootstrap rejects all of it, even in `@noawait`; `semantics/05` exempts pointer and array stackalloc locals in an async body (grouping it with `struct iter`) while S08 and `semantics/06` unassign every named stackalloc after `await` | **Decided 2026-11-06: the `class iter` rule.** Unassigned after each `await`, alias of backing memory rejected. Amend the `semantics/05` grouping; file the bootstrap gap |
| Q5 | Frame allocation without a `within` parameter: the bootstrap falls back to `malloc`. Under beta's explicit-within policy, is the default allocator the fallback, or does a suspending async definition need `within`? | **Decided 2026-11-06:** Default allocator, matching the bootstrap fixtures (none declares `within`). A declared `within` is retained, must be escaped, and frees the frame |
| Q6 | Terminal order: complete then free (bootstrap) or clean up, free, then complete (D5)? | **Decided 2026-11-06:** D5 |
| Q7 | `await` inside a `finally` block | **Decided 2026-11-06:** Reject, mirroring `SEMANTIC_YIELD_IN_FINALLY` |
| Q8 | `await` inside a larger expression (`1 + await f()`, conditions, arguments). The bootstrap parses it and fails in C | **Decided 2026-11-06:** Support it in Stage 9 by spilling; until then, a dedicated diagnostic rather than an unlocated failure. **Amended 2026-11-07:** `await` is legal anywhere in an enclosing async scope (or illegal anywhere in a scope that forbids it, as `finally`); no expression pattern may prevent it. It follows expression evaluation order and short-circuits (`a && await b()` does not await `b()` when `a` is false; `c ? await x() : await y()` awaits one arm); loop conditions await each evaluation. The bootstrap must agree (D6a, section 8) |
| Q9 | 22-1-27 says omitted defaults are "bound"; the bootstrap and S08 make an omitted defaulted slot an open parameter of the result (`postpone add3(1)` is `once int(int, int)`) | **Decided 2026-11-06:** Open parameters, as the bootstrap does; rewrite 22-1-27's purpose to say so |
| Q10 | Allocation of the `postpone` context, and of the escaped completion context `await` builds (the frame itself is the context, so only `postpone` allocates) | **Decided 2026-11-06:** The B7.12 owning-`once` rule, whatever it settled for allocator choice |
| Q11 | Golden additions 22-1-31 to 22-1-43 | **Approved 2026-11-06** (all IDs). The content of 35 and 42 still follows Q7 and Q8 |
| Q12 | A non-`@noawait` async body with no `await` still needs a resumer (bootstrap line 1 of `async_stage34_scheduler_invalid`). Keep that? | **Decided 2026-11-06:** Keep: it matches "can suspend" by declaration, and `@noawait` is the documented escape |

### Decided by the owner, 2026-11-06

Beyond Q3 and Q4, after the comparison with `class iter`:

1. The shared suspension contract (section 3) is the rule: one implementation, parameterized by suspension kind.
2. Async differs from `class iter` only in having no destroy path, callee ownership and a synchronous first segment.
3. A scoped lambda stored in a frame local may survive an `await` when it captures only the frame.
4. An exact erased `T` local, and a by-value escaped-class local, in an async body that contains an `await` is rejected
   at the declaration.
5. The retained `sizeof`, `typenameof` and `vtableof` evidence lives in the frame.

## 8. Bootstrap findings (2026-11-06; probed at 9e0283c4, re-probed on the Release rebuild at f4916867)

### Bug candidates

BUG-509 to BUG-515 were filed on 2026-11-06 and are all fixed in the rebuild at f4916867 (the probes now behave per the
docs, so 22-1-08, 22-1-09, 22-1-22, 22-1-26 and the interface case have bootstrap oracles). Filed on the rebuild:
BUG-516 (a literal `null` completion context shifts the arguments of a `within` async call) and BUG-517 (every
`stackalloc` in an async body is rejected, per Q4). Originally: A1-A4 and A6 as BUG-509 (A1), BUG-510 (A2), BUG-511 (A3),
BUG-512 (A4) and BUG-513 (A6), with minimal repros in `tmp/p102/r`. A5 was filed as BUG-514 (a diagnostic-reporting issue; `await` is never valid in a lambda) and A7 as BUG-515.

| # | Defect | Probe |
|---|---|---|
| A1 | `postpone f(next())` evaluates `next()` when invoked, not when postponed (prints 0 then 1). S08: "supplied arguments are evaluated and captured immediately" | `c1_postpone` |
| A2 | A frame of an async function with `within Counting* allocator` is not allocated or freed through that allocator (0 allocs, 0 frees) | `b1_alloc` |
| A3 | A written `scoped` parameter read after `await` is accepted; L15 marks it an error | `a4_scoped` |
| A4 | An extension `resumeAsync` (explicit `this` parameter) is not a resumer candidate; S08 says out-of-scope receiver methods are | `b7_ext` |
| A5 | `await` inside a lambda inside an async body reaches C emission ("does not yet support expression node UnaryExpression") instead of the diagnostic it gives in a sync body | `b9_lambda_await`, `c4_await_lambda_sync` |
| A6 | Awaiting an async interface method emits C calling the slot without the completion (clang: "too many arguments") | `b3_iface` |

A7 (BUG-515, `tmp/p102/r/r7.camp`): `IsCompatibleAsyncResumerFunction` accepts
`async void resumeAsync(int x)`, which has an ordinary parameter. S08 says the async form must declare none. The
emitted C calls it as `Bad_resumeAsync(frame->b, run_asyncResume, frame)` against a four-parameter declaration (clang:
"too few arguments"), instead of reporting "must provide exactly one compatible resumeAsync method".

### Unsupported constructs (oracle gaps, not necessarily bugs)

- `await` inside an `if` body: "C emission does not yet support async frame statement node IfStatement" (`a1_if`).
- `await` inside any larger expression (`a3_subexpr`). Re-probed 2026-11-07 at dev 22a876d8: every form fails with the
  unlocated "C emission does not yet support expression node UnaryExpression." (`tmp/p111/f1`..`f6`, `sc1`, `sc2`): `n = 100 +
  await f()`, an argument `side(await f())`, an `if` condition, `t && await f()`, a `while` condition and `c ? await x() : await y()`.
  **This is now a bootstrap bug to file (owner 2026-11-07: the bootstrap must agree with D6a); not yet filed.** Until it is fixed
  the Stage 9b goldens have no bootstrap oracle, and the bootstrap-first rule needs the fix before 22-1-42 is finalised.
- `async iter` with `yield` (`b8_asynciter`), which is consistent with Q1.

### What works

The following all ran correctly and are usable oracles:

- inline and deferred completion;
- `try`/`catch` around an await;
- `finally delete` across an await;
- throw after an await;
- `foreach` with an await in its body;
- the async-void resumer;
- `postpone` of an async target;
- manual calls with a lambda completion.

## 9. Risks

| Risk | Mitigation |
|---|---|
| The generated completion parameter leaks into source-shape consumers (hover, metadata, parameter counts, overload diagnostics) | Flag it; unit test in Stage 2; `all.sh` |
| Inline completion re-enters `RESUME` while the outer activation is still on the stack, and it touches the frame after the call | Every await is "store, call, return" with no frame access after the call; 22-1-06 with an inline resumer and an inline operation |
| Unbounded stack depth in a loop of inline completions | Known property of callback async; the bootstrap has it too. Note it in docs, do not trampoline |
| Frame freed while a cleanup or completion still reads it | D5 order; logging allocator in 22-1-08 and 22-1-34 |
| A flat-walk check treats the body as synchronous (return checks, result conversion, lifetime) | Audit every `asyncBody` exception in Stage 1; Stage 5 goldens |
| WIR call limit of 16 arguments: the completion takes two | Accept, as for lambdas |
| `tmp/p102` probes predate the bug fixes | Re-probe in Stage 0 |

## 10. Notes for the implementer

- Commands, working rules, golden rules and probe-writing tips are the lambda plan's section 9
  (`beta/tmp/p100/LAMBDA_PLAN.md`); they apply unchanged. The group 22 filter is `testsuite22Async`
  (`camp_testsuite_parent_tests.camp:224`).
- **Windows stack limit (found by the 2026-11-07 sweep).** Stage 10 first stored the retired `thrown` parameter inside
  `SemanticSignatureDescriptor`. That descriptor is copied by value all over the semantic passes, and the parameter
  descriptor carries about 450 characters of text buffers, so on Windows (1 MB main stack) the `camp-wir` module and
  goldens groups 04, 05, 07, 13 and 23 died with a stack overflow (exit code -1073741571) while macOS and WSL passed.
  The parameter now lives in `SemanticSignatureSet` (`asyncThrownParameters`, read with
  `getAsyncThrownParameter(owner)`); the signature keeps only `asyncThrownSlot`. Do not add large by-value members to
  `SemanticSignatureDescriptor`. `camp-service` has one fewer test on Windows than WSL and `camp-workspace` one fewer;
  that gap predates this plan.

- Bootstrap probes for this plan are in `beta/tmp/p102` (`common.inc` holds the shared resumer and helpers). The
  beta probe project is `tmp/p102/beta/x.campbuild`.
- **Calling an async function.** In bootstrap probes, a manual call passes the completion as `complete, null` (a
  `void complete(void* context, int value)` function plus a null context). A thrown async function also needs
  `catch _` at the manual call (`rethrowAsync(&resumer, completeRethrow, null, catch _)`). Goldens should prefer a
  lambda completion: it is target-neutral and needs no `void*` context function.
- **Bootstrap emitter.** The bootstrap's async lowering is `CCodeEmitter.cs` 3060-3830 (frame, resume, completion,
  free). Declaration checks are `BindableNodeAnalyzer.Declarations.cs` 1913-1960 and 2490-2640; await typing is
  `MethodBody.Semantics.cs` 1981-2140; `postpone` and lambdas are in `MethodBody.cs` near `CreateAsyncLambdaSourceShape`.
  Treat these as behaviour to match, not design (D9).
- **Prior B7.13 decisions.** `semanticExecutableAppendValue` is the single redirect for lifted locals. The
  `foreach` hidden-local lifting and the `within`-in-state rule came out of iterator phase 4
  (`tmp/p87/retired/ITERATOR_GENERATOR_PLAN.md`); read its phase 2 and phase 4 "Done" notes before Stage 4.
- **255 registers.** Beta's `main` has a 255-register limit. Put golden cases in helper functions.
