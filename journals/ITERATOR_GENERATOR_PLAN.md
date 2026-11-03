# Iterator and generator implementation plan (`struct iter`, `class iter`)

Status: phased 2026-10-31 after owner rulings; phase 1 done 2026-10-31. Governs plan stage B7.13 ("Synchronous iterators and
generators") and checklist group 23. Worked one phase at a time; no tickets are created for it.
Remove this file when B7.13 is checked in `B0-self-hosting-implementation-index.md`; the durable parts then live in the
code, the goldens and `docs/`.

Authority: `dev/docs/semantics/` is canonical (02 Iterators, 05 Return/Yield and Async And Iterator Frames, 06
Capabilities, `sizeof(T)` and Generic Arrays And Iterators, 07, 08 retained witnesses, 10 `stackalloc` Locals and Async And
Iterator Restrictions, 11 Generated Versus Source Declarations), then `dev/docs/language/14` and `18`, B7 (B7.1, B7.13)
and `camp-visible-expansion-and-lowering-report.md` (2.3, 4.2). Accepted proposals 015, 016, 022, 024, 025 and 026 were
cross-read; a later proposal supersedes an earlier one, and every rule below that came from a proposal was confirmed in the
semantics docs (a proposal is not the current language). The bootstrap (`BindableNodeAnalyzer.Expansion.Iterators.cs`)
is a reference for behavior only; where it differs from the docs, the docs win and the golden follows the docs.

## What the docs fix (the contract)

- **Visible and normative:** the state type `<name>Iter` (struct or class), the factory `<name>`, and the state's
  `next`, `destroy` and `op_iter` members with their flattened identities (`getItemsIter_next`). Direct calls and
  `foreach` must resolve the **same** B7.1 symbol (B7.13 criterion 1).
- **Private and implementation-variable:** the state's fields (state number, parameters, lifted locals, retained
  receiver, saved capabilities) and the resume labels. They are not Camp lookup targets but must have complete
  `camp.wir-map` origins (criterion 3). The documented C model (`state`, parameters, locals) is explicitly
  illustrative, so field order and names are not a language promise. A `struct iter` does expose its layout over the
  ABI and in exported metadata (language 14, "Choosing"; semantics 11), so keep the order stable once chosen. An
  exported `struct iter` state field of type `void<Private>*` projects as `void*`; `stackalloc` locals are not part of
  the exported layout (semantics 11).
- **Early skeleton, late layout:** the public skeleton exists before body binding (already so in `camp-expansion`); the
  private layout is completed after body analysis without changing the skeleton identity (visible-expansion report 4.2,
  B7.1 work list).
- **Factory:** calling a generator stores its arguments (defaults resolved at the call) in state and does not run the
  body. The `struct iter` factory constructs its state in the caller's destination (C model:
  `void range(int first, int last, rangeIter* state)`); copying an existing fixed struct stays illegal (semantics 10).
  The `class iter` factory allocates through the active `within` allocator and retains it for destruction.
- **Body:** `yield` writes one current value; `yield break` completes; `return` is invalid (done, 23-1-04). Locals and
  parameters live in state across yields. Named `stackalloc` locals and `foreach (stackalloc ...)` targets are **not**
  lifted: storage is allocated on entry to each resume activation and is unassigned after each `yield`
  (semantics 06, 10, 05). A named `stackalloc` local's type must be `void<V>` or a void-represented `T` with checked
  `sizeof(T)` in scope; a specified-size type is an error (semantics 10), so non-generic generators use `void<V>`. Pointer and array locals initialized by `stackalloc` may be lifted; their validity after a
  yield is the author's concern.
- **Cleanup:** a top-level `finally` statement in the body registers state cleanup. It runs once, on completion, on a
  thrown error and on `destroy` (early exit). `finally delete` on a heap-backed local keeps its destructor contract on
  both normal exhaustion and early destruction (semantics 05). `finally delete` on a `struct iter` value destroys it in
  place (language 14, "Cleanup").
- **Consumers:** `foreach` over an iterator drives `next` and runs `destroy` on normal exit, `break`, `return` and
  `throw` (language 18). The source may be a generator call, a state variable or an `iter T` value. An `iter T` value is
  a callable plus context: `values(&cur)` advances, `values(null)` destroys.
- **Types:** `iter T`, `iter(T)`, `iter(T, thrown E)`; the docs also write named slots, `iter(int value, thrown E error)`.
  A thrown slot is not a generator parameter (23-1-05 done). A plain function returning `iter T` is not a generator.
  `newtype iter nuint ByteReader(byte[] buffer)` named an iterator contract **with a parameter list** (language 14,
  semantics 07). **Superseded by proposal 027 (2026-11-03): that form is removed. A nominal iterator is
  `newtype Name: iter T;`, a factory is `newtype F: fn iter T(params);`; see "Proposal 027 realignment".**
- **Generics:** a generator over a void-represented `T` gets an implicit `sizeof(T)` state field; explicit capability
  parameters become fields (`_sizeof_T`, `_typenameof_T`, `_vtableof_T_I`), read on every resume (semantics 06). The
  `next(T* current)` slot of a generic iterator is one erased slot, whole `void<A>` storage when instantiated with an
  expanded argument. A local of exact erased `T` cannot be lifted: it must be written `stackalloc T name`, which makes
  it per-resume storage. `sizeof(T)` is a checked copy/layout capability, including when the generator supplies it
  implicitly: classes, fixed structs and fixed arrays cannot satisfy it (semantics 06). An integer-represented `T: int`
  supplies its size intrinsically and keeps ordinary lifted locals. A retained `vtableof(T: I)` keeps its
  target-plus-interface identity as a durable table pointer, never a scoped struct interface carrier (semantics 08).

## Where beta stands

Parsing, signature and body binding, and the yield-lifetime and stackalloc-after-yield checks work. Generator shape
diagnostics (23-1-02, 03, 04, 05, 09, 27) are done (commit 4d5d414b). Nothing lowers.

| Piece | State today |
|---|---|
| Generator identity | `struct iter`, `class iter` or `async iter` prefix (`signatureRegionHasGeneratorPrefix`). Its signature result type is the **yielded** type. |
| Generated declarations | `predeclareIteratorStates` declares `fooIter` (empty STRUCT/CLASS, no fields) before signature binding; `buildAbiExpansion` adds the `next(T* current)`, `destroy` and `op_iter` signatures (`camp_expansion_iterators.camp`). They have no bodies, so calling one fails with an unlocated "semantic analysis failed". |
| Call typing | A generator call has the state type (`generatorCallType` on the signature; a pointer for `class iter`); the signature keeps the yielded type for body checks. Signatures can name `fooIter`. |
| `iter(T, thrown E)` | Not bound at all (unlocated "semantic analysis failed"). The thrown slot has no place in the type representation. |
| `iter T` values | Cannot be called (`values(&cur)` fails to type). |
| `foreach` | Arrays only; every other source lowers to `UNSUPPORTED`. |
| Executable IR | Has `LABEL`, `GOTO`, `SWITCH`, `TRY`, `FINALLY`, `DESTROY`, but no `YIELD`. |

Bootstrap probes (2026-10-31, `dev/bin/campc` at ce6825d2): a top-level `finally cleanup();` generator works through the
manual protocol; `yield` inside `try/catch` compiles; `yield` inside `try/finally` **crashes the compiler**
(`InvalidCastException` in `RewriteIteratorStatement`). No open bootstrap bug mentions iterators.

## Design approach

