# B10N. Native Artifacts Through C

Status: sub-segment 3 of 4 of B10 (owner decision, 2026-11-19)  
Depends on: B9 and the B10P package contract and reference/restore path\
Canonical references: compiler Sections 11, 15 and 18, program Sections 11–13
and gates P4.4–P4.6, and Waystone Section 11

## Sub-segment outcome

Waystone publishes native executables, static libraries and shared libraries
by generating C and invoking an installed toolchain. It can also deliver
the same C99 source tree for compilation on a host that lacks Camp. Camp
supplies portable WIR, declaration origins and publication orchestration.
Waystone owns materialization, lowering, code generation, toolchains and
publication. Ordinary interpreted building, running and debugging use WIR
and require no C compiler.

## Owner decisions

The B9 and B10 owner decisions apply. Every ordinary `campc build` emits
portable WIR. Target selection happens in Waystone, and PC-1 to PC-4
remain passing. Generated declarations project natural Camp exports.

**Native output priorities, 2026-11-28**

1. Build portable `.wir`, interpret it and debug it through Waystone without a
   C compiler. The interpreter path already supplies this capability.
2. Publish native artifacts by generating C into a temporary directory and
   compiling it immediately with the selected installed toolchain. This is the
   primary native path. WASM initially uses a C toolchain as well.
3. Deliver the same portable C99 tree so another host can build it without
   an installed Camp binary. This is the new-host bootstrap path.
4. Plan managed CIL or C# output as a future backend.
5. Plan direct assembly for targets where Camp itself is unlikely to run.

**Backend and release decisions, 2026-11-28**

- **D1.** Interpreted compiler builds, runs and tests need no C compiler. The
  native release `campc` uses step 2. A new host gets its first `campc` from
  the C99 tree in step 3.
- **D2.** Both C paths use one generated source base for all eligible targets.
  C compilation selects facts and layout with preprocessor branches. Each
  shared library ships one portable public header. C output goldens use the
  same expected tree across targets.
- **D3.** Portable delivery includes a Makefile and a Windows `build.bat`.
- **D4.** Direct assembly work establishes the backend interface. A working
  exotic-target implementation is deferred.
- **D5.** Build and inspect macOS arm64 artifacts using the Clang driver.
  Running them on arm64 is deferred to tix `12cf`.
- **D6.** A self-contained interpreted executable with appended WIR is deferred.
- **D7.** Managed output gets an interface review and design note.

**Portable C rules, 2026-11-28**

1. The default target set contains catalog targets with a C toolchain profile
   that satisfy every input image's required facts and recorded minimum and
   maximum natural widths. Check both pointer and `nint` widths. The default
   minimum is four bytes, excluding 16-bit targets. An explicitly narrowed
   set is allowed. Diagnose an ineligible requested target before writing C,
   naming both the requirement and image.
2. Resolve build flags once when generating C. Keep target facts symbolic
   through materialization and lowering for the C backend.
3. Emit C99 by default. C89 is a deferred opt-in emitter feature.
4. One self-contained public header per library includes its prelude under
   versioned guards. Headers for two libraries, including different prelude
   versions, can be included in one C project.
5. Use defined C semantics on every compiler. Use unsigned arithmetic for
   wrapping operations, mask shifts to the operand width and use `memcpy`
   for representation changes.
6. Immediate publication explicitly supplies the selected target macro.
   Portable delivery can detect the target from compiler macros, diagnoses
   ambiguous or unsupported selections, and lists override macros in its
   README. A few compile-time checks of the detected target's basic facts,
   such as pointer width, catch incorrect detection.
7. The interpreter binds portable WIR at startup. Generated C binds layout
   and conditions when the C compiler compiles it.

**C output direction, 2026-11-29**

- Waystone semantics are C semantics. The C backend expresses WIR
  directly in C and never uses C as a virtual machine that runs WIR.
  Where Waystone differs from C, Waystone is fixed; generated C does
  not work around the difference.
