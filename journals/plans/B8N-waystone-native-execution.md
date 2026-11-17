# B8N. Waystone Native Execution

Status: implementation segment inserted between B8 and B9 (owner decision,
2026-11-15)  
Depends on: B8  
Canonical references: Waystone Sections 8–10; compiler Section 18

## Segment outcome

The Waystone interpreter executes WIR as the host machine would. A WIR object
pointer is a host address. Heap memory comes from whatever allocator the
program calls, normally the C library's `malloc` reached as an ordinary import. Native
calls of any supported signature pass values unchanged in both directions.
Native code can call interpreted functions, including from a thread it
created. The standard library's `errno`, environment, and timer code runs
under beta on Windows, macOS, and Linux. The B8 library-suite items deferred
to this segment close here.

This segment replaces the interpreter memory model that B4 built: the arena,
object-indexed pointers, the checked address translation, and the native
boundary translation. B4's records stay as history.

## Owner decisions

These are settled. They are the segment's invariants.

1. The Waystone interpreter is not a sandbox or a virtual machine. It aims to
   be an execution environment as close to the host machine as possible. It
   does no memory checks that native code would not do, and provides no
   safety features. A producing compiler that wants checks (bounds, null,
   lifetime) emits them in its WIR. Camp has never promised automatic bounds
   checking.
2. A WIR object pointer is a host address. No code, document, test, name, or
   diagnostic treats an interpreter pointer and a native pointer as different
   kinds of thing. There is no translation at the native boundary.
3. Waystone has no heap-allocation instruction, and it stays that way. Heap
   memory comes from the program's own allocator: the C library's `malloc`
   and `free`, an OS call, or whatever the language's standard library uses,
   reached as ordinary imports. Under interpretation an import binds to the
   native function, or to an interpreter service where binding to the native
   function cannot work, such as `setjmp` and `longjmp`. A service is
   acceptable where it behaves like the native function on host memory. The
   runtime itself places frames, `ALLOCA` areas, globals, and read-only data
   in host memory, as a native loader and stack would.