Beta does not rewrite the source. The transformation belongs to the **executable IR** (`camp-semantics`,
`camp_executable_bind.camp`), so the generator body becomes the body of the **visible** `next` declaration, `destroy`
and `op_iter` get bodies, and the factory becomes the body of the generator's own declaration. That keeps one symbol per
operation, keeps origin mappings, and reuses beta's `goto`, `finally` and `foreach` lowering.

## Owner rulings (2026-10-31)

- `yield` is legal inside a `try` block that is followed by `catch` and/or `finally`, and inside a `catch` block
  (nothing prevents it; the bootstrap runs it correctly). It is an error inside a `finally` block: a suspended
  `finally` would have to save the in-flight exit (return, throw, break, continue) in state, and an early `destroy`
  during it would have to finish the rest of the cleanup.
- Ordering by the B-plan stage list is ignored for now. The phases below are ordered by dependency and payoff.
- An `iter T` value is a delegate, with expanded components `call` and `context` (phase 6).
- A lifted local of a plain private type in an exported `struct iter` is an error; use `void<V>` or another carrier
  (phase 9).
- A concrete yielded type that expands (array, optional, delegate) distributes over several `current` component
  parameters in the iterator signature (`const char **current, uintptr_t *current_length`; `int *current,
  bool *current_specified`; a delegate's call and context pair), exactly like any other expanded parameter. Only a
  generic `T* current` is one erased `void<A>` slot (phase 8). Delegates behave like the other concrete yields (the bootstrap
  yield-delegate bug, BUG-451, was fixed in d523c09c).
- Iterator semantics goldens live in group 23 (iterators).
- Every iterator is destroyed with `delete` or with `next(null)` (an `iter T` value called with null). Destruction must be safe whether or not the iterator has started: the `finally` blocks that run depend on where the iterator last yielded, so a state that never started runs none. Any method with the iter pattern that is blessed as an iter signature gets this guarantee, and the call site cannot know whether cleanup is owed. `foreach` always deletes the iterator when the block exits (normally or early); a manual consumer must delete the state or call the delegate with null (2026-10-31).
- Confirmed (2026-10-31): goldens 23-1-33 and 23-1-34 stand; the `within` allocator is kept in the generator state; the `foreach`-over-a-state-variable copy question stays open.
- No tix tickets for this work; progress is tracked by phase. Ticket 0d8f (generated calls, availability) is still the
  record for phase 9.

## Phases

One phase at a time, each bootstrap-first (probe, then golden, then beta), each ending with its groups, module tests
and structure validation green and a local commit. Placeholders are activated, never added; a new golden ID needs
approval. Each phase lists spikes to answer first, work, goldens, and unit tests at the owning layer.

Every golden whose behavior the bootstrap cannot show (see the try/finally crash below) takes its expectation from the
docs, with the owner's confirmation before adoption, per the golden rules.

### Phase 1: Typing foundation for generators

Spikes: (a) late layout: nothing caches struct layout or ABI components before body analysis; lift one `int` local and
read the state size in a caller. (b) Add a generator-state result type to the signature descriptor (the signature keeps
the yielded type for body checks) and pre-declare expansion type names before signature binding.

Work: a generator call has the state type; `rangeIter it = range(1, 3);` types; signatures and bodies can mention
`fooIter`; `it.next(&cur)` binds to the generated `next` symbol. No lowering yet.

Exit: a typing-only probe set (calls, `next` binding, the symbol identity for a direct call) as a camp-semantics
`@test`; existing group 23 and groups touching call typing stay green. Goldens: none activate yet.

Done 2026-10-31. Spike (a) moves to phase 2: it needs a lifted field to measure, and nothing reads the state's
layout until a body lowers. Spike (b): the state type is declared by
an expansion pre-pass (`predeclareIteratorStates`, called by the service before type binding since phase 2, so a source field can name a state too), so the skeleton exists
before signatures as report 4.2 orders it; `buildAbiExpansion` reuses it, or declares it itself when a caller skipped
the pre-pass. `next` now takes `T* current` as the docs and the bootstrap do (null `current` is the destroy call of an
`iter T` value, which an `out` slot cannot express). `SymbolIndex.withExpansion` now keeps the source index's
declaration-form diagnostics, which signature binding consults. The test is a camp-expansion `@test`
(`expansionIteratorPredeclaredStates`): camp-semantics cannot see expansion. Probes: `beta/tmp/p82/s23/p1`.

### Phase 2: `struct iter`, manual protocol

Spikes: (a) late layout, carried from phase 1: confirm nothing caches the state's layout or ABI components before its
fields are added. (c) lifting mechanism: give lifted locals a storage binding to `this + field offset` in lowering instead of
rewriting each `LOCAL`; compare on `range`. Keep it independent of `iter` so async can reuse it. (d) `goto` into nested
blocks: a resume jump lands inside loops and `if` blocks without running scope-entry or cleanup code (19-1-19 covers only
simple labels). (e) Factory destination: reuse the construct-into-destination path for the struct state.

Local classification (decided in the spike, tested here): *lifted into state* are parameters, the retained receiver,
ordinary locals, pointer and array locals initialized by a `stackalloc` expression (the view is lifted, its backing memory
lives one resume), and the hidden temporaries of a construct that spans a yield (the index of a `foreach` over an array,
the state of a `foreach` over an iterator, registered-cleanup flags). *Not lifted* are named `stackalloc` locals and
`foreach (stackalloc ...)` targets: their storage is one area allocated on entry to every `next` call, before the resume
dispatch, so no resume jump skips it (hoisted, not per loop pass); their initializer runs where declared; and they are
unassigned after each yield (the definite-assignment check is done, 23-1-31). The classification is computed once and
also drives phase 8.

Spike outcomes (2026-10-31):
- (c) Fields are given symbols early: expansion seeds a private field symbol (`ITERATOR_FIELD`, ABI-only, no collision
  domain) for `__state`, the receiver (`__this`), each parameter and each body DECLARATION_TARGET except a named
  `stackalloc` one, matched later by name span. `__state`, receiver and parameter fields are typed at expansion; a local's
  field is typed by `completeIteratorLayouts` (service, after body binding, before lowering), from the generator
  bound as written (`generatorSource`). The executable binder binds `next` from the generator body with the state
  pointer and `current` as its parameters; a lifted local's load becomes a FIELD_ACCESS through the state pointer
  (one hook in `semanticExecutableAppendValue`), so lowering needs no new storage path. Lowering-level storage binding
  was rejected: locals carry array/optional/pointer companions in many paths.
- (d) `yield` lowers to `*current = v; __state = k; return true; resume_k:` with `next` opening on
  `if (__state == k) goto resume_k` and `if (__state != 0) return false`; a GOTO is a plain jump to the label
  statement's own block, so landing inside loops needs nothing more.
- (e) The factory returns an AGGREGATE of the state with the receiver and arguments; lowering takes a body's result
  type from `getCallResultType()` (the state for a generator).

Work: state fields (`__state`, parameters, retained receiver, lifted locals); factory into the caller's destination that
stores arguments and defaults without running the body; `next` with resume dispatch, `yield`, `yield break`, loops
containing yields; `destroy`. Named `stackalloc` locals are not lifted and are unassigned after each yield.

Goldens: 23-1-06, 07, 08, 10, 12, 15, 17 (O), and 23-1-13 (E, scoped values retained by a `struct iter`). Approved new
golden (2026-10-31; ID assigned when written): non-generic `stackalloc` scratch across yields, since no placeholder runs
it. Spelling per semantics 10: a `stackalloc void<V>` local reassigned after each yield, plus an array local initialized by
a `stackalloc` expression (`char[] scratch = stackalloc char[16];`) whose view is lifted and reused as scratch.

Done 2026-10-31. Goldens 23-1-06, 07, 08, 10, 12, 13, 15, 17 and the new 23-1-32 (`generatorStackallocScratch`) pass.
Spike (a): nothing caches a layout (`getSemanticTypeLayout` computes on demand), so a state whose local fields are
added by `completeIteratorLayouts` lays out correctly in every lowered body. Type binding skips compiler-declared
(`DECLARATION_EXPANSION`) types, which have no declaration syntax. Known gaps, left to the phases that make them
observable: the state is not a fixed struct, so beta does not reject copying it or returning it by value (docs: the
`struct iter` state is fixed); whether `finally delete` of a state calls `destroy` is not observable until a generator has
cleanup code, so phase 4 checks it.

### Phase 3: `foreach` over iterators

Work: sources are a generator call, a state variable and (later) an `iter T` value. Normal exhaustion, `break`,
`continue`, `return` and early exit register `destroy`, using the existing cleanup machinery. `foreach` and a direct
`next` call bind the same symbols.

Goldens: 23-1-19, 20, 21, 22 (O). The symbol identity and cleanup-once checks are lowering-level `@test`s.

After this phase a program can use `struct iter` end to end.

Done 2026-10-31. A `foreach` over a generator call or a state variable evaluates the source into a hidden state local,
loops on `next(&state, &current)` into a hidden current slot, declares the loop variable from the slot on each pass
(`auto` takes the yielded type) and calls `destroy` from a `finally` around the loop, so normal exhaustion, `break`,
`continue` and `return` all clean up once. A `foreach` variable's scope now ends with its statement, so sequential loops
may reuse a name as the docs say (this was also rejected for arrays). Goldens 23-1-19 to 22 are active. The generator
`finally` statement, which would make the cleanup observable, is phase 4: until then 20, 21 and 22 prove it only by the
generator not being resumed after `break` or `return`, and phase 4 extends them. The symbol-identity and cleanup-once
`@test`s listed above are not added (language behavior is covered by the goldens); say so if you want them.

### Phase 4: `try`, `catch` and `finally` in generators

Spike: (f) how a resume label inside a `try` body is entered and left, reusing the existing `TRY`/`FINALLY` lowering.

Work: top-level `finally` statements are cloned into completion and `destroy`, exactly once; `finally delete` on a heap
local keeps its destructor on exhaustion and on early destroy. `yield` inside a `try` body resumes correctly, a pending
`finally` runs once on completion or early destroy, and a `catch` sees only errors raised after the resume. A `yield` in
a `catch` block resumes inside the handler (the catch variable is a lifted local). A `yield` in a `finally` block gets a
new dedicated diagnostic (new `SEMANTIC_*` code, message, name and mapping in camp-service, with
a rebuild).

Goldens: extends 23-1-20 and 22; yield in `try` with `catch` and with `finally`, and yield in `catch`, need new IDs
(approval), as does the `finally` rejection golden. The bootstrap crashes (`InvalidCastException`) on any
generator with a `try/finally`, so that part has no oracle: record the crash under `dev/tests/OutstandingBugs.md` when
the golden lands and take the expectation from the docs.

Done 2026-10-31 . A generator body now keeps every compiler-made local
that lives across a `yield` (the hidden locals of `foreach` over arrays and iterators, of a `finally` expression and of a
`do` loop) in the state: expansion declares a field at a span derived from the statement, and binding lifts the local.
This also fixed a `yield` inside a `foreach` in a generator (phase 3 left it broken, and phase 2 never lifted these
locals). `yield` is a new SUSPEND statement and its resume point a RESUME statement: a suspension runs no `finally` body
and releases nothing, and a resume clears the pending exit of each enclosing `try`. `destroy` is bound from the generator
body too: it jumps to the resume point of the suspension, sets the state finished and returns, so the `finally` bodies
around that point run as on any other exit (newest first), and a state that never started or already finished owes
nothing. A `yield` inside a `finally` block is rejected with `SEMANTIC_YIELD_IN_FINALLY`. A catch variable is filled from
a local of the activation when the handler is entered, so it can be read after a `yield` in the handler. Goldens 23-1-07,
15, 20, 21 and 22 are extended (the registered `finally` is observed running once on exhaustion, `break`, `return` and
`destroy`). `Type name = expression finally delete;` now cleans up the struct variable itself, not a copy of the
expression, which the iterator `finally delete` pattern needs.

A `within` block's allocator is kept in the state too, so a `yield` inside it resumes with the allocator active and
`destroy` releases the allocation through it. Goldens: the `try`/`catch` and `within` resumes extend 23-1-07 and the
struct `finally delete` case extends 20-1-14. Two new goldens were needed because the bootstrap crashes on a generator
`try`/`finally` (BUG-454) and so cannot be their oracle: 23-1-33 (O, `try`/`finally` around a `yield`, break, newest-first
and `within` release on `destroy`) and 23-1-34 (E, `SEMANTIC_YIELD_IN_FINALLY`). Both take their expectations from the
docs and await owner confirmation (they cannot be adopted on a bootstrap match). Bootstrap bugs found: BUG-452, 453, 454
and 455.

Not done: a `within` *parameter* of a generator is not retained in the state.

### Phase 5: `class iter`

Work: heap state through the active `within` allocator, retained allocator, `destroy` frees the state, scoped-retention
rejection, and instance generators on an escaped class.

Goldens: 23-1-16 (O), 23-1-14 (E).

Done 2026-11-01. A `class iter` state is a class: expansion gives it the same private fields as a struct state, and a
retained `allocator` field when the generator declares a `within` parameter (a class state reserves that field name, so a
source name `allocator` becomes `allocator_value`). The factory allocates the state like `new` through its own `within`
parameter (the default allocator without one; a caller's ambient `within` reaches a callee only through a `within`
parameter, as for every function), stores the arguments and the allocator, and returns the escaped pointer. `destroy`
wraps the same resume-and-cleanup body in a `try` whose `finally` frees the state through the retained allocator (default
free when none), so the free comes after the cleanups. `next` and `destroy` of a state value or pointer, `foreach` over a
`class iter` call or state pointer (it destroys and frees the state), `delete state` and instance generators on an escaped
class work. Lifetimes: a `class iter` call is escaped; its pointer-bearing arguments, its receiver and its `within`
allocator must be escaped, or the call fails with the new `SEMANTIC_LIFETIME_HEAP_GENERATOR`. Goldens: 23-1-14 and 16 are
activated; the heap cases extend 07, 12, 20, 21 and 22 and match the bootstrap. 23-1-14 has no bootstrap oracle (BUG-456).
Bootstrap bugs found: BUG-456 (scoped retention accepted), BUG-457 (call result not escaped).

Not done: a `within` parameter of a `struct iter` or a use of the `within` parameter inside a generator body is still not
retained; the body of a `class iter` cannot allocate through its own `within` parameter after a resume.

### Phase 6: `iter T` values and type forms

Done. An `iter T` value is the delegate `bool(T* current)` (`semanticCallableCarrier` maps `iter T` to it; expanded
components are `values` and `values_context`). `values(&current)` advances it and `values(null)` destroys it. A generator
state converts implicitly to `iter T`: the state's generated `op_iter(this, current)` adapter (`null` current destroys, else
`next`) is bound to the state like a method reference, so the delegate's context is the state address (a struct state
value, a pointer for a `class iter`). A raw delegate or function does not convert to or from an iterator. `iter T`
locals, parameters and results lower as delegates, and `foreach` over an `iter T` value keeps the value in a hidden local,
advances it with `values(&current)` and destroys it with `values(null)` in the `finally`. `iter(T)` and the named slot
`iter(T name)` bind; the five invalid shapes of language doc 14 report one of six codes (`SEMANTIC_ITERATOR_EMPTY`, `_YIELD_MULTIPLE`, `_YIELD_AFTER_THROWN`,
`_THROWN_BEFORE_YIELD`, `_THROWN_MULTIPLE`, `_SLOT_MODIFIER`) with the bootstrap's message text, located at the offending slot.
The bootstrap has messages only and no codes, and reports a follow-on second diagnostic for three shapes that beta (one
failure per type) does not. [Superseded by proposal 027, see the realignment section: the next sentence describes the removed protocol.] `newtype iter T Name` and the parameter-bearing `newtype iter T Name(params)` bind
as the delegate `bool(T* current, params)`, remain iterator contracts that yield `T` (`iteratorNewtypeYield`) and are
initialized by a receiver-bearing method that ascribes them; `foreach` over a contract is rejected like the bootstrap.
Lifetimes: a `struct iter` state converted to an iterator value is scoped to the local that holds it (a temporary state is
scoped to the activation), so returning it, or storing it in escaped storage, is rejected; a `class iter` state keeps its
escaped fact. The symbol index named `newtype iter T X` after `iter`; it now finds `X`. Goldens: 23-1-01, 23-1-18 and 23-1-26
are activated and 23-1-27 gained the contract case. 23-1-18 has no bootstrap oracle for the never-started case (BUG-452).