- Generated C names functions, types, fields and globals from the
  image's Camp metadata, and locals where the image records them.
  Numbered names are only for what the compiler made up.
- Registers are typed C locals, fields are read and written as C
  members, stack locals are C locals and read-only data is
  `static const`.
- Each image is generated separately. A referenced image, the standard
  library included, is linked as a library, with unused code stripped.
- The C compiler owns layout. Generated C has no per-type layout checks.
- D2 stands. Each target condition is defined once and guards whole
  functions or blocks.
- Output size close to the bootstrap's is measured and reported; it is
  not yet a criterion.

## Pipeline

Verify portable WIR and use the AOT publication profile. For C, resolve
build configuration while retaining target conditions and symbolic layout.
For assembly, select and bind one target. Shared lowering works one
function at a time and streams deterministic output. C generation produces
one source tree and public headers. Immediate publication compiles that tree
in temporary storage. Portable delivery includes the same files with build
instructions. Native closure, companions and transactional artifact sinks
apply to both native publication flows as appropriate.

Keep compiler-specific spellings in a common prelude for visibility,
calling conventions, alignment, nonreturning functions, atomics and integer
types. Lower layout to C structs, member access, `sizeof` and `offsetof`.
Emit compiler-specific packing and alignment through the prelude.

## Stage dependencies

All stage commits pass PC-1 to PC-4 and carry their own `Beta-Stage: B10N.n`
trailer. The accepted planning revision enables B10N.3 and B10N.5 without
unfinished implementation prerequisites. Ticket `b73d` precedes B10N.2
and supplies the selected target for immediate publication, interpreter
comparison and assembly. B10N.4 consumes B10N.2 and B10N.3. It can group
files by module until declaration origins are available. B10N.6 needs
B10N.4 and B10N.5. B10N.8 needs B10N.6 and B10N.7.

B10N.7 can develop companion and mismatch checks on fixture libraries.
Its final criteria require B10N.6. B10N.9 can develop its build description,
README and determinism checks on fixtures before B10N.4 supplies real C
trees. The compiler tree is qualified using the self-build from B10N.8.
B10N.10 can develop embedding independently and uses B10N.4's type and
declaration printer. B10N.12 requires all preceding stages to be accepted.

## Deferred work

| Ticket | Deferred scope |
|---|---|
| `0503` | Direct Mach-O, COFF and ELF object writers |
| `b78e` | Managed backend, CIL or C# |
| `3b70` | Direct assembly for one exotic target |
| `a43d` | Direct WASM output |
| `a923` | Opt-in C89 output |
| `ccd9` | Self-contained interpreted executable with appended WIR |
| `12cf` | Run native arm64 artifacts on an arm64 host |
| `eb93` | musl linking and target qualification |

## B10N.1 — Extension-owned AOT contracts

Work:

- Freeze, with extension ownership throughout:
  - the logical AOT request and the plan for a chosen target;
  - the legalization result and relocatable objects;
  - archive, shared-library and executable plans;
  - tool descriptions;
  - diagnostics, progress and cancellation;
  - artifact sinks.
- Activate the AOT contracts behind the `--import`, `--link` and
  `--framework` placeholders:
  - a plain shared-library import applies to dynamic AOT without a
    separately supplied import library;
  - `--link` stays an unnamed raw linker input;
  - interpreter `@import` metadata is ignored.
- Freeze and name the build-operation predicate that can exclude an import
  from AOT. Until then, the placeholder's unnamed status stays.

Tests:

- On macOS: mock and built-in extensions for valid, unsupported, malformed,
  conflicting, cancelled, streaming and deterministic planning cases.

Completion criteria:

- [x] Core WIR and Camp APIs contain no concrete object format, assembler,
  linker, SDK, sysroot or platform-command policy.
