# B8. Camp Testing and the Shared Standard Library

Status: implementation segment 8 of 11  
Depends on: B7 and the prepared bootstrap release (see Entry requirements)  
Canonical references: program Sections 5–9 and 12; compiler Sections 12, 16–18,
and 20; Waystone Sections 8–10

## Segment outcome

The beta compiler compiles the same standard-library source that the bootstrap
compiler compiles, and beta `campc test` passes the library's complete `@test`
suite on Windows, macOS, and Linux. Beta gains the bootstrap's whole test
surface, the two reserved atomic intrinsic families, native providers for the
library's private bindings, and the implicit `std` reference. Beta needs no C
input and no C compiler to build, run, or test with the library. Sponsored Ext
package completion belongs to B9. Four library tests need native execution
that the interpreter gains in B8N; they are deferred there (see "Deferred to
B8N.9"), and so is package WIR for the library, which is B9.1a.

Unless a statement names the bootstrap, every requirement in this segment
describes the beta compiler.

## How the standard library reaches beta

The C-free rewrite of the standard library is done in the bootstrap's
repository, before this segment starts. Beta does not rewrite it.

- Each repository keeps its own copy. The **shared set** is the library's Camp
  sources, its Camp tests, and its main build file. The shared set is
  byte-identical in both repositories.
- The bootstrap's copy is authoritative. Beta's copy changes only by
  synchronization from a bootstrap installation.
- The shared build file ends with two optional includes,
  `@?std-bootstrap.campbuild` and `@?std-beta.campbuild`. Beta holds only the
  second. It carries what only beta needs: the `STD_FILE` and `STD_TIMER`
  formulas and the `--import` mappings. The shared build file declares those
  two flags and `STD_PLATFORM_HOOKS`, all false by default; beta never
  configures the third.
- The bootstrap may keep C helpers of its own. They are never synchronized and
  beta never needs them.
- A standard-library change that beta needs is made in the bootstrap's copy
  first and arrives in beta by synchronization. The beta implementer may
  develop and prove such a change in a working tree, but does not commit it to
  a synchronized file.

## Entry requirements

- B7 is closed. Its language coverage is good enough to start this segment; it
  is not claimed to be perfect. Expect small language defects and differences
  between the two compilers to surface while the library is compiled and
  tested. Handle each through the normal defect process: beta defects through
  tickets and goldens, bootstrap defects through the bootstrap's bug protocol.
  Do not bend shared source around one compiler's defect without a record.
- A bootstrap Release build that carries the prepared standard library is
  available: canonical configuration names, `@import` acceptance, the reserved
  atomic identities, the shared and bootstrap-only build split, and the C-free
  Camp implementation of UTF, console, file, path, environment, and time code.
  B8.1 records its version as the minimum bootstrap version.
- B3 supplies the target and SYSABI fact model, B4 the verified runtime and FFI
  facilities, and B7.8 interpreted `--import`.

## Segment invariants

- Beta stays portable. No tracked file names a path to a bootstrap checkout,
  release, or machine. Tools find the bootstrap only through
  `CAMP_BOOTSTRAP_TOOL` or an explicit argument. Beta builds from a bootstrap
  Release installation alone; bootstrap compiler sources are never required.
- Synchronized files are not edited by hand. Repository validation detects a
  synchronized file that no longer matches its recorded content.
- The bootstrap never compiles beta's copy of the library. The beta compiler
  itself is built against the bootstrap's bundled library, as before.
- Every maintained behavioral test is a Camp `@test` in its owning module. A
  non-`@test` external boundary keeps the written justification required by
  `beta/AGENTS.md`.
- Private native declarations never appear in public standard-library metadata.
- No compiler-owned runtime or console abstraction is introduced. Hello World
  runs on the library's real `Console`.
- Generic work runs on the implementation host. B8.9 owns the required
  Windows, macOS, and Linux qualification.

## B8.1 — Adopt the prepared bootstrap release and re-baseline beta

Work:

- Build every beta module with the prepared bootstrap Release `campc` and run
  the complete maintained beta suite on the implementation host: module `@test`
  suites, every golden group, CLI parity, and repository validation.
- Repair any beta source or test that the new bootstrap or its library breaks.
- Replace the old configuration names in beta source with canonical names.
  Beta's own targets define canonical facts only, so a guard that names
  `OS_WIN32` or `SUBSYSTEM_POSIX` compiles under the bootstrap and is an
  unknown flag once beta compiles itself. When this item was written, source
  outside tests held 46 uses of `OS_WIN32` and 13 of `SUBSYSTEM_POSIX`, with a
  few more in tests.
  - `OS_WIN32` is false on 16-bit Windows and `OS_WINDOWS` is true there.
    Translate each use to `OS_WINDOWS && !ARCH_X16` or to plain `OS_WINDOWS`,
    and record the choice where it is not obvious.
  - There is no canonical generic POSIX fact. Translate `SUBSYSTEM_POSIX` to
    the SYSABI facts the code actually supports.
  - The local `projects/std-lib` copy is exempt, because B8.2 replaces it.
    Test text that names an old flag as data stays as it is.
- Record the bootstrap version as the minimum for this segment.
- Audit tracked beta files for paths into a bootstrap checkout and list each
  one for removal in B8.2.

Tests:

- The complete maintained beta suite on the implementation host, with verbose
  output captured on the first full run.

Completion criteria:

- [x] Every beta module builds with the prepared bootstrap Release `campc`, and
  the minimum bootstrap version is recorded in tracked documentation.
- [x] The complete maintained beta suite passes on the implementation host with
  totals no lower than the B7 gate, and every changed total is explained.
- [x] No guard in beta source outside the local library copy names a
  non-canonical configuration fact, and every module still builds with the
  bootstrap.
- [x] The build and suite ran with no bootstrap source checkout in use: only
  the Release installation named by `CAMP_BOOTSTRAP_TOOL`.
- [x] Every tracked reference to a bootstrap checkout path is listed with its
  owning B8.2 action.
- [x] A commit with trailer `Beta-Stage: B8.1` is reachable from `HEAD`.

## B8.2 — Standard-library synchronization and beta build file

Work:

- Add a synchronization tool with paired shell and PowerShell entry points. It
  takes the source location as an argument and otherwise derives it from the
  installation that contains `CAMP_BOOTSTRAP_TOOL`. It has an update mode and a
  check-only mode, maps the main build file's name, and never copies
  bootstrap-only files.
- Record a tracked stamp holding the bootstrap version and a content hash per
  synchronized file. The stamp contains no path outside beta.
- Run the first synchronization. Remove the retained C sources and headers from
  beta's copy.
- Add `std-beta.campbuild`, which configures `STD_FILE` and `STD_TIMER` by
  formula and holds placeholders for the `--import` mappings B8.5 completes.
  It leaves `STD_PLATFORM_HOOKS` at its declared false.
- Retire the standard-library half of the old provenance tooling and ledger,
  including its fixed sibling-checkout path, and correct the library README.

Tests:

- Tool fixtures cover update, check, a missing source, a hand-edited
  synchronized file, an added and a removed source file, and the excluded
  bootstrap-only files.
- Repository validation, including the test-module guard, passes on the
  synchronized copy.

Completion criteria:

- [x] After synchronization the shared set is byte-identical to the source
  installation's, and check mode reports a difference in either direction.
- [x] Repository validation fails when a synchronized file differs from its
  stamp, without needing a bootstrap installation.
- [x] No tracked beta file contains a path to a bootstrap checkout or release,
  and the seeded-world validation still passes.
- [x] Beta's copy contains no C source or header, and beta's build file is the
  only library build input that exists in beta alone.
- [x] A commit with trailer `Beta-Stage: B8.2` is reachable from `HEAD`.

## B8.3 — Reserved atomic intrinsics

Work:

- After binding, recognize only declarations that carry the exact identities
  `__intrinsic_atomic_exchange` and `__intrinsic_atomic_compare_exchange`.
  Validate the shape, infer operand width and kind from the bound signature,
  and emit Waystone `ATOMIC.XCHG` or `ATOMIC.CMPXCHG`.
- Support exactly the approved `nint`, `nuint`, and pointer overloads under
  `requires (HAS_ATOMIC)`.

Tests:

- Goldens and lowering tests cover exact, misspelled, and invalid shapes,
  capability off and on, opcode and import inspection, operand kinds, and
  executed exchange and compare-exchange behavior.

Completion criteria:

- [x] The six approved overloads emit exact atomic opcodes and no native import,
  external symbol, or call.
- [x] A reserved identity with an invalid shape is a diagnostic before WIR
  publication and never falls back to an ordinary extern.
- [x] With `HAS_ATOMIC` off, guarded declarations remain in metadata and only an
  active unsupported use is rejected.
- [x] A commit with trailer `Beta-Stage: B8.3` is reachable from `HEAD`.

## B8.4 — Compile the shared standard library to portable WIR

Work:

- Make `campc build` compile the synchronized library, unchanged, to verified
  portable WIR. This exercises formula flags, file, block, and member
  requirements, conditional aliases and constants, header-faithful private
  records and externs, and every generic, lifetime, and lowering construct the
  library uses.
- Treat extern `@symbol` text as an opaque linked name. The bootstrap permits
  `$` in an extern function's symbol, and the shared library uses it for
  Darwin x64 names such as `stat$INODE64`. Beta carries such a name unchanged
  through metadata, WIR, provider lookup, and any later native emission; it
  never rewrites or rejects it as an identifier.
- Support the conditional form `@symbol(configured(X) ? "a" : "b")`, which the
  shared library uses and the bootstrap accepts. Portable WIR retains each
  name with its condition. Beta's symbol extraction currently takes the first
  string literal it finds, which would bind the wrong name without a
  diagnostic; replace that with real evaluation of the attribute argument.
- Fix each beta defect this exposes, with a golden where the behavior is
  source-visible.

Tests:

- Build the library and inspect its metadata and WIR. Add focused goldens or
  module tests for each construct that first failed.

Completion criteria:

- Criteria 1 and 2 moved to B8.8a (steering-10) and then, with package WIR, to
  B9.1a (owner decision 2026-11-15, Q-33). The library builds to
  target-selected WIR here.
- [x] No private native alias, record, handle, constant, or extern appears in
  the library's exported API or ABI metadata.
- [x] `STD_FILE` and `STD_TIMER` come only from their explicit formulas; an
  unrelated fact cannot enable them, and an unknown fact is rejected.
- [x] Every beta defect found has a ticket, a fix, and its golden or test; every
  bootstrap or library defect found is recorded for the bootstrap. (Every
  blocking defect is fixed; non-blockers 98ba, 7d79 and f449 are ticketed, as
  are b277, dc97 and 4d05, steering-08.)
- [x] A commit with trailer `Beta-Stage: B8.4` is reachable from `HEAD`.

## B8.5 — Native providers, implicit `std`, and the real console

Work:

- Complete the `--import` mappings in `std-beta.campbuild` so every active
  private extern binds to exactly one provider on each primary host.
- Reference `std` implicitly unless `--nostdlib` is given, with the implicit
  root import of `Std`. Locate the library from the compiler's installation
  root or a documented override; repository tools supply the override for
  in-tree use. The library is compiled from source; a compiled-WIR form is B9
  work.
- Make the library's declared flags part of every build that references it.
  `STD_FILE`, `STD_TIMER`, and `STD_PLATFORM_HOOKS` are declared and configured
  by the library's build files, and they guard public API, so a consumer names
  them in `requires` and `configured` without declaring them and always sees
  the values the library was built with.
- Run Hello World on the library's real `Console`, and retire test-only console
  stand-ins that it replaces.

Tests:

- Cover provider selection, a missing and an ambiguous provider, inactive
  imports that need not exist, `--nostdlib`, an explicit `Std` import replacing
  the implicit one, and console output through `campc run`.

Completion criteria:

- [x] On each primary host every reachable private extern resolves to one
  selected provider through ordinary Waystone FFI, and inactive target imports
  are never resolved.
- [x] An extern with a conditional `@symbol` binds the name its configuration
  selects, and the names it does not select are never resolved.
- [x] A program with no library reference and no `--nostdlib` uses `Std`
  declarations; `--nostdlib` removes them; both match the documented rules.
- [x] A consumer sees each flag the library declares, with the library's own
  value; redeclaring one is a diagnostic; `--nostdlib` removes them.
- [x] `Console.writeLine("HELLO WORLD")` prints exactly that line plus the
  platform newline through `campc run`, using the synchronized library.
- [x] The library location rule is documented and no tracked file fixes a
  machine path.
- [x] A commit with trailer `Beta-Stage: B8.5` is reachable from `HEAD`.

## B8.6 — Camp test discovery and execution

Work:

- Add the `camp-test` module and the `campc test` command. Discover `@test`
  and `@testonly` declarations with `TEST_MODULE` participation, build test
  WIR, and run each selected test in the interpreter with isolated state.
- Supply the runner arguments the bootstrap supplies: the tracking allocator
  for a `within` allocator slot, with its fill pattern, leak detection, and
  invalid-operation detection, and the `thrown Assertion*` slot.
- Report pass, assertion failure, checked failure, trap, memory leak, memory
  error, and skip as distinct stable results, with the command exit rule.
- Support in-module test runs and external test projects over source project
  references. Compiled-WIR dependencies in tests are B9 work.

Tests:

- Runner fixtures cover every result class, ordering, state isolation,
  repeated runs, production code that must not see test-only declarations, and
  agreement between `campc test` and the service API.

Completion criteria:

- [x] Discovery finds exactly the committed tests, attributes each to its
  owning project, and gives each the bootstrap's manifest identity.
- [x] Every result class has a distinct stable result, and the command exits
  zero only when every selected test passed or was skipped.
- [x] The tracking allocator reports leaks and invalid operations as the
  bootstrap does, and fresh tracked storage carries the nonzero fill.
- [x] No state leaks between tests, and `campc test` and the service API agree
  on selection, results, and output.
- [x] A commit with trailer `Beta-Stage: B8.6` is reachable from `HEAD`.

## B8.7 — Complete `campc test` parity, including factory tests

Work:

- Implement the rest of the bootstrap's test surface: `@factorytest` child
  results and `@testname`, `--filter` with wildcards and child filters,
  `--list`, `--ignore-leaks`, `--test-result-format`, `--test-output-dir`, the
  test manifest, JSON results, and the text summary line.
- Reuse a validated compilation when inputs are unchanged, where the compiler
  service already provides it. Reuse must not change any result.
- Coverage (`campc cover`) is B10 work and is excluded.

Tests:

- Run shared fixture projects through beta and through the bootstrap named by
  `CAMP_BOOTSTRAP_TOOL`, and compare selection, result classes, names, child
  results, JSON, and exit status. The library has no factory tests, so the
  fixtures supply them.

Completion criteria:

- [x] Every documented `campc test` option and attribute of the bootstrap is
  implemented, or has an approved omission recorded here. Coverage is the one
  planned exclusion.
- [x] On the parity fixtures beta and the bootstrap agree on selected tests,
  result class per test and child, and command exit status.
- [x] Manifest and JSON results carry the same identities and fields a
  bootstrap consumer reads, with every intended difference documented.
- [x] A commit with trailer `Beta-Stage: B8.7` is reachable from `HEAD`.

Accepted by steering-13 at 08595664 and 98e292f1, with criteria 1 and 3 left
open for the B8.7 follow-up. The follow-up is done: lowering builds the
self-reporting factory-test wrapper (tix 5136, Q-32; `camp_scalar_factory.camp`),
which covers unnamed and `in`/`out` parameters, comments inside parameter lists,
expression bodies and character-view `@testname`, and counts occurrences by
exact name; the source-text rewrite is gone. It implements the BUG-580 nested-call
stop rule (an interruption check after each call in the body, returning through
pending cleanups) and the BUG-581 character-view test-name case; the BUG-582
parent-failure filter cases are in the factory parity fixture; and
`--sourcefile-paths`/`--sourcefile-root` are implemented (09c3; no omission
approved). The parity fixtures `factory` and `factory-shapes` cover every shape
and each nested form (direct, helper, delegate, condition, cleanup, skipped
inner) against the bootstrap. Beta rejects an `out` parameter on a factory
test, as the bootstrap does (tix 168a). Factory names and calls use growing
storage, so beta has no name or call limit and keeps full names, as the
bootstrap does since BUG-584 and BUG-585; the `factory-storage` fixture covers
long names, duplicates, filters and 513 calls. No bootstrap fix is pending.
`tools/run-test-parity.sh` passes 38/38 with the Debug binary and with a Release
build of the follow-up (`clang-macos-x64_RELEASE/campc`, built 2026-11-15
18:06) on bootstrap `3e00e7d6`. Two filter cases of the `factory-storage`
fixture (`Storage::grows/*299` and `*299.2`) run out of the interpreter arena
under beta and are listed under "Deferred to B8N.9" (tix f2f6, B8N.2). Default
result-file placement is non-blocking tix 3ad1.

## B8.8 — Standard-library suite on the implementation host

Work:

- Run the complete synchronized library suite through beta `campc test` on the
  implementation host and fix what fails.
- Route each failure to its owner: a beta defect is fixed here; a library or
  bootstrap defect is fixed in the bootstrap and resynchronized.

Tests:

- The complete library suite under beta, and the same suite under the
  bootstrap on the same host for comparison.

Completion criteria:

- [x] Beta `campc test` passes the complete synchronized library suite on the
  implementation host with the same selected-test and pass totals as the
  bootstrap on that host, apart from the tests deferred to B8N.9.
- [x] Every test skipped or unavailable under beta has a stated reason that
  also holds under the bootstrap, or an approved difference.
- [x] Building, running, and testing the library through beta invoke no C
  compiler and no Waystone C99 frontend.
- [x] The synchronized copy matches the bootstrap installation used for the
  comparison.
- [x] A commit with trailer `Beta-Stage: B8.8` is reachable from `HEAD`.

Left out of the B8.8 and B8.9 comparison totals and named in each outcome:

- the two layout-only tests the bootstrap runs and beta excludes (an approved
  difference);
- the four tests deferred to B8N.9 (owner decision 2026-11-15). Until B8N, the
  three io tests fail on their `errno` reads. A function value passed to a
  native parameter other than the `qsort` comparator traps at the call
  (tix 4af2), so the library run completes and the timer test reports a trap
  failure.

Outcome (macOS, bootstrap `3e00e7d6`; beta Release
`clang-macos-x64_RELEASE/campc` built 2026-11-15 18:06):

- The bootstrap runs 32 tests (32 passed, 0 skipped). Leaving out the two
  layout tests and the four tests deferred to B8N.9 gives 26 comparable
  tests; beta passes all 26 and skips none. Beta selects 30 tests (the 32 less
  the two layout tests); the four deferred tests fail under beta as stated
  above: the three io tests trap on their `errno` reads (`EXECUTION_FAILED`),
  and `sleepAsyncTimersAndCancellationSmoke` traps with
  `UNSUPPORTED_NATIVE_CALL` (tix 4af2).
- Approved layout exclusions: `ioNativeLayoutMatchesSystemHeaders`,
  `timeNativeLayoutMatchesSystemHeaders`. Deferred to B8N.9:
  `environmentFilesystemAndFileHandleRoundTrips`, `fileOpenReportsNotFound`,
  `directoryIterationAndNoFollowProbes`, `sleepAsyncTimersAndCancellationSmoke`.
- No C compiler and no C99 frontend: the library `test`, `build` and
  `run` (Hello World) pass with a macOS sandbox profile that denies every
  process execution except `campc` itself (a control run of `clang` under the
  profile is refused), with results identical to the unrestricted run.
- `tools/sync-std-lib.sh --check` and `--verify` pass against the installation
  that holds the bootstrap used for the comparison.

## B8.8a — Moved to B9.1a

Owner decision 2026-11-15 (Q-33): package WIR for the shared standard library
is stage B9.1a, with B8.4 criteria 1 and 2 and the cross-host byte-identity
claim that B8.9 carried. Step 1 (design against the Waystone WIR and
materialization documents, and a measured prototype of target-free semantics)
was done here, and its findings are B9.1a's starting point.

## B8.9 — Windows, Linux, and macOS qualification

Work:

- Qualify the library and the test runner on Windows, Linux with glibc, and
  macOS: providers, private bindings, native error translation, console, files,
  paths, environment, time, and atomics. Native error translation through
  `errno` and the timer callbacks are qualified in B8N.9.

Tests:

- On each host: the complete library suite under beta and under the bootstrap,
  the runner parity fixtures, Hello World, and a no-C environment check. Run
  Windows first, then Linux, then macOS.

Completion criteria:

- [x] On each of the three hosts beta passes the complete library suite with
  the bootstrap's totals for that host and no unexplained difference, apart
  from the tests deferred to B8N.9. (macOS and Linux: 26 of 26. Windows: 25 of
  26, with `endpointBindingDoesNotAllocateAndFilesStayOpenForTheirOwner` named
  as deferred to B8N.9 on Windows only, steering-21.)
- [x] Each host selects and runs only its own alternatives from target-selected
  builds. (Byte-identical portable library WIR across hosts is B9.1a, owner
  decision 2026-11-15.)
- [x] On each host, library build, run, and test succeed in an environment with
  no C compiler available.
- [x] Runner parity fixtures pass on all three hosts. (macOS 38 of 38, Linux
  38 of 38, Windows 37 of 37 with one case pending BUG-587, steering-21.)
- [x] A commit with trailer `Beta-Stage: B8.9` is reachable from `HEAD`.

Outcome (bootstrap `3e00e7d6` on all three hosts; beta Release built from
`126f62c5`/`05baab90`, which differ only in a parity script; runner
`beta/tmp/BETA-019/b89/b89-run.sh`, results under `tmp/BETA-019/b89/`):

- Library suite. The bootstrap runs 32 tests on each host and passes 32. Leaving
  out the two approved layout exclusions (`ioNativeLayoutMatchesSystemHeaders`,
  `timeNativeLayoutMatchesSystemHeaders`) and the four tests deferred to B8N.9
  (`environmentFilesystemAndFileHandleRoundTrips`, `fileOpenReportsNotFound`,
  `directoryIterationAndNoFollowProbes`, `sleepAsyncTimersAndCancellationSmoke`)
  leaves 26 comparable tests, each named and run with its own `--filter`.
  macOS (Release `clang-macos-x64_RELEASE`): beta 26 of 26, none skipped.
  Linux (WSL Ubuntu 24.04, glibc, `gcc-linux-x64_RELEASE`): 26 of 26.
  Windows (MSVC `msvc-windows-x64_RELEASE`): 25 of 26. The one failure,
  `endpointBindingDoesNotAllocateAndFilesStayOpenForTheirOwner`, is a beta
  defect on the Windows host only: `File.getPosition` calls `SetFilePointerEx`
  with a `LARGE_INTEGER` by value, which the provisional FFI bridge does not
  marshal (B8N.4), so it returns a garbage position without an error (Q-36,
  answered in steering-21: deferred to B8N.9 on Windows only; the probe is
  `tmp/BETA-019/b89/wprobe/`).
- The four deferred tests fail or crash under beta on every host. Alone, on
  macOS and Linux they trap or fail; on Windows two crash `campc test` with a
  segmentation fault (a native pointer result at or above 2^32 is dereferenced,
  the Q-20 asymmetry) and two fail. This is why the runner never runs them in
  the same process as the comparable tests.
- Target selection. A library program that reports the platform-selected
  `Path` separators prints `SELECTED posix alternative` on macOS and Linux and
  `SELECTED windows alternative` on Windows. The 26 comparable tests, which
  call the host's native alternatives (`kernel32` on Windows, libc on Linux and
  macOS), and the camp-cli provider-selection and `cliRealStandardLibraryHelloWorld`
  tests pass on each host. The other hosts' native symbols (`kernel32`
  names on POSIX, libc names on Windows) do not exist on a host, so a
  wrongly selected alternative would fail at its first native call.
