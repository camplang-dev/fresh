# Waystone Agent Guide

This file records project guidance that future LLM agents need in order to work
on Waystone with little additional context. Keep it free of machine-identifying
details such as personal absolute paths, hostnames, account names, and local-only
tool quirks. Put those in `local/`, which is ignored by git. Use ignored
`tmp/` for scratch files, smoke-test inputs, temporary `.wir` output, and other
throwaway artifacts.

## Project Identity

Waystone is an independent Camp project, not part of the Camp compiler repo. It
is intended to become a binary IR, assembler/disassembler, runtime host, and AOT
target for C-like programs. The current strategic path is:

- Build stable, reliable C99-to-WIR capability first.
- Use WIR to harden C compatibility with real C library slices.
- Keep the Camp compiler away from a direct WIR dependency until Waystone is
  mature and public.
- Do not build a direct Camp-to-WIR backend in the current Waystone roadmap.
  It belongs to later self-compiling-Camp work, not to the active C99,
  interpreter, or packaging plans.
  Earlier Camp targeting should happen indirectly by producing C99 that can be
  compiled to WIR.
- The long-term bootstrap goal is that Camp/WIR tooling can build Camp and
  Waystone without requiring an external C compiler. Do not model callback or
  export bridges as source-level naked Camp functions. Model them as WIR ABI
  bridge descriptors that interpreters can satisfy with prebuilt/generated
  helper stubs and AOT backends can lower directly to native code.
- Segment 5's generated-C package path is a bootstrap convenience, not the
  final package architecture. Segment 6 is planned to remove the C compiler from
  normal executable/shared-library packaging by adding generated assembly stubs,
  direct object-file emission, statically linkable interpreter runtime
  artifacts, and first-class Linux x86/x64, macOS x64/arm64, and Windows x86/x64
  package support. Static interpreter linking is the primary path; shared
  runtime linking is possible for embedders and diagnostics but should not drive
  the default architecture. The eventual no-assembler/no-linker self-contained
  package writer remains a later bootstrap-era goal.
- Segment 6 also owns binary GitHub releases for all six first-class platforms.
  Release archives should contain Waystone binaries, C headers, and required
  runtime/package artifacts only; users should not need Camp, `campc`, or a C
  compiler to install and use Waystone. README one-line installers should fetch
  GitHub Release archives, verify checksums, install the layout, and leave only
  assembler/linker requirements for native package production.

Always consult the current segment plan in `docs/` before starting work. Segment
plans are living documents while active. Once a segment is completed and the
project moves on, the previous segment plan is frozen for historical purposes.

## Current Direction

Segments 1 through 4 are complete. Segment 5 is the active planning direction:
finish enough C99, interpreter, diagnostics, and shared-library packaging to
compile and run real portable C libraries such as zlib and libpng. AOT
compilation is not a goal for Segment 5. Segment 6 has been drafted as the next
packaging architecture segment: no-C-compiler native packaging, static
interpreter linking, and Linux x86/x64, macOS x64/arm64, and Windows x86/x64 as
first-class targets. Windows x86/x64 belongs near the beginning, not as a late
port. Segment 6 also includes release-build/release-publish workflows,
installers, release notes, checksums, and archive smoke tests. macOS arm64 and
Linux x86 are not assumed to be locally testable; GitHub Actions must cover
them during the release cycle.

Waystone should be shaped as an underlying engine for Camp as much as a
standalone tool. The likely future Camp compiler shape is that the Waystone
interpreter is statically linked into `campc`; `campc run` can run/debug `.wir`
directly, perhaps compile and run through in-memory WIR, and may produce
standalone executables/shared libraries without exposing Waystone as a concept
casual Camp users need to understand.

The intended import model remains simple for WIRS/C authors: declare the
logical library, entry point, calling convention, and signature, then call the
function as an ordinary function. Runtime, package, and later AOT layers own
platform-specific loading, thunking, relocation, and linker details.

For native callbacks into interpreted WIR, the current direction is a build-time
fixed thunk catalog for generic interpreter artifacts and artifact-specific
generated stubs for packaged interpreter outputs. In the eventual
self-hosted/no-C-compiler world, these stubs are emitted by Waystone AOT from
ABI bridge descriptors rather than compiled from C helper sources.

## Repository Layout

- `docs/` contains the draft specification, public API notes, binary format
  notes, and segment plans.
- `src/waystone-core` contains shared binary constants, IDs, diagnostics,
  opcodes, and low-level record definitions.