Not done: the thrown slot (`iter(T, thrown E)` is rejected as an invalid type until phase 7); arguments missing from a call
of a callable newtype are not diagnosed (the same for delegate newtypes; the bootstrap reports them); a file-level function
named `destroy` that takes an `iter` parameter and is called with a generator state makes the generator bodies fail to
resolve their parameters (`tmp/p82/s23/p6/c4.camp`, not yet understood); a contract cannot be initialized from a
brace-initializer pair or by `contract.call = ...` yet.

Original plan for phase 6:

Work: bind `iter(T)` and `iter(T, thrown E)` including named slots, with the shape diagnostics; `op_iter` adapter;
state-to-iterator conversion; `values(&cur)` and `values(null)`; nominal `newtype iter` contracts, including
parameter-bearing ones; `foreach` over an `iter T` value.

Spike: (g) reuse the delegate lowering (`CALLABLE_FUNCTION`/`CALLABLE_CONTEXT`) with `op_iter` as the function and the
state address as the context. An `iter T` value is a delegate (owner ruling 2026-10-31): its expanded components are `call` and
`context` like every other delegate, with the same ABI bindings as the delegate row of semantics 02 (`values`,
`values_context`), and the carrier and context stay a bound pair.

Goldens: 23-1-01 (E), 18, 26 (O).