- No C compiler. macOS: a sandbox profile denies every process execution
  except `campc` (control refused); Linux: `ulimit -u 1` so a fork is refused
  (control refused); Windows: a job object that allows two processes (control
  refused with WinError 1816). In each, the 26 comparable library tests, the
  Hello World `run` (`HELLO WORLD`) and a `build` give the unrestricted
  results.
- Runner parity (`tools/run-test-parity.sh`, Release): macOS 38 of 38, Linux
  38 of 38, Windows 37 of 37 with one case pending. The pending case is
  `factory-storage [-]`, listed in the fixture's `windows-pending.txt`: the
  bootstrap writes the non-ASCII child name in the OEM code page on redirected
  stdout (BUG-587), while beta and Camp's `Console` write UTF-8 (Q-37, ruled
  in steering-21). The script now reads and writes result JSON as UTF-8 and
  compares the decoded values; the earlier Windows JSON difference came from
  Python reading beta's UTF-8 with the locale code page, not from the files.
  CLI parity (all groups): Linux 538 of 538, Windows 537 of 538 (golden 01-1-31
  in Release, the known Windows stack overflow, tix 3ea6), macOS passes; a parity
  script defect found on every host is fixed in `05baab90` (tix f5e0).
- Complete maintained beta suite on Windows and Linux. Linux: all modules
  pass (camp-cli 67, camp-service 77 in slices) except the known `wstn-c99`
  `wirC99ExecutesParenthesizedFunctionPointerFieldCall` (dc97): 856 passed,
  1 failed, plus the 37 golden groups 1000 passed, 41 skipped, 0 failed. Windows: the
  same modules pass (camp-service 76 there), except dc97; `wstn-target` passes
  21 of 21 once its extension fixtures are built; `camp-wir` passes 21 of 21
  without `wirRegisterSpill`; the golden groups pass 899, skip 38, and
  groups 01 and 21 do not run. The Windows exceptions (`wirRegisterSpill`,
  groups 01 and 21 in Debug, golden 01-1-31 in Release) are the 1 MB stack
  overflows documented in `journals/COMPILER_SCALE_AND_INCREMENTAL_FINDINGS.md`
  and tracked as tix 3ea6. `camp-cli` and `camp-service` run in slices because
  the bootstrap harness kills a module run after 300 s. `tools/validate.sh`
  passes on Linux and (under Git bash) on Windows. Details: Q-38.
