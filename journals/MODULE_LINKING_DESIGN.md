# B9.6 design note: running several modules

Stage B9.6. It implements `journals/MODULE_LOADING_CONTRACT.md` sections 5, 6, 7, 8 and 11
at run time. The contract says what a module is and what the loader checks; this note says
how the interpreter and the two command paths use it, and it costs the stage. Where the two
differ the contract wins and this note is corrected.

## 1. What exists (read at beta `4f0fb05f`)

- **Camp already emits the edges.** `camp-wir` writes one `WIR_MODULE` import per
  `(provider, link name)` and one function export per visible callable (B9.5). A referenced
  project builds to its own `.wir`. `run APP.campbuild` still compiles the referenced projects
  from source into the program's one image; `run APP.wir` of a consumer links the modules the image records (the
  `-r` files, and `std.wir` found as a build finds it) and the native providers each one's build recorded (ticket 1ffb;
  before it, the run loaded the root image alone and trapped on the first import).
- **The loader links but nothing runs.** `linkWirRuntimeModules` validates, orders and binds
  each input, loads each one (`loadVerified`), and records the active edges. Its results are
  only inspected by tests.
- **A loaded module is already a complete instance.** `WirRuntimeModule` holds its bound
  tables and a persistent `WirRuntimeContext`; `initializeRuntimeContext` allocates every
  global of the module on the host and applies its symbolic initializers (data only: a static
  initializer is a constant tree, never code). So "initialize in dependency order" means
  "create each module's context before any module that calls it".
- **A call into another module is not run.** `executeNativeImport` and `callNativeImport` bind
  an import to a native function; a `WIR_MODULE` import has no native function and traps with
  `UNRESOLVED_IMPORT`.
- **Values are `long` registers.** Arguments and the result of a call are `long` values
  (pointers are host addresses, floats are their bits, aggregates by pointer in the expanded
  form). `executeFunctionCore` runs one function of one context on a fresh frame array and
  returns a `long`; the callback path (`runRuntimeCallback`) already enters it from native code.

## 2. The design

**D1. A cross-module call is a nested run in the provider's context.** In `callNativeImport`
(and the two call opcodes that reach it), an import whose source is `WIR_MODULE` is not
resolved natively: it looks up the edge the loader recorded for this module (provider
`WirRuntimeModule`, exported function id) and calls `executeFunctionCore` on the provider's
context with the argument values and the remaining frame depth. The result `long` goes back
into the caller's register. A trap in the provider is the caller's trap, with the provider's
function and position kept. The provider's own stack region holds its frames; a pointer to a
caller local stays valid because the caller's frame is live for the whole nested call.

**D2. A program is the modules of one link, with the edges in each context.** After
`linkWirRuntimeModules`, a `WirRuntimeProgram` owns the loaded modules in initialization
order. Each module's context gets an edge table (imported function id, provider module index,
exported function id), filled from the links the loader already records, and the same
execution controls (instruction limit, cancellation, deadline, log sink, native import host)
when a run starts. `WirRuntimeProgram` gains `createExecution(root)` (a persistent execution of
the root module, as `WirLoadedModule.createExecution` is today) so `campc run` and `campc test`
keep their session model: one session per test, the root's context persistent, every
provider's context persistent for the life of the program.

**D3. Globals cross by address.** A global import names a provider's global by link name;
the loader gives the consumer's global id the address of the provider's storage, which is
already a host address in `globalAddresses`. A use of an imported global in the consumer's
code reads and writes that address, so there is one instance of the storage per loaded module
(contract 5.2, rule 2). The format change is a new import source and export record kind for
globals (specification 13.3, written with the code), verified like the function ones and
conditional like them.

**D4. The link checks run in preflight.** The caller (`camp-wir`, `camp-cli`, `camp-service`) reads
each image's name and interface fingerprint from its metadata and passes them in
`WirRuntimeModuleInput` (steering 34, Q-46: the loader reads no Camp schema). The loader refuses a
name that differs from the one in the request (`NAME_MISMATCH`). It compares
an import's recorded function shape with the export's (`IMPORT_TYPE_MISMATCH`) and the
import's recorded interface fingerprint (`IMPORTS` offset 20, written by `camp-wir` from the
provider's fingerprint) with the one the caller gave for the provider (`INTERFACE_MISMATCH`). Every
link failure names consumer, provider and link name in a result field the caller can read
(`WirRuntimeLinkResult.detail`). Nothing runs on failure: contexts are created only after
preflight, as today.

**D5. Limits come from the inputs.** The module, edge, fact, startup value and name capacities
become tables sized from the images (contract 11), with one ceiling each, reported as
`CAPACITY_EXCEEDED` naming the limit. The measured counts for the standard library, the Ext
libraries and the B9.7 programs go into `docs/runtime/loader.md` and Waystone open item row 2.

