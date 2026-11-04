# Nominal Newtype Alignment Plan (proposal 027)

Status: plan approved with the owner decisions in section 5 (2026-11-03). Phase 0 in progress.

Reference: `dev/docs/proposals/accepted/027-nominal-newtypes-and-stream-callables.md`; bootstrap
commits `bcc4fe1b` (phase 1: syntax and streams), `3bd0208d` (phase 2: nominal conversions),
`7443b926` (phase 3: iterator factories), `a62d1cf1` (docs). Canonical semantics now live in
`dev/docs/semantics/03`, `07`, `dev/docs/language/11`, `14`, `16`.

## 1. What changed in the bootstrap

1. **Declaration order.** Callable and iterator newtypes are `newtype Name<params>: UnderlyingType;`.
   Parameter lists, names, defaults, receiver contracts, call specs and target specs all move into
   the underlying callable type (`newtype Callback: fn _pascal nint() _near;`). The kind-first form
   is dead; beta needs no recognition or special diagnostic for it.
2. **`newtype iter` protocol removed.** `newtype iter nuint Sink(char[] buffer)` (advance call is
   `bool(T* current, params)`) has no replacement. A nominal iterator is `newtype Name: iter T;` or
   `iter(T, thrown E)`, with only the ordinary protocol. A factory is explicit:
   `newtype F: fn iter int(int initial)` or `delegate iter ...`.
3. **Conversions are nominal and target-directed.**
   - Out: a value newtype implicitly unwraps to its representation, then takes an ordinary
     implicit conversion to a destination fixed independently (initializer, assignment, argument,
     return, conditional arm, array element). Never to another newtype, never through pointers,
     arrays, `out`, or optionals.
   - In: always an explicit cast. Integer-backed: ordinary explicit integer conversion both ways.
     Callable newtypes: structural callables (values, function and method references, lambdas) no
     longer initialize one implicitly; a cast acquires the identity, a lambda operand of a cast is
     checked against the cast target, an ascribed reference already has the nominal type.
   - A context-free `fn` newtype converts implicitly to raw `fn*`; recovery is an explicit cast.
   - Inference never treats N as U: `auto`, `[a, 1u]`, `flag ? a : 1u` and generic inference keep the
     nominal type and fail on mixed arguments; a fixed target allows the conversion.
   - `==` / `!=` on the same newtype, `default` either side; no cross-type or underlying operands.
4. **Stream contracts.** Reader and writer newtypes become operation delegates:
   `ByteReader: delegate nuint(byte[] buffer, thrown IoError error)`, writers take `const T[]`.
   Added `writeAll`, `tryReadChar`, `ACharReader`/`ACharWriter` on `FileHandle`; the `getCharReader(ByteReader)`
   family of raw call/context casts is removed; calling through a callable newtype with
   `catch error` fills the declared thrown slot.

## 2. Assessment of beta

### 2.1 Where beta stands

- **Value newtypes already use `newtype Name: uint;`.** Only callable and iterator newtypes change
  spelling.
- **The beta parser probably needs little.** The type declaration parser accepts `: type-list`
  and the callable and iterator type nodes already parse their own parameter lists. The old kind-first
  prefix parse can be dropped for newtypes.
- **The semantic binder reads the signature from the wrong place.** It takes the parameter list as a
  direct `PARAMETER_LIST` child of the declaration node. After the change it lives inside the
  `CALLABLE_TYPE`/`ITERATOR_TYPE` node under `UNDERLYING_TYPE_LIST`.
  Sites: `camp_type_bind.camp` (about 573, 916, 1133, 1214, 1750, 1820), `camp_signature_bind.camp`
  (about 27, 210, 696, 2909, 4366: ascription overload shape, `escaped this`, defaults, ordinals),
  and the symbol and metadata extraction of parameter names and defaults.