- Pending bootstrap fixes (BUG-587): the bootstrap writes its own text output,
  and the program output it relays, through the OEM code page on Windows. The
  interim rule is UTF-8 everywhere, which beta already does; the long-term rule
  (wide characters to a real console, UTF-8 when redirected) is later work for
  `campc` and the library's `Console`. The `factory-storage [-]` case returns to
  the Windows run, without a stage trailer, when a Release has the fix.
- Pending library fix (BUG-586): the library's
  `endpointBindingDoesNotAllocateAndFilesStayOpenForTheirOwner` writes into
  `tmp/` without creating it, so it fails alone under `--filter` on a fresh
  copy. The runner (`b89-run.sh`, stage `lib`) creates `projects/std-lib/tmp`
  until the fix reaches beta through synchronization.

## Deferred to B8N.9

Owner decision 2026-11-15. These items depend on the interpreter executing
WIR as the host does, which B8N delivers. They are not B8 criteria; B8N.9
closes each one here, with its evidence.

- [x] `environmentFilesystemAndFileHandleRoundTrips`, `fileOpenReportsNotFound`
  and `directoryIterationAndNoFollowProbes` (`std_io_tests.camp`) pass under
  beta on Windows, Linux, and macOS. They read `errno` through a pointer a
  native call returns (B8N.4). Closed in B8N.9: all 30 comparable library
  tests pass under beta Release on the three hosts (macOS `n9f`, Windows and
  Linux `n9e`, 2026-11-17), with no deferred outcome. The Windows run needed
  the commit that binds every native import before the first native call, so
  that a lazy symbol lookup no longer clobbers the last-error value
  (`fileOpenReportsNotFound`).
