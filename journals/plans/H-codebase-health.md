# H: Codebase health

This plan carries out the thirteen work packages of the 2026-11-16 design review
(`codebase-health-analysis.md`, section 5) as stages **H0 to H12**, plus a
closing gate **HQ**. The stage numbers match the review's package numbers.

It is not a numbered B segment. The owner decided on 2026-11-17 that it runs
after segment B8 and before B9. It adds no B stage, changes no row of B0, and
its commits carry `Beta-Health: Hn` instead of `Beta-Stage`. It is the owner's
authorized exception to following the B plans in order.

Removal trigger: when HQ is accepted, move a brief summary to
`journals/milestones.md` and delete this file or reduce it to the decisions that
still bind.

## Rules

- **No change to observable behavior.** The packages make the compiler and the
  interpreter faster and easier to change. They do not change what Camp accepts
  or rejects, any diagnostic's text or order, the WIR format, the metadata
  format, the CLI or any public API. Golden expected output never changes in
  this plan. WIR may change on purpose in H8 only, under "Intended output
  changes".
- The B8N owner decisions bind H1: the interpreter is not a sandbox and does no
  check native code would not do; a WIR pointer is a host address; threads run
  under a global interpreter lock, each with its own registers, frames and stack
  region; only the host target is interpreted.
- Camp's implementation limits stay met: 63 expression levels, 127 statement
  levels, chains of at least 1024, at a 1 MiB stack in Debug and Release on every
  host (`tools/probe-limits.sh`). Windows has a 1 MB main-thread stack: never put
  large by-value members in descriptors that are passed by value.
- No edit in `dev/`, no commit to a synchronized standard-library file.

## Stage order and decision points

```text
H0 ─┬─ H1
    ├─ H2 ─────────────────────────────────┐
    ├─ H3                                  │
    ├─ H4 (ruling 1) ─┐                    │
    ├─ H5 (ruling 2) ─┴─ [ruling 3] ─ H6 ─ H7 ─ H8
    │                                      └──── H9 (needs H2, H5)
    ├─ H10 (1f16)
    └─ H12
H11: ruling 4 only.  HQ: after the last stage the plan ends up containing.
```

Decision points, each a `RULING` entry in the packet's queue:

1. **H4: what a name is.** The per-owner name stores that tix 3ea6 added, or one
   interning name table in `camp-core` with a 32-bit `NameId`.
2. **H5: the container.** The library `List<T>`, or a compiler-local table type.
3. **After H5: where H6 to H9 go.** Before B9, interleaved with it, or after it.
4. **H11: the future of `wstn-c99`.** A tree and a second pass, or frozen at the
   subset the shims and qualification need.
5. **H8: the size limit** for a file in `camp-semantics`, asked when H8 starts.

Tickets in review that later stages build on (the owner rules on them; this plan
never sets one to done): a19e before H5, 845e before H7 to H9, 5136 before H9,
1f16 before H10.

## Testing tiers

Full suites take 20 to 30 minutes per platform, so they run once, at HQ.

- **Tier A, every commit, macOS:** build the modules changed; their `@test`
  suites; the output comparison against the current baseline
  (`tools/compare-outputs.sh`); the golden groups for the area changed
  (`--filter`); `tools/probe-limits.sh` in Debug when the change touches a
  recursive path in the parser, binders or lowering.
- **Tier B, when a stage is committed, macOS:** the full macOS golden suite, only
  if WIR changed during the stage or the stage changed the interpreter;
  `probe-limits.sh` in Debug and Release; `tools/probe-performance.sh`, with its
  numbers in the stage outcome.
- **H1 cross-host check, Windows and Linux:** the `wstn-runtime` module suite; the
  golden groups that execute the most code; the interpreter benchmark. No full
  suite.
- **Tier C, HQ:** the full three-host gate, Windows, then Linux, then macOS,
  compared with the B8.11 gate (beta `fbb93b8d`).

Remote runs are authorized only in H0 (the timing baseline), H1 (the cross-host
check) and HQ, one host at a time. A test is never lowered, skipped or added to a
pending list in this plan.

## Baselines

Filled in by H0.

### Output comparison

Baseline at the `4e053951` code (a Release `campc` built from it): `tools/compare-outputs.sh record --tag 4e053951`
gave 1,029 inputs (995 goldens, the standard library, the three Ext packages and 30 `probe-limits.sh` shapes) in about
two minutes on macOS (8 parallel compiles; 118 to 123 s over three runs). Two records at that commit are identical.
Of the goldens, 581 inputs build (the others are `errors` goldens or sources the beta compiler rejects, whose
diagnostics are recorded in order). The Ext sources, and beta's own compiler and Waystone modules, are rejected by the
beta compiler today, so they are recorded only as diagnostics (the modules are not in the corpus; tix e24a).
Manifests live in `tmp/BETA-022/outputs/<short-hash>/` (ignored). Compare a later commit with
`tools/compare-outputs.sh compare 4e053951`.

### Timing probes

`tools/probe-performance.sh` at the `4e053951` code, Release `campc` on each host (macOS on the development machine,
Windows MSVC and Linux gcc on the shared test host, one after the other).

**Compile seconds by size** (a series stops at its first failing size; `timeout` is 120 s). Growth exponents (time against
size, first to last size that compiled), macOS / Windows / Linux: `stmts` 1.3 / 1.3 / 1.4, `locals` 1.7 / 1.5 / 1.8,
`localuse` 1.9 / 1.8 / 1.9, `funcs` 1.8 / 1.8 / 1.9, `structs` 2.0 / 1.9 / 2.1. Every shape except `stmts` is
superlinear, `structs` worst: it passes 120 s at 10,000 items on every host. `cleanups` is rejected with "A compiler
resource limit was reached" at 31 cleanups in one body on every host (the fixed 32-entry table of review section 3.6).