- **`newtype iter` has its own machinery to delete.** `semanticBindIteratorContract`
  (`camp_type_bind.camp` 1781), `recordIteratorNewtype` and `iteratorNewtypeYield`
  (`camp_type_system.camp` 1362, `camp_erased_type.camp` 91, `camp_body_bind.camp` 5121). These
  become "nominal wrapper over an ITERATOR type": foreach, calls, generator-state conversion and
  erasure must treat it like the iterator it wraps. Beta's iterator work (phases 1 to 9) already
  covers iterator values and callable results of iterator type, so factories are mostly re-spelling
  plus the known pending bootstrap bug about a delegate newtype returning an iter.
- **Conversion code is context-free today.** `classifySemanticConversion`
  (`camp_conversion.camp`) is used both for destination checks and inference. Implicit acquisition of
  callable newtypes lives at `camp_conversion.camp` 52 to 74 and `camp_body_bind.camp` ~2202.
  Value-newtype out-conversion is currently rejected outright (golden 03-3-08 asserts it).
  027 needs a target-directed unwrap step applied only after a destination is independently fixed,
  and inference/common-type/generic-inference must not use it.
- **Operators and comparison largely match.** `INVALID_NEWTYPE_OPERATION` and the comparison rule
  already reject arithmetic and mixed operands. Needed: `default` on either side of `==`/`!=`.

### 2.2 Size of the migration

- **Source declarations.** Std-lib 8 stream newtypes; compiler 2 delegates
  (`ServiceOutputSink`, `ExecutionLogSink`); wstn about 25 `newtype fn _cdecl ...` and 3 delegates
  across 6 files plus `wstn-waystone/docs/wir`.
- **Goldens with legacy callable newtypes.** About 38 files: 14-callables (18), 11-constness (6),
  01-structure (2), 13-generics (2), 23-iterators (2), and one each in 06, 08, 12, 15, 17, 24.
  Mechanical re-spelling, plus semantic edits where they relied on implicit acquisition.
- **Goldens whose meaning changes.**
  - 03-3-08 (value newtype boundary): `int toInt = meters;` and `long toLong = meters;` become legal;
    `Distance distance = meters`, mixed comparisons and literals stay errors.
  - 14-1-22 (callable implicit source): purpose is now the opposite; acquisition needs a cast.
  - 14-1-10/11/13/16/25/29/33/35 and related ascription goldens: check each for implicit acquisition.
  - 23-1-26 (iteratorNominalContract) uses `newtype iter nuint Sink(const char[] buffer)`; the
    concept is removed. Needs rewrite as nominal iterator plus explicit factory (owner decision on ID).
  - 23-1-27, 13-1-49: re-spell.
- **Std-lib.** Beta's `std-lib` is an older snapshot than the bootstrap's `lib/std` (it differs from
  the pre-027 bootstrap by about 16 lines in `std_stream`, 21 in `std_list`, and lacks the directory
  externs, `within (allocator)` forms, `tryGetItem`, `take`). So the 027 delta must be applied as a
  patch (`git diff bcc4fe1b^ HEAD -- lib/std`, about 460 lines in 5 files), not as a file copy. It
  includes new std tests that exercise the operation-delegate contract.
- **Consumers of the stream API.** About 35 files use `CharWriter` and friends (CLI, JSON, testsuite
  capture, ext-json, ext-argparser, wstn-cli), but almost all go through `write`, `writeLine`,
  `.CharWriter` (the `getCharWriter` accessors keep their names). Direct protocol users are only the
  std-lib itself and `std_stream_tests`. ext-ansiterm has no stream newtype usage.
- **Metadata/API publication.** Declarations must publish with the new spelling and keep names and
  defaults (027 section 1). Verify the beta metadata schema stores callable newtype parameter names
  and defaults, and what writes `_api.camp` text (the checked-in `bin` copies are bootstrap output).
  Likely at most a small metadata change; the `24-attributes` Api golden covers it.

### 2.3 Gate: the current state