- [x] `sleepAsyncTimersAndCancellationSmoke` (`std_timing_tests.camp`) passes
  under beta on Windows, Linux, and macOS. A native timer thread calls
  interpreted code (B8N.5, B8N.6; tix 7206). Closed in B8N.9: one of the 30
  comparable library tests that pass on the three hosts (same runs as above).
- [x] `Storage::grows/*299` and `Storage::grows/*299.2` of the shared
  `tools/test-parity-fixtures/factory-storage` fixture (a child filter over 301
  distinct factory names) match the bootstrap under beta. They run out of the
  4 MiB interpreter arena because frame-local objects are never reclaimed when
  a frame returns (tix f2f6, B8N.2). The bootstrap passes all 819 children of
  the fixture; the two cases return to `cases.txt` at B8N.9. Closed in B8N.9:
  the two cases are back in `cases.txt` and match the bootstrap under beta
  Release in the runner parity run on macOS (40 of 40), Linux (40 of 40) and
  Windows (39 of 39; the one pending case is the bare run of this fixture,
  BUG-587). The interpreter's frames now return their storage (B8N.8d).
- [x] `endpointBindingDoesNotAllocateAndFilesStayOpenForTheirOwner` passes
  under beta on Windows. `File.getPosition` passes a structure by value to
  `SetFilePointerEx` (B8N.4). It passes on Linux and macOS. Closed in B8N.9:
  it passes on all three hosts. Lowering did not mark by-value structure
  arguments of an import, so `SetFilePointerEx` received an address; the
  side-fix commit `5dfc657a` passes the structure by value.
