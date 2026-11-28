# B10N. Native Artifacts

Status: sub-segment 3 of 4 of B10 (owner decision, 2026-11-19)  
Depends on: B9; the package path of B10N.7, and B10N.9, depend on
B10P (owner decision, 2026-11-25)\
Canonical references: compiler Sections 11, 15 and 18; program Sections 11–13
and gates P4.4–P4.6; Waystone Section 11

## Sub-segment outcome

Camp produces native executables, static libraries and shared libraries
without a C compiler. Waystone extensions own every target-specific step. The
inputs come from three places:

- **Portable WIR** from `campc build`, materialized for the chosen native
  target.
- **Generated C declarations** describe natural Camp exports.
- **A small static Waystone runtime** embeds in foreign hosts.

## Owner decisions

The B9 and B10 owner decisions apply. In particular:

- **Materialization picks the target, not the build.** Native publication
  takes portable `.wir` and materializes it for the requested native target;
  that is where a target is chosen. `campc build` output stays portable, and
  this sub-segment never adds a target-specific build mode.
- **Platform tests are named per stage.** This is the one sub-segment whose
  tests are platform-specific. Each stage names the hosts and lanes it
  tests. Platform-independent parts run on macOS.
- **Mach-O first.** The owner works on macOS.
- **Apple Silicon deferred.** B10N.3 delivers Mach-O x64. Tix `12cf`
  tracks arm64 objects, linking, inspection, and native execution when an
  Apple Silicon host is available. B10N.11 gates on macOS x64.
- **musl deferred.** B10N.5 delivers glibc ELF x86 and x64. B10N.6
  qualifies WASI materialization. Tix `eb93` tracks musl linking and target
  qualification. B10N.11 gates on the glibc Linux lanes.

## B10N.1 — Extension-owned AOT contracts (old B10.7)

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

Outcome: The B10N.1 commit adds the versioned target planner, bounded artifact
plans and transactional streaming. Camp evaluates `BUILD_AOT` only for
native import conditions. On macOS x64 the Waystone AOT and target suites,
focused Camp native-import tests, and PC-1 to PC-4 pass. The built-in
planner covers explicit generated-C planning. The adapter's selected-fact
wiring remains tracked by tix `b73d`.

## B10N.2 — Shared native lowering and legalization (old B10.8)

Work:

- Lower verified, materialized WIR to a compact target-neutral native
  function representation. Then apply the extension's ABI and instruction
  legalization, calls, frames, unwind and cleanup, constants, relocations and
  debug records.
- Keep per-function memory bounded and discardable.

Tests:

- On macOS, run every supported operation family both interpreted and
  native, including errors, lifetimes, callbacks, async and iterator state,
  and allocation failure.

Completion criteria:

- [ ] Every reachable verified WIR operation is lowered, or gets a precise
  unsupported-target diagnostic before publication.
- [ ] Interpreted and native results, traps, cleanup, imports and
  ABI-visible values agree for the complete legalization corpus.
- [ ] Function-at-a-time peak memory and deterministic output meet their
  bounds, whatever the size of the whole program.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.2` is reachable from `HEAD`.

## B10N.3 — Mach-O x64 objects and macOS linking (old B10.11)

Work:

- Implement extension-owned x64 Mach-O:
  - sections, symbols, relocations and visibility;
  - dead stripping, and unwind and debug data as selected;
  - SDK and tool discovery;
  - deterministic executable, static and shared link plans.
- Complete macOS dynamic-library `--import`, raw `--link` and `--framework`
  behavior. Framework providers take part in interpreted symbol resolution
  and in native framework link and deployment planning.

Tests:

- On macOS x64, inspect, link and run artifacts with FFI,
  callbacks, initialization, failures and architecture mismatches.

Completion criteria:

- [ ] Objects pass independent Mach-O inspection and the declared Apple
  toolchain validation on x64. Tix `12cf` tracks arm64 qualification.
- [ ] Executable, static and shared results match the interpreter, with
  exact symbol, relocation, initialization and supported unwind behavior.
- [ ] Selected dylib and framework fixtures bind both interpreted and AOT,
  and framework lookup, link identity and deployment are deterministic.
- [ ] SDK, tool and architecture failures occur before publication, with
  complete provenance.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.3` is reachable from `HEAD`.