The rebuilt `dev/bin/campc` (today 08:39) rejects the old spelling with an error that never lets the
declaration compile (verified with a probe). Beta's compiler and ext packages are built by that
bootstrap, so **beta cannot currently be rebuilt** until its own callable newtype declarations are
re-spelled. The compiler's own source also links the bootstrap's `lib/std` (already migrated); the
golden suite links beta's `projects/std-lib`. I have not run the beta build or any suite.

## 3. Plan

Each phase ends with a local commit (no Co-Authored-By) and targeted runs only; no Windows/Linux
sweeps unless asked.

### Phase 0: restore the build (unblocks everything) — DONE 2026-11-03
Done: 28 declarations re-spelled (compiler 2, wstn 25, wir spec doc 1); casts or ascriptions added where the
bootstrap now requires explicit acquisition (`camp_wir_execution.camp`, `camp_cli_compile.camp`, the two testsuite
log captures, one wstn runtime test). Left for phase 1 because beta's own binder still reads them: the source string in
`camp_metadata_erased_projection_tests.camp`, std-lib streams (phase 4), the goldens. Bootstrap bug: a namespace-qualified
ascription (`: Wstn::WirLogSink`) did not give the nominal type (BUG-476, fixed in dev; the two explicit casts in
`camp_wir_execution.camp` and `camp_cli_compile.camp` were dropped again). Results:
camp-cli builds; module tests camp-wir 15, camp-service 59, wstn-target 21, wstn-runtime 101 pass; groups 01, 03, 14, 23
match the pre-change counts (45/49/32/43 passed). wstn-cli, wstn-c99 and wstn-tool do not compile with this bootstrap for
reasons unrelated to 027 (byte/char comparison, a scoped-lifetime check, long to ulong); not verified against the older bootstrap.
Original scope:
- Re-spell the legacy declarations in compiler sources (`camp_service_compilation.camp`,
  `camp_wir_execution.camp`), wstn projects and docs, and the module tests that embed source strings.
- Build beta (`build.sh`) with the new bootstrap; fix whatever the bootstrap's nominal rules (cast
  required to acquire a callable newtype) now reject in beta's own sources.
- Exit: beta builds; a smoke golden group (01, 03) matches the pre-change results except for the
  known legacy-syntax goldens.

### Phase 1: new declaration syntax in beta — DONE 2026-11-03
Done: the parser no longer takes the kind-first form or a declaration-level parameter list for `newtype`; the binder binds a
callable or iterator newtype's underlying type node directly (parameters live in the node), the ascription overload-shape
check reads that node's list, and `semanticBindIteratorContract` is gone. 35 goldens and the metadata test string re-spelled
(`respell.py` mis-converted two `fn constof(source) byte*` results; fixed by hand); 06-1-21's column moved to the callable
node (20,25)-(20,34), as in the bootstrap. beta's std-lib sources were made identical to the bootstrap's `lib/std/src` (13 files,
which also brought the 027 stream delegates), because the golden suite links them. Results: groups 01, 03, 04, 05, 06, 08, 11,
12, 13, 14, 15, 17, 18, 19, 20, 24 and module tests camp-metadata/syntax/semantics pass; 23 passes except 23-1-26 and 23-1-27 (phase 2: they
still declare `newtype iter`). Left: `iteratorNewtypeYield` (now always none) and `recordIteratorNewtype`, std-lib tests (phase 4).
Found: named arguments through a callable newtype (`f(b: 4, a: 3)` for `Adder: delegate int(int a, int b)`) are accepted by the
bootstrap and rejected by beta ("names a parameter that the callee does not declare"); beta only names parameters from a written
callable type, not from the newtype's declaration. Not verified whether the legacy spelling worked; to be decided with phase 3.
Tracked as tix 1b7b (fixed together with 9093, defaults through a newtype); the aggregate `{ 5, default }` crash with a callable field is tix 792f.
Original scope:
- Parser: drop the kind-first path for newtypes; confirm `newtype Name<T: ...>: fn _cdecl R(...)
  _near;` (and iter, once, delegate, async forms) parse.
