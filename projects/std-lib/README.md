# Beta Standard Library

This is the Camp standard library, and this copy is the canonical one.
Bootstrap's copy is frozen at its last release; the cross-compile check
(`TESTING.md` section 7) shows that Bootstrap can still build the sources here.
The library needs no C input and no C compiler.

## Layout

- `std-lib.campbuild`: the main build file (Bootstrap names it
  `std.campbuild`). It ends with optional includes of `std-bootstrap.campbuild`
  (Bootstrap's own, not kept here) and `std-beta.campbuild`.
- `src/` and `tests/`: the library source and its `@test` suite.
- `std-beta.campbuild`: the only library build input that exists in beta alone.
  It configures `STD_FILE` and `STD_TIMER` by formula (the bootstrap's formulas,
  written with canonical target facts), never configures `STD_PLATFORM_HOOKS`,
  and holds the native `--import` mappings: the host C library `c` wherever
  `STD_FILE` holds, and `kernel32` on Windows. Every private extern is
  unqualified, so each must be exported by exactly one active provider. The library's image records those lines in
  its own `camp.imports`, so `campc` adds no provider for it; the lines are decided when a program starts.
- `README.md`: this file.

## Use

A module references this library implicitly unless it passes `--nostdlib`; the
CLI loads its compiled image `lib/std/std.wir` from below `CAMP_HOME`, from the
`campc.ini` beside a Debug compiler, or from below the installation root beside the
running executable's `bin` (see the camp-cli README). The compiler never builds it.

## Portable image

`campc build std-lib.campbuild -o std.wir` writes the library as one verified portable `.wir` that names no
target. `tools/build-release.sh` builds it with the new release `campc` and installs it as `lib/std/std.wir`, the only
file of the installed library; a library that does not build stops the install.

## Testing

`campc test std-lib.campbuild` runs the suite
under beta. Beta selects 30 tests: the bootstrap's 32 less its two
layout-only tests (`ioNativeLayoutMatchesSystemHeaders`,
`timeNativeLayoutMatchesSystemHeaders`), which check C layouts and are
bootstrap-only. All 30 pass under beta on Windows, Linux and macOS, with the
bootstrap's results for the same tests, since stage B8N gave the interpreter host
memory, native call stubs and native error translation. The run needs no C
compiler and no C99 frontend.
