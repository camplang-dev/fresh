# Waystone verified runtime loader

The runtime loader is transactional. It accepts a bounded set of named WIR
modules, a selected target/catalog/profile identity, the concrete target data
model, and selected startup facts. It produces one `WirRuntimeProgram` only
after the entire link set passes preflight.

## Preflight and initialization

Preflight performs these operations in order:

1. validate each image directly in the borrowed byte slice supplied by the caller.
   Both mapped and buffered inputs supply the complete slice.
2. consume a content-bound `WirRuntimeVerificationProof`, or structurally verify
   the image when no proof is supplied;
3. compare exact target, catalog, and profile identities;
4. validate module names and duplicate exports;
5. resolve each active `WIR_MODULE` import to exactly one named export and reject
   duplicate import records;
6. compute a dependency-first, lexical-tie-broken initialization order; and
7. bind each input against the selected target using one reused workspace.

Embedding verifies contents by default. A caller that trusts its inputs, or has already performed its requested
check, can set `WirRuntimeLinkRequest.skipVerification`. The loader then retains container bounds, identity
comparisons, import compatibility, ordering and target binding. `WirRuntimeOptions.skipVerification` makes the
same choice for `runWirImage` and `runWirImageWithHost`; `loadWirRuntimeModuleInto` takes `verify = true` by default.
Camp owns this policy at admission: ordinary commands trust stored hashes, and `--verify` checks captured inputs
once before passing trusted captures to the runtime.
The C API keeps `__wstn_runtime_open` verified and offers `__wstn_runtime_open_trusted` as an additive opt-out;
the options layout and ABI version remain unchanged.

No loaded module, global storage, rodata object, or initializer exists during
preflight. Therefore missing/duplicate imports, invalid WIR or proof data,
target/catalog/profile mismatch, link cycles, and target binding failure return
without running an initializer. After preflight, initialization proceeds in the
recorded dependency order. Allocation failure during this commit phase releases
modules already created for the incomplete program.

`WirRuntimeVerificationProof` is an in-process optimization for trusted callers,
not a signed artifact or security boundary. It binds the verifier version,
length, and WIR content identity. Arbitrary native calls still execute with host
process authority.

## Link and startup inspection

The initialized program retains:

- the exact module initialization order;
- active import-to-export edges with importer/provider initialization indexes
  and both function identities;
- every selected Boolean startup fact supplied by the target/materializer;
- every valid bound startup constant with its module order and constant ID; and
- fragment work showing the requested root, indexed function-record count, and
  decoded function-body count.

Callers inspect these records through bounded count/`At` methods and copy module
names into caller-provided buffers. No inspection method reparses WIR.

## Fragment behavior

A nonzero `requestedFunction` selects one runtime fragment root. The loader still
indexes the function record and link metadata needed to bind the module, but the
interpreter keeps canonical code bytes mapped and decodes instructions only as
they execute. Loading one requested function therefore reports one indexed
function record and zero decoded bodies; unrelated function bodies are not
recreated in memory.

The link set is bounded to 64 modules (module names up to 127 bytes), 1,024 selected facts
and link names up to 1,023 bytes. The edge table is sized from the active module imports of the
inputs and the startup values grow with the modules bound, each with a ceiling of 1,048,576
(`WIR_RUNTIME_LINK_EDGE_CAPACITY`, `WIR_RUNTIME_STARTUP_VALUE_CAPACITY`). A request over a
ceiling reports `CAPACITY_EXCEEDED`. These limits prevent accidental whole-program workspace
multiplication on legacy-memory hosts.