| Shape | Size | macOS | Windows | Linux |
|---|---|---|---|---|
| stmts | 1000 | 0.06 | 0.06 | 0.04 |
| stmts | 2000 | 0.12 | 0.13 | 0.09 |
| stmts | 5000 | 0.34 | 0.37 | 0.33 |
| stmts | 10000 | 1.25 | 1.01 | 0.94 |
| stmts | 20000 | 2.87 | 3.25 | 3.00 |
| locals | 1000 | 0.05 | 0.07 | 0.04 |
| locals | 2000 | 0.11 | 0.14 | 0.13 |
| locals | 5000 | 0.47 | 0.57 | 0.64 |
| locals | 10000 | 1.78 | 1.95 | 2.20 |
| locals | 20000 | 7.25 | 7.09 | 8.66 |
| localuse | 1000 | 0.16 | 0.20 | 0.17 |
| localuse | 2000 | 0.48 | 0.55 | 0.53 |
| localuse | 5000 | 2.43 | 2.69 | 2.88 |
| localuse | 10000 | 10.37 | 10.43 | 11.12 |
| localuse | 20000 | 42.03 | 46.58 | 50.63 |
| funcs | 1000 | 0.23 | 0.29 | 0.24 |
| funcs | 2000 | 0.66 | 0.84 | 0.77 |
| funcs | 5000 | 3.33 | 4.36 | 3.97 |
| funcs | 10000 | 13.26 | 16.65 | 15.20 |
| funcs | 20000 | 57.36 | 68.37 | 65.67 |
| structs | 1000 | 0.13 | 0.16 | 0.13 |
| structs | 2000 | 0.51 | 0.56 | 0.52 |
| structs | 5000 | 3.33 | 3.45 | 3.46 |
| structs | 10000 | timeout | timeout | timeout |

**Nesting** (compile seconds, best of three; process start-up is about 0.01 s):

| Case | Depth 4 / 8 / 12 / 16 / 63, macOS | Windows | Linux |
|---|---|---|---|
| nested calls `f(f(...))` | 0.012 / 0.014 / 0.015 / 0.018 / 0.146 | 0.017 / 0.018 / 0.020 / 0.024 / 0.201 | 0.004 / 0.005 / 0.007 / 0.011 / 0.169 |
| nested member calls `s.add(s.add(...))` | 0.012 / 0.013 / 0.016 / 0.018 / 0.146 | 0.016 / 0.018 / 0.020 / 0.024 / 0.210 | 0.004 / 0.005 / 0.007 / 0.011 / 0.178 |
| nested parentheses | flat, about start-up | flat | flat |

**Interpreter** (loop iterations per second of one fixed loop body, `functions` is the module's function count; the CLI
does not expose the instruction counter, so an iteration stands for a constant instruction sequence and ratios are
instructions-per-second ratios). `first` and `last` are the loop function's position in the function table (the
lowering numbers functions in the order `main` reaches them):

| Functions | macOS first / last (last/first) | Windows first / last | Linux first / last |
|---|---|---|---|
| 10 | 1,065,332 / 812,917 (0.76) | 618,096 / 517,883 (0.84) | 251,793 / 233,004 (0.93) |
| 1,000 | 1,070,662 / 43,988 (0.041) | 618,465 / 29,197 (0.047) | 250,926 / 33,404 (0.133) |
| 10,000 | 1,055,969 / 4,648 (0.004) | 617,924 / 3,071 (0.005) | 247,268 / 3,439 (0.014) |

Raw output: `tmp/BETA-022/perf-macos.txt`, `perf-windows.txt` and `h0/lin-run2.log` (interpreter) with `perf-linux-first.txt`
(shapes and nesting, the first Linux run).

**What the numbers say about the review.** Section 3.1 (the interpreter scans tables by function position) is confirmed:
the same loop is 24 times slower as the last of 1,000 functions and 230 times slower as the last of 10,000 on macOS, with
the same shape on Windows and Linux. Section 3.2's worry that nested calls double in cost with each level is refuted
for the tree at `4e053951`: time grows about with the 1.5th power of depth (63 levels cost 0.15 s on macOS), and
nested parentheses cost nothing measurable. (The member-call exponential the review suspected was fixed with
tix 3ea6.) The same probes show section 3.5's linear lookups: every size shape except `stmts` is quadratic, so H3's
completion criterion is a real change.

## H0: measure first

Status at `4e053951`: partly done (`tools/probe-limits.sh` checks depth, not
time). Work: move the review into `journals/plans/`; write this plan; build
`tools/compare-outputs.sh` and `tools/probe-performance.sh`; record baselines on
all three hosts.

Completion criteria:

- [x] The review is in `journals/plans/` with its status section, and this plan
  file exists with every stage.
- [x] `compare-outputs.sh` covers the corpus, gives identical results for two
  runs at one commit, and has a recorded baseline for `4e053951`'s code.
- [x] `probe-performance.sh` runs on all three hosts, and this plan records its
  numbers.
- [x] The outcome says whether the nested-call and interpreter results confirm or
  refute review sections 3.1 and 3.2.
- [x] `tools/README.md` describes both tools.

Outcome: accepted (steering 01). Tools: `tools/compare-outputs.sh`
(1,029-input corpus, about 2 minutes, repeatable) and `tools/probe-performance.sh`,
plus `probe-limits.sh --emit`. Section 3.1 confirmed (a loop that is the last of
10,000 functions runs about 230 times slower); section 3.2's exponential nested-call
cost refuted (about n^1.5, 0.15 s at 63 levels). Size shapes are quadratic except
`stmts`; `structs` passes 120 s at 10,000 items. Beta cannot compile its own modules
or the Ext sources yet (diagnostics recorded; tix e24a for a concurrent-build crash).

## H1: interpreter tables

Scope: `wstn-runtime`, with small additions to `wstn-bind` and `wstn-read`. No WIR
format change.

- At load time, build per function: the register type, size and execution class
  arrays; the parameter types; whether the callee is an import; the switch table.
  Index them by function position.
- Keep the section views on the loaded module. No per-instruction helper calls
  `findSection`.
- Scalar reads and writes use width-specific access; object copies use the
  platform block copy.
- A frame is sized by its function's register count. A call does not clear a whole
  fixed frame. The frame stack is allocated once per thread, not per entry into the
  interpreter.
- One countdown handles the yield and instruction-limit checks. A separate loop
  body runs when no debugger is attached.
- Dispatch is a `switch`.

Completion criteria:

- [x] The benchmark shows the same speed for the first and the last function of the
  10,000-function module, within 5 percent, on macOS.
- [x] Interpreter speed, before and after, on all three hosts, is recorded in this
  plan.
- [x] The output comparison is identical to the baseline.
- [x] Tier B on macOS, plus the H1 cross-host check.

Interpreter speed, loop iterations per second, `functions` is the module size, `first` and `last` the loop function's
position (`tools/probe-performance.sh CAMPC --group interp`; before is the `4e053951` code from H0):

| Host | Functions | Before first / last | After first / last (last/first) |
|---|---|---|---|
| macOS | 10 | 1,065,332 / 812,917 | 1,802,044 / 1,823,087 (1.012) |
| macOS | 1,000 | 1,070,662 / 43,988 | 1,801,091 / 1,799,427 (0.999) |
| macOS | 10,000 | 1,055,969 / 4,648 | 1,803,689 / 1,795,845 (0.996) |
| Windows | 10 | 618,096 / 517,883 | 1,202,338 / 1,213,704 (1.009) |
| Windows | 1,000 | 618,465 / 29,197 | 1,202,876 / 1,210,775 (1.007) |
| Windows | 10,000 | 617,924 / 3,071 | 1,200,077 / 1,218,050 (1.015) |
| Linux | 10 | 251,793 / 233,004 | 702,623 / 733,578 (1.044) |
| Linux | 1,000 | 250,926 / 33,404 | 702,052 / 731,162 (1.041) |
| Linux | 10,000 | 247,268 / 3,439 | 710,737 / 706,751 (0.994) |

A call-heavy check (`fib(27)`, macOS, 832,000 calls) went from 0.49 s to 0.29 s.

Cross-host check (Windows, then Linux, a Release `campc` built on each host with the bootstrap): the `wstn-runtime`
module suite 116 passed, 0 failed, and the groups `testsuiteExecutionCapture`, `testsuite05Calls`, `12Lifetimes`,
`17Lifecycle`, `21Lambdas`, `22Async` and `23Iterators` all passed on both. macOS: the same module suite and groups,
the full macOS golden suite (43 units, 1,013 passed, 0 failed, 43 skipped as before), `probe-limits.sh` in Release and
Debug (30 probes, 0 failed each) and the output comparison against `4e053951` (1,029 inputs, 0 differ).

