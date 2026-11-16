# Beta Standard Library

This is beta's copy of the standard library. The bootstrap compiler's copy is
authoritative: the Camp sources, tests and main build file form a shared set
that both compilers compile unchanged, and this directory holds that set
byte-for-byte. Beta needs no C input and no C compiler for it.

## Layout

- `std-lib.campbuild`: the main build file, synchronized (the bootstrap names it
  `std.campbuild`). It ends with optional includes of `std-bootstrap.campbuild`
  (bootstrap only, never copied here) and `std-beta.campbuild`.
- `src/` and `tests/`: the library source and its `@test` suite, synchronized.
- `std-beta.campbuild`: the only library build input that exists in beta alone.
  It configures `STD_FILE` and `STD_TIMER` by formula (the bootstrap's formulas,
  written with canonical target facts), never configures `STD_PLATFORM_HOOKS`,
  and holds the native `--import` mappings: the host C library `c` wherever
  `STD_FILE` holds, and `kernel32` on Windows. Every private extern is
  unqualified, so each must be exported by exactly one active provider.
- `std-sync.stamp`: the bootstrap version and a SHA-256 per synchronized file.
- `README.md`: this file.

## Use

A module references this library implicitly unless it passes `--nostdlib`; the
CLI finds it as `lib/std` below `CAMP_HOME` or below the installation root
beside the running executable's `bin` (see the camp-cli README). Repository
tools set `CAMP_HOME` to a scratch root whose `lib/std` is this directory.

## Testing

`campc test std-lib.campbuild` (with `CAMP_HOME` set as above) runs the suite
under beta. Beta selects 30 tests: the bootstrap's 32 less its two
layout-only tests (`ioNativeLayoutMatchesSystemHeaders`,
`timeNativeLayoutMatchesSystemHeaders`), which check C layouts and are
bootstrap-only. Until stage B8N, four tests fail under beta and are not counted
(`environmentFilesystemAndFileHandleRoundTrips`, `fileOpenReportsNotFound`,
`directoryIterationAndNoFollowProbes`, `sleepAsyncTimersAndCancellationSmoke`).
The run needs no C compiler and no C99 frontend.

Two notes for running a subset. A deferred test that crashes (on Windows two of
them crash the whole `campc test` process) must not share a run with other
tests, so run the comparable tests by explicit `--filter` and each deferred test
alone. And `endpointBindingDoesNotAllocateAndFilesStayOpenForTheirOwner`
writes `tmp/camp-stdlib-stream-endpoints.bin` relative to the working directory
and expects an earlier test to have created `tmp/`, so create that directory
before running it alone. On Windows it fails under beta because `getPosition`
passes a struct by value to `SetFilePointerEx` (queue entry Q-36, B8N.4).

## Synchronization

Synchronized files are not edited by hand. `tools/sync-std-lib.sh` (or
`tools/sync-std-lib.ps1`) copies the shared set from a bootstrap installation's
`lib/std` directory and rewrites the stamp:

```sh
tools/sync-std-lib.sh --source <installation>/lib/std   # update
tools/sync-std-lib.sh --check                          # compare source, copy and stamp
tools/sync-std-lib.sh --verify                         # compare copy and stamp only
```

Without `--source` the tool derives the library from the installation that
contains `CAMP_BOOTSTRAP_TOOL`. `tools/validate.sh` runs `--verify`, which needs
no bootstrap installation. A change that beta needs in the library is made in
the bootstrap's copy first and arrives here by synchronization.

`tools/run-std-sync-fixtures.sh` covers the tool itself.
