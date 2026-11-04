# Close-out checklist: proposal 027 follow-ups and group 23 (B7.13)

Prepared 2026-11-03. Order is chosen to share beta rebuilds (about 3 minutes each, `tmp/p82/s9/build.sh 40`) and
group runs, and to leave the bootstrap-dependent tickets for last. Work stops after each block's commit; nothing
is pushed. Rules that apply to every step: macOS runs stay narrow (targeted groups and module suites only), new or
changed expected output is checked against the bootstrap (`tmp/p20/bs2.sh`) before it is renamed to `.expected.txt`,
ask before adding a golden ID, commit messages carry no Co-Authored-By line, a closed ticket gets `tix done`.

Decisions already taken (owner, 2026-11-03): no golden for the deprecated callable newtype spelling (14-1-38 dropped);
beta ext packages are not synced with the packages repo yet; `@symbol` on a generator moves the state type and helpers
too; the `Owner_nameIter` spelling is confirmed; implicit `escaped` and the thrown slot get metadata markers; the
unguarded-availability error case extends 02-1-12; one three-platform layout run of group 23 happens at close-out.

## Gate 0: owner's bootstrap work (before anything below starts)

- [x] BUG-481 (delegate call, expanded result, `catch` argument) fixed in dev.
- [x] BUG-482 (`@symbol` on a generator) fixed in dev, with the docs sentence.
- [x] BUG-483 (`null` to a pointer to an expandable type) fixed in dev, with the docs sentence.
- [x] Owner question, not a filed bug (filed as tix 287d for review): the bootstrap accepts a non-trailing `thrown` slot (`int f(thrown Err e, int n)`)
  and then emits C that clang rejects (`f(4, &e)`). Docs only ever say "trailing". Decide: diagnose it, or support it.
  Repro `tmp/p82/s23/p9/q/t4.camp`. If diagnose or support, a bootstrap bug is filed after the ruling.
- [x] Release `dev/bin/campc` rebuilt (ask the owner before rebuilding it myself), then `git -C dev log` read so the
  fixed behaviour is what the later steps compare against.

## Block A: record keeping (no build)

- [x] A1. `journals/NOMINAL_NEWTYPE_PLAN.md`: replace the phase 5 note about the proposed 14-1-38 with "no golden for
  the deprecated spelling (owner ruling 2026-11-03)"; record that beta packages are intentionally unsynced; point the
  named-arguments gap at 1b7b and the aggregate-default crash at 792f; keep the lambda rows noted as Incomplete.
- [x] A2. Memory: `project_nominal_newtype_027.md` and its `MEMORY.md` line (drop 14-1-38 and "ext package sync" as next
  steps; point to this checklist). `project_group23_iterators.md`: mark the owner rulings of 2026-11-03.
- [x] A3. `tmp/p82/s23/PENDING_BOOTSTRAP_BUGS.md`: add a closing note (filed as BUG-482 and BUG-483; the rest filed
  earlier as BUG-471..481; the non-trailing thrown slot is Gate 0).
- [x] A4. Confirm the dev docs rows for semantics 02 "Generated State Behavior" and language 14 are in dev HEAD (they
  are: the working tree is clean). Nothing to commit there.

## Block B: callable newtype call binding and aggregate defaults (one rebuild; groups 03, 14)

- [x] B1. 1b7b + 9093: resolve the arguments of a call through a callable newtype against the newtype's declared
  callable type (names and defaults). Repro `tmp/p85/r1_named.camp`; 9093's repro for defaults.
- [x] B2. Candidate 14-1-15-ascriptionNamedDefaults (`tmp/p41/cand/`): run through the bootstrap first, install the
  golden, mark the CHECKLIST.md row (`[ ]` to `[x]`, PASSING).
- [x] B3. 792f: lower a positional `default` item for a callable field in an aggregate initializer. Repro
  `tmp/p85/r2_default.camp`; then restore the `Row row = { id, id, default };` row in the 027 conversions probe
  (`tmp/p84/ph5/conv3.camp`) and run it on beta.
- [x] B4. Build, run groups `03Values`, `14Callables`, `01Structure`; module suites camp-semantics and camp-lowering
  (whichever exist for the touched modules). Commit; `tix done 1b7b 9093 792f`.

## Block C: generators (one rebuild; group 23, group 02)

- [x] C1. 5aa4: accept `foreach (v in &s)` over a pointer to a state, in place, destroying the state. Repro
  `tmp/p85/r3_foreach_ptr.camp`. Extend an existing 23-1-xx foreach golden, not a new ID (ask first if none fits).
