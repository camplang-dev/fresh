# B9.6 design note: running several modules

Stage B9.6. It implements `journals/MODULE_LOADING_CONTRACT.md` sections 5, 6, 7, 8 and 11
at run time. The contract says what a module is and what the loader checks; this note says
how the interpreter and the two command paths use it, and it costs the stage. Where the two
differ the contract wins and this note is corrected.

## 1. What exists (read at beta `4f0fb05f`)

- **Camp already emits the edges.** `camp-wir` writes one `WIR_MODULE` import per
  `(provider, link name)` and one function export per visible callable (B9.5). A referenced
  project builds to its own `.wir`. `run APP.campbuild` still compiles the referenced projects
  from source into the program's one image; `run APP.wir` of a consumer traps on its imports
  (`campc: execution trapped with diagnostic 23`).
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

**D4. The link checks run in preflight.** The loader reads the module's name from its image
(`camp.module`), and refuses a name that differs from the one the caller passed. It compares
an import's recorded function shape with the export's (`IMPORT_TYPE_MISMATCH`) and the
import's recorded interface fingerprint with the provider's (`INTERFACE_MISMATCH`). Every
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

## 3. Order of work and cost

Waystone first, each slice tested with the hand-made module fixtures in
`wstn_runtime_loader_tests.camp` before Camp uses it; one commit per slice, each green on the
tests it touches.

| Slice | What | Module | Cost (hours) |
|---|---|---|---|
| A | D1 and D2 for functions: edge table, nested call, program execution, hand-made diamond and chain | `wstn-runtime` | 8 |
| B | D4: module name in the image, shape check, interface fingerprint check, errors naming consumer and provider | `wstn-runtime`, `wstn-core`, `camp-wir` | 7 |
| C | D5: limits from inputs, measured and documented | `wstn-runtime`, docs | 5 |
| D | D3: global imports and exports through format, emitter, verifier, binder, runtime, and `camp-wir` | all of `wstn-*` that read imports, `camp-wir`, `camp-lowering` | 14 |
| E | D6: `run` and `test` through the program; `-r` and `--project-reference` both; implicit `std` as `.wir` | `camp-wir`, `camp-service`, `camp-cli` | 14 |
| F | goldens as separate modules, 01-1-40's variable row, mixed graphs, library suite, PC-1 to PC-4, documents | tests, READMEs | 8 |

About 56 hours, against the plan's weights 6, 8, 5, 9 for this row. The plan sizes B9.6 as a
medium stage; the cause of the difference is global imports (D) and moving both command paths
(E), neither of which the plan priced from a design. Recommendation: continue on this path;
every slice is reversible (new code beside the single-module path, which stays until E
switches `run` and `test`), and nothing here changes an owner decision.

## 4. Risks and what is not designed

- **Instruction limits and cancellation are per context** in a nested run until D2 copies the
  controls; a limit then counts each module's instructions separately. The first slice records
  the behaviour and does not hide it.
- **Threads.** The interpreter lock is per context. A provider called from a foreign thread
  (a callback) takes the provider's lock. The first slice runs single-threaded programs; the
  contract's PC-4 programs are single-threaded.
- **Debugger and hot replacement** (`wstn_runtime_debug_control`, `wstn_runtime_replacement`)
  stay single-module. They are not B9 criteria.
- **A function value of an imported function** is already a thunk in the consumer (B9.5 S6c),
  so no function pointer crosses a module.
