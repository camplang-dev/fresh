# wstn-toolchain

`wstn-toolchain` plans how an installed C toolchain turns generated C into
executables, static libraries and shared libraries. It is Waystone's side of
native delivery through C: the C emitter writes one source tree, and this
module says which commands compile and link that tree for one target. It
depends only on `wstn-core` and `wstn-target`, and no `wstn-*` module in it
references a `camp-*` one.

## What it does

- `planToolchain` turns a `ToolchainRequest` (profile, architecture, artifact
  kind, C sources, inputs, discovered tools) into a `ToolchainPlan`: an ordered
  list of commands, each a list of program arguments. Planning runs no tool and
  writes no file. The same request always gives the same plan.
- Profiles: Clang on macOS (x64 and arm64), MSVC (x86 and x64), GCC with glibc
  (x86 and x64), and WASI SDK Clang with `wasm-ld`.
- A shared-library input becomes a link input by path. A DLL input on MSVC
  needs no user-supplied import library: the plan writes a module-definition
  file from the program's imported symbols and runs `lib` on it. A name ending
  in `.lib` is an explicit import library and is linked directly. Generated names start with `wstn-import-`, so a
  partial import library cannot hide an SDK library such as `kernel32.lib`. On x86, `ToolchainImport.abi` carries
  stdcall parameter sizes; generated definitions map the decorated COFF symbol to the actual DLL export with
  `EXPORTAS`. The import-library commands precede C compilation. Plain logical names on GCC/Clang become `-lNAME`.
- `ToolchainLibrary` checks Windows export names before generating an import library. It maps the selected-bitness
  image as a resource, without running `DllMain`, and releases the mapping with the object. POSIX builds pass
  libraries to the linker without loading them; missing libraries or symbols produce the toolchain's link diagnostic.
- A link or archive line longer than a profile's limit moves its arguments into
  a response file, planned as a `WRITE_FILE` command that runs first.
- `generateToolchainDelivery` writes a Makefile, `build.bat` and a README for a
  portable C tree. A delivered executable or shared library can list separate
  static provider trees in link order. Each provider has its own build files,
  either a copy inside the tree or its own tree beside it, named with `../`.
  The root build compiles those providers and links their archives. A tree built
  as a provider builds no providers of its own (`WSTN_NO_PROVIDERS`): the tree
  that builds it builds them all, once each.
- A request a profile cannot serve fails at planning, before any command is
  returned: an architecture the profile does not build, a missing tool or SDK,
  a framework off macOS, a shared library for WASI, an input path that holds a
  quote or a line break.

Object files take the stem of their source and live in the request's work
directory. When two sources share a stem, ignoring case, every object name
starts with its source's position (`0_main.o`). Paths in a request use `/`.
MSVC paths that start with `/` are written with backslashes in the plan.
Raw linker switches such as `/MAP` keep their spelling. Use `\name` or add
an extension when naming a raw input at the drive root with no directory part.

## The target set

`toolchainProfileForTarget` resolves a built-in catalog target's C profile and architecture without discovering tools.
Each catalog platform has one C compiler in the shipped table, and its native target name spells the compiler
(`clang-macos-x64`, `gcc-linux-x64`, `msvc-windows-x64`; `wasm32-wasi`). `resolveToolchainCompilerTargetName` reads such a name into the
platform and the compiler word, and `getToolchainCompilerTargetName` writes it. The platform's own compiler is the default row; a
test can add a second one with `registerToolchainFixtureCompiler(platform, word, pathPrefix)`: it has the platform's profile and
machine, and its tools are searched for in `pathPrefix` before the program search path. The shipped table never holds one.
`computeToolchainTargetSet` lists the catalog targets a build can produce C
for. A target is eligible when it has a toolchain profile (macOS x64 and arm64,
Windows x86 and x64, glibc Linux x86 and x64, WASI), its native build is
available, and every input image binds under the target's data layout and
facts: module requirements hold and the recorded natural-width constraints pass.
The answer comes from the images and the catalog alone. A target that is not
eligible keeps its reason, the first failing image and the requirement or
constraint record. A request may name a narrower set; naming a target the catalog
lacks, or one that is not eligible, fails the request with that target's row
before any C is written.

## Running a plan

- `discoverToolchainTools` finds the compiler, linker, archiver and SDK for a
  profile from a `ToolchainSearch` (`readToolchainHostSearch` fills one from
  `PATH`, `SDKROOT` and `WASI_SDK_PATH`). Clang and GCC drive both compiling and
  linking; macOS archives with `libtool -static -D` and the others with `ar rcsD`, so an archive of the same objects is the same file whenever it is built; WASI uses the SDK's own `clang`,
  `wasm-ld` and `llvm-ar`, never a `wasm-ld` found on the path; the macOS SDK is
  a named root, then `xcrun`, then the developer-tools directory.