- [x] C2. 31af: diagnose a generator whose state-type name is already declared, at the generator name. Repro
  `tmp/p85/r4_dup.camp`. Check whether 23-2-01 takes the case; otherwise ask.
- [x] C3. 07a0: statements after `yield break;` (local plus call) must compile like the bootstrap. Repro
  `tmp/p85/r5c.camp`. Cover it by extending 23-1-08.
- [x] C4. Extend 02-1-12-unavailableReference with the unguarded generated-availability error (bootstrap first).
- [x] C5. Build, run groups `23Iterators`, `02*` availability group; commit; `tix done 5aa4 31af 07a0`.

## Block D: diagnostic positions (one rebuild; wide blast radius, so after Blocks B and C)

- [x] D1. 3874: report a conversion error on a member-access expression at its last name (return, throw, assignment,
  argument). Repros `tmp/p85/r7b.camp`, `r7c.camp`.
- [x] D2. cc46: report an unhandled manual `next` call at the call parenthesis. Repro `tmp/p85/r6_manual.camp`.
- [x] D3. Select the groups whose expected files contain conversion diagnostics on member-access expressions
  (`grep` the `.expected.txt` files), run them, and check every changed position against the bootstrap before
  renaming any `.actual.txt`. Run group 23.
- [x] D4. Commit; `tix done 3874 cc46`.

## Block E: metadata (one rebuild; after the bootstrap fixes land)

- [x] E1. 1e3c: read what the bootstrap's metadata and API output carry for escaped receivers/parameters and thrown
  slots; add the markers to beta's schema and API projection to match.
- [x] E2. Api golden: owner ruled no golden (2026-11-03); the camp-service module test covers the markers.
- [x] E3. Module suites camp-service and any metadata or API tests; groups with Api goldens. Commit; `tix done 1e3c`.

## Block F: tickets that wait on the bootstrap fixes (one rebuild)

- [x] F1. 4ba8: diagnose `null` to a pointer to an expandable type, with the fixed BUG-483 text and position. Repro
  `tmp/p85/r8_optptr.camp`; the ticket's three-form repro.
- [x] F2. 8f41: `@symbol` on a generator renames the state type and helpers like the fixed BUG-482 does; metadata and
  API follow; add the case to an existing group 23 golden (23-2-02 or 23-2-03).
- [x] F3. Build, run group 23 and the groups that hold the 4ba8 case; commit; `tix done 4ba8 8f41`.
- [ ] F4. b71b (256-record cap) stays open: it is a Waystone limit, not part of this close-out. Its note already
  records the group 23 effect (23-2-03 holds one conditioned generator).

## Block G: verification and B7.13 close-out

- [x] G1. Module suites camp-syntax, camp-service, camp-semantics (plus any module touched in B to F). Groups 01, 02,
  03, 14, 23 once more on macOS. Not the whole suite.
- [x] G2. One targeted run of group 23 on Windows, then Linux, for the state-layout check (authorized for this step
  only). Record results.
- [x] G3. Check the four B7.13 completion criteria in `journals/plans/B7-camp-lowering-execution-and-debugging.md`
  against the goldens; tick them.
- [x] G4. Commit the close-out with the `Beta-Stage: B7.13` trailer (format as in earlier stage commits).
- [x] G5. Tick `[ ] B7.13` in `journals/plans/B0-self-hosting-implementation-index.md`.
- [x] G6. Move `journals/ITERATOR_GENERATOR_PLAN.md` to a tmp folder (move, not delete); update the memory entries
  for group 23 and the class iterator model.
- [x] G7. Owner asked for the broad Windows then Linux sweep (2026-11-03); done, see the results below. macOS stayed narrow.

## Results, Blocks A to C (2026-11-03)

- B: name and default binding for a call through a callable newtype value now reads the newtype's own declaration
  (`semanticNewtypeCallableType`, body and executable bind); omitted trailing arguments are lowered from the declared
  defaults. A `default` delegate gets its context companion constant (`scalarFieldHasCompanion`), which fixed the aggregate
  and field store crash (792f). 14-1-15 installed as a name-first golden with named-argument rows; the bootstrap's
  conversions probe row `{ id, id, default }` runs on beta again.