4. Only the host target is interpreted. Interpreting another target (the AVR
   and flat64 targets, or another OS's data model) is removed. Target
   descriptors stay where verification, materialization, C99, or AOT use
   them. Asking the runtime to interpret a non-host target is a diagnostic.
5. There is no checked mode.
   - Out-of-bounds access, use after free, and null dereference behave as in
     native code.
   - The arena, the object table, the address encoding, `runtimeAddressRange`,
     `ALLOCATION_LIMIT`, and `maxAllocationBytes` are removed.
6. A memory fault in `campc test` ends the process, as in the bootstrap's
   harness. The test allocator in the generated harness still detects leaks
   and bad frees.
7. An explicit trap instruction is still reported as a trap result. A memory
   fault is never converted into a trap.
8. Writable-executable memory is available, because the interpreter is not
   for release or production use. Call stubs and callback trampolines are
   generated at run time. Reserving trampolines at compile time is a later
   option.
9. A WIR function value passed to native code is a native-callable address.
   One function has one address. A native function pointer called from WIR
   goes through a call stub for its signature.
10. Native calls take any signature the library needs, in both directions, for
    SysV x64 (macOS, Linux) and Win64 (Windows). That includes structures by
    value. There are no variadic calls. arm64 is not required, but each
    calling convention sits behind one interface so arm64 can be added later
    (arm64 macOS needs `MAP_JIT` with write-protect toggling).
11. Threads get only the minimum that native timer threads need: a global
    interpreter lock.
    - Each host thread that runs interpreted code has its own execution
      state.
    - One thread interprets at a time.
    - The lock is released around every native call and at a fixed
      instruction interval.
    - A native thread entering through a trampoline acquires it.

    Parallel interpretation and full multithreading are deferred Camp features.
12. The debugger and read-only evaluation read memory only through the OS
    safe-read call. Unreadable memory is reported as unreadable and never
    crashes the session.
13. (2026-11-16) `new` and `delete` never lower to `ALLOCA`. `new`
    allocates through the current allocator, or through the accessible
    `malloc` when the allocator is null; `delete` releases the same way
    through `free`. Without an accessible `malloc` or `free` the program is
    rejected, as the bootstrap rejects it. `ALLOCA` is for `stackalloc` and
    for storage that ends with its frame. No value that outlives a frame
    holds the address of that frame's storage.

## Entry requirements

- B8.1–B8.9 are accepted, apart from the items the B8 plan defers to B8N.9;
  B8.10 and B8.11 are not prerequisites.
- The B8 runtime state: the interpreter refuses a function value passed to a
  native parameter other than `qsort`'s comparator (tix 4af2), and native
  timer callbacks are not supported (tix 7206).

## Segment invariants

- The decisions above.
- No golden's expected output changes. Goldens are compared with the
  bootstrap, which does no bounds checks, so a golden that needs a change
  points to a defect in this segment.
- The WIR format, verification, materialization, and the C99 and AOT
  backends do not change. Lowering and WIR emission change only in B8N.8a
  to B8N.8c, and only as those stages say. A need to change anything else
  is a plan change. Two exceptions are recorded. `wstn-c99` emits a sized
  `MEMCPY` for an aggregate assignment through a pointer (queue Q-03,
  2026-11-16). Defects that the three-host qualification and its probes found are fixed
  in lowering and WIR emission before B8N.9: every class object is zeroed
  before its constructor runs, a struct that a native function takes by
  value is passed by value (queue Q-17, 2026-11-16), and a struct that a
  native function returns by value is received by value (queue Q-19,
  2026-11-17).

## B8N.1 — Contract and inventory

Work:

- Amend the Waystone product plan (plan 2) to the owner decisions:
  - §10.2: the fixed prebuilt thunk catalog;
  - §10.4: checked interpretation, and inspection of bounds, initializedness,
    lifetime, and provenance;
  - the logging section's checked guest-pointer translation;
  - criteria RUN.4, RUN.6, RUN.9, and LOG.4.

  A criterion that no longer applies gets the canonical
  `NO_LONGER_RELEVANT` record, citing the 2026-11-15 owner decision. Accepted
  proposals stay as they are.
- Rewrite the runtime documents (`projects/wstn-waystone/docs/runtime/`),
  especially `native-ffi.md`. Replace the WIR specification draft's §11.2
  sentence "The interpreter's physical backing does not need to match native
  addresses" with the host-address rule; §11.3's abstract pointer value
  describes provenance and stays. Update the CLI and target documents where
  they describe interpretation.
- Inventory:
  - every use of the address encoding and `runtimeAddressRange`;
  - every test that depends on the arena, the object table, a memory trap,
    the null or handle rule, the allocation limit, or non-host
    interpretation;
  - every golden or test that prints a pointer value;
  - every caller of the runtime API outside `wstn-runtime`.

Tests:

- Plan validation, public-docs validation.

Completion criteria:

- [x] Plan 2, the runtime documents, and the specification state the host-memory
  model, with no remaining statement that interpreter and native pointers
  differ.
- [x] The inventory is recorded in the stage outcome.
- [x] A commit with trailer `Beta-Stage: B8N.1` is reachable from `HEAD`.

## B8N.2 — Host-backed storage

Work:

- Place frames, `ALLOCA` areas, globals, and read-only data in host memory.
  A pointer value is the address.
- Frame storage, including frame-local objects, is released when the frame
  returns (tix f2f6). Moved to B8N.8d: releasing it showed that beta's
  lowering keeps addresses of frame storage, which B8N.8a to B8N.8c fix
  first.
- Remove the arena, the object table, the encoding, and the allocation limit.
- The interpreter's C-library services (`resolveRuntimeNativeService`: `malloc`,
  `calloc`, `realloc`, `free`, the `mem*` and `str*` functions, `abs`, the
  `printf` family, `setjmp`, `longjmp`) exist only because the arena is not
  host memory. `malloc`, `calloc`, `realloc`, `free`, the `mem*` and `str*`
  functions, and `abs` bind to the native C library. `setjmp` and `longjmp`
  stay services, because they unwind interpreter frames. The `printf` family
  stays a service that reads host memory, since native calls take no variadic
  arguments (decision 10). Record each outcome in the stage outcome.
- Tests that cause a trap through a memory error, in order to test trap
  reporting, switch to an explicit trap.
- Inspection identifies memory by ranges derived from frame, global, and
  constant descriptors, with handles valid for one inspection stop. Heap
  memory has no identity, as in a native debugger, and freed state is not
  tracked.

Tests:

- `wstn-runtime` suites; affected golden groups.

Completion criteria:

- [x] Every interpreted allocation, frame, global, and constant has a host
  address, and no arena or object table remains.
- [x] An explicit trap is still reported as a trap result.
- [x] A commit with trailer `Beta-Stage: B8N.2` is reachable from `HEAD`.