- Binder: read parameters, defaults, receiver contract, specs from the underlying callable node.
  Carry names and defaults for callable newtypes through to signature and metadata.
- Migrate all callable-newtype goldens' declarations (about 38 files) and run groups 01, 08, 11, 12,
  13, 14, 15, 17, 24 targeted. Behavior must not change in this phase except where the old iter
  protocol was used (23-1-26).
- Exit: all those groups pass with the new spelling and the old conversion rules still in place.

### Phase 2: nominal iterators and factories — DONE 2026-11-03
Done: `newtype N: iter T` / `iter(T, thrown E)` binds as a wrapper of the ITERATOR type (`semanticNominalIteratorUnderlying`);
`recordIteratorNewtype`/`iteratorNewtypeYield` are gone. The wrapper has the iterator's yield and call carrier, so it is
called (`n(&cur)`, `n(null)`) and enumerated by `foreach`. Conversions as the bootstrap: nominal to `iter T` implicit, `iter T`
or another nominal to a nominal is explicit only, a generator state (struct or class) never converts or casts to a nominal
(`FORBIDDEN_CAST`), and a state converts implicitly only to a structural `iter`. Generic substitution now descends into
`iter T` / `iter(T, thrown E)`, so `Repeater<T: int>: fn iter T(T)` constructs. Lowering: a call through a callable value
whose result has components (array, optional, iterator) now places them before the `thrown` slot, as a direct call does (a
factory with a thrown input and `catch` set the wrong slot before). 23-1-26 is rewritten as the nominal iterator and factory
test (the bootstrap's own `nominal_iterator_factories` shape, split into small functions; output equals the bootstrap); 23-1-27
keeps its cases minus "a contract is not enumerated". Results: group 23 43/43; groups 11, 12, 13, 14, 15, 17, 05 and module tests
camp-semantics/lowering/expansion pass.
Found, not fixed (beta): (1) a local that shares a function's name is not the callee of `name(...)` (tix c43f; semantic call validation
and lowering pick the function; `iter int gen = gen(1); gen(&cur);` works in the bootstrap). (2) A function with more than 255
registers reports "semantic analysis failed" without a message when the cause is the cap (seen in `main` of a long probe).
Found, bootstrap: a call through a `delegate int[](int, thrown Err)` with `catch e` leaves `e` unset (the `fn` form sets it);
probe `tmp/p83/ph2/d1.camp`, filed as BUG-481.
Original scope:
- Remove `semanticBindIteratorContract`, `recordIteratorNewtype`, `iteratorNewtypeYield`; bind
  `newtype N: iter T` / `iter(T, thrown E)` as a nominal wrapper of the ITERATOR type.
- Foreach, calls, and the generator-state to iterator conversion accept the wrapper; erasure of
  generic factory results; `newtype F: fn iter ...` and `delegate iter ...` as ordinary callables
  whose result is an iterator (distinct factory and iterator contexts).
- Rewrite goldens 23-1-26/27. Check the pending bootstrap bug list for the delegate factory defect.
- Exit: group 23 passes.

### Phase 3: nominal, target-directed conversions — DONE 2026-11-03
- Add the unwrap step at fixed destinations only: locals, fields, assignments, arguments, returns,
  conditional arms, array elements. Exclusions: another newtype, pointers, arrays, `out`, optionals.
- Explicit casts: integer-backed in both directions with the literal range check; pointer-backed keep
  their fences; callable newtypes require a cast to acquire; lambda operand of a cast typed from the
  cast target; ascribed references keep the nominal type; fn newtype to `fn*` implicit, back explicit.
- Remove implicit callable acquisition (`camp_conversion.camp`, `camp_body_bind.camp`) and fix
  every golden and beta source site that relied on it.
- Inference: auto, conditional, array literals, generic argument inference keep nominal identity and
  fail on mixed arguments in either order; fixed targets allow conversion. `default` either side of
  `==`/`!=`.
