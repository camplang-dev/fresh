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

## Not here yet

Tool discovery, process execution, and deployment records are later parts of
the same stage. The profiles do not yet add a runtime search path
for loaders, and a response file quotes only spaces and tabs.