- `src/waystone-read` reads immutable in-memory `.wir` bytes.
- `src/waystone-write` writes low-level `.wir` images.
- `src/waystone-verify` performs structural validation.
- `src/waystone-wirs` assembles/disassembles the current `.wirs` subset.
- `src/waystone-emit` provides the higher-level emitter.
- `src/waystone-bind` binds target-dependent facts into a mutable bound module.
- `src/waystone-target-flat64` defines the first flat 64-bit target.
- `src/waystone-runtime` interprets bound WIR.
- `src/waystone-c99` contains the early custom C99 frontend/producer.
- `src/waystone-cli` contains the CLI library surface.
- `src/waystone` contains the current `waystone` executable wrapper.
- `src/waystone-c99-cli` contains the `waystone-c99` executable wrapper.
- `src/waystone-aot` contains the prototype AOT/native C emitter library.
- `src/waystone-aot-cli` contains the `waystone-aot` executable wrapper.
- `src/waystone-lib` builds the non-C99 shared library artifact named
  `waystone`.
- `tools/build-deliverables.sh` builds Stage 12 deliverables into ignored
  repository `bin/` and moves stale ignored artifacts under `tmp/`.

Tests live with their package, usually under `src/<package>/tests`. Top-level
integration tests should stay minimal and cross-layer. If Camp's test runner
cannot support a needed golden/integration workflow, improve or extend the
general runner rather than building a Waystone-only test process.

## Camp Tooling

Use the current development Camp compiler from the sibling `dev` checkout:

```sh
../dev/bin/campc test src/waystone-core/waystone-core.campbuild
```

Run targeted package tests while iterating, then finish meaningful stages with a
full package suite. A practical full suite command is:

```sh
for build in \
  src/waystone-core/waystone-core.campbuild \
  src/waystone-read/waystone-read.campbuild \
  src/waystone-write/waystone-write.campbuild \
  src/waystone-verify/waystone-verify.campbuild \
  src/waystone-wirs/waystone-wirs.campbuild \
  src/waystone-emit/waystone-emit.campbuild \
  src/waystone-bind/waystone-bind.campbuild \
  src/waystone-target-flat64/waystone-target-flat64.campbuild \
  src/waystone-runtime/waystone-runtime.campbuild \
  src/waystone-c99/waystone-c99.campbuild \
  src/waystone-cli/waystone-cli.campbuild \
  src/waystone-aot/waystone-aot.campbuild \
  src/waystone/waystone.campbuild \
  src/waystone-c99-cli/waystone-c99-cli.campbuild \
  src/waystone-aot-cli/waystone-aot-cli.campbuild \
  src/waystone-lib/waystone-lib.campbuild
do
  ../dev/bin/campc test "$build" || exit 1
done
```

Use `tools/build-deliverables.sh` to produce the current runnable artifacts.
It creates target-specific artifact directories plus convenience links such as
`bin/waystone`, `bin/waystone-c99`, `bin/waystone-aot`, and the target shared
library link.

Use `campc cover` when coverage work is requested. Test artifacts use `_TEST`
outputs and coverage artifacts use `_COVER` outputs by compiler design.

Consult `../dev/docs/camp-llm-coding-guide.md` and the relevant language or
semantics docs before using unfamiliar Camp features. If examples of idiomatic
working Camp code are needed, inspect `../pkg.camplang.org/ext-*`. For package
dependency examples, inspect:

- `../playground/projects/jsonview`
- `../playground/projects/askmeansi`
- `../playground/win32-forms-sample`

## Camp API And Style Decisions

- All Waystone packages use namespace `Wstn`. Do not create separate namespaces
  per package, because the namespace is a hard prefix on exported native symbols.
- Package directories use names such as `waystone-core` on disk.
- Name public types and methods with the eventual public symbol in mind. Public
  symbols should be boring, obvious, and pleasant across the C ABI.
- Use `public` only for declarations needed downstream.
- Use `internal` only for declarations truly shared across files in a package.
- Use no visibility modifier for file-private declarations.
- Do not hand-write C-style header files. Group code naturally and let Camp
  visibility generate the public interface.
- Camp structs expose their fields. This is normal and expected. If layout must
  be hidden, use a class rather than accessor-heavy structs.
- Do not add `getValue`/`setValue`-style methods unless property accessor syntax
  is intended.
- Prefer standard library helpers for trimming, equality, copying, parsing, and
  other ordinary operations. Do not reimplement helpers unless the local code
  needs different semantics.

## CLI State

The current CLI has two layers: `src/waystone-cli` is the callable library
surface used by tests and embedding code, and `src/waystone` builds the
`waystone` executable into the ignored repository `bin/` directory. Current
public names are:

- `WirCliCommand`
- `WirCliOptions`
- `WirCliResult`
- `parseWirCliArgs`
- `disposeWirCliOptions`
- `runWirCliArgs`
- `runWirCliArgsWithHost`

The current command shape is:

```text
waystone run [--entry FUNCTION] file
waystone verify file
waystone assemble -o FILE file
waystone disassemble -o FILE file
waystone package-exe -o FILE file
waystone package-lib -o FILE file
waystone-c99 compile -o FILE file
waystone-aot emit-c -o FILE file
waystone-aot emit-asm -o FILE file
```

When `--entry` is omitted, the CLI resolves a function named `main`; if no such
function can be found, it falls back to function id 1. This matters because
imported functions can occupy lower function ids than `main`.

The executable currently has a deliberately tiny dynamic native resolver for
logical library `"c"` and raw scalar `cdecl` imports with up to eight
integer/pointer-class parameters. This is enough for Stage 9 smoke tests such as
`c.getpid()` and `c.labs(c_long)` while keeping general ABI thunking out of the
CLI wrapper. Import remapping flags, broader dynamic loading policy, typed
callsite metadata, variadic imports, and native callback thunks remain Segment 3
work.

`waystone-c99` is a thin executable over `compileC99ToWir`. It uses a fixed
Stage 12 command shape, not the shared `waystone-cli` parser. `waystone-aot`
is a thin executable over `compileWirToNativeC` and `compileWirToX64Assembly`.
It emits deterministic C source with `emit-c` and NASM-style x64 assembly with
`emit-asm` for the prototype AOT subset. Both wrappers treat
`main(string[] args)` as including the program name and return exit code 2 for
malformed arguments.

`src/waystone-pack` owns packaging semantics. The current `waystone package-exe`
and `waystone package-lib` commands emit generated C stub source that embeds the
WIR image and a compact interpreter runtime, plus manifest/header sidecars. The
helper `tools/package-native.sh`, symlinked by `tools/build-deliverables.sh` as
`bin/waystone-package-native`, compiles those generated sources through `CC` or
`cc`. Treat this as a Segment 5 bootstrap path. Segment 6 should make normal
package production use assembly/object stubs and statically linked interpreter
runtime ABI entry points instead of requiring a C compiler. Shared runtime
linking should remain possible but secondary.

The default interpreter callback catalog is `cdecl`, up to eight
integer/pointer-class parameters, integer/pointer returns, no floats, and no
aggregates. `waystone run` validates exported callback shapes against that
catalog before execution.

`WirRuntimeModule` is the persistent runtime API. Prefer it for new runtime,
debugger, profiling, package, and replacement work. It owns bound metadata,
global/rodata/object state, cached function/callsite/switch/debug-line tables,
debug stop state, stack-frame inspection state, selected checked runtime flags,
and profile counters. The older `runWirImage` helpers remain valid convenience
APIs for one-shot execution.

## Compiler Bug Protocol

If you suspect a Camp compiler bug:

1. First verify intended behavior by reading `../dev/docs`, especially semantics
   docs and the LLM coding guide.
2. Create a minimal repro that does not depend on Waystone.
3. Describe the bug in general Camp terms in `../dev/tests/OutstandingBugs.md`.
4. Do not include personal absolute paths, host-specific details, or references
   to Waystone in compiler bug reports.
5. Work around the issue in Waystone only if needed.
6. Document any workaround in the Waystone source near the workaround, in the
   active segment plan, and in `OutstandingBugs.md`.
7. Try to remove workarounds before signing off a segment.

Compiler diagnostic misunderstandings should be corrected rather than logged as
compiler bugs. For example, unnamed `thrown` parameters have the implicit surface
name `error`; a local named `error` in that scope should be rejected because it
would shadow the thrown parameter.

## Documentation And Planning Discipline

Before beginning a stage, confirm that every numbered design decision in the
stage plan has been answered. When decisions are open, ask numbered questions
and include a best guess for each answer.

Public API surfaces and command-line APIs must be discussed before
implementation. Scope and direction should also be discussed before large
modules are started.

As stages are completed:

- Check off completed criteria inside the stage.
- Update the segment-level checklist.
- Record outstanding compiler bugs or deliberate deferrals in the active segment
  plan.
- Make regular commits after coherent increments pass relevant tests.

When the human gives durable general instructions, record them in one of:

- `AGENTS.md` for repo-wide guidance that is safe to track;
- `local/` for machine-specific or private guidance;
- `tmp/` for ignored scratch files and temporary generated artifacts;
- the active segment plan for stage-specific decisions and completion state.

## Privacy And Local Files

Tracked documentation and source must not contain machine-identifying details.
Before committing docs or bug reports, scan for personal absolute paths and
replace them with relative paths or generalized descriptions.

Use `local/` for private notes such as local checkout paths, local environment
setup, shell aliases, or machine-specific troubleshooting. Use `tmp/` for
scratch inputs and generated outputs. Files under `local/` and `tmp/` must
remain untracked.
