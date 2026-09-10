# B8. Camp Testing and Cross-Platform Standard Library

Status: implementation segment 8 of 11  
Depends on: B7  
Canonical references: program Sections 5–9 and 12; compiler Sections 12, 16–18,
and 20; Waystone Sections 8–10

## Segment outcome

Ship `campc test` early as the migration/qualification tool, then complete the
supported beta standard library as a C-free Camp implementation whose maintained
`@test` suite passes through the beta compiler on Windows, macOS, and Linux.
Rewrite UTF, implement header-faithful private SYSABI bindings and ordinary
Waystone FFI for I/O/time, and replace the atomic PAL with the two reserved
intrinsic families. Sponsored Ext package completion moves to B9.

## Entry requirements

- B7 lowers and interprets every executable Camp construct, emits verified
  target-agnostic WIR, and supplies the small surviving string/console slice used
  by the first real program.
- B3 supplies the target/SYSABI fact model and B4 supplies verified runtime/FFI
  facilities.

## Segment invariants

- Every maintained behavioral test is a Camp `@test` in its owning module. A
  non-`@test` external boundary retains the explicit justification required by
  `beta/AGENTS.md`.
- Private native declarations preserve header names in `namespace global`, use
  `requires`/`configured`, and never leak into public stdlib metadata.
- The B7 Hello World slice evolves into the final stdlib; no parallel compiler-
  owned runtime/console abstraction is introduced.
- Generic work runs on the implementation host; B8.11 owns the required
  Windows/macOS/Linux stdlib/SYSABI gate.

## B8.1 — Migration inventory and supported surface lock

Work:

- Reconcile every beta stdlib file/API/test with alpha provenance and classify
  implemented, partial, omitted, and replacement work. Inventory the UTF-8,
  UTF-16, atomic, I/O, and time C helpers and callers.
- Freeze the v1 supported API/test surface and direct source project graph.

Tests:

- Validate provenance, public API inventory, C-input references, dependency
  graph, test ownership, and the B7 surviving console/string slice.

Completion criteria:

- [ ] Every source unit and public declaration has one beta disposition with
  provenance/reason and every maintained test has one owning module.
- [ ] All five C helper/PAL areas have complete caller/test inventories and one
  replacement stage B8.3–B8.8.
- [ ] The supported API and direct source graph are explicit with no accidental
  package-transition or outside-beta inputs.
- [ ] A commit with trailer `Beta-Stage: B8.1` is reachable from `HEAD`.

## B8.2 — Camp test discovery and execution

Work:

- Discover Camp `@test` declarations per project/module, build test WIR, execute
  cases in persistent sessions, isolate/report outcomes, and support listing,
  filtering, deterministic parallelism, cancellation, timeout/resources, skip,
  fixtures, memory accounting, and no-change execution reuse.

Tests:

- Cover pass/assertion/checked failure/trap/skip/timeout/cancel/leak, ordering,
  filters, one/many workers, repeated sessions, and multi-module ownership.

Completion criteria:

- [ ] Discovery finds exactly the committed tests and attributes each to its
  owning Camp project/module.
- [ ] Every outcome class has a distinct stable result; skip metadata and per-
  test memory agree with exact fixtures.
- [ ] One/many-worker summaries are identically ordered and no state leaks
  between cases unless explicitly shared.
- [ ] Repeated unchanged tests reuse validated compilation/session artifacts;
  changed inputs rebuild only their affected closure.
- [ ] `campc test` and direct service APIs agree on selection/results/output/
  cancellation, and no synthetic cross-project test layer is created.
- [ ] A commit with trailer `Beta-Stage: B8.2` is reachable from `HEAD`.

## B8.3 — UTF-8 implementation in Camp

Work:

- Replace `std_utf8.c` with idiomatic allocation-conscious Camp while preserving
  public behavior, invalid-sequence policy, streaming, ABI, and attribution.

Tests:

- Port valid/overlong/truncated/surrogate/boundary/streaming/property/fuzz and
  large-input allocation fixtures to maintained `@test` tests.

Completion criteria:

- [ ] Every approved behavior vector has the exact Camp result and diagnostics.
- [ ] Normal stdlib builds contain no compile/link/reference to `std_utf8.c` and
  required attribution remains.