- [x] Extensions declare their complete requirements, tools and outputs
  before any write, and unsupported combinations fail with nothing
  published.
- [x] Plans and results are deterministic, bounded and cancellable, and keep
  WIR and source provenance in diagnostics.
- [x] PC-1 to PC-4 (B9, "Portability checks") pass.
- [x] A commit with trailer `Beta-Stage: B10N.1` is reachable from `HEAD`.

Outcome: The accepted B10N.1 commit `6ee79c33` adds the versioned target
planner, bounded artifact plans and transactional streaming. Camp evaluates
`BUILD_AOT` only for native import conditions. On macOS x64 the Waystone AOT and target suites,
focused Camp native-import tests, and PC-1 to PC-4 pass. The built-in
planner covers generated-C planning. Tool descriptions also support C
compiler drivers through B10N.5.

## B10N.2 — Shared native lowering

Work:

- Lower verified WIR to a backend-neutral function representation for blocks,
  typed registers, locals, calls, cleanup, traps, imports and callbacks.
- Remove fixed 256-entry lowering limits. Discard scratch after each function
  and write output in chunks.
- Preserve target conditions and symbolic types, sizes and field offsets
  for C. Resolve them to one target for assembly.
- Review how conditions and layout survive materialization before work that
  depends on that representation.

Tests and completion criteria (macOS):

- [x] Every reachable operation lowers or gets a precise unsupported-target
  diagnostic before publication.
- [x] Both backend views preserve the required condition and layout semantics.
- [x] Output is deterministic. Peak per-function scratch is bounded and
  measured for one large function and many small ones.
- [x] PC-1 to PC-4 pass.
- [x] The `Beta-Stage: B10N.2` commit is reachable.

Outcome: The portable C view in `wstn-aot` lowers, from one flow plan over
the selected eligible targets, typed registers (64-bit slots holding each
value in the canonical form of its register type), integer, floating and
pointer operations, loads and stores through `memcpy`, typed frame locals,
compact and wide field operations, `SWITCH`, `ADDR.FUNC`, direct and indirect
calls, and symbolic sizes, alignments and offsets that the emitted C checks
per target. The selected-target x64 view shares the operand decoding and
plans locals and fields for one target. Every operation outside those
classes, including tail calls (no interpreter handler), reports
`RUNTIME_UNSUPPORTED_INSTRUCTION` at its instruction before any chunk is
published. The classes that need emitted runtime support (traps, last error,
allocator hooks, globals with initializers, lifetimes, atomics, intrinsics and
callbacks) are B10N.4 work, as queue entry Q-08 proposes. Scratch is the
flow table and worklist for the portable view and the label map and local plan
for assembly, each released per function. The probes in `4e9b2b75`, `9dcaa88a`
and the local-plan test measured one large function and 128 small ones. Output
is repeatable. Qualification used the scalar smoke (21 fixtures compiled under
all seven target macros with strict C99 flags and run on macOS x64 against the
interpreter or a model of the specification), 51 AOT tests, PC-1 to PC-4,
validation and a 1,054-input compiler comparison with zero differences.
Divergences found on the way are queue entries Q-09 and Q-10.

## B10N.3 — Declaration origins in WIR

Work:

- Approve the format for an optional, language-neutral `ORIGINS` table
  mapping functions, globals and types to `FILES` records. Support it in the
  Waystone reader, writer, verifier and WIRS. Have Camp record origins.
- Preserve origins in portable packages and all materialization profiles,
  including `AOT_PUBLICATION_V1`. Treat `DEBUG_LINES` separately.

Tests and completion criteria (macOS):

- [x] Every function, global and type has a valid origin or an explicit
  absence. Paths are project- or module-relative.
- [x] Origins survive materialization with debug mappings dropped.
- [x] PC-1 to PC-4 pass.
- [x] The `Beta-Stage: B10N.3` commit is reachable.