## B8N.3 — Memory access

Work:

- Loads, stores, block copy and fill, atomics, and the memory intrinsics read
  and write host memory directly.

Tests:

- `wstn-runtime` suites, the atomic goldens, and the golden groups that
  exercise memory.

Completion criteria:

- [x] Every memory operation acts on host memory directly, with no address
  check native code would not make.
- [x] A commit with trailer `Beta-Stage: B8N.3` is reachable from `HEAD`.

## B8N.4 — Native calls of any signature

Work:

- Pointers cross the native boundary unchanged. The null rule and the
  opaque-handle rule are removed.
- Generated call stubs for SysV x64 and Win64 cover integer, pointer,
  floating, and by-value structure arguments and results, with any parameter
  count. They replace the prebuilt thunks and the fixed argument array.

Tests:

- `wstn-target` and `wstn-runtime` suites; the library's `errno` and
  environment paths; a by-value structure call on Windows
  (`SetFilePointerEx`).

Completion criteria:

- [x] A pointer returned by a native call (`__error`, `__errno_location`,
  `getenv`) is read and written directly.
- [x] By-value structure arguments and results work on both calling
  conventions.
- [x] A commit with trailer `Beta-Stage: B8N.4` is reachable from `HEAD`.

## B8N.5 — Callbacks and function addresses

Work:

- Trampolines make WIR function values native-callable, one address per
  function.
- A call through a function pointer works whichever side the pointer came
  from.
- The `qsort` special case and tix 4af2's refusal are removed.

Tests:

- `qsort`; a native function that stores a callback and calls it later; a
  function-pointer equality check.

Completion criteria:

- [x] Native code can call any interpreted function whose signature the call
  stubs support, synchronously or later.
- [x] A commit with trailer `Beta-Stage: B8N.5` is reachable from `HEAD`.

## B8N.6 — Native threads under one interpreter lock

Work:

- Per-thread execution state and the global interpreter lock (decision 11).
  Debugging a native thread is deferred: the debugger lists and stops only
  the thread that started the run.
- Read the library's POSIX and Windows timer paths first:
  `std_timing.camp`'s POSIX path runs the whole timer loop as an interpreted
  thread start routine.

Tests:

- A native thread that calls back repeatedly while the main thread sleeps in
  a native call; an interpreted spin loop that does not starve the other
  thread; the library's timer test.

Completion criteria:

- [x] Interpreted code runs on native threads it did not start, one thread at
  a time, without deadlock while the main thread is in a native call.
- [x] A commit with trailer `Beta-Stage: B8N.6` is reachable from `HEAD`.

## B8N.7 — Debugger, inspection, evaluation, and logging over host memory

Work:

- Inspection, raw byte reads, read-only evaluation, and `LOG` rendering read
  host memory. The debugger and evaluator use the OS safe-read call
  (decision 12). `LOG` behaves as native formatting code would. Inspection
  identity over descriptor ranges is done in B8N.2.

Tests:

- Inspection and evaluation tests, including an unreadable address.

Completion criteria:

- [x] Inspecting an unreadable address reports it as unreadable and leaves
  the session usable.
- [x] A commit with trailer `Beta-Stage: B8N.7` is reachable from `HEAD`.

## B8N.8 — Host-only interpretation

Work:

- Remove interpretation of non-host targets (decision 4), and add the
  diagnostic.

Tests:

- The diagnostic; the target, verification, and materialization suites that
  use the remaining target descriptors.

Completion criteria:

- [x] The runtime interprets only the host target, and target descriptors
  used outside interpretation still work.
- [x] A commit with trailer `Beta-Stage: B8N.8` is reachable from `HEAD`.

## B8N.8a — `new` and `delete` allocate from the heap

Work:

- Classify every producer of the lowering `ALLOCATE` and `FREE` opcodes as
  frame storage, heap storage, or static data. Record the table in the
  stage outcome.
- Heap storage with a null allocator lowers to a call of the accessible
  `malloc`, and its release to `free` (decision 13). That covers `new`,
  `delete`, and every compiler-made object that outlives its frame: escaped
  lambda and delegate contexts, class iterator state, and async frames.
- A `new` or `delete` with no accessible `malloc` or `free` is rejected
  with the bootstrap's diagnostics.
- Remove the runtime's special case that answers `free` of an interpreter
  address with a no-op.

Tests:

- The complete golden suite; the camp-cli and camp-service suites; the
  library suite under beta. A missing-`malloc` rejection.