- [x] The library's native error translation is qualified on the three hosts
  (the B8.9 work item). Closed in B8N.9: the complete library suite passes
  under beta and the bootstrap's comparable totals on macOS, Windows and Linux
  (beta 30 of 30; bootstrap 32 of 32, the two bootstrap-only layout tests
  excluded).

## B8.10 — Moved to B10.12

Owner decision 2026-11-17: the musl and WASI target levels are stage B10.12,
with this stage's work, tests and criteria. The bootstrap has no musl target
yet. This decision is the owner's waiver for B8.11's musl criterion, and it
names B10.

## B8.11 — Segment gate and refactoring review

Work:

- Close test-runner and library documentation, module READMEs, the
  synchronization and provenance records, and the debt and refactoring review.
- Record measured baselines for library build, the library suite, and test
  runner memory.

Tests:

- The complete maintained beta suite and the complete library suite on Windows,
  Linux, and macOS, plus the musl lane.

Completion criteria:

- [x] The complete maintained beta suite and the complete library suite pass on
  Windows, macOS, and Linux. (Totals under "B8.11 outcome" below.)
- [x] Every public library API has a caller-accessible doc comment; each gap
  found is recorded for the bootstrap's copy. (157 gaps in nine files, tix
  add1.)
- [x] Public docs, module READMEs, the synchronization stamp, and no-C scans are
  current, and the old alpha-port wording for the library is gone.