Outcome: accepted (steering 01). The interpreter no longer searches by function position. A register table
built once per run context (`WirRuntimeContext.registerInfo`, from the REG_TYPES section) gives the size and
floating-point kind of every register, so a float conversion, a signed or unsigned read and a register size no longer
find the function record by scanning the FUNCTIONS section (the review's section 3.1 cost) or look the type up per
instruction; the function record is also found directly when function IDs are one-based positions (as the other lookups
already did). A switch index (`switchStarts`, `switchOrder`, grouped by switch ID in image order) replaces the scan of
every switch case, an import flag per function ID skips the import table search for a call to an ordinary function, and
one countdown replaces the two modulo tests per instruction. `WirRuntimeFunction` gained `registerFirst`;
`WirRuntimeContext` gained the four tables (public structure fields, released with the other context tables). Not done
from the stage scope, filed as tix b1c7: width-specific scalar access and the platform block copy, frames sized by
register count without a whole-frame clear per call, one frame stack per thread, a debugger-free loop body, the
per-instruction `findSection` calls that remain in `runtimeLocalObjectSize`, `findWirCallsite` and
`findWirWideDescriptor`, and whether the opcode if-chain needs to become a `switch`. A replaced function version now
uses its own module's register table where the old code looked its registers up in the entry image.

## H2: bind each body once per compile

Scope: the `camp-service` driver, small changes in `camp-semantics`.

- The `SemanticBodyAnalysis` that `compilationBindBodies` fills is kept and handed
  to iterator layout and lowering.
- A body whose requirement is false is lowered like any other and stays in the
  WIR. The whole-module lowering retry remains only for a module in which such a
  body fails to lower.
- The symbol index is built once per compile.

Completion criteria:

- [x] A test-visible counter of `bindSemanticBodyCore` calls equals the number of
  bodies in a module test's sample. Generator and async roles are excluded until
  H8; the test says so.
- [x] A module with many false-requirement declarations lowers once (a module test).
- [x] The output comparison is identical to the baseline.

Outcome: accepted (steering 01). `compilationBindBodies` keeps its
`SemanticBodyAnalysis` on the compilation; iterator layout and lowering use it instead of a new one, so
a plain module's bodies are bound once (`serviceBindsEachBodyOnce`: four functions, four binder
calls, one lowering pass). `SemanticBodyAnalysis.getCoreCallCount()` and the compilation's
`getBodyBindCount()`/`getLoweringPassCount()` are the test-visible counters. One body that fails to
bind is reported only when it was the first one asked for, and lowering asks in its own order, so a
failed bind anywhere in the first pass (std-lib's `std_timing.camp` has two) makes lowering start from
a fresh analysis as before; every build with a clean first pass shares it. A module with many
declarations whose requirement is false lowers once (`serviceLowersOnceWithFalseRequirements`) because
those bodies lower like any other. A false-requirement body that fails to lower still costs the second whole-module lowering pass; the owner ruled (Q-05) that the retry stays and that false-requirement bodies stay in the WIR, because portable package WIR (B9.1a) must keep every guarded alternative. The symbol index was already
built once per compile. Output comparison against `4e053951`: 1029 inputs, 0 differ. Checks:
camp-service 79 and camp-semantics 45 module tests pass; golden groups 01, 02, 05, 17, 20, 21, 22 and
23 pass.

Tier B at `e3bf6d50` (macOS, once for H2, H3 and H12): `probe-limits.sh` Debug and Release, 30 probes, 0 failed. `probe-performance.sh` (Release): every size shape (`stmts`, `locals`, `localuse`, `funcs`, `structs`) and nesting shape linear (exponents 0.04 to 1.01; `funcs` 1.3 s at 10,000 and 2.5 s at 20,000, `structs` 0.79 s and `locals` 0.54 s at 20,000); interpreter last/first 1.02, 1.10 and 1.13 at 10, 1,000 and 10,000 functions; `cleanups` still stops at the resource limit between 16 and 31 (H5).

## H3: indexes for the core lookups

Scope: `camp-semantics`, `camp-wir`.

- A symbol-to-type array, and a hash for structural types. The primitive and `void`
  type IDs are stored fields.
- A document-to-tree array.
- Local lookup by scope: a per-body name hash or a scope chain.
- Function lookup by ID in WIR emission and lowering (tix d69f).

Completion criteria:

- [x] Compile time for the `structs`, `locals` and `funcs` shapes is linear up to
  20,000 items, shown by `probe-performance.sh`.
- [x] d69f is submitted as `review`.
- [x] The output comparison is identical to the baseline.
- [x] Compile time for the `localuse` shape is linear up to 20,000 items, shown by
  `probe-performance.sh` (added by steering 01).

Outcome: accepted (steering 01); commits `5b1877bd`, `e3bf6d50`.
Shapes on macOS at 5,000 / 10,000 / 20,000 items (baseline at 20,000): `structs` 0.17 / 0.33 / 0.67 s (hung past 120 s at 10,000), `locals` 0.15 / 0.26 / 0.50 s (7.25 s), `funcs` 0.54 / 1.03 / 2.0 s (57.4 s); `funcs` is 4.2 s at 40,000. All three series read linear. Indexes added: symbol records (growable name slots and chains), symbol-to-type, structural type hash, primitive and `void` ids, fields by symbol and by owner, signatures by symbol, accessor and constructor lists, source-name candidates for the dependency scan, bound bodies by signature, operands by owner (`SemanticExecutableBody.operandFirst`), local names per body (duplicate check), and a fact set on the lowering fragment for validation. Lowering `scalarFindSymbol` indexes directly, `scalarLocalHeldByLambda` is computed once per body, and the WIR verifier's `functionExists` tries the id's own position first. `campWirFindFunction` already used a per-symbol chain; d69f's remaining scans were the lowering ones above. Not done (profile-driven, outside the three shapes): `expressionFindLocal` is still a scan, so `localuse` stays superlinear (about n^1.8 at 20,000, 6.7 s); a body that uses `new` or member access still walks the constructor or accessor list. Comparison with `4e053951`: 0 differ (1029 inputs); an earlier run found the `constantContainingDeclaration` fast path losing top-level `inline` constants, fixed. Module suites: camp-symbols 6, camp-expansion 6, camp-semantics 45, camp-lowering 40, camp-wir 22, camp-service 79, wstn-verify 33 pass; golden groups 01/02/05/17/20/21/22/23 pass.

Local lookup (`e3bf6d50`): every local record carries the bucket heads of the body's name chain, so `expressionFindLocal` walks the chain instead of the whole local list; `localuse` is 1.5 s at 20,000 items (9.2 s before) and linear to 40,000. The `new` and member-access walks over every constructor and accessor are ticketed as f66a. Tier B: see the H2 outcome.

## H4: names and reference access to records

Needs ruling 1. Status at `4e053951`: about half done. Tix 3ea6 moved names out of
the signature, parameter, attribute, local, capture and constant records into
per-owner name stores. `SemanticTypeDescriptor` still holds its names inline,
`getType` still returns a copy (about 2,000 call sites), and names are compared
character by character.

Work, staged so that each step builds and passes:

1. Accessors that do not copy: `typeKind(id)`, `typeRef(id)`, and a reference view
   of a signature. Migrate the hot call sites.
2. Names, as ruling 1 decides. Long text (defaults, attribute arguments) goes to a
   text store with a start and a length (tix 366c).
3. The by-value `SemanticSignatureDescriptor` parameters become references.

Completion criteria:

- [x] No semantic record has an inline text buffer.
- [x] `getType` by value is gone from the binders.
- [x] 366c is submitted as `review`.
- [x] `probe-limits.sh` passes in Debug and Release on macOS, and the outcome gives
  the frame sizes of the recursive binder functions before and after.
- [x] The output comparison is identical to the baseline.

Amended by steering-02.
Owner ruling (steering-02): the evaluator's transient `ConstantValue` is not a stored record; the evaluator pool is tix bd48.

Outcome: accepted (steering-02); commits `b6a9ee5b` (step 1), `33bd2c5a`, `670b656b`, `919329ae`, `090153ee`, `45ea1927`, `37e40719` (step 2), `361097f3`, `40f22f11` (step 3) and the stage commit.
Step 1: type descriptors live in fixed 256-entry pages that never move; `typeRef(id)` and `typeKind(id)` borrow, `getType` stays as the copying public form, and the 44 binder files use the borrowing forms. A slice assignment whose target has a side effect ran the effect twice while the page table grew (BUG-595, filed in dev); the table now takes the index first.
Step 2: `Table<T>` (camp-core, the H5 table type) and `NameTable` with `NameId` (camp-core): text is interned once, equality is by ID, long text has no cap. The five owners (type system, signature set, body analysis, constant set, executable body) intern into a `NameTable`; `SemanticNameStore` is gone. Records hold views into it or into the source: type descriptors, parameters, attributes, locals, captures, constants, configuration values, spec results, name references and import aliases. 366c: attribute arguments and parameter defaults are no longer capped at 256 characters (`semanticsLongAttributeArgument` tests 300 characters). Left: the constant evaluator's transient `ConstantValue` still holds a 192-character text buffer and a 16-step program; it is a stack value of the folder, not a stored record, and moving it needs a residual pool through the whole evaluator (queue Q-08, COMPLEXITY).
Step 3: signature descriptors live in 128-entry pages as well; `signatureRef`, `signatureRefAt` borrow, binder parameters and the body, executable and expression states hold pointers, and the public entry points other modules call (`substituteSemanticParameterType`, `semanticWitnessInterface`, `projectSemanticOpaqueCallable`, the heap/escaped/receiver helpers) keep a by-value form that forwards. Editing in place went wrong once: a driver that sets `propertyKind` after the append must keep a copy, because `updateSignature` compares the slot with the copy to decide whether the accessor index is stale; the drivers keep copies and the set never writes through the empty descriptor.
Frame sizes (x86-64 `subq` in the prologue, `tmp/BETA-022/h4/frames.sh`): all functions, Debug 1,547,328 → 1,311,408 bytes (-15%), Release 876,312 → 726,288 (-17%). Recursive binder functions: `bindSemanticBodyCore` (Debug) 3968 → 3232, `describeSemanticExpression` (Release) 1512 → 728, `lifetimeCheckCall` (Release) 4072 → 3160, `bindSemanticLambdaSignature` (Debug) 1120 → 800, (Release) 968 → 648. The largest frame in the compiler stays about 4,070 bytes (`validateCampMetadataInput`, `compilationDescribeTest`; not binder recursion). `probe-limits.sh` at 8192 KB stack: Release 30 probes 0 failed, Debug 30 probes 0 failed. Comparison with `4e053951`: 0 of 1029 differ. Tests: camp-semantics 46, camp-expansion 6, camp-lowering 40, camp-metadata 31 pass; golden groups 01 to 24 (Debug) pass.

## H5: one growable table, and no fixed per-body tables

Needs ruling 2 and a ruling on a19e.

- One container, as ruling 2 decides, replaces the hand-written growth functions in
  every compiler module and `wstn-emit`.
- The fixed per-body arrays of review section 3.6 become tables sized from the body.
  Parallel arrays become arrays of structs.
- `BUILD_MAX_MODULES` and `BUILD_MAX_PROJECTS` are raised or removed.

Generic containers lean on the bootstrap's generics: probe the pattern under the
bootstrap before building on it.

Completion criteria:

- [x] A search for growth functions finds only the two containers: `Table<T>` in `camp-core` for the compiler, and the table in `wstn-core` for Waystone. Excluded: the paged tables whose entries must not move, and the open-addressing hash tables that rebuild on growth.
- [x] The journal's resource-limit shapes (1,000 cleanups, 400 regions) compile.
- [x] The output comparison is identical to the baseline.

Amended by steering-02.

Outcome: accepted (steering-02); complete, the completing commit is the one with trailer `Beta-Health: H5`. Commits `53a4a6b9`, `8ae597e6`, `5aaa2c14`, `906fd689`, `3db8d49a`.
`Table<T>` (camp-core; `reserve`, `append`, `extend`, `at`, `range`, `clear`, `release`; 32-bit indices; ceiling-checked growth) replaces the hand-written growth in camp-semantics, camp-lowering (builder, failure set, id set, demand stack, vtables, per-body state), camp-syntax (tree, lexed document, conditional projection and availability), camp-symbols, camp-expansion, camp-build, camp-service (diagnostic set, test children, generated-source builder). Per-table ceilings that name a real limit (diagnostics, nodes, children, formulas, symbols, documents, lowering limits) stay as checks before each append; `CONDITIONAL_MAX_REGIONS`, `BUILD_MAX_MODULES`, `BUILD_MAX_PROJECTS` and the fixed per-body tables of review 3.6 (targeted arrays, pending lambdas, handlers, cleanups, yield sites, spilled values, vtable classes, return pointer addresses, copy-back arguments, capabilities, spilled owners) are gone. Parallel arrays became arrays of structs (cleanups, exits, copy-backs, capabilities, signature name links, owner chains).
Kept on purpose: the paged tables whose entries must not move (type and signature pages), and the open-addressing hash tables that rebuild on growth (symbol index slots, id set slots, name table buckets, expansion seed slots, fragment fact set); bounded per-module directive and reference arrays in camp-build and fixed argument scratch arrays (128 parameters) are language limits, not growth. The generated test harness text in `camp_service_test_factory.camp` grows its own tables inside the user program; it cannot use a compiler type.
Checks: camp-core 11, camp-semantics 46, camp-lowering 40, camp-syntax 21, camp-symbols 6, camp-expansion 6, camp-build 20, camp-service 79, camp-metadata 31, camp-workspace 21 pass; Release comparison with `4e053951`: 0 of 1029 differ (after each commit); `probe-limits.sh` 30 probes, 0 failed; cleanup shapes with 16, 24, 100, 400 and 1,000 regions return the expected codes.
Waystone (Q-09, steering-02: Waystone never depends on Camp): `WstnTable<T>` in `wstn-core` (`wstn_table.camp`, 32-bit indices, ceiling `0x40000000`, `reserve`, `append`, `extend`, `at`, `range`, `clear`, `release`; 11 `@test` tests in `wstn_table_tests.camp`). `WirEmitter` holds its 17 record tables, the string and rodata tables as `WstnTable`s; the 17 `reserveX` functions, `reserveStrings`, `reserveRodata` and `growEmitterCapacity` are gone, and `growRuntimeJumpBuffers` in `wstn-runtime` too (the context's jump buffers are a `WstnTable`; a context that does not own its tables still traps when a buffer does not fit). No `.campbuild` under `wstn-waystone` references a `camp-*` project. Tier A: wstn-core 22, wstn-emit 8, wstn-runtime 116, and the modules that read the emitter (wstn-c99 141, wstn-wirs 41, wstn-bind 8, wstn-aot 16, wstn-pack 11, wstn-materialize 8, wstn-target-avr 5) pass. Tier B at `3db8d49a` (macOS, full golden suite, 42 suites): 0 failed. A search for `grow`, `expanded = within` and doubling in `projects` finds `Table<T>`, `WstnTable<T>`, the name table (hash buckets and text blocks that must not move), the generated test harness text, and `std-lib` stream buffers (the library, not the compiler or Waystone). Left: the entries of an erased `WstnTable` are reached through `at` and `append` from non-generic code, which the bootstrap requires; the 17 tables start empty and grow from 16 entries instead of fixed initial sizes of 16 to 1,024.

## Decision point after H5

Ruling 3 decides whether H6 to H9 run now. Until steering answers it, work on H10
and H12. If they are done too, the packet ends its turn.

## H6: syntax facts on nodes

- Each node records what the parser knows: the operator for unary, binary and
  assignment nodes; the allocation form of a construction (`new`, `stackalloc`,
  neither); the keyword of a keyword statement; flags such as `await`, `configured`
  and `postpone`.
- Semantic records hold syntax IDs, not spans, to find their nodes.
- The token-text tests are replaced, a file at a time (tix 9aac).
- Kind dispatch uses `switch` in the files this stage touches.

Completion criteria:

- [x] The binders make no keyword, operator, modifier or punctuation test on token text. The name and reference scans (tix 6e34) and the token-grammar validators (tix 524c) remain; readers that fetch a span or a name are allowed.
- [x] 9aac is submitted as `review`.
- [x] The output comparison is identical to the baseline.

Amended by steering-02.

Outcome: accepted (steering-02); `841c3f91`, `e2ca526c`, `c37a021b`, `3c4f4fba`, `3900f6f8`, `e61b3a5a`, `a8d51e41`. Criterion 1 is met for keyword, operator and modifier tests only; see Q-10.
Each syntax node records `words` (its direct tokens), `subtreeWords` and `op` (`SyntaxWord`, `SyntaxOperator` in camp-syntax; computed once in `finalizeBuilder` from the token edges; imported hole subtrees keep the imported facts). The binders read them through `nodeHasWord`, `nodeContainsWord`, `nodeHasWordBefore`, `spanContainsWord`, `getNodeOperator`. Converted: every keyword, modifier, operator and punctuation test in the body, expression, executable, lifetime, signature, type, lambda, await, postpone, constof, constant, enum-target and brace-list binders; `bodyNodeHasToken` is gone (two name-spelling callers use `bodyNodeSpellsName`); attribute arguments (`@symbol`, `@test`, `@skip`, signature attributes, documentation attributes) are read from the argument nodes, so the constant evaluator and attribute validators no longer re-lex (9aac). Operator and kind dispatch in the touched files uses `switch`.
Left on purpose (about 55 token-text tests and 73 token-range scans): the `configured(...)` query grammar validator and the availability proof (token grammars over a span); the read-before-assign, `this.field` and `local.name()` scans in `camp_body_bind.camp` and `camp_lifetime_bind.camp` (name and reference scans; H7's expression table replaces them); first and last identifier, first-token text and parameter-name extraction (span or name readers, not tests); doc comment scanning. Checks: camp-syntax 23 and camp-semantics 46 module tests pass; Release comparison with `4e053951`: 0 of 1029 differ after every commit; `probe-limits.sh` 30 probes, 0 failed.

## H7: a bound expression table

Needs H4 and H6, and a ruling on 845e.

- Expressions are bound once per body, children before parents, into the expression
  table keyed by syntax node.
- Every validator, the lifetime pass, lambda capture analysis and the executable
  binder read the table. `describeSemanticExpression` fills it, once per node.
- The per-body passes fold into the fewest walks that keep the diagnostics and their
  order.

The riskiest stage: diagnostic order and late-typed `auto` locals (lambda results)
depend on today's order of passes. Commit in small green steps.

Completion criteria:

- [x] The nesting probes are linear in depth.
- [x] The output comparison is identical to the baseline, diagnostics included.

Outcome: accepted (steering-02); `63b54d4f`, `8fd13c9a`. Criteria met; the per-body pass folding and the validators' own table reads are not done (below).
`describeSemanticExpression` answers from a per-body expression table (`camp_expression_table.camp`, `SemanticExpressionTable`, held by `SemanticConstantSet`, which every describe call already carries) keyed by syntax node, span, tree, locals slice, body and target. The table is begun after local collection and lasts through the lifetime pass; code that sets a local's type calls `bodyLocalsChanged`, which makes every entry stale (a generation counter), so late-typed `auto` locals and lambda parameters see the order they saw before. A request made in any other context bypasses the table. Before: the lifetime pass spent nearly all its time re-describing each nested subtree once per enclosing call, and depth 32 to 63 grew with exponent about 2.5; a file of 150 statements of depth-60 calls took 15.8 s, now 1.6 s; the nesting probes are flat from depth 8 to 63 (0.046 to 0.050 s, start-up 0.045).
Not done: folding the per-body passes into fewer walks, and validators reading one shared table (they still call describe, which now answers from the table). Diagnostic order is untouched. Found: flat chains (4,000 terms: 16 s operator, 25 s member-call, 13 s conditional chain) are quadratic in the executable binder, the binary-tree validator and the folder; filed as tix 1b4a.
Checks: camp-semantics 46 module tests pass; Release comparison with `4e053951`: 0 of 1029 differ after each commit; `probe-limits.sh` 30 probes, 0 failed; size shapes (`stmts`, `locals`, `localuse`, `funcs`, `structs`) linear at 5,000 to 20,000 (`funcs` 2.8 s, `locals` 0.7 to 0.9 s at 20,000 against 0.54 s at H3: the table keeps one description per node while a body is bound).

## H8: desugaring out of the binder

Needs H7. Status at `4e053951`: the chain walkers this stage builds on are already
iterative for postfix, conditional and operator chains (tix 3ea6).

- Generator, async, cleanup and lambda-context construction move out of
  `camp_executable_bind.camp` into a stage that rewrites the bound model, in the
  module the architecture plan names.
- What remains is split by construct.

Completion criteria:

- Moved out of BETA-022 by owner ruling (steering-02): a generator or async source body is bound once and its roles derive from that result (tix 6d1b).
- [x] No file in `camp-semantics` exceeds 3,000 lines.
- [x] WIR may change here. Each commit that changes it follows "Intended output
  changes" below.

Amended by steering-02.

Outcome: accepted (steering-02); complete, the completing commit is `b3b633d9` (trailer `Beta-Health: H8`). The file split is `86d6c1f6`, `65a93705`, `ddd11c1d`; the largest `camp-semantics` file is under the 3,000 lines the owner set (Q-11); no commit changed WIR. The single-bind rewrite moved out of BETA-022 (tix 6d1b).
`camp_executable_bind.camp` (12,641 lines) now holds the state, the bind entry and the seeds (1,549 lines); the rest moved by construct into `camp_executable_{generator,lambda,async,postpone,residual,statements,errors,cleanup,values,construction,postfix,arguments,assignment,operations,calls,interpolation}.camp`. `camp_body_bind.camp` (9,712) became `camp_body_{casts,locals,initializers,operators,calls,keywords,flow,dependencies,report,syntax,capabilities}.camp` plus a 932-line core; `camp_signature_bind.camp` (5,334) became `camp_signature_{parameters,validate,hierarchy,lifecycle,interfaces,contracts,attributes,syntax,diagnostics}.camp` plus a 1,543-line core; `camp_lifetime_bind.camp` (3,144) gave 1,271 lines to `camp_lifetime_checks.camp`. The largest file is `camp_type_system.camp`, 2,732 lines. Moves are whole top-level declarations with their comments; the only edits are `internal` on declarations used across files and one doc reference reworded (a `[name]` reference does not resolve across files).
Generator and async roles still bind the source body once per role (tix 6d1b). No WIR change in this part; 0 of 1029 differ after each commit; camp-semantics 46 module tests pass.

## H9: one driver, one test compile

Needs H2 and H5, and rulings on 845e and 5136.

- Tests are discovered from the first compilation's signatures. The harness is added
  without parsing and binding the project again.
- Moved out of BETA-022 by owner ruling (steering-02): tix ac1f (harness), caa4 (typed result channel), 61fc (one phase list), e433 (module moves).

Completion criteria:

- [x] `campc test` parses each source once and binds each body once (a module test).
- [x] The output comparison is identical, and the test-mode golden groups pass.

Amended by steering-02.

Outcome: accepted (steering-02); complete, the completing commit is `541012fc` (trailer `Beta-Health: H9`). The second test-mode pass adopts the first pass's syntax trees and parses only the harness; `Compilation.getParsedSourceCount()` and the module test `serviceTestBuildParsesAndBindsOnce` (3 parses for 2 sources and the harness; no more binds than lowered bodies) check it. Commits `1514ed6d` and the completing commit. Checks: camp-service 80 module tests pass; `run-test-parity.sh` 40 passed against the bootstrap; group 24 (`@test`, `@factorytest`) 46 passed, 10 skipped; output comparison 0 of 1029 differ.
Moved out of BETA-022: the harness, the typed result channel, one phase list and the module moves (tix ac1f, caa4, 61fc, e433). The declaration phases still run twice in test mode (tix 61fc).

## H10: one diagnostic table

Needs a ruling on 1f16. May run any time after H0.

- One source of truth per diagnostic: code, severity, message, arguments. The
  enumerations and the mappings are generated from it, and the generator is
  committed.
- The mapping `if` chains become table lookups.

Completion criteria:

- [x] Adding a diagnostic is one entry in one file.
- [x] The output comparison is identical, diagnostic text included.

Outcome: complete; the completing commit is the one with trailer `Beta-Health: H10`. The semantic and symbol part is `2d7672a0`, `f38c8e89`.
`projects/camp-compiler/diagnostics/diagnostics.def` declares each diagnostic once: service code, message, text, severity, the members of the stage enumerations that map to it (body, signature, type, symbol, constant, spec, iterator, lexer, parser, configuration, response-file `request`, WIR `execution`, `session` and `emission`, and `lowering`) with their `///` documentation and, for the binders, what the failure shows as related location and arguments. `tools/generate-diagnostics.py` writes `camp_service_diagnostic_table.camp` (the two service enumerations, the catalog with severity, `compilerMessageText` for every message with one fixed wording, and one code map per stage, with a message map for the lexer, parser, configuration and response-file stages) and the ten stage enumerations, one file in the module that owns each. The hand-written maps and if chains are gone from `camp_service_parse.camp`, `camp_service_build.camp` and `camp_service_compilation.camp` (`compilerLexerDiagnosticCode`, `compilerParserDiagnosticMessage`, `buildRequestFailureCode`, `compilationExecutionDiagnostic`, the session, emission and lowering chains), and 48 static message texts moved out of `compilerDiagnosticMessageText`. Existing enumeration numbers are written in the table because they appear in diagnostic output; a new member takes the next number. Adding a diagnostic is one `diagnostic` block in the table (a dry run adding a lexer diagnostic regenerated the enumeration, the catalog, the code map, the message map and the text, then was reverted).
Stays by hand, on purpose: wording that depends on a parser or lowering detail (`compilerParser*Text`, `compilerLoweringUnsupportedText`) and the three failures that choose a code or an argument from other state (`CAPACITY_EXCEEDED` in lowering, the name argument of `VERIFICATION_FAILED`, the bespoke body arms listed in the camp-service README). The detail enumerations (`ParserDiagnosticDetail`, `LoweringDiagnosticDetail`) are not diagnostics and are not generated.
A stale generated file fails a check: `tools/generate-diagnostics.py --check` exits 1 and lists the files, and `tools/validate.sh` runs it (shown by appending a line to a generated file: exit 1; restored: exit 0).
Python: the generator is Python 3, standard library only. `tools/validate.sh` calls it (`python3`, else `python`), so the bash lane needs Python 3 on Linux and under WSL or Git bash on Windows; `tools/validate.ps1` does not run the check (it also omits the projection and public-docs checks). HQ runs `python3 tools/generate-diagnostics.py --check` directly on each host, and `tools/compare-outputs.sh` already needs Python 3 on every host, so no new prerequisite appears. The generated files are committed, so a build never needs Python. Not run on Windows or Linux in this packet (no remote runs authorized); HQ is where they are.
Checks: camp-syntax 23, camp-build 20, camp-wir 22, camp-lowering 40, camp-semantics 46, camp-symbols 6, camp-service 80 and camp-cli 68 module tests pass; Release comparison with `4e053951`: 0 of 1029 differ; `tools/validate.sh` passes.

## H11: the future of `wstn-c99`

Ruling 4 only. No work unless a steering file says what to do.

Outcome: ruling 4 given (steering-01, Q-04: option 2, freeze). `wstn-c99` stays a
single-pass compiler with no tree, frozen at the subset its users need. The
subset is written in `projects/wstn-waystone/modules/wstn-c99/README.md`, derived
from the users: `wstn-c99-cli` as built by `tools/build-deliverables.sh`,
`tools/profile-waystone.sh`, the `wstn-aot` tests, the header overlay in
`include/waystone-c99`, the zlib and libpng qualification workloads, and the
module's own tests. No source, diagnostic or behavior changed. Static-initializer
function pointers are in the subset (zlib's `deflate` configuration table); tix
e967 carries a note recommending the fix, its status unchanged. Checks:
`tools/validate.sh`. H11 has no completion criteria and no stage ticket.

## H12: build files as a model in the CLI

May run any time after H0.

- `camp_cli_build.camp` uses the `camp-build` model, including for the implicit
  standard-library reference. The text flattening is gone.

Completion criteria:

- [x] No build file is read as text in `camp-cli`.
- [x] `tools/run-cli-parity.sh` passes for the groups that cover build files.

Outcome: accepted (steering 01). `camp_cli_build.camp` no longer flattens, scans or edits build text. It reads each
build file's bytes as an opaque document (file I/O stays in the CLI: `camp-build` is a closed,
I/O-free model) and hands the closed set to `camp-build`. New `camp-build` public functions:
`nextBuildArgumentFile` (selected `@` references of a document, target conditions evaluated),
`nextBuildSourcePattern` (source patterns of a flattened document), and an
`implicitStandardLibrary` parameter on `expandBuildRequestUniverse`, which appends
`--project-reference=<relative path>:static` to every module that neither writes `--nostdlib`
nor already references a build file named like the library's. The CLI's frame stack,
`parseCampCliSourcePattern`, line scanners and implicit-reference text append are gone; the
CLI universe keeps the raw documents and exposes the expanded universe through its accessors.
Fixed on the way: a blank or comment-only line in an `@` response file failed expansion with
`OUTPUT_LIMIT` (`appendRebasedBuildRequestLine` treated a tokenless line as a path directive);
`buildRequestResponseCommentLines` covers it. Two intended differences: response-file path
directives are now rebased relative to the response file (the service already did this; the
only response files in the tree sit beside their includer, so output is unchanged), and a
missing explicit source file is reported by the model as a build diagnostic instead of a
generic load failure. Checks: camp-build 20, camp-cli 68, camp-service 79 module tests pass;
`run-cli-parity.sh` 30 (default) and 176 (groups 01, 02, 06, 08, 09, 15, 18, 23, 24, every
golden) pass; output comparison against `4e053951`: 0 of 1029 differ.

## HQ: the closing gate

Runs once, after the last stage the plan ends up containing (ruling 3 decides
whether that is H5 or H9). It is the only full three-host run.

- Run the B8.11 gate runner on a `git archive` of HEAD, stages unchanged: Windows,
  then Linux, then macOS.
- Compare every total with the B8.11 gate and explain each difference.
- After a fix, rerun only the affected stages, groups or modules on the hosts where
  they failed. Find a regression's commit by rebuilding at earlier commits on macOS
  and running the output comparison or the failing test, not by full suites on other
  hosts.

Completion criteria:

- [x] Every stage in the plan is committed, and the full suites pass on Windows,
  Linux and macOS.
- [x] Every total differs from the B8.11 gate only for a reason the outcome gives.
- [x] A commit with trailer `Beta-Health: HQ` is reachable from `HEAD`. (This commit.)

Outcome: HQ passes (completing commit: the one carrying `Beta-Health: HQ`). Bootstrap
`v0.14.0-preview.1+1b44048185dc4e8ebfce3f348bfd86ae40236edc` on all three hosts, as at
B8.11. Runner and stages as at B8.11 (`tmp/BETA-019/g27/gate-run.sh`, copied with its data
files to `tmp/BETA-022/hq/`, stages unchanged), run on a `git archive` of `8357cc16`
(the last code commit; later commits change records only): Windows (MSVC), then Linux
(glibc, WSL), then macOS. Logs: `tmp/BETA-022/hq/{win,lin,mac}-hq1.out`.

| Stage | Windows | Linux | macOS | B8.11 |
|---|---|---|---|---|
| library, bootstrap / beta | 32 of 32 / 30 of 30 | same | same | same |
| runner parity | 39 passed, 1 pending (BUG-587) | 40 of 40 | 40 of 40 | same |
| Hello World, no C compiler | passes, 30 of 30 | passes, 30 of 30 | passes, 30 of 30 | same |
| module suites | 895 passed, 0 failed | 898, 0 | 898, 0 | 873 / 876 / 876 |
| CLI parity, all groups (Release) | 545 of 545 | 545 of 545 | 545 of 545 | same |
| golden groups (42 entries) | 1013 passed, 43 skipped, 0 failed | same | same | same |
| `validate` (includes `generate-diagnostics.py --check`), sync check and verify | passes; `validate.ps1` fails (tix 0b34, unchanged) | passes | passes | same |
| `probe-limits` (30 probes) | Debug 30, Release 30 | Debug 30, Release 30 | Debug 30, Release 30 | same |

Differences from B8.11 (all in module suites, +22 on Linux and macOS, +22 on Windows):
tests added by the stages: camp-core +8 (H4 name table, H5 `Table<T>`), camp-build +3
(H12), camp-service +3 (H2 `serviceBindsEachBodyOnce`, `serviceLowersOnceWithFalseRequirements`;
H9 `serviceTestBuildParsesAndBindsOnce`), camp-syntax +2 (H6 syntax facts), wstn-core +5
(H5 `WstnTable<T>`), camp-semantics +1 (H4). Windows still lacks the same three
`pthread` tests as at B8.11. Golden, library, parity, CLI parity and probe totals are
unchanged. Every other module count equals its B8.11 count.

Notes: the macOS `slices` stage found no slice file in the first run (the runner changes
directory, and it was started with a relative path); only that stage was rerun on macOS with an
absolute path (camp-cli 68 and camp-service 80 in slices, all pass). The camp-service slice
list gained the three tests above. The macOS Release build, Linux and Windows
builds were produced fresh by each host's bootstrap. No fix and no rerun on Windows or
Linux was needed. Python 3 (`python` on Windows under Git bash) ran the generated-file
check inside `validate` on all three hosts.

## Intended output changes

Some steps change WIR on purpose (H8 above all). For each such commit: say so in the
commit message, with the inputs whose output changed and why; run the affected golden
groups for real and the module suites of the modules whose output changed; record a
new baseline manifest at that commit and compare later commits with it. A change to a
golden's expected output, or to any diagnostic's text or order, is never an intended
change: it is a regression.