Completion criteria:

- [x] No `new` or `delete` emits `ALLOCA` or `LIFETIME_END`, and the
  runtime has no `free` special case.
- [x] A commit with trailer `Beta-Stage: B8N.8a` is reachable from `HEAD`.

## B8N.8b — String literals are static data

Work:

- A string literal is emitted once as read-only data, and its value is that
  address. An array literal keeps frame storage, as in the bootstrap.

Tests:

- The complete golden suite; the queue Q-04 repro (a literal's address kept
  in a heap object after its frame returns).

Completion criteria:

- [x] No string literal emits `ALLOCA`.
- [x] A commit with trailer `Beta-Stage: B8N.8b` is reachable from `HEAD`.

## B8N.8c — No escaped value points into a frame

Work:

- Fix each construct whose lowering stores the address of frame storage in
  a value that outlives the frame. Known: an escaped lambda that captures a
  delegate; an optional array's components in an escaped capture (golden
  `21-1-07`); async continuations and frames (16 goldens of group 22).
- Find the rest by running the complete golden suite with frame release
  turned on. Record each construct and its fix in the stage outcome.
- A default-initialized aggregate local of a class iterator is zeroed in
  place. Today WIR emission writes the scalar `ZERO` for the aggregate and
  then copies from address 0 (queue Q-08).

Tests:

- The complete golden suite with frame release on; the library test
  `directoryIterationAndNoFollowProbes` under beta; a class-iterator golden
  that executes an iterator with a default-initialized `fixed` local.

Completion criteria:

- [x] The complete golden suite passes with frame storage released on
  return, and no expected output changed.
- [x] `directoryIterationAndNoFollowProbes` passes under beta.
- [x] A commit with trailer `Beta-Stage: B8N.8c` is reachable from `HEAD`.

## B8N.8d — Frame storage is released on return

Work:

- A returning frame releases its locals, its by-value parameter copies and
  its `ALLOCA` areas (tix f2f6). Remove the separate region that kept
  `ALLOCA` areas alive after return.
- Record the peak memory of the tix f2f6 repro before and after.

Tests:

- `wstn-runtime`; the complete golden suite; the camp-cli and camp-service
  suites; the library suite under beta; focused Windows and Linux runs of
  `wstn-runtime`.

Completion criteria:

- [ ] Frame storage and `ALLOCA` areas are released when their frame
  returns, and tix f2f6 is submitted for review.
- [ ] A commit with trailer `Beta-Stage: B8N.8d` is reachable from `HEAD`.

## B8N.9 — Qualification, B8's deferred items, and segment gate

Work:

- Update the remote bootstraps if needed, then qualify on Windows, Linux, and
  macOS.
- Close the items B8 deferred here: the library tests
  `environmentFilesystemAndFileHandleRoundTrips`, `fileOpenReportsNotFound`,
  `directoryIterationAndNoFollowProbes` (all in `std_io_tests.camp`), and
  `sleepAsyncTimersAndCancellationSmoke` (`std_timing_tests.camp`).
- Close the debt and documentation review, and record the golden-suite and
  library-suite wall times before and after the segment.

Tests:

- The complete maintained beta suite on Windows, Linux, and macOS. The
  complete library suite under beta and the bootstrap on each host. The B8
  runner parity fixtures.

Completion criteria:

- [x] The complete library suite passes under beta on all three hosts with the
  bootstrap's totals. The only exclusions are the two bootstrap-only layout
  tests.
- [x] Every item in the B8 plan's "Deferred to B8N.9" list is marked closed
  there, with this stage's evidence.
- [x] The complete maintained beta suite passes on all three hosts (accepted
  exceptions: `wstn-c99`, dc97; on Windows, the 1 MiB main-thread stack
  overflow of tix 3ea6 in golden groups 01 and 21 and cli-parity
  `01-1-31`, owner decision 2026-11-17), and no golden's expected output
  changed in this segment.
- [x] No tracked current-state document, comment, test name, or diagnostic
  distinguishes interpreter pointers from native pointers, or describes the
  arena, the encoding, or the null and handle rules.
- [x] A commit with trailer `Beta-Stage: B8N.9` is reachable from `HEAD`.

## Segment gate and hands-on result

B9 may start only after every B8N criterion and its B0 box are checked. A
beta-interpreted program calls native code the way a native build does: it
reads `errno`, receives native memory and structures, and passes callbacks
that native threads call. A wild pointer crashes the process, as it would
natively.