- [x] The B8 debt register has no gate blocker and records library build, test,
  and memory baselines. (Below.)
- [x] musl is qualified under B8.10, or the owner has recorded an explicit
  waiver naming the segment that will qualify it. (Waived by the owner in
  planning commit `5f1af195`; B10.12 qualifies musl and WASI.)
- [x] A commit with trailer `Beta-Stage: B8.11` is reachable from `HEAD`.

### B8.11 outcome

Bootstrap `v0.14.0-preview.1+1b44048185dc4e8ebfce3f348bfd86ae40236edc` on all
three hosts. Runner `beta/tmp/BETA-019/g27/gate-run.sh` (from the B8.9 runner;
results under `tmp/BETA-019/g27/`): stages `info`, `release` (a fresh beta Release built by
the host's bootstrap), `lib` (the bootstrap's library baseline against beta's
`campc test` on every comparable test), `hello`, `parity`
(`tools/run-test-parity.sh`), `nocheck`, `fixtures`, `modules`, `cliparity`
(`PER_GROUP=all`, Release), `validate` (and, on Windows, PowerShell
`sync-std-lib.ps1 -Check` and `-Verify`), `groups` (the 42 suite entries, among
them the five `testsuiteApi*` tests) and `limits` (`tools/probe-limits.sh`:
Debug `campc` under `ulimit -s 768` and Release under 1024 on macOS and Linux,
both builds at the native 1 MiB stack on Windows). The library tests no longer
have a deferred list: every comparable test runs on every host; the two native
layout tests stay excluded.