- `queryToolchainCompilerIdentity` runs the discovered compiler's version query
  in its captured environment and returns a bounded one-line profile/version
  identity for native publication and reuse. The caller supplies the probe log;
  the query compiles no source.
- `executeToolchainPlan` writes a plan's generated files, runs its commands in
  order through `runToolchainProcess` (no shell; output goes to
  `<work>/log-<n>.txt`), and stops at the first failure.
- `executeCheckedToolchainPlan` also calls the supplied validation callback
  immediately before each link or archive command, after preceding compilation
  and response-file writes. Refusal returns `INPUT_REFUSED` without starting
  that child. `executeDiscoveredToolchainPlan` keeps the same execution path
  without a callback.
- On Windows, `getToolchainNativeHostTargetName` chooses the native default
  from `VSCMD_ARG_TGT_ARCH`, then `Platform` when the first is blank, then OS
  bitness. Trimmed, case-insensitive `x64`/`amd64` and `x86`/`win32` aliases,
  including `_amd64` and `_x86` suffixes, are accepted. An unknown nonblank
  first variable prevents fallback to `Platform`. This selection does not
  change the interpreter's physical-host ABI.
- A native MSVC build sets `ToolchainSearch.architecture`. Matching tools on
  `PATH` are reused; otherwise discovery locates `vcvarsall.bat` through
  `WSTN_VCVARSALL`, `WSTN_VSINSTALLDIR`, `vswhere` (optionally `WSTN_VSWHERE`),
  then known Visual Studio installation roots. Invalid explicit setup/root
  overrides fail. Discovery captures the requested x86/x64 environment and
  verifies its `VSCMD_ARG_TGT_ARCH` before compiling. A missing or mismatched
  setup produces diagnostic 1014 with the required architecture and remedy.
  `executeDiscoveredToolchainPlan` applies that environment only to child
  tools. It never changes the parent environment or serializes it into a
  portable plan, manifest, or log. Leaving `architecture` as `NONE` preserves
  caller-supplied direct tool discovery and inherited-environment execution.
  An optional `ToolchainSearch.observeMsvcSetup` callback runs immediately before an actual setup invocation,
  including one that fails. A matching inherited environment and a restored selection do not call it. The callback
  and its context are borrowed only during discovery and are never saved in the discovery record.
- Callers can save discovery in their project's build output with `saveToolchainDiscovery` and restore it with
  `restoreToolchainDiscovery`. A record keeps search inputs, tool paths/sizes, the banner and the captured child
  environment. MSVC also checks its selected installation/toolset and the contents of
  `Microsoft.VCToolsVersion.default.txt`; modification times are not used. Restoration returns a candidate:
  the caller must query the compiler in that environment and compare the saved banner. Missing, old, incomplete
  or changed records miss. This local record is separate from portable plans and published artifacts.
- A shared-library input is found beside the artifact that uses it: the plan
  adds `-Wl,-rpath,@loader_path` on macOS and `-Wl,-rpath,$ORIGIN` on glibc.
  Deployment copies each shared input next to the artifact. A verified native
  provider passed as a raw linker input selects the same policy through
  `ToolchainRequest.siblingRuntimeLibraries`.
  This shared-runtime copying and search-path policy is temporary until after the B10N gate.
- `privateStaticDependencies` keeps absorbed static implementations inside a
  shared library: hidden compilation visibility plus `--exclude-libs,ALL` on
  glibc, or `-load_hidden` for raw archives on macOS. For MSVC,
  `preparePrivateToolchainArchives` owns derived archive paths under the work
  directory. It blanks only COFF `/EXPORT:` directives, preserving object and
  archive offsets, indexes and unrelated directives. Original archives stay
  unchanged; `validate` rechecks the derived files before linking. Unsupported
  or malformed object formats refuse preparation.
- `streamToolchainFile` streams a built artifact in chunks of at most 65,536
  bytes to a writer shaped like the B10N.1 chunk writer.
- `describeToolchain...Failure` words a missing tool or SDK (1002, 1003), a
  refused build (1004), a failed tool (1005), a tool that did not start (1006)
  and work-file failures (1007), an unreadable built artifact (1008), a
  requested target the target set refuses (1009, naming the target, the image
  and the requirement or constraint it broke) and an unknown target (1010) as
  target AOT diagnostics, before anything is published.

Target macros and detection conditions (`describeToolchainTargetMacro`) live
here, not in the target catalog.
The current `__WSTN_TARGET_*` macros are temporary until after the B10N gate.

A C tree's fact macros are named `<MODULE>_<FACT>`: the module's name in
capitals with every other character as an underscore, then the fact's name, for
example `APP_OS_WINDOWS`. The entry module is named by the build's output name.
A tree's `Makefile` and `build.bat` write them, with the target macro, to
`build/settings.h`.