## B10N.4 — COFF objects and Windows linking (old B10.9)

Work:

- Implement extension-owned x86 and x64 COFF:
  - sections, symbols, relocations, imports and exports;
  - COMDAT and dead-strip behavior, and unwind and debug data as selected;
  - response files and MSVC/LLVM-compatible tool planning;
  - subsystem handling.
- Complete Windows AOT behavior for `--import` and `--link`:
  - a selected DLL import generates the required COFF import artifact or
    typed loader bridge, and a deployment record, without requiring the user
    to provide an import `.lib`;
  - each `--link` value is passed as an unnamed raw linker input.

Tests:

- On Windows x86 and x64: inspect, link and run console and GUI executables,
  static and shared libraries, long commands, callbacks, FFI,
  duplicate and missing symbols, and unwind fixtures.

Completion criteria:

- [ ] Produced objects pass independent inspection and the selected linker
  and toolchain validation on Windows x86 and x64.
- [ ] Executable, static and shared artifacts run and call correctly, with
  exact import, export, relocation, initialization and supported unwind
  behavior.
- [ ] A DLL-only `--import` fixture builds and runs without a user-supplied
  import library, and an explicit raw `.lib` fixture links through `--link`.
- [ ] Failures and cancellation are diagnostic, deterministic and atomic.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.4` is reachable from `HEAD`.

## B10N.5 — ELF32/ELF64 objects and Linux linking (old B10.10)

Work:

- Implement extension-owned x86 and x64 ELF:
  - sections, symbols, relocations, PIC and visibility;
  - dynamic and static linking with glibc;
  - dead stripping, and unwind and debug data as selected;
  - deterministic tool plans.
- Complete Linux AOT behavior for selected shared-library `--import` values
  and raw `--link` inputs, including runtime lookup and deployment metadata
  and the exact loader search policy.

Tests:

- On Linux (WSL) x86 and x64 with glibc,
  inspect, link and run executable, static and shared artifacts, including
  FFI, callbacks, failures and long plans.

Completion criteria:

- [ ] Objects pass independent ELF inspection and the declared linker and
  toolchain validation for glibc x86 and x64. Tix `eb93` tracks musl.
- [ ] Executable, static and shared results match the interpreter and the
  exact symbol, relocation, visibility and initialization expectations.
- [ ] Shared-library imports and raw archive or shared-link inputs follow
  their distinct command-line contracts, without treating `@import` as
  linker metadata.
- [ ] Unsupported combinations fail before publication, with actionable
  target and tool provenance.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.5` is reachable from `HEAD`.

## B10N.6 — WASI target level (old B10.12, from B8.10)

Work:

- **WASI:** materialize the portable library `.wir` for the WASI target.
  Executing WASI artifacts is B10N.7.

Tests:

- Run WASI materialization checks from macOS.

Completion criteria:

- [ ] The WASI alternative binds, verifies and materializes with only its own
  imports, and its execution qualification is recorded in B0 against B10N.7.
- [ ] WASI support is described at the materialization level proven here.
  Tix `eb93` tracks musl materialization and library qualification.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.6` is reachable from `HEAD`.

## B10N.7 — WASI artifact support (old B10.13)

Work:

- Implement the selected WASI object, module and package path:
  - imports and exports;
  - memory and table conventions;
  - capability constraints;
  - tool integration;
  - manifest records.

  None of it may overstate unsupported host facilities.

Tests:

- On macOS, under the selected WASI runtime: validate and execute the claimed WASI artifacts under the selected runtime,
  and reject unsupported extern, library and capability combinations.

Completion criteria:

- [ ] Every advertised WASI artifact validates and executes the exact
  portable fixtures under the pinned environment.
- [ ] Unsupported capabilities are represented and diagnosed truthfully
  before publication.
- [ ] WASI manifests and portable metadata keep the correct target and
  dependency identities.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.7` is reachable from `HEAD`.

## B10N.8 — Native multi-input closure, libraries and companions (old B10.14)

Work:

- Compose WIR and native objects, static, shared and system libraries,
  exports, initialization, dead stripping and extension-owned link options.