- Exit: groups 03, 04, 10, 13, 14, 19 pass; affected goldens updated (03-3-08, 14-1-22).
- Result: `classifySemanticDestinationConversion` (camp_conversion.camp) adds the value-newtype unwrap and is
  used only at fixed destinations (copy checks, executable ConvertValue for non-casts, assignment and setter
  metadata, overload applicability, array-literal elements); `classifySemanticConversion` stays context-free
  for inference. New `SEMANTIC_INVALID_NEWTYPE_CAST`; casts check the literal range, reject newtype to another
  newtype, pointer-backed newtype to an integer and a delegate newtype to or from `fn*`. A representation
  extension is no member of a value newtype, and a common-type failure names the non-nominal operand.
  Goldens: 03-3-07 and 03-3-08 rewritten from the bootstrap matrix, 14-1-22 renamed ...ExplicitSource,
  14-1-29/33/37 cast their raw sources. All 22 golden groups and the six compiler module test suites pass.
  Left: lambda operands of a cast (lambdas are not implemented in beta; m3 probe lines 22 and 27).

### Phase 4: standard library and packages — DONE 2026-11-03
- Apply the bootstrap's `lib/std` delta (std_stream, std_console, std_file, std_list, std tests) to
  `projects/std-lib` as a patch; resolve the snapshot differences by hand.
- Diff the whole public std surface against `dev/lib/std` and reconcile it exactly (owner decision 2).
- Adapt ext-json, ext-argparser (callbacks, retained writers), and check ext-ansiterm output.
  Update std-lib `std_stream_tests` and package tests; keep write failures from truncating silently.
