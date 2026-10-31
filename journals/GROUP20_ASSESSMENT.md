# Group 20 (cleanup) assessment, 2026-10-30

Status: group 20 is complete as the checklist defines it. 21 goldens run and pass (`bash tmp/p82/s9/groups.sh 20Cleanup`), plus the two grammar goldens. Everything below is what a probe session found beyond the checklist. Probe sources are in `beta/tmp/p82/s20/` (`r1`/`r4` runtime, `e1` diagnostics, `z1` and `x3` the unfiled bug, `v*`/`w*`/`x*`/`y*` array cleanup narrowing).

## Done

- Golden 20-1-19-finallyDeleteArray added, bootstrap-first, beta identical (commit 205e90c9).
- Beta fix, commit 536a72b4 in `camp_scalar_lowering.camp`: `new int[n] finally delete` freed the array twice. A local that owns a `new` array was freed by the return's exit action (`scalarReleaseOwnedLocals`), which is lowered before the `finally` body that deletes it. The manual form `try { return 1; } finally { delete a; }` crashed the same way. The exit action now skips a local that a finally it crosses deletes (`scalarDeletedByFinally`, `scalarEnclosingFinally`, `scalarBlockWithin`).
- Ticket 8929 filed: the `thrown(E)` status-return form (docs 09 and 17). The bootstrap never implemented it (emits C with no `return 0` on the success path, so a `catch` can run on success); beta rejects the declaration. New work, no golden covers it.

## Open, not filed (ticket creation needs the user's approval)

- Beta double-frees when an owned array is copied and the copy is deleted, with no `finally` involved. Repro (`s20/z1.camp`): `int[] t = new int[n]; int[] a = t; delete a; return 1;` fails with "execution failed with status 10"; the bootstrap prints 1. The same shape with `int[] a = t finally delete;` (`s20/x3.camp`) fails for the same reason. The owned-allocation tracking (`ownedAllocations`/`allocationAliases` in `camp_scalar_lowering.camp`) does not see that `a` and `t` share an allocation. My finally fix does not cover it.

## Awaiting the user's rulings

The bootstrap accepts all six silently and beta agrees; the docs do not rule on them. Probe: `s20/e1.camp`. I did not check runtime behavior of any of them.

1. Catch type that no call in the `try` throws (unreachable handler).
2. Duplicate catch type on one `try` (the second handler never runs).
3. `catch (int n)`: a non-error type is accepted as a handler that never matches; the call is then reported as unhandled, but the catch itself gets no diagnostic.
4. `return` inside a `finally` body (`try { return 1; } finally { return 2; }`).
5. `break` inside a `finally` body in a loop.
6. `finally delete` on a struct value (`Val v = default finally delete;`).

Both compilers do report: a call whose error no catch matches, `throw` with no thrown slot or handler, `try` with no `catch`, and a wrong-typed `catch`.

## Not holes

- Pointer catch variables (`catch (Err* e)` with `delete e`), `finally` in loops with `break`/`continue`, rethrow from a `catch`, `finally` method cleanup on a struct, and `finally delete` on class pointers all match the bootstrap in beta. Only the first of these (pointer catch variable) has no golden of its own.
- Cleanup inside lambdas, async and iterators belongs to groups 21 to 23 (deferred).