Totals (each run on a `git archive` of beta; Windows and Linux ran the full list
at `fb4d116f` and the stages named below again at `e715842b`; macOS ran the full
list at `e715842b`):

| Stage | Windows (MSVC) | Linux (glibc, WSL) | macOS |
|---|---|---|---|
| library, bootstrap / beta | 32 of 32 / 30 of 30 | 32 of 32 / 30 of 30 | 32 of 32 / 30 of 30 |
| runner parity | 39 passed, 1 pending (BUG-587) | 40 of 40 | 40 of 40 |
| Hello World, no C compiler | passes, 30 of 30 | passes, 30 of 30 | passes, 30 of 30 |
| module suites | 873 passed, 0 failed | 876 passed, 0 failed | 876 passed, 0 failed |
| CLI parity, all groups (Release) | 545 of 545 | 545 of 545 | 545 of 545 |
| golden groups (42 entries) | 1013 passed, 43 skipped, 0 failed | 1013, 43, 0 | 1013, 43, 0 |
| `validate`, sync check and verify | `validate.ps1` fails (tix 0b34); the module-edge check ran empty for lack of `rg` (tix 9304); PowerShell sync `-Check` and `-Verify` pass | pass | pass |
| `probe-limits` (30 probes) | Debug 30, Release 30 | Debug 30, Release 30 | Debug 30, Release 30 |