- C: `foreach (v in &state)` accepted (5aa4); a generator's state type that collides with an authored declaration is
  reported at the generator name as SEMANTIC_ITERATOR_STATE_COLLISION (31af); unreachable code is a warning instead of a
  body failure, which had stopped the state layout from completing (07a0, root cause), and dead statements and yields of a
  generator are not lowered; 02-1-12 extended with a generator declared in a requires block.
- Verified on macOS: groups 01, 02, 03, 14, 23 and the camp-syntax, camp-service, camp-semantics, camp-expansion and
  camp-lowering suites pass. Not run: other golden groups, Windows or Linux.


## Results, Blocks D and E (2026-11-03)

- D: a failed conversion of a postfix expression is reported at its last member name, call parentheses or index brackets
  (`bodyConversionReportSpan`), and an unhandled thrown error of a call at the call parenthesis; both match the bootstrap on
  the repros and on ten expected files, which moved to the bootstrap's positions (03-3-06, 08-1-24, 10-3-07, 11-1-05,
  13-1-34, 14-1-20, 14-1-28, 15-1-34, 19-1-25, 19-1-26). Groups 01, 03, 04, 05, 08, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20 and
  23 were run. Four position differences that were already there are filed as tix 6e8d.
- E: metadata schema 1.3. A callable type's `thrown` slot gets its own component role (`CALLABLE_THROWN_PARAMETER`);
  a parameter that must be escaped, as written or as a `class iter` factory implies for its pointer-bearing arguments,
  carries `CAMP_METADATA_PARAMETER_ESCAPED` in its flags; an instance `class iter` factory carries
  `CAMP_METADATA_CALLABLE_ESCAPED_RECEIVER` in its callable flags. The reader gains `typeComponentRole`. The row validators
  now accept the flag bits the semantic enums already had (parameter flags up to 2047, callable flags up to 65535).
  The declared `thrown` parameter was already in the parameter flags. Beta writes no `_api.camp` text, so there is no
  second projection to change.
  Verified by `serviceEscapedAndThrownMetadata` (camp-service) and the metadata, semantics, expansion and symbols suites;
  groups 06, 23 and 24 pass. The Api golden is not written: it waits for the owner (see E2).

## Results, Blocks F and G (2026-11-03)

- F: `null` converting to a pointer to an optional, array or delegate is reported at the literal as
  SEMANTIC_NULL_EXPANDABLE_POINTER for a declaration, assignment, return and argument, at the bootstrap's positions
  (4ba8; covered by 04-2-09). A generator's native state type is its effective factory symbol followed by `Iter`, and the
  helpers extend it (8f41; covered by 23-2-02 at run time and the camp-expansion test `expansionIteratorSymbolOverride`
  for the names, since no golden kind shows a native name). A native duplicate-symbol diagnostic (the bootstrap reports
  "Duplicate symbol name" for two `@symbol` declarations that agree) is not implemented in beta, with or without a generator.
- G1: groups 01, 02, 03, 04, 10, 14, 23 and the camp-syntax, camp-lowering, camp-expansion, camp-metadata, camp-symbols,
  camp-semantics, camp-service and camp-cli suites pass on macOS. The Block D position change had left
  `loweringArrayDirectCallModel` expecting the whole call; it now expects the call parentheses.
- G2: group 23 passes on Windows and on Linux (WSL), 43 of 43 each, with the bootstraps updated to `305e65c1`. The
  hosts' bootstraps had been v0.13 and could not build beta; Windows needs a short root (`subst`) because the
  semantics archive command line exceeds the Windows limit.
- G7 (broad sweep, 2026-11-03, bootstrap `305e65c1` on both hosts, beta at 8ef826d4): every beta module suite and std-lib
  passes on Windows and on Linux (WSL), and every golden group does too. Golden testsuite totals, identical on both hosts:
  781 passed, 0 failed, 111 skipped (the skips are the incomplete lambda, async and attribute rows). Module counts:
  camp-core 3, symbols 6, syntax 20, semantics 39, expansion 6, lowering 36, wir 15, metadata 18, packages 6, build 16,
  target 3, workspace 20, service 60 (59 on Windows: `serviceConcurrentSnapshotReaders` sits under `SUBSYSTEM_POSIX`),
  cli 29, std-lib 29. The whole `camp-testsuite` module in one run passes on Linux but exceeds the bootstrap harness's
  fixed 5-minute limit on Windows (all 37 tests report "test harness timed out"), so Windows ran each testsuite test with
  `--filter`. Nothing differs from the bootstrap by platform.