- For each native library, emit a metadata-only companion `.wir`, itself
  portable, and an identity-bound manifest.

Tests:

- On macOS, and on Windows and Linux where a stage's object format is needed: build diamond and mixed graphs, and check initialization order, long
  plans, duplicate, missing and incompatible inputs, companion equivalence,
  and corrupt or mismatched identities.

Completion criteria:

- [ ] Mixed graphs resolve and initialize deterministically, prune inactive
  inputs, and report exact provider and consumer provenance on failure.
- [ ] Every native library has a verified metadata-only companion and
  manifest exposing the complete Camp API, documentation and conditions,
  equivalent to its source.
- [ ] Corrupt or mismatched native, metadata, manifest or target components
  fail before the consumer links.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.8` is reachable from `HEAD`.

## B10N.9 — Camp native build, publication and no-C packaging (old B10.15)

Work:

- Add Camp API and command-line requests for executables, static libraries
  and shared libraries, covering:
  - extension and target choice;
  - dependency closure;
  - plans and manifests;
  - atomic sinks;
  - reproducibility;
  - normal static Waystone runtime integration without a C compiler.

  The target is chosen here, at publication, from portable inputs.
- Complete captured native callback contexts over the FFI import lowering and
  lambda contexts, including exact ownership and teardown after native
  return. B8N supplies the interpreter's call stubs, trampolines and native
  thread entry. This stage adds captured contexts and their ownership.

Tests:

- On macOS, Windows and Linux, one host per object format: compare API and command-line plans and artifacts, atomicity under
  cancellation and failure, reproducible clean builds, installed execution,
  and explicit bootstrap modes.
- Import a Camp-built shared library from interpreted code:
  - extern calls with `thrown` slots;
  - Camp callbacks invoked by native code, whose cleanup runs once and whose
    errors reach the caller's slot.

Completion criteria:

- [ ] The API and the command line produce identical plans, artifacts and
  manifests for every enabled kind and target.
- [ ] Normal supported publication uses object or approved assembly paths and
  never invokes a C compiler. An explicit generated-C bootstrap stays
  labeled as such.
- [ ] Clean builds are reproducible under documented normalization, and
  failed or cancelled builds publish no named output.
- [ ] Extern calls with `thrown` slots, and native-invoked callbacks over a
  Camp-built shared library, deliver errors and run cleanup exactly once,
  both interpreted and native.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.9` is reachable from `HEAD`.

## B10N.10 — Generated C declarations and static Waystone embedding (old B10.16)

Work:

- Generate C declarations and documentation from natural Camp WIR metadata,
  for handles, values, enums, callbacks, allocators and streams, and calling
  layouts.
- Freeze and package the small static Waystone runtime ABI used by foreign
  embedders.

Tests:

- Compile C consumers, inspect layouts and symbols, exercise compiler
  operations, callbacks, ownership and errors, and run a standalone runtime
  embedder on Windows, macOS and Linux. These tests are ABI-specific.

Completion criteria:

- [ ] Generated declarations are reproducible, with no hand-maintained
  duplicate API surface.
- [ ] C consumers and the static runtime embedder pass the ownership, layout,
  callback, build, run and debug scenarios on Windows, macOS and Linux.
- [ ] Every API change produces the exact corresponding change in the
  generated declarations and in the compatibility check.
- [ ] PC-1 to PC-4 (B9, "Portability checks") pass.
- [ ] A commit with trailer `Beta-Stage: B10N.10` is reachable from `HEAD`.

## B10N.11 — Gate

Work:

- Close the sub-segment. Every enabled native target passes object
  inspection, linking, execution, the interpreter comparison, companion
  consumption and atomic publication, on the hosts its stage named.

Completion criteria:

- [ ] Every B10N criterion is met. PC-1 to PC-4 pass, and no native stage
  added a target-specific mode to `campc build`.
- [ ] The macOS x64 and Linux glibc x86/x64 lanes pass their stage gates.
  Tix `12cf` and `eb93` track the deferred arm64 and musl lanes.
- [ ] A commit with trailer `Beta-Stage: B10N.11` is reachable from `HEAD`.