Outcome: The accepted B10N.3 commit `faeb1398` (Waystone side `99dd21fb`)
adds the `ORIGINS` table (kind 33, ignorable by older readers) and the
`FILES` table to the emitter, reader, verifier, WIRS and every
materialization profile. Camp records the file and module of each function,
global and struct, with paths relative to the directory of the root build
file, so one project built in two checkouts gives identical bytes. Without a
project directory neither table is written. The format is in
`docs/wir/origins-v1.md`.

## B10N.4 — The C emitter

Work:

- Generate C through B10N.2 for scalar values, memory, aggregates, direct
  and indirect calls, traps, cleanup, errors and `thrown` slots, lifetimes,
  async and iterator state, atomics, native imports and callbacks.
- Emit Waystone runtime support for traps and atomics. Last error is
  preserved by construction, since each native import is a direct call,
  and B10N.6 adds a Windows scenario for it. No allocator hook exists
  until a WIR operation or the B10N.10 embedding API defines one
  (owner, 2026-11-29).
  Generate one C file per declaration origin and a module file for anything
  without an origin. Make sanitized paths and collisions deterministic.
  Emit selected source mappings as `#line` directives.
- Emit a private header per image, using the common prelude, target
  selection and target conditions, each defined once.
  The public-header projection is completed in B10N.10.
- Generate each image as its own tree. A consumer declares what it uses
  from a referenced image through that image's header and calls it by
  name. Name, type and lay out everything as the C output direction says.

Tests and completion criteria (macOS with Clang):

- [x] Compiled C and interpretation agree on results, traps, cleanup counts
  and ABI-visible values across the conformance corpus.
- [x] Repeated generation gives the same bytes on different hosts and for
  every target in the set. Each C golden has one expected tree. This stage
  adds no C golden. The `wstn-aot` determinism tests and a comparison of the
  standard library tree's digest across hosts meet the criterion (owner,
  2026-11-29).
- [x] The same tree compiles warning-free for macOS x64 and arm64, and
  compiles under the explicit macro for every eligible target.
- [x] Generated C follows the C output direction. The stage outcome
  reports, beside the bootstrap's, the generated source and Debug binary
  size of a hello program and the standard library's code size per
  function at `-O0`.
- [x] PC-1 to PC-4 pass.
- [x] The `Beta-Stage: B10N.4` commit is reachable.

Outcome: The `Beta-Stage: B10N.4` commit completes the portable C emitter.
Each image is generated as its own tree, with C names from the image's
metadata, typed locals, C struct members, C stack locals, `alloca` for the
remaining stack storage, read-only data as `static const`, native imports
called by their own names, target conditions defined once and no layout
checks. Atomic intrinsics are functions of the image, and `STACK.MARK` and
`STACK.RESET` are rejected. Images record no local names, so locals keep
numbered names.

On macOS x64, 516 of 528 corpus goldens build. The whole corpus ran at
`e6b32801`; later changes reran the goldens they select and those that then
disagreed. By each golden's last run, 504 pass interpreted and through C. The
other 12 have tickets: `16-2-11`, `17-1-09` and `17-1-25` hold a direct call
with one argument fewer than its callee declares (`1b51`); `17-1-31` reads past
an allocator interface table (`f46a`); and `17-1-40`, `21-1-41`, `22-1-08`,
`22-1-24`, `22-1-25`, `22-1-28`, `22-1-39` and `23-1-16` crash in both lanes
(`3337`). A program's native library defines its externs when it links, as in C,
so the two goldens that declare natives nothing defines link definitions that
abort.

With the emitter of `70e0321f`, the standard library and hello trees (46
files) are byte-identical from macOS, Windows and WSL, build without warnings
with Clang, GCC and MSVC and run, and their image units compile under all seven
target macros. The corpus trees compile strictly for macOS x64 and arm64. The
72 `wstn-aot` tests and PC-1 to PC-4 pass.