**D6. Camp loads through the program.** `camp-wir` gets `createCampWirProgramExecution`: the
root's `CampWirModule` plus the `.wir` of each referenced project and each `-r`, plus `std`
as `.wir`. `camp-service` (`compilationCreateSession`) and `camp-cli` (`run`, `test`) pass
them. The portable build already writes every referenced project's `.wir` next to its output;
`std` is `lib/std/std.wir` (B9.4). A graph with source references and `.wir` references runs
the same way (mixed graphs).

**D7. A function value is the same function in every module that holds it (steering 34, Q-47).**
*Representation.* Inside a module nothing changes: `ADDR.FUNC` and a function-address initializer
produce `runtimeFunctionValue(context, function)`, and the image's function-address constant keeps its
meaning (a module-local function id). On a host that generates callback trampolines the value is the
trampoline of (context, function id): a native-callable address, unique in the process, that records
which context created it. So the value already names (module, function) program-wide, and a provider's
value that reaches a consumer by any path is still that address. On a host without trampolines the
value was the bare function id, which collides across modules; the loader now gives each module of a
program a base, in initialization order, so a value is `base + id` and the ranges do not overlap (a
module run alone has base 0, as today). The image is unchanged either way.
*How a call finds the module.* `CALL.I` resolves the value in this module first, as it does today (a
value in this module's range, or a trampoline whose token is this context). Only when that fails does
it ask the program: each context holds the program's module table; a trampoline whose token is one of
those contexts, or a value inside another module's range, names (module, function). The call then runs
as a link call does (`executeLinkedImport`): in the owning module's context, with the registers of the
callsite, under the same depth limit, instruction accounting and trap rules. A value that no module of
the program owns is native code, as before. Across modules the compatibility check compares the
argument count and the shape of the result, as the shape check of an import does, because type ids are
per image.
*The ways a value travels.* A result, an argument, a field, a global, an `out` parameter, a vtable or
interface slot and the function of a delegate are all the same integer in a register or in memory, and
`CALL.I` is the only consumer, so one resolution rule covers them. A function-address initializer in a
provider's static data is evaluated in the provider's context and gives the provider's value. A
consumer's address of an imported function is still its own thunk (B9.5 S6c): that value resolves in
the consumer and calls the provider as an import.
*Cost.* The hot path is the local resolution, which is unchanged: a function value of this module
resolves with the same comparison as before (the range test replaces the `< length` test, with base 0
for a single module). The program lookup is reached only by a value that is not this module's, which
today is a trap, a wrong function, or a native call. Before and after timings of the Hello World
baseline and a call-heavy program are recorded in the commit.
*Tests.* One loader test per way a value travels that the goldens do not cover (result, argument,
field, global, `out`, vtable, delegate) on hand-made modules, the interface case of Q-45, and golden
01-1-26 as a separate-module run. PC-1 to PC-5 check the portable image, which D7 leaves as it is:
PC-4 (the disk and memory runs agree) still holds because the value is a run-time quantity.

## 3. Order of work and cost

Waystone first, each slice tested with the hand-made module fixtures in
`wstn_runtime_loader_tests.camp` before Camp uses it; one commit per slice, each green on the
tests it touches.

| Slice | What | Module |
|---|---|---|
| A | D1 and D2 for functions: edge table, nested call, program execution, hand-made diamond and chain | `wstn-runtime` |
| B | D4: module name in the image, shape check, interface fingerprint check, errors naming consumer and provider | `wstn-runtime`, `wstn-core`, `camp-wir` |
| C | D5: limits from inputs, measured and documented | `wstn-runtime`, docs |
| D | D3: global imports and exports through format, emitter, verifier, binder, runtime, and `camp-wir` | all of `wstn-*` that read imports, `camp-wir`, `camp-lowering` |
| E | D6: `run` and `test` through the program; `-r` and `--project-reference` both; implicit `std` as `.wir` | `camp-wir`, `camp-service`, `camp-cli` |
| F | goldens as separate modules, 01-1-40's variable row, mixed graphs, library suite, PC-1 to PC-4, documents | tests, READMEs |

The owner declined hour estimates (2026-11-21), so the slices carry none. Owner decision 5 (nothing is merged:
the program and each reference stay separate modules at build and at run) rules out a merged-image design, so
this path, nested calls in the provider's context, stands (Q-44, steering 33). Every slice is reversible (new
code beside the single-module path, which stays until E switches `run` and `test`), and nothing here changes an
owner decision.

## 4. Risks and what is not designed

- **Instruction limits and cancellation are per context** in a nested run until D2 copies the
  controls; a limit then counts each module's instructions separately. The first slice records
  the behaviour and does not hide it.
- **Threads.** The interpreter lock is per context. A provider called from a foreign thread
  (a callback) takes the provider's lock. The first slice runs single-threaded programs; the
  contract's PC-4 programs are single-threaded.
- **Debugger and hot replacement** (`wstn_runtime_debug_control`, `wstn_runtime_replacement`)
  stay single-module. They are not B9 criteria.
- **A function value of an imported function** is already a thunk in the consumer (B9.5 S6c).
  A function value a provider creates and hands out is D7.