- Module totals differ by three tests on Windows: `camp-service`
  `serviceConcurrentSnapshotReaders`, `camp-workspace`
  `workspaceSemanticWorkerParity` and `wstn-target`
  `targetCatalogAndContextSupportConcurrentPublicOperations` use `pthread` under
  `requires (SYSABI_DARWIN || SYSABI_GLIBC)` and are not discovered on Windows.
- `camp-cli` runs in six slices on Windows, Linux and (after a harness timeout of
  the whole module) macOS, and `camp-service` in three slices on Windows and
  Linux, because the bootstrap harness kills a module run after 300 s.
- Known items, not failures: BUG-586 (the library `tmp/` directory; the runner
  creates `projects/std-lib/tmp` before the filtered library run) and BUG-587
  (Windows `factory-storage [-]` pending).
- Side fixes the gate run needed: tix f7a5 (`e715842b`). On Linux the Release
  `campc` crashed on 63 nested calls under a 1 MiB stack; gcc folded the postfix
  phases into `expressionPostfixType` (9,040-byte frame). The five phases moved
  into `camp_expression_postfix_phases.camp`, and the probes now pass down to
  768 KB.
- Method change, Linux no-C check: the B8.9 method (`ulimit -u 1`) also stops
  thread creation, and the library's timer test (no longer deferred) needs a
  thread. The Linux check now runs in a private mount namespace in which every
  `gcc`, `cc`, `c99`, `g++`, `cpp`, `as` and `ld` executable is covered by
  `/dev/null` (`nocompiler-linux.sh`); its control shows each compiler refused and
  `/usr/bin/true` running. The 30 comparable tests, Hello World `run` and a
  `build` give the unrestricted results.
- Findings, ticketed at the close of B8 (0b34 `validate.ps1`, 9304 `rg` missing passes, fbdb `STDSYNC010`-`012` lines; golden for nested member calls 2c60): the Windows module-graph check of
  `tools/validate-structure.sh` ran without `rg` on the Windows host (51 "command
  not found" lines, `validate` still exits 0), so its edge check was empty on
  Windows; `tools/validate.ps1` calls the `.sh` scripts directly, which
  PowerShell cannot run; `tools/sync-std-lib.ps1` loses the `STDSYNC010`,
  `011` and `012` difference lines because `Compare-Manifests` output is
  captured into `$status`. The Windows bootstrap tree had three library files
  (`std_assertion`, `std_numerics`, `std_strconv`) with CRLF line endings in
  its working tree (index LF); they were restored from git before the
  PowerShell `-Check` passed.

Baselines (macOS Intel, beta Release `campc` built by the bootstrap `3e00e7d6`
from `a565ee3d`; scripts and logs `beta/tmp/BETA-019/s22/b811/`):

- Beta Release build of `camp-cli`: 113 s, 502 MB peak resident set.
- Library build (`campc build std-lib.campbuild -o std-lib.wir`): 10.3 s, 108 MB,
  381,565 bytes of WIR.
- Library suite under beta (the 30 comparable tests, one `--filter` each): 30 of
  30, 18.0 s, 242 MB peak resident set (B8N.1: 19 s for 26 tests; B8N.9: 20 s for
  30).

B8 debt register (no gate blocker; each item is a ticket, none is a B8
criterion):

- Tooling: 0b34, 9304, fbdb (Windows validation and sync tooling, from B8.11); 2c60 (golden for 63-level nested member calls).
- Test runner and factory: 3ad1 (plain `campc test` writes no manifest or
  results), ca97 and 168a (review).
- Library and native: add1 (doc gaps, bootstrap copy), BUG-586, BUG-587, b277
  (function references to reserved intrinsics), 4d05 (metadata projection cannot
  spell `alias _winapi = _stdcall;`), e967 (C99 static function pointers), d4ee,
  b1b6 and e3ee (B8N leftovers).
- Platform: a37f (64-bit integers in int-typed C99 temporaries; not a gate
  blocker); f7a5 (review).
- Structural: 845e, a19e, 9aa2, 7bd5, d69f, 12c5 (review or open refactoring
  items from B7 and B8, unchanged).
- Stage-gate refactoring review: nothing new blocks the gate. The one structural
  finding of this segment is the by-value descriptors carried through the
  recursive binder (`SemanticSignatureDescriptor` before 3ea6 step B), recorded
  under Q-39 and reduced by 3ea6.

## Segment gate and hands-on result

B8 and B8N have run (B8N closed 2026-11-17); B9 follows. A beta-built program
uses the standard library implicitly for UTF, console, files, paths,
environment, time, and atomics as available. `campc test` runs the library's own
suite through interpreted WIR on Windows, macOS, and Linux: all 30 tests the
bootstrap runs on each host apart from its two native-layout tests pass, and
agree with the bootstrap's results. Beta's copy of the library is the
bootstrap's shared source, synchronized by a portable tool, and normal beta
operation has no C input and no C compiler requirement.