Beside the bootstrap at `-O0 -g` on macOS x64, a hello program's own source is
1511 bytes against 535 (9219 against 42954 with the runtime or standard
header), and its binary 66048 bytes against 65896 (stripped 48792 against
41144). The standard library's tree is 2.9 MB against 386 kB, and its machine
code 515 kB against 105 kB, or 733 bytes per function against 155. Reading the
generated C, most of that gap appears to be the register copies around each
operation; this is not measured.

## B10N.5 — C toolchain profiles and the target set

Work:

- Extend the AOT tool descriptions with C compiler drivers and target macro
  and detection descriptions. Support Clang and SDK discovery on macOS,
  MSVC on Windows, GCC on glibc Linux and WASI SDK Clang with `wasm-ld`.
  An LLVM Windows driver or Emscripten may use the same profile interface.
- Plan executables and static and shared libraries. Route `--import`,
  `--link` and `--framework` through the toolchain. Handle Windows DLL
  imports through generated `.def` and import libraries, Windows subsystems,
  and ELF loader-search and deployment metadata. Publish through B10N.1 sinks.
- Compute target eligibility from the images and target catalog.

Tests and completion criteria (macOS, Windows x86/x64 and WSL glibc x86/x64):

- [x] Fixed C fixtures build, link and run in the enabled lanes. On macOS,
  arm64 builds and inspects, and WASI fixtures run under Wasmtime.
- [x] Missing tools and tool failures are diagnosed before publication.
- [x] The target set is derived from image records alone. Ineligible
  explicitly requested targets receive the requirement-and-image diagnostic.
- [x] PC-1 to PC-4 pass.
- [x] The `Beta-Stage: B10N.5` commit is reachable.

Outcome: The accepted B10N.5 commit `1bece95a` completes `wstn-toolchain`:
plans, discovery, running and diagnosis of C builds for Clang on macOS, MSVC,
GCC with glibc and the WASI SDK, the target set computed from image records,
and artifacts streamed to the B10N.1 sinks. Fixtures passed on macOS, Windows
x86 and x64, and WSL glibc x86 and x64.

## B10N.6 — Immediate native publication across all lanes

Work:

- Compile the B10N.4 tree through the B10N.5 profiles with selected target
  macros and flags. Qualify executables, static libraries and shared
  libraries where the lane supports them.
- Compile each referenced image to a library once and link it, stripping
  unused code.
- Report compiler diagnostics against generated code as Waystone defects
  with WIR provenance. Diagnose unsupported WASM capabilities early.
  Qualify WASI materialization, including the portable library's own
  imports, with no bootstrap musl dependency.

Tests and completion criteria (macOS x64, Windows x86/x64, WSL glibc x86/x64
and WASI under Wasmtime on macOS):

- [ ] Each lane compiles the same C bytes generated on macOS. Artifacts
  run and agree with interpretation. macOS arm64 builds and inspects.
- [ ] Driver tests cover dynamic shared-library imports, raw linker inputs
  and macOS frameworks. Windows DLL imports work without a supplied
  import library. A shared library's single header compiles in a consumer.
- [ ] The portable library binds, verifies and materializes for WASI with its
  own imports. Unsupported capabilities and tool failures leave no
  published output. Compiler failures keep WIR provenance.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.6` commit is reachable.

## B10N.7 — Native closure, libraries and companions

Work:

- Compose WIR, native objects and static, shared and system libraries, with
  exports and extension-owned link options. Preserve deterministic closure,
  initialization, symbol resolution and dead stripping.
- Produce each native library with a metadata-only companion WIR and
  manifest that identify the source image, artifact, toolchain and target
  configuration. Carry native ABI metadata and keep portable producer
  metadata intact.

Tests and completion criteria (macOS plus affected native lanes):

- [ ] Diamond and mixed module, project and package graphs publish and run
  with stable initialization order and reachable inputs. Long plans and
  duplicate, missing or incompatible inputs retain provider and consumer
  provenance in diagnostics.
- [ ] The verified companion is portable and exposes the full Camp API,
  documentation and conditions of its source. Corrupt or mismatched
  native objects, companions, manifests or target identities fail before
  linking.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.7` commit is reachable.