- Exit: std-lib, ext-json, ext-argparser test projects pass (macOS, targeted).
- Result: `projects/std-lib/src` was already byte-identical to `dev/lib/std/src` (phase 1), so the public surface
  matches exactly. `tests/` is now the bootstrap's 20 test files, each behind beta's `requires (TEST_MODULE);`
  header (the old copies predated `within escaped` allocators, `tryGetItem`/`take`, `compareTo`, the 027 stream tests);
  `campc test std-lib.campbuild` with the bootstrap: 29 passed. ext-json 7, ext-argparser 8 and ext-ansiterm 5 tests pass
  unchanged against it (they only use `CharWriter` through `write`). Beta's packages intentionally stay unsynced with the
  packages repo for now (owner, 2026-11-03). Left: beta's ext packages are older branches of the
  `packages` repo (`Ext::Json` namespace, JsonWriter error reporting, argparser partial-writer coverage, ansiterm edits
  in its working tree), not synced; beta's own CLI has no `test` mode, and the beta CLI cannot build the std-lib project
  by itself (the golden suite and beta sources use the bootstrap's lib/std), so the std tests run on the bootstrap only.

### Phase 5: golden coverage, docs and close-out — DONE 2026-11-03 (one golden question open)
- Walk the bootstrap's `nominal_newtype_conversions_invalid`, `nominal_newtype_inference_invalid`,
  `callable_newtype_acquisition_invalid`, StdRun `nominal_newtype_conversions`,
  `nominal_iterator_factories` and the std stream tests against the existing goldens. Fold each case
  into an existing golden where one fits (rewrite it); retire goldens that no longer test anything.
  A new ID is proposed only for a case with no home, with the justification, and goes through the
  bootstrap first.
- Update `CHECKLIST.md`, `docs/metadata/camp-metadata-v1.md` if the schema changes, this plan, and
  the memory entries.
- Run affected groups, module tests (`modtests.sh`) and `validate.sh`.
- Result: the bootstrap's `nominal_newtype_conversions_invalid` was already 03-3-08 (phase 3); its
  `nominal_newtype_inference_invalid` matrix is now folded into 03-3-08 (same lines as the bootstrap, GroupId stands
  in for ProductId) and `callable_newtype_acquisition_invalid` rewrote 14-1-16 (retiring its two-newtype crossing, which
  the matrix covers). The StdRun `nominal_newtype_conversions` runs on beta apart from its lambda rows and the known
  `{ id, id, default }` delegate-field crash, so its callable rows (bound method, `void*` context, `fn*` round trip) were
  added to 14-1-22 and the value rows were already 03-3-07; `nominal_iterator_factories` is 23-1-26 (the bootstrap file
  runs on beta except where its `auto repeated` local hides the generator `repeated`, the shadowing bug of tix c43f). Beta now reports
  the bootstrap's legacy `newtype fn T Name(...)` spelling once per declaration at the `newtype` keyword
  (`SYNTAX_LEGACY_CALLABLE_NEWTYPE`, one static message instead of the bootstrap's per-declaration rewrite).
  Same positions as `callable_newtype_legacy_invalid`. No golden covers that diagnostic: the owner ruled on
  2026-11-03 that no golden tests the deprecated spelling (14-1-38 dropped). All affected groups
  (01, 03, 14, 23) and the camp-syntax, camp-service and camp-semantics suites pass.

## 4. Risks

1. **Largest risk: conversion rewiring.** One classifier serves inference and destination checks.
   Target-directed unwrap must not leak into inference, overload ranking, or generic deduction
   (027 section 2.6). Mitigation: add the unwrap as a separate step at fixed-destination call sites,
   and port the bootstrap's inference matrix tests first.
2. **Beta cap.** Modules with `requires` conditions are limited to 256 functions plus instruction
   records; new std delegate helpers could push `std` near it (ticket not filed; needs approval).
3. **Std-lib divergence.** The patch will not apply cleanly; the std tests are the check.
4. **Iterator factories.** The pending bootstrap bug about a delegate newtype returning an iter
   (duplicate `context`) may limit what the oracle can confirm.
5. **Three dependent states.** The bootstrap binary, beta's `std-lib`, and the bootstrap's `lib/std`
   must line up; keep `dev/bin/campc` as built today (no rebuild without asking).

## 5. Owner decisions (2026-11-03)

1. **Goldens: rewrite, don't add.** These are changes to existing semantics, so the original test
   surface should cover most of it. Rewrite existing goldens to the new rules; retire a golden when its
   test is no longer necessary; add a new golden ID only when the new behavior has no existing home and
   the addition can be justified. No trail of half-used leftovers of the old syntax. The bootstrap's
   new matrices (`nominal_newtype_conversions_invalid`, `nominal_newtype_inference_invalid`,
   `callable_newtype_acquisition_invalid`, `nominal_iterator_factories`) are a checklist of cases to
   find homes for in existing goldens (03-3-07/08, 04-2, 10-2, 13-1, 14-1, 23-1), not a list of new
   goldens. 23-1-26 is rewritten in place as the nominal iterator and explicit factory test (its
   parameter-bearing `Sink` half is retired: streams are now operation delegates, covered by the std
   tests); 23-1-27 loses the "contract is not enumerated" case.
2. **The std-lib public API surface must match the bootstrap's exactly.** The two compilers will
   share std-lib code, so beta follows the bootstrap: `getCharReader(ByteReader)` and the other raw
   call/context casts are dropped, `ACharReader`/`ACharWriter` accessors added, and so on. Because
   beta's `std-lib` is an older snapshot, phase 4 compares the whole public surface (not only the
   027 delta) and reconciles every difference, including the directory externs, `tryGetItem`, `take`
   and the `within (allocator)` forms. Anything beta cannot yet compile is recorded, not dropped from
   the surface.
3. **The 256-function cap ticket** is still open (needs approval before filing); phase 4 will show
   whether the larger std surface reaches it.
4. **Group 23 plan.** `ITERATOR_GENERATOR_PLAN.md` is updated: the nominal `newtype iter` row, the
   thrown slot order of a parameter-bearing contract and the related phase 6/7 notes are marked
   superseded by 027. `@symbol` on a generator and the nested state spelling remain undecided.