### Phase 7: Thrown iterators (done 2026-11-02)

**Step 7.0 (done): the `class iter` escaped state rules.** Owner request 2026-11-01. The bootstrap
(dev 76be99c4) lowers a `class iter` to an `escaped class`; semantics 02, 05 and 10 and language 14 list the rules. Beta
has the argument, receiver, yield and by-value escaped-class-local checks; what is missing, with the golden that drives it
(each is a skipped fixture with a bootstrap oracle, already in group 23; activate it by moving the `.skip.camp` aside and
generating the expectation, then compare lines and columns with the bootstrap):

1. A non-`stackalloc` local of a `class iter` is escaped storage: assigning a non-escaped pointer-bearing value to it, at
   the declaration or later, is an error (an alias of scratch, a view of scratch); a copy of the data is fine. New
   diagnostic at the assignment. Golden 23-1-35 (E).
2. A `foreach` whose body yields keeps its source in the state: a `stackalloc` source, an array literal or a call that
   borrows scratch is an error; a loop with no yield after it may read scratch. New diagnostic at the source. Golden
   23-1-35.
3. A yielded array literal in a `class iter` is rejected (the yield check already rejects views of scratch). Golden 23-1-35.
4. A `stackalloc` pointer or array local in a `class iter` is activation storage of one resume and is unassigned after
   each `yield` (reading it again without assigning is an error); the capture of a `finally` that a later `yield` can follow
   spans the suspension, so a `finally` that reads scratch before a later `yield` is an error. This reuses the existing
   unassigned-after-suspension diagnostic. A `struct iter` keeps its current behavior. Golden 23-1-36 (E), which also
   carries the yielded `stackalloc` view and the by-value escaped class local.