Measured against the standard library as a module of its own (B9.6, 2026-11-22; `bin/references/std.wir` of a project
that references one library, and the image's exports read from its `EXPORTS` section): 497 exported link names (types, namespaces and members), the
longest 108 bytes (`namespace:Std/member:findLastIndex#StdTArray_findLastIndex(const T[],T,delegate bool(in T, in T, sizeof(T)))`),
against 1,023 allowed; module names of the programs and goldens are under 16 bytes, against 127;
a program with the standard library, its own module and several referenced projects is under 12 modules,
against 64, and a chain of 40 modules with long link names links and runs (`wirRuntimeProgramLinksAChainOfFortyModulesWithLongLinkNames`);
the active imports of one consumer of the whole standard library cannot exceed those 497 exports, against
the 1,048,576 edge ceiling. No limit needed raising; the numbers leave room of 5 to 100 times in each
dimension. A request over a limit reports `CAPACITY_EXCEEDED` and, like every other link failure, loads
nothing and runs no initializer.

## Calls between linked modules (B9.6, slice A)

After `linkWirRuntimeModules` each module's context holds the edges the link resolved. A call
to an imported function of a `WIR_MODULE` import runs the provider's exported function in the
provider's own context, as a nested run: arguments and the result are the call's `long`
registers, so a pointer means the same address in both modules. The nested run uses the
caller's instruction budget, cancellation and deadline (`lendRuntimeExecutionControl`), so one
run stops at one limit across modules. `WirRuntimeProgram.createExecution(index)` enters any
module of the program. Replacement stays single-module: it replaces code of the module the execution enters.

A debugger run (`startDebug`) does not nest a call into another module of the program: the call is a frame of the
run, owned by the provider module (`WirRuntimeExecutionFrame.owner`), and the run executes each frame in its own
module's context under the same instruction budget, cancellation and deadline. Breakpoints, stops, stepping, frames and
inspection therefore work in every module of the program that has debug lines; see [debugging.md](debugging.md),
"Debugging across modules". A call into a native import stays opaque.

## Global imports and exports (B9.6, slice D)

A module exports a global with an `EXPORTS` record of kind `SYMBOL_GLOBAL` (its `global` field names a
record of the module's `GLOBALS` section) and imports one with an `IMPORTS` record of kind `SYMBOL_GLOBAL`
and source `WIR_MODULE`: the `global` field names a global of the importing module that has no initializer,
and the module and entry fields name the provider and the export's link name. The two names share one
namespace of link names per module, so a function and a global of one module never export the same name.

The loader resolves an import of either kind in preflight: the export must exist, be of the kind the import
names, and have the same shape (a global's type has the same kind, and the same primitive when it is one; a pointer,
array, struct or union matches any of them, since each crosses the module as the address of its storage, so a caller
that knows a type of another module only by its address links to the provider that names its layout).
A mismatch is `IMPORT_TYPE_MISMATCH` and names the import, as for a function. `WirRuntimeLinkResult.detail` carries the import's index, the module it names (`providerName`, as the consumer's image spells it), the loaded module's input index and the link name, for every failure about one import; the Camp compiler turns them into `module APP: the import `NAME` of module PROVIDER ...` on `run` and `test`. A global import is an edge of
the dependency graph, so a provider is initialized before its consumers and a cycle is `LINK_CYCLE`. A cycle names the first module left over as the consumer (`inputIndex`) and a module it waits for as the provider (`detail.providerName`, with no link name): `module APP needs module PROVIDER, which is part of a cycle of modules that import each other`. A shape mismatch also says what differs (`detail.difference`: the parameter count with both counts, `result` or `parameter N` with the kind and primitive of each side). A failed link loads nothing and runs no initializer.

**Names and interfaces.** The loader reads no metadata of a language, so it is told two facts about each module by its caller: `WirRuntimeModuleInput.declaredName`, the name the image declares, and `interfaceFingerprint`, the version of the interface the image provides. A non-empty `declaredName` that differs from the request's `name` fails with `NAME_MISMATCH` (`inputIndex` is the module, `detail.providerName` the requested name, `detail.difference` `the image declares X`). Each WIR-module import records, at `IMPORTS` offset 20, the version of its provider the importer was built against; when both that string and the provider's `interfaceFingerprint` are present and differ, the link fails with `INTERFACE_MISMATCH` at the import (`inputIndex` the consumer, the provider and the link name in `detail`, `detail.difference` the first twelve characters of each version). Either side missing skips the comparison. Both fail before any module is loaded or initialized.

At load the consumer's context takes the provider's address for the imported global instead of allocating
storage, so a program has one instance of the storage per loaded module: a write by either module is read by
the other, and the provider's static initializer ran when the provider's context was created, before any
consumer exists. `WirRuntimeProgram.resolvedLinkAt` reports global edges with `kind` `SYMBOL_GLOBAL` and the
two global ids. A provider's global that is itself an import keeps the address of the module that owns the
storage. A global's address is a host address, so it is valid only for the life of the program.

The emitter spells these with `addGlobalExport` and `addWirModuleGlobalImport`. The semantic `.wirs` form
has no spelling for module imports or for exports of globals; such an image disassembles to the lossless
form, which preserves both records.

### Facts of each module

A fact ID belongs to its image: the fact with ID `n` is the `n`-th name of the image's
`MATERIALIZATION` section. `wirImageFactCount` and `copyWirImageFactName` read those names, so a
caller selects the facts of every module by name and passes them as
`WirRuntimeModuleInput.facts`. A module with no facts of its own is bound with the request's
`selectedFacts`. The link retains the request's list for inspection only.

## Function values across modules (B9.6, Q-47)

A function value means the same function in every module of a program, wherever it came from: a result, an
argument, an initialized global, or an address stored in memory. Where the host generates callback trampolines
(x64 today) a value is a trampoline that records the context that created it, unique in the process. Elsewhere it is
the function's ID plus a base the loader assigns to the module: the bases are the prefix sums of each module's
largest function ID plus one, in input order, with the first module at 0, so the ranges never overlap.

An indirect call (`CALL_I`) resolves the value in its own module first, then in the other modules of the program (the
range of IDs, or the trampoline's context), then as native code. A function of another module runs in that module's
context as a nested run, as the call of an import does, and the call is checked against the callsite: the same
argument count and the same shape of result (type IDs differ per image, so shapes are compared by what they are). A
value that no module owns is native code. The portable image is unchanged: a `.wir` never holds a function value
base. `wirRuntimeUseFunctionIdValues` (internal) forces the ID form on a host that has trampolines, so tests run
both forms.

## Planned changes (B9.3)

The loader will be extended, not replaced, by B9.6. The [module loading contract](../../../../design/MODULE_LOADING_CONTRACT.md)
defines the link checks of
its section 5.3 (the shape check and the global imports and exports are done; the module name and interface
fingerprint checks are open), flag formulas evaluated for the whole link,
errors that name consumer and provider, and replaces the v1 limits above with sizes taken
from the inputs (its section 11).