## Compiler messages

`parseToolchainCompilerLine` and `nextToolchainCompilerMessage` read a tool log
into file, line, severity and text, for Clang, GCC and MSVC. The file and line
are the ones the compiler reported, so a `#line` directive in generated C
decides them, and a caller can map them back to where the code came from. Lines
without a file, a line and a severity, such as linker reports, are not messages.

## Qualifying a C tree

`qualifyToolchainTree` builds one C tree for each target the running host
qualifies, runs what the host can run, and compares each program's exit status
and standard output with an expected-results record. It reads data only: it
generates no C and interprets no WIR.

It takes:

- the tree's directory, with its `tree.manifest`;
- the record's text;
- the eligible target set, as catalog names (a target the set lacks is
  `NOT_ELIGIBLE` and is not built);
- the host's targets (`listToolchainHostTargets`), a work directory and a tool
  search.

macOS qualifies `macos-x64`, `macos-arm64` (built and inspected with `lipo` on a
host that cannot run it) and `wasi` (run under Wasmtime). Windows and glibc
qualify one machine per run, x64 or x86. Each target is built with its selection
macro, the tree as the include directory, and its outputs under
`<work>/<target>/`. A library artifact is then linked into the record's consumer
source, which is what runs; WASI builds no shared library (`NOT_SUPPORTED`).

The result holds one row per host target, and `<work>/qualification.txt` repeats
it with the compiler's messages after a failed build. The status is `OK` only
when no target failed and at least one was built. A failed build leaves no
artifact, including one an earlier run left there. A program that does not end
is not stopped.

### The tree manifest

`createToolchainTreeBuilder`, `appendToolchainTreeFile` (in chunks, as an
emitter writes) and `finishToolchainTree` write a tree:

```
wstn-tree 1
<SHA-256 of the file> <length> <path>
```

One line per file, ordered by the bytes of the path. Paths are relative, use
`/`, and have no `.` or `..` segment. The tree's digest is the SHA-256 of the
manifest. Qualification checks it, and every file against it, before it builds.

### The record

A record is lines that end in `\n`. Blank lines and lines that start with `#`
are ignored.

```
wstn-qualification 1
tree <digest of the tree's manifest>
artifact executable | static-library | shared-library
source <path in the tree>             one or more, in link order
consumer <path in the tree>           libraries only: the source that uses it
import <symbol>                       shared libraries: what the consumer calls
target <catalog name>                 the eligible set, for a lane to pass on
trap-status <1-255>                   the exit status the tree's runtime ends with on a trap
exit <0-255>  | trap                  how the program is expected to end
stdout <length>                       last: the next <length> bytes are the expected output
```

The output is compared byte for byte, so a Windows program must write its
standard output in binary mode. Standard error is kept in the work directory and
not compared. A program stopped by a signal never agrees with a record.

## Lanes

Every lane builds the same bytes. The trees are written on macOS, packed, copied
to the other hosts and qualified there without being generated again. The
scripts are in `lanes/`:

```
lanes/export-fixtures.sh <campc> trees.tar     macOS: the fixture trees
lanes/pack.sh <directory of trees> trees.tar   macOS: any other trees
lanes/qualify.sh <campc> trees.tar <work>      macOS and glibc
lanes\qualify.cmd <campc> trees.tar <work>     Windows, in a developer prompt
```

The qualify scripts run the module's `theLaneTreeAgreesWithItsRecord` test once
per tree and print each report. `WSTN_FIXTURE_ARCH=x86` picks the 32-bit machine
on Windows and glibc.

The module's tests run on macOS, Windows (MSVC, x86 and x64) and glibc Linux
(x86 and x64). The fixture tests build fixed C sources and run the results:
executables, static and shared libraries, a library whose one header its
consumer compiles, a DLL imported through a generated import library, a macOS
framework, an arm64 build that is inspected, and a WASI program under Wasmtime.
A response file quotes only spaces and tabs.

The tests of `wstn-aot` that build for the host run on x64 Windows; under an x86 developer prompt they would build for
`windows-x64` with 32-bit libraries. One of them writes a path longer than 260 characters below the working directory,
so a Windows checkout is run through a short drive root (`subst`).

A delivery tree written by `campc build --target c99` is qualified the same way as the fixture trees: copied from macOS,
checked against `tree.manifest`, built with its own `Makefile` or `build.bat`, run, and compared with interpretation. A
program that prints the size of a structure with an 8-byte member differs on 32-bit glibc, whose i386 alignment is 4,
because the emitted C takes the layout of the C compiler; its expectation is per target family.

`wstn-aot` carries the one file that publishes built files through the B10N.1
sinks (`produceToolchainArtifact`); this module never references `wstn-aot`.
