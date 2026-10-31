# Group 20 (cleanup) assessment, 2026-10-30

Status: group 20 is complete as the checklist defines it. 21 goldens run and pass (`bash tmp/p82/s9/groups.sh 20Cleanup`), plus the two grammar goldens. Everything below is what a probe session found beyond the checklist. Probe sources are in `beta/tmp/p82/s20/` (`r1`/`r4` runtime, `e1` diagnostics, `z1` and `x3` the unfiled bug, `v*`/`w*`/`x*`/`y*` array cleanup narrowing).

## Done

- Golden 20-1-19-finallyDeleteArray added, bootstrap-first, beta identical (commit 205e90c9).
- Beta fix, commit 536a72b4 in `camp_scalar_lowering.camp`: `new int[n] finally delete` freed the array twice. A local that owns a `new` array was freed by the return's exit action (`scalarReleaseOwnedLocals`), which is lowered before the `finally` body that deletes it. The manual form `try { return 1; } finally { delete a; }` crashed the same way. The exit action now skips a local that a finally it crosses deletes (`scalarDeletedByFinally`, `scalarEnclosingFinally`, `scalarBlockWithin`).
- Ticket 8929 filed: the `thrown(E)` status-return form (docs 09 and 17). The bootstrap never implemented it (emits C with no `return 0` on the success path, so a `catch` can run on success); beta rejects the declaration. New work, no golden covers it.

## Open, not filed (ticket creation needs the user's approval)

- Beta double-frees when an owned array is copied and the copy is deleted, with no `finally` involved. Repro (`s20/z1.camp`): `int[] t = new int[n]; int[] a = t; delete a; return 1;` fails with "execution failed with status 10"; the bootstrap prints 1. The same shape with `int[] a = t finally delete;` (`s20/x3.camp`) fails for the same reason. The owned-allocation tracking (`ownedAllocations`/`allocationAliases` in `camp_scalar_lowering.camp`) does not see that `a` and `t` share an allocation. My finally fix does not cover it. Re-probed 2026-10-31 with a beta binary newer than the last lowering change: both repros still fail, so it is not fixed.

## Rulings (2026-10-31)

Probe: `s20/e1.camp`. Both compilers accepted all six silently; the docs did not rule. Owner rulings, now tracked in tix:

1. Catch type no call in the `try` throws: warning, like other unreachable code (ticket baf6).
2. Duplicate catch type on one `try`: error (ticket 245a).
3. `catch (int n)`: the same warning as 1, not handled separately (baf6).
4. `return` inside a `finally` body: forbidden (ticket 7d3f).
5. `break` inside a `finally` body: forbidden (7d3f).
6. `finally delete` on a struct value: already specified in the docs; it destroys the value's owned resources and does not free the local storage, so whether it does anything depends on the struct. No work.

## Not holes

- Pointer catch variables (`catch (Err* e)` with `delete e`), `finally` in loops with `break`/`continue`, rethrow from a `catch`, `finally` method cleanup on a struct, and `finally delete` on class pointers all match the bootstrap in beta. Only the first of these (pointer catch variable) has no golden of its own.
- Cleanup inside lambdas, async and iterators belongs to groups 21 to 23 (deferred).