5. Runtime: `&local`, `&parameter`, a view of a lifted `fixed` array and `&this.field` of the retained receiver are escaped
   values in a `class iter` (kept in another local, passed to an `escaped` parameter), a state can be held and deleted
   inside a `struct iter`, and a heap value assigned after the declaration can be deleted before the generator ends. Beta
   fails today on the lifted local initialized with `&this.field` in an instance `class iter` ("Unsupported method body
   syntax" when the generator is used, `tmp/p82/s23/p7/q10.camp`). Golden 23-1-37 (O).

The new diagnostics use the bootstrap's message text, as for the iterator type shapes (the bootstrap has no codes). Not in
this step: the implicit `escaped` written into the exported API and metadata (phase 9, with the exported state API) and the
escaped `typenameof` parameter of a generic `class iter` (phase 8, goldens 23-1-28 to 30).

Done in beta: `struct iter(T, thrown E) name(...)` and `class iter(T, thrown E) name(...)` declare the thrown slot in the result
(`iteratorThrowing` in the type system, `generatorThrownType` on the signature); the generated `next` and `op_iter` gain a
`thrown E` parameter after `current` (its expansion span is a distinct zero-length span so lowering does not confuse it with
another parameter); `destroy()` has none. A `throw` in the body (or in a `catch`) runs the pending `finally` statements
newest first, finishes the state and reaches the caller through the slot; a `try`/`catch` inside the generator catches
first. `foreach` over a thrown iterator propagates through an enclosing `try`/`catch` or the running function's own `thrown`
parameter and destroys the iterator once; with neither it is `UNHANDLED_THROWN_ERROR` at the call parenthesis, as in the
bootstrap. A manual `next(&cur, catch err)` works the same. `yield break;` (also from a `catch`) completes with no thrown
value. A `throw` in a generator whose iterator type has no thrown slot, and that no `try` of the generator catches, is
`SEMANTIC_GENERATOR_THROW_WITHOUT_SLOT` once per generator at its name (the bootstrap text); a thrown value that does not
convert to the declared thrown type is the ordinary conversion error. The parameter flag `THROWN` is now read only from the
modifiers before a parameter's type (it used to match the `thrown` of a nested `iter(T, thrown E)` or callable type).
Goldens 23-1-23 and 23-1-24 are installed with bootstrap-identical output; 23-1-01 now accepts `iter(int, thrown ReadError)`
and its named form.

Thrown iterator values and callable thrown slots (owner request 2026-11-02, finishing phase 7). A `fn`, `delegate` or `once`
callable type now records which of its parameters is the `thrown` error slot (`thrownParameters` mask on the type
descriptor, beside `inParameters` and `outParameters`; part of the type's identity, shape matching, display text
`thrown E` and erased projection). It is set where a callable type is written (`fn int(int, thrown Fault)`), where a
callable shape is formed from a declaration (a `thrown` parameter of a function or method used as a value), and for the
iterator carrier. An `iter(T, thrown E)` value is the delegate `bool(T* current, thrown E)`; a nominal
`newtype iter(T, thrown E) Name(params)` is `Name(&current, <thrown>, params...)`, the slot right after the current one (the
bootstrap's order; its C emission drops the slot for a contract with later parameters, which no golden uses). [Superseded by
proposal 027: parameter-bearing iterator contracts no longer exist, so the question of their slot order is moot. A nominal
`newtype N: iter(T, thrown E)` keeps the ordinary iterator protocol, the slot right after the current one.] A call through
a callable value does not write the slot positionally: a `catch` argument fills it, and without one the error goes where a
direct call sends it (enclosing `try` handler, else the running body's own `thrown` parameter), with the same
`UNHANDLED_THROWN_ERROR` when neither exists, for `fn` and `delegate` calls and for `foreach` over an `iter(T, thrown E)`
value. `foreach` over a thrown iterator value propagates like the one over a state, and destroying (`values(null, ...)`)
passes a slot nothing reads. Goldens: 23-1-24 gained consumers of iterator values (`foreach` propagating, caught, a manual
call with `catch`, struct and class sources), 14-1-18 gained a `fn`/`delegate` thrown slot after expanded arguments
(catch, propagation, handler, bound method); both are bootstrap-identical. Not done: the metadata projection of a
callable's thrown slot (the component role has only in/out), so an exported callable type loses it across a package
boundary; `semanticCallableCallMember` (the raw `.call` member) shifts the mask but is untested. Bootstrap gaps found: a
call through a `fn` value with a thrown slot and no handler gets no diagnostic (pending bug entry, `p7b/d2.camp`).

Original work list: `next` gains the thrown parameter after the current slot; `throw` in a generator runs the pending `finally`
statements and marks the state finished; `foreach` error flow; a local `catch` receives an advance-time error. Check
open ticket 8929 (`thrown(E)` status-return form) for overlap before starting.

Include `yield break;` (see the `yield break` coverage section): in a thrown iterator it completes without a thrown value, also from a
`catch` block, and runs each pending cleanup once.

Goldens: 23-1-23, 24 (O), 23-1-38 (E).

### Phase 8: Expanded and generic yields (done 2026-11-02, with the gaps listed at its end)

Note from the 2026-11-01 bootstrap refresh: the `typenameof` parameter that a generic `class iter` stores in its state is a
static name and carries an escaped fact, so it stays storable in the escaped state (goldens 23-1-28 to 30).

Work: array and `params` current slots; erased `T` current via `sizeof`; implicit `sizeof(T)` state field for a bare
void-represented `T`; saved `sizeof`, `typenameof` and `vtableof` capability fields read on every resume (a
`typenameof(T)` after a yield is valid); `stackalloc T` locals and `foreach (stackalloc T ...)` targets use the phase 2
classification (allocated from the saved `sizeof(T)` on entry to each resume, unassigned after each yield, never state
fields); an ordinary or `auto` local of exact erased `T` is rejected with the explicit-`stackalloc T` diagnostic
(23-1-29); a fixed integer representation (`T: int`) keeps ordinary lifted locals and rejects `stackalloc`; `T* current`
is one whole `void<A>` slot for expanded arguments, and a generic passthrough preserves the expanded value; the implicit
`sizeof(T)` is a checked copy obligation at the call (a class, fixed struct or fixed array type argument is rejected);
a retained `vtableof(T: I)` field is a durable table pointer. A manual consumer inside a generator
(`stackalloc T current = default; while (values(&current)) { yield current; current = default; }`) must reassign
`current` after the yield before passing it again (semantics 06, "Manual iterator consumption").

Prerequisite: open ticket 80ee (beta accepts a plain `T value` as an erased `foreach` target; the docs require
`stackalloc T value`) lands first or in this phase, since generic generators use that form.

Concrete array, optional and delegate yields distribute their `current` components (owner ruling above); a delegate yield has a bootstrap oracle since BUG-451 was fixed (`dev/tests/StdRun/generator_yield_delegate_runtime.camp`).

Goldens: 23-1-25, 28, 30 (O), 23-1-29 (E); expand 23-1-31 with the manual-consumer case, which fits its purpose.

**Done.** Goldens 23-1-25, 28, 30 (O) and 23-1-29 (E) are active and 23-1-31 gained the foreach-target and manual-consumer
cases; every output and every diagnostic position equals the bootstrap (the messages differ, as elsewhere).

- *Generic state.* A generator's state shares the generator's generic parameter types (`adoptExpansionGenericParameters`
  sets each parameter's `relatedType` to the state), so the call type is `GENERIC_INSTANCE(state, [T...])`, pointer-wrapped
  for `class iter`, and call sites substitute it (`substituteSemanticParameterType` gained an ITERATOR branch, and an
  `iter T` argument converts to an `iter U` parameter by component compatibility, which a generic passthrough needs).
  Lowering stores a construction of a generic struct under its declaration type (`scalarAggregateStorageType`), because the
  WIR emitter matches storage by exact type and otherwise treated the temporary as a scalar register.
- *Capabilities.* The factory stores `sizeof`, `typenameof` and `vtableof` evidence in retained state fields
  (`_sizeof_T`, `_typenameof_T`, `_vtableof_T_I`); the generated `next` reads them through its receiver (named
  `__iterator`, which `scalarThisParameterValue` now accepts) on every resume, so they are valid after a suspension.
- *Erased locals.* `stackalloc T` locals and the hidden `foreach` current of erased type are never lifted or state fields
  (`semanticExecutableAppendHiddenLocal`, `completeIteratorLayouts`); `scalarHoistErasedLocalStorage` allocates them at
  `next` entry from the saved `sizeof(T)` and binds the local to that storage, and `= default` zeroes it dynamically. An
  ordinary or `auto`-typed local of exact erased `T` gets `ERASED_LOCAL_REQUIRES_STACKALLOC` with its location, once per
  instantiated generator (23-1-29 instantiates them).
- *Expanded and fixed representations.* A `T` instantiated with an optional or array makes `current` one whole `void<A>`
  slot; the consumer converts from the erased payload (the hidden current is loaded as the payload, not as `void<A>`). A
  `T: int` yield is the integer carrier (`substituteIteratorYield`), so a `short` instantiation writes two bytes.
- *Callable fields.* A delegate or `iter` value in a struct or state is two pointer-sized fields (context, function), with
  `scalarCompanionField` finding the function field; optional and array fields keep their own companion. Generators with
  `delegate` and `iter` parameters work.
- *Suspension check.* `foreach (stackalloc T item ...)` targets are `stackallocStorage` locals; every unassigned read is
  reported (the bootstrap does; beta stopped at the first per local), and an assignment after the loop's last suspension
  that dominates the loop end makes the loop-head read valid. Passing `&current` to a manual consumer is not an
  assignment, which is why 23-1-31's `manualNotReassigned` reports both the pass and the yield.

Owner decisions (2026-11-02) on the phase 8 gaps, all done in a local commit (not pushed) except where noted:

1. *Delegate yield* (done). The bootstrap fixed BUG-451 in d523c09c; beta failed in lowering with an unlocated error.
   Three causes: (a) `&c` of a delegate local went through the generic companion path (`scalarFieldHasCompanion` now
   covers a plain context callable); (b) `scalarInlineLeaf` read the leaves of a callable local that nothing had
   assigned (the hidden `foreach` current) without preparing its two-field storage; (c) `stackalloc void<delegate> c =
   default;` read the fields of a null carrier, so the declaration now zeroes the storage. 23-1-25 gained `calls`,
   `bound`, a manual `next(&delegateLocal)` and a generic `each` and `passthrough` over `delegate int(int)`. Still open
   (not iterator specific, bootstrap accepts or rejects at the argument): `int?* p = null;`, `int[]* p = null;` and
   `delegate int()* p = null;` fail unlocated in beta (`= default` works; probes `p8b/y1`..`y3`, `w1`, `x4`); a manual
   `next(&c)` on a generic state, or a generic call, whose pointer argument is a distributive `int?*` or `delegate*` where
   the parameter is `void<A>*` is rejected by the bootstrap at the argument and by beta at the call or unlocated (`m1`,
   `k1`, `k2`).
2. *`stackalloc T` for `T: int`* (nothing to do). Both compilers already reject it, in the same phase and at the same
   position; 04-2-17 (`representation<T: int>() { stackalloc T x = default; }`) holds it. The bootstrap reports it only
   when no earlier-phase error exists, so it cannot share a file with the erased-local errors of 23-1-29.
3. *Erased locals reported at the declaration* (done). `bindSemanticLocal` reports `ERASED_LOCAL_REQUIRES_STACKALLOC` for
   an exact erased `T` local without `stackalloc` in every generic body, instantiated or not (a plain generic function
   too, 13-1-45). The service records it as a deferred body error: later phases still run, so 13-1-08 and 13-1-45 keep
   their `MISSING_SIZE_CAPABILITY` errors (the diagnostic set drops the duplicate the lowering phase raises), and the
   build fails after lowering. 23-1-29 no longer instantiates its generators.
4. *`auto` locals in generators* (done; BUG-472 fixed in dev). Allowed unless the inferred type needs `stackalloc
   T`; then the erased-local error at the `auto` token (3,2). 23-1-29 holds the accepted `auto` of a fixed type. The
   erased `auto` error has no golden: the bootstrap reports it in a later phase, so it disappears when the file has
   any other erased-local error (probe `p83/auto/e3`), as for item 2.
5. *Call resolution* (done). A function, delegate, once, async or iterator value, or a nominal wrapper over one, has no
   members other than `.call`, `.context`, `.value`, `.specified`, its own declared members and receiver extensions, so
   `values.next(&current)` is `SEMANTIC_UNRESOLVED_NAME` at the member (`bodyCallableValueLacksMember`; 23-1-27). A
   scalar argument to a pointer or callable parameter fixed by explicit type arguments is reported at the argument
   (13-1-58).
6. *`sum += shortValue` does not sign-extend* (tix f226). 23-1-28 keeps `sum = sum + s` until it is fixed.
7. *`yield break;` in generic and expanded-yield generators* (done). 23-1-08 was extended (the ID offered, 23-1-32, was
   taken) with a generic, an optional and a delegate generator.

### Phase 9: Generated calls, availability and close-out

Work: ticket 0d8f (direct and sugared calls, availability inherited from the generator), default native symbols
derived from the generator's effective native symbol (`<prefix>_<name>Iter_next`, `_destroy`, `_op_iter`; semantics 11),
metadata and API projection of exported `struct iter` state (generated declarations appear only as exported source API;
`void<Private>*` fields project as `void*`), `camp.wir-map` origins for the hidden fields, the three-platform check of
the state layout, one representative `campc build`/`run` fixture, user
docs/README updates, and the Checklist.

Goldens: 23-2-02, 23-2-03 (O).

Added 2026-11-01: the implicit `escaped` of a `class iter` factory's pointer-bearing parameters and receiver is written into
the exported API header and metadata as if written (`escaped` on the parameter type, `escaped this` on the receiver), so an
importer checks callers against it, and the synthesized destructor is not declared next to `destroy()` on an exported
`class iter` state (it made importing one fail with a duplicate method name). A golden for it is to be proposed with the
metadata work.

Owner ruling (2026-10-31): a lifted local of a plain private type (for example `PrivateService* service`) in an
exported `struct iter` is an error; it must be written with a representation type such as `void<PrivateService>*` or
another carrier. This adds a diagnostic at the local's type, with an error golden (new ID, needs approval when the
phase starts) and a bootstrap probe first.

Progress (2026-11-02), in a local commit. Done:

- 23-2-02 (O) and 23-2-03 (O) are active, with bootstrap oracles. 23-2-03 holds one conditioned generator: a beta module with
  requirements is limited to 256 functions plus instruction maps (the Waystone materialization capacity and the 256-entry
  condition builder), so two conditioned generators in one module fail with `WIR emission failed` or at execution. Plain
  `requires` functions hit it too (`tmp/p34/dg/big.camp`); it is not iterator specific.
- Default native symbols: the state takes the function separator after a namespace (`Lib_rangeIter`, `Lib_rangeIter_next`,
  `_destroy`, `_op_iter`), matching the bootstrap; a nested generator is `LibOwner_countsIter` as before. The expansion test
  expectations were edited in place. A `@symbol` on the generator renames the factory only, in the bootstrap (`renamed`
  factory, `Lib_namedIter_next`); the docs say the helpers derive from the effective native symbol: owner question.
- Metadata: `metadata emit` and `metadata json` failed for any generator (the `create` helper of the generated state named a
  generated declaration as its origin). The projection now traces a helper's origin through generated types to the authored
  declaration (`emitCampSourceMetadataWir`). Tests: `serviceIteratorMetadata` (native names, authored origins, the retained
  `void<Hidden>*` is `void*` in the public view), `cliMetadataJsonGenerator`, `wirIteratorProvenance` (every instruction of
  a lowered generator has a cause symbol), `cliBuildRunGeneratorProject` (the build and run fixture).
- Private-type lifted local (owner ruling 2026-10-31): `SEMANTIC_GENERATOR_LOCAL_UNEXPORTED_TYPE` at the local's type (the
  allocated type for an `auto` local). The bootstrap reports the same five positions (pointer, by-value, cast, `auto`,
  instance generator) and accepts `void<Private>*`, a `class iter` local and a generator that is not exported. Golden
  23-1-39 (approved 2026-11-02) is installed with the bootstrap's lines and columns.
- The synthesized destructor of a `class iter` state is not declared next to `destroy()` (one `destroy` row).

Close-out after the owner's 2026-11-02 answers:
- `foreach` over a state variable, field or element now runs in place (`semanticExecutableLowerIteratorForeach`: a source
  that lowers to a load, field, element or dereference is iterated through its address and destroyed there; a call stays in a
  hidden local). 23-1-20 gained a `held` state with cleanup and now differs from the bootstrap, which copies (pending bug).
  `auto` of a `struct iter` call was already always the state in beta (bootstrap differs; pending bug). `foreach (v in &s)`
  is still rejected in beta, as `foreach` over any pointer to a struct state (the bootstrap accepts it).
- The nested state spelling `Counter_countsIter` resolves (`SymbolIndex.lookupStateIdentity`, used by the type binder after the
  ordinary lookup fails), as the bootstrap does; 23-1-12 uses it instead of `auto`. Awaiting owner confirmation; a type
  that already has that name is not diagnosed in beta (the bootstrap reports "Iterator state type ... is already declared").
- The confirmed rows are written into `dev/docs/semantics/02` ("Generated State Behavior") and `dev/docs/language/14`
  (`auto`, `foreach` in place), uncommitted in `dev`. The nominal-contract row, the thrown slot order and the nested spelling
  are not written.

Waiting for the owner: `@symbol` on a generator (the bootstrap renames only the factory), the nested spelling (the nominal
`newtype iter` shape and the thrown slot order of a parameter-bearing contract were settled by proposal 027 on 2026-11-03), the implicit `escaped` in the exported API and
metadata (beta metadata has no `escaped` marker on parameters or receivers at all, so it needs a schema addition, and the
Api golden kind), an E golden for the unguarded generated-availability rejection (extend 02-1-12 or a new ID), a ticket for the
256 function-plus-instruction-record cap of a module with `requires`, and the three-platform layout check (not run).

## Discovered semantics (owner rule, 2026-10-31)

Behavior found while working that the docs do not state. Each needs owner confirmation and a home in a golden (an
existing one, or a newly proposed one); phase 9 writes the confirmed ones into `dev/docs/semantics/`.

| Found | Behavior (bootstrap unless noted) | Golden home |
|---|---|---|
| phase 2 | After exhaustion (`yield break` or falling off the end) every further `next` returns false. | 23-1-08 |
| phase 2 | A `next` that returns false leaves the caller's current slot unchanged. | 23-1-08, 23-1-17 |
| phase 2 | After `destroy()`, `next` returns false. | 23-1-15 |
| phase 2 | An instance generator retains its receiver by address: writes through `this` in the body are visible to the caller, and the caller's writes are visible to the body. | 23-1-12 |
| phase 2 | An instance generator's state type is nested in its owner (native `Counter_countsIter`) and is spelled `Counter_countsIter` in source (the bootstrap accepts it, also as `Lib::Counter_countsIter` and as a field type; `Counter.countsIter` and `Counter::countsIter` do not parse as types). Proposed 2026-11-02, awaiting owner confirmation; not yet in the owner docs. | 23-1-12 |
| phase 2 | The generator state may be initialized in place in a fixed struct field (`holder.state = over(values)`), and the stored state's retained views are lifetime-checked against that field's storage. | 23-1-13 |
| phase 2 | A source struct field may name a generator's state type (`overIter state;`). | 23-1-13 |
| phase 3 | (Owner ruling 2026-11-02.) `foreach` over a state variable, field or element iterates that state in place and destroys it; it never copies. The bootstrap copies (pending bug), so 23-1-20 differs from it. `auto` bound to a `struct iter` call is always the state (the bootstrap makes it an `iter T` value unless `finally delete` follows; pending bug). | 23-1-20 |
| phase 4 | (Owner-confirmed 2026-10-31.) Destroying a state that never started, or one that finished, runs no cleanup; destroying a suspended state runs the cleanups registered so far, newest first. The bootstrap now agrees (BUG-452, 453, 454 and 455 are fixed). | 23-1-15, 23-1-18, 20, 33 |
| phase 5 | A `class iter` factory takes its allocator only from a `within` parameter the generator declares; the state keeps it and `destroy` frees through it, whatever context the destroy is under. Without the parameter the default allocator is used. The bootstrap does the same. | 23-1-16 |
| phase 5 | A `class iter` call is an escaped pointer, so its state can be deleted. Its parameters and receiver are implicitly escaped (the state is an `escaped class`), so a scoped argument or receiver is rejected with the ordinary escaped-parameter and escaped-receiver diagnostics, and the same holds in the bootstrap (BUG-456, 457 fixed). A `within` allocator is kept in the state and must be escaped (`SEMANTIC_LIFETIME_HEAP_GENERATOR`); the bootstrap rejects a `within` parameter of a `class iter` at its declaration when the allocator interface is not escaped, so that case has no oracle (the standard library `Allocator` is escaped). | 23-1-14 |
| phase 5 | `foreach` over a `class iter` pointer destroys and frees the state itself, so the pointer must not be used afterwards. | 23-1-20 |
| phase 6 | An `iter T` value called with `null` destroys the iterator whether or not it started (a never-started one runs no cleanup), and a finished one is not cleaned twice. | 23-1-18 |
| phase 6 | A nominal `newtype iter T Name(params)` is called as `Name(&current, params...)`, destroys with `Name(null, params...)`, can only be initialized from a receiver-bearing method that ascribes it, and cannot be enumerated by `foreach` (the bootstrap says the same). **Superseded by proposal 027 (2026-11-03): the parameter-bearing advance protocol is removed. `newtype Name: iter T;` wraps an ordinary iterator (no extra advance inputs, `foreach` accepts it, acquired by explicit cast); a factory is `newtype F: fn iter T(params)` or `delegate iter T(params)`, called with its parameters once and returning an iterator. Streams are operation delegates.** | 23-1-26 (rewritten), 23-1-27 |
| phase 6 | A `struct iter` state converted to an iterator value borrows the state: the value cannot outlive the local (or the activation, for a temporary) that holds it. Not checked by the bootstrap. | none yet (owner to confirm; probes in `tmp/p82/s23/p6/b1.camp`, `b3.camp`) |
| phase 7 | A finished thrown iterator's `next` returns false and leaves the caller's error slot untouched; a `next` that yields or completes (`yield break;`, falling off the end) clears it to the default value, and `destroy()` has no error slot. A consumer must handle the error: `foreach` and a manual `next` without `catch` need an enclosing `try`/`catch` or a `thrown` parameter. | 23-1-23, 23-1-24 |
| phase 7 | A throw in a generator without a thrown slot is one diagnostic per generator at its name, not one per `throw` (the bootstrap). | 23-1-38 (approved 2026-11-02) |
| phase 7 | The thrown slot of an `iter(T, thrown E)` value (and of any callable type) is a parameter of the callable, not a result: a call through the value supplies it from a `catch` argument or by propagation. In a nominal iterator contract it sits right after the current slot (`Name(&current, <thrown>, params...)`). **The nominal-contract sentence is superseded by proposal 027 (2026-11-03): a parameter-bearing iterator contract no longer exists, so its slot order is moot; a factory's thrown input describes construction-time failure and an iterator's thrown slot advance-time failure. Only the first sentence is in the owner docs.** | 14-1-18 (callable), 23-1-24 (iterator values) |
| phase 8 | A read of a `stackalloc` local after a suspension is reported for every such read, not only the first. A `&local` pass to a manual consumer is a read, not an assignment, and an assignment after the loop's last suspension covers the loop-head read of the next pass. | 23-1-31 |
| phase 8 | An erased `T` local needs `stackalloc T`: `T value = ...;`, `T value = default;` and `T value;` assigned later all give the explicit-storage diagnostic; the `foreach` target form is `stackalloc T item`. A `T: int` generator keeps ordinary lifted locals. | 23-1-29, 23-1-28 |
| phase 8 | A `T` instantiated with an optional or array yields through one `void<A>` slot and a passthrough preserves the flag and the length. | 23-1-25 |
| phase 4 | `Type name = expression finally delete;` for a struct cleans up the variable, not a copy of the initializer (the bootstrap does; beta copied). | 23-1-15 (a plain struct golden may be wanted) |

## Proposal 027 realignment (2026-11-03)

The bootstrap (DEV-022, commits bcc4fe1b, 3bd0208d, 7443b926, 04d9f00b) changed callable newtype syntax and the
conversion rules; the full plan is `NOMINAL_NEWTYPE_PLAN.md`. What it means for group 23:

- *Removed.* `newtype iter T Name(params)`: no per-advance inputs, no `Name(&current, params...)` call, no slot-order question,
  no ascription of a receiver-bearing method to an iterator contract. Beta's `semanticBindIteratorContract`,
  `recordIteratorNewtype` and `iteratorNewtypeYield` go away.
- *New.* `newtype Name: iter T;` and `newtype Name: iter(T, thrown E);` wrap an ordinary iterator type and add only nominal
  identity. `foreach` accepts a named iterator. Factories are `newtype F: fn iter T(params);` and `delegate iter T(params)`,
  whose inputs are supplied once; `iter T(args)` is not a factory shorthand. Factory and returned-iterator contexts stay
  distinct. A generator call still gives its concrete state (`auto` is the state); the state converts to the iterator value,
  and an explicit cast to a nominal iterator adds the identity (acquisition is always a cast).
- *Goldens.* 23-1-26 (`iteratorNominalContract`) is rewritten in place as the nominal iterator and explicit factory test; its
  parameter-bearing `Sink` half is retired (streams are operation delegates, tested with the std-lib). 23-1-27 loses the
  "a nominal contract is not enumerated" case and keeps the raw-function and member-resolution cases (`named.next(...)` is
  still unresolved). 23-1-24 and the other thrown goldens use no nominal declaration and are unaffected. No new group 23 ID
  unless a case has no home (owner rule, 2026-11-03: rewrite or retire, no leftovers of the old syntax).
- *Docs.* The nominal-contract and thrown-slot-order entries above are superseded, not to be written to the owner docs.
  `@symbol` on a generator and the nested state spelling stay undecided.
- *Order.* Phase 2 of the newtype plan (nominal iterators and factories) does the group 23 work after the build is restored
  (phase 0) and the declarations are re-spelled (phase 1).

## Bootstrap changes since BUG-450 (2026-11-01)

Release build of dev at 76be99c4. Fixed: BUG-450 to 462 (the ones filed from this plan, plus the ones the bootstrap agent
filed itself). Iterator goldens re-run on the new build: every active golden matches except 23-1-01 and 23-1-34 (known
differences) and 23-1-14 and 23-1-16, which hit the `within` problem below. 23-1-18 (never-started destroy), 23-1-33
(`try`/`finally` in generators) and 23-1-10 (range views, now extended with a window generator) have bootstrap oracles.
Semantics changed by the bootstrap: a `class iter` lowers to an `escaped class`, so its parameters and receiver are
implicitly escaped (written into the exported API and metadata), non-`stackalloc` locals are escaped fields, and the owner
docs (language 14, semantics 02, 05, 10) now list the rules. Beta already has: scoped argument and receiver rejection
(now with the ordinary diagnostics, as the bootstrap), escaped yields, by-value escaped class local rejection. Beta lacks:
assigning a non-escaped pointer-bearing value to a `class iter` local, `foreach` with a yield over a non-escaped source
in a `class iter`, a `finally` capture that a later `yield` can follow, the unassigned-after-suspension check for
`stackalloc` pointer and array locals in a `class iter`, the implicit `escaped` in exported API and metadata, and
escaped typenameof parameters. Bootstrap bugs filed 2026-11-01: BUG-463 (slice yield rejected when a range bound reads a generator parameter) and BUG-464
(`yield` in `finally` emits invalid C). A third candidate, that a `class iter` cannot declare a `within` parameter, was
withdrawn: it happens only when the user's `Allocator` interface is not `escaped`, and the standard library's is; goldens
16 now use an `escaped interface Allocator` and `escaped class Tracker`, which gives 23-1-16 a bootstrap oracle. 23-1-14
keeps a non-escaped interface so that a scoped allocator exists, and its allocator cases still have no oracle.
Step 7.0 of phase 7 lists the remaining class iter rules and their goldens (23-1-35, 36, 37).

**Update 2026-11-01 (dev 149852bf):** BUG-463 and BUG-464 are fixed. 23-1-10 passes a generator parameter as the range
width again (the literal-width workaround is gone). The bootstrap now rejects `yield` and `yield break;` in a `finally`
block or `finally` statement, at any nesting depth, with "A yield statement, including 'yield break;', is not allowed inside
a finally block; the block runs when the iterator finishes or is destroyed." Beta already rejected both at the same lines
and columns; its message now matches, and 23-1-34 has a bootstrap oracle (it adds `yield break;` in a `finally` block, a
`class iter` `finally` statement, and accepted `yield break;` positions). Semantics 02 now states the rule.

## `yield break` coverage

`yield break;` is implemented in beta since phase 2 (completion: state finished, `next` returns false, every pending
cleanup runs newest first, the caller's current slot is untouched). Where it is covered: 23-1-03 (a body with only
`yield break;` satisfies the needs-a-yield rule), 23-1-04 (`return` is rejected, `yield break;` accepted), 23-1-08 (struct and
class generators, manual `next` and `foreach`, nested loops, inside `try`/`finally` and in a `catch` block), 23-1-20 and
23-1-33 (cleanup order on a `yield break;`), 23-1-34 (rejected inside a `finally`). Still to cover, with the phase that owns it:

- phase 7 (done, 23-1-23 and 23-1-24): in a thrown iterator `yield break;` completes normally (`next` returns false and writes no thrown value, even from
  a `catch` block that handled an error), and a thrown result and `yield break;` leave through the same return, so the
  cleanups run once; goldens 23-1-23 and 23-1-24 carry it.
- phase 8: `yield break;` in a generic and in an expanded-yield generator (23-1-28..30 and 23-1-25).

## Evidence gaps to put to the owner as new goldens (not created)

The B7.13 test list names cases no placeholder covers: nested iterator loops, exhaustion then repeated `next`, native
calls inside a generator, value versus reference yields, and a direct call versus `foreach` returning the same values.
Propose each at the phase that needs it, with Checklist section and purpose, and wait for approval. Candidates: nested and
exhausted-repeat (phase 3), yield in `try` and `catch` and the `finally` rejection (phase 4), native call (phase 9).

## Risks

- `camp_scalar_lowering.camp` is 15k lines with one owner-tracking model (`ownedAllocations`, `allocationAliases`);
  lifted locals and state destruction add a second storage class there. Open ticket ba66 (owned-array copy-delete double
  free) is in the same code and can corrupt state destruction in phases 4 and 5.
- Lifetime analysis assumes locals live in the frame; lifted locals live in the state, so retained scoped values interact
  with 23-1-13/14.
- Erased and `stackalloc` semantics are decided in phase 2 (classification) even though the generic cases arrive in
  phase 8; deciding them late would mean reworking the lifting mechanism.
- A `struct iter` exposes its layout over the ABI, so a layout change after release is an ABI change.
- Each new diagnostic is a new `SEMANTIC_*` code and message in `camp-service` and costs one beta rebuild (about 8 minutes).
- The bootstrap has no working oracle for `try/finally` inside a generator.

## Next step

Phases 1 to 8 are done. Phase 9 (generated calls, availability and close-out) is done except for the items listed in
its progress note, which wait for the owner.

Other leftovers from phase 7, for the owner: an unreachable statement after `yield break;` or `throw` in a generator fails
without a location (existing; the goldens avoid it); a manual `state.next(...)` with an uncaught thrown error reports at the
receiver where the bootstrap reports at the call parenthesis; a conversion error on `throw` reports at the start of the
expression where the bootstrap reports at its last name (same difference as for `return`).