- [ ] Public API/ABI matches the approved baseline except reviewed corrections;
  large streaming conversion stays within its allocation bound.
- [ ] A commit with trailer `Beta-Stage: B8.3` is reachable from `HEAD`.

## B8.4 — UTF-16 implementation in Camp

Work:

- Replace `std_utf16.c` in Camp, including endian/surrogate/stream behavior and
  UTF-8 interoperability, preserving ABI and attribution.

Tests:

- Port valid/invalid/boundary/endian/stream/property/fuzz, round-trip, and large-
  conversion cases.

Completion criteria:

- [ ] Approved UTF-16 vectors and UTF-8↔UTF-16 valid-corpus round trips pass
  exactly on applicable hosts.
- [ ] Normal builds contain no reference to `std_utf16.c` and attribution remains.
- [ ] Malformed-input status/diagnostics and large-stream allocation behavior
  match the documented contract.
- [ ] A commit with trailer `Beta-Stage: B8.4` is reachable from `HEAD`.

## B8.5 — Native binding vocabulary and SYSABI guards

Work:

- Create feature-organized private native-binding files in `namespace global`
  preserving header spellings, with file/member `requires`, configured aliases/
  constants, and the smallest truthful SYSABI/architecture fact distinctions.

Tests:

- Generate authoritative host probes for aliases, constants, layouts, offsets,
  signatures, qualifiers, redirects, and symbols, recording host/SDK/libc/
  compiler/sysroot without leaking machine details into tracked fixtures.

Completion criteria:

- [ ] Windows, Darwin, glibc, musl, and selected WASI declarations match every
  claimed target oracle and unknown SYSABI use is rejected.
- [ ] Shared conditional records and separate incompatible records follow the
  canonical structural rules without redundant aliases/symbols.
- [ ] No native type, handle, constant, record, or extern appears in public
  stdlib API/ABI metadata.
- [ ] A commit with trailer `Beta-Stage: B8.5` is reachable from `HEAD`.

## B8.6 — Console, file, directory, path, and environment services

Work:

- Reimplement `std_io_pal.c` behavior in Camp through selected Windows/Darwin/
  glibc/musl/WASI bindings. Cover console, files/directories, environment,
  current/executable paths, recursive/copy operations, buffering, partial loops,
  native error translation, ownership, and availability flags.

Tests:

- Run behavioral/error/partial-I/O/path/Unicode/permission/race/large-stream and
  binding-oracle tests on supported hosts.

Completion criteria:

- [ ] Supported operations match documented stdlib behavior and native error
  translation on Windows, macOS, Linux, and truthfully scoped WASI targets.
- [ ] `STD_FILE` and related flags are enabled only by explicit completed SYSABI
  formulas; adding an unrelated extension cannot enable them.
- [ ] Normal builds have no `std_io_pal.c` input and interpreter calls resolve
  only selected ordinary externs with correct ownership/partial-loop behavior.
- [ ] The B7 Hello World uses this final console implementation unchanged in
  architecture and passes on the three primary hosts.
- [ ] A commit with trailer `Beta-Stage: B8.6` is reachable from `HEAD`.

## B8.7 — Time services

Work:

- Reimplement `std_time_pal.c` in Camp using selected clocks/time structures,
  UTC/local conversion, timezone offsets, errors, precision/range, and the same
  private binding discipline.

Tests:

- Cover monotonicity, duration, UTC/local boundaries, DST/timezone, pre/post-
  epoch, invalid ranges, precision, and host-oracle comparisons.

Completion criteria:

- [ ] Supported monotonic/UTC/local/timezone operations match documented
  behavior and oracle results on every claimed SYSABI.
- [ ] `STD_TIMER` is enabled only by completed explicit formulas and unavailable
  operations fail truthfully.
- [ ] Normal builds contain no `std_time_pal.c`; private types remain absent from
  public metadata and portable WIR retains all guarded alternatives.
- [ ] A commit with trailer `Beta-Stage: B8.7` is reachable from `HEAD`.

## B8.8 — Reserved atomic intrinsics and stdlib atomics

Work:

- Recognize only exact reserved `__intrinsic_atomic_exchange` and
  `__intrinsic_atomic_compare_exchange` declarations after binding; infer type
  from the signature and emit Waystone `ATOMIC.XCHG`/`ATOMIC.CMPXCHG`.
- Supply exactly the approved `nint`, `nuint`, and pointer overloads under
  `requires(HAS_ATOMIC)` and remove the C atomic PAL from normal builds.

Tests:

- Cover exact/misspelled/invalid shapes, capability off/on, opcode/import
  inspection, widths/types, behavior, and contention on supported hosts.

Completion criteria:

- [ ] Six approved overloads emit exact atomic opcodes and no native imports;
  invalid reserved shapes fail before WIR publication.
- [ ] Capability-off metadata retains guarded declarations and rejects only
  active unsupported use.
- [ ] Contention and compare-exchange behavior passes on every primary host with
  `HAS_ATOMIC`, and `std_atomic_pal.c` is absent from normal inputs.
- [ ] A commit with trailer `Beta-Stage: B8.8` is reachable from `HEAD`.

## B8.9 — Remaining standard-library surface and documentation

Work:

- Complete every approved remaining stdlib module and convenience flag, preserve
  API/ABI behavior or document reviewed corrections, organize by feature with
  narrow visibility, and add caller-oriented docs and maintained tests.

Tests:

- Run module-owned unit/property/integration tests plus public API/ABI inventory,
  allocator/lifetime, configuration, docs, and representative application cases.

Completion criteria:

- [ ] Every approved stdlib declaration is implemented/documented/tested or has
  an explicit approved omission; no partial/commented placeholder remains.
- [ ] File-private/internal/public/export visibility and allocator/lifetime rules
  pass the repository audits.
- [ ] Public API/ABI and configuration availability match the approved surface;
  every intentional correction is documented with a regression.
- [ ] A commit with trailer `Beta-Stage: B8.9` is reachable from `HEAD`.

## B8.10 — Beta-runner stdlib suite and C-input removal

Work:

- Run the complete maintained stdlib suite through beta `campc test`, close test
  ownership/gaps, remove every normal beta C input/reference, and verify ordinary
  build/run/test requires no installed C compiler or Waystone C99 frontend.

Tests:

- Execute complete stdlib tests, graph/input scans, no-C environment builds,
  portable WIR verification/materialization, and source/API surface comparisons.

Completion criteria:

- [ ] Beta `campc test` passes the complete maintained stdlib suite with exact
  totals and no external test substitute lacking approved justification.
- [ ] Normal stdlib/compiler build/use graphs contain no `.c` input and succeed
  without a C compiler or Waystone C99 frontend.
- [ ] Portable stdlib WIR verifies, retains every supported guarded alternative,
  and materializes/runs selected host behavior correctly.
- [ ] A commit with trailer `Beta-Stage: B8.10` is reachable from `HEAD`.

## B8.11 — Three-platform stdlib/test gate and refactoring review

Work:

- Close Windows/macOS/Linux stdlib behavior and native ABI qualification,
  `campc test` parity, resource/performance baselines, public docs, READMEs,
  provenance, and debt/refactoring review.

Tests:

- Run B8 and affected downstream suites on all three hosts plus declared
  SYSABI/architecture probes and only the additional target lanes required by
  the support matrix.

Completion criteria:

- [ ] Complete stdlib/test results pass on Windows, macOS, and Linux with exact
  applicable binding-oracle and behavior records.
- [ ] Source and portable-WIR stdlib consumers expose equivalent API/docs/
  conditions and run selected behavior without recompilation.
- [ ] Public docs, module READMEs, attribution/provenance, API inventory, and no-C
  scans are current and complete.
- [ ] The B8 debt register has no gate blocker and records measured stdlib build,
  test, streaming, and memory baselines.
- [ ] A commit with trailer `Beta-Stage: B8.11` is reachable from `HEAD`.

## Segment gate and hands-on result

B9 may start only after every B8 criterion and its B0 box are checked. A beta-
built program uses the completed stdlib for UTF, console, files, paths,
environment, time, and atomics as available; `campc test` runs the stdlib's own
suite through persistent interpreted WIR sessions on Windows, macOS, and Linux;
and normal beta operation has no C input or C compiler requirement.