## B10N.8 — Camp native publication and native self-build

Work:

- Add Camp service and CLI publication of executables and static and shared
  libraries over portable references, using the accepted package vocabulary,
  Waystone target and extension selection, plans, manifests and artifact sinks.
- Complete captured native callback contexts over the FFI and lambda
  lowering, including ownership and teardown after native return.
- Build the beta compiler to a native `campc` through the immediate
  generated-C path. Qualify it with focused compiler suites.

Tests and completion criteria (one host per enabled lane):

- [ ] API and CLI agree on plans, artifacts and manifests. Clean builds are
  reproducible and failures or cancellation publish no named output.
- [ ] Normal publication invokes the selected C toolchain. A missing
  toolchain names the interpreted workflow as the available alternative.
- [ ] The native self-build completes and passes focused suites.
- [ ] Extern calls with `thrown` slots and native-invoked callbacks over a
  Camp-built shared library deliver errors and run cleanup exactly once in
  interpreted and native execution.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.8` commit is reachable.

## B10N.9 — Portable C99 delivery

Work:

- Deliver the unchanged generated source tree with a Makefile, a Windows
  `build.bat` and a README describing targets and macro overrides. Use only
  project-relative paths.

Tests and completion criteria (macOS, WSL and Windows):

- [ ] A fixture tree and the compiler tree are generated once each and
  compile for their eligible targets. GCC and Clang pass `-std=c99 -pedantic`.
  MSVC compiles the same tree. Executed results agree with interpretation.
- [ ] Generation from different hosts and directories produces identical
  files. The tree builds on a host without a Camp binary.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.9` commit is reachable.

## B10N.10 — Generated C declarations and static embedding

Work:

- Use B10N.4's type and declaration printer to generate headers and
  documentation for natural Camp exports, including handles, values, enums,
  callbacks, allocators, streams and calling layouts.
- Freeze and package the small static Waystone runtime ABI.

Tests and completion criteria (Windows, Linux and macOS):

- [ ] Each library ships one reproducible, self-contained header with the
  same bytes across targets. Two library headers compile in one consumer.
- [ ] C consumers and a standalone runtime embedder pass layout, ownership,
  callbacks, errors, build, run and debug scenarios.
- [ ] API changes produce matching generated declarations and compatibility
  check results.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.10` commit is reachable.

## B10N.11 — Managed and direct-assembly groundwork

Work:

- Review the lowering interface for CIL and C#, covering control flow,
  managed and unmanaged memory, and pointer representation. Write a design
  note.
- Adapt the existing NASM prototype to exercise the assembly backend
  interface over B10N.2 and the one-target binding path.

Tests and completion criteria (macOS):

- [ ] The design note identifies managed backend requirements.
- [ ] The assembly interface is exercised with a selected target and a
  small fixture. No additional exotic-target implementation is required.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.11` commit is reachable.

## B10N.12 — Gate

Tests and completion criteria:

- [ ] Prior stages are accepted. The gate includes a debt and refactoring
  review and all accepted gate-scoped fixes.
- [ ] macOS x64, Windows x86/x64, WSL glibc x86/x64 and WASI pass applicable
  interpreter comparisons, companion checks and atomic publication tests.
  macOS arm64 builds and inspects.
- [ ] Immediate publication and portable delivery use the same generated
  tree, with reproducible artifacts and toolchain and target provenance.
- [ ] Ordinary `campc build` still emits portable WIR. Interpreted build,
  run, test and debug remain available without a C compiler.
- [ ] PC-1 to PC-4 pass.
- [ ] The `Beta-Stage: B10N.12` commit is reachable.
