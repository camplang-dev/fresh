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
  in `.lib` is an explicit import library and is linked as given.
- A link or archive line longer than a profile's limit moves its arguments into
  a response file, planned as a `WRITE_FILE` command that runs first.
- A request a profile cannot serve fails at planning, before any command is
  returned: an architecture the profile does not build, a missing tool or SDK,
  a framework off macOS, a shared library for WASI, duplicate object names, an
  input path that holds a quote or a line break.

Object files take the stem of their source and live in the request's work
directory, so two sources with one stem are a conflict. Paths in a request use
`/`.

## The target set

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
  linking; macOS archives with `libtool`; WASI uses the SDK's own `clang`,
  `wasm-ld` and `llvm-ar`, never a `wasm-ld` found on the path; the macOS SDK is
  a named root, then `xcrun`, then the developer-tools directory.
- `executeToolchainPlan` writes a plan's generated files, runs its commands in
  order through `runToolchainProcess` (no shell; output goes to
  `<work>/log-<n>.txt`), and stops at the first failure.
- A shared-library input is found beside the artifact that uses it: the plan
  adds `-Wl,-rpath,@loader_path` on macOS and `-Wl,-rpath,$ORIGIN` on glibc.
  Deployment copies each shared input next to the artifact.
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

## Lanes

The module's tests run on macOS, Windows (MSVC, x86 and x64) and glibc Linux
(x86 and x64). The fixture tests build fixed C sources and run the results:
executables, static and shared libraries, a DLL imported through a generated
import library, an arm64 build that is inspected, and a WASI program under
Wasmtime. A lane picks the 32-bit machine with `WSTN_FIXTURE_ARCH=x86`. A
response file quotes only spaces and tabs.

`wstn-aot` carries the one file that publishes built files through the B10N.1
sinks (`produceToolchainArtifact`); this module never references `wstn-aot`.
