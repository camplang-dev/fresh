# Waystone verified runtime loader

The runtime loader is transactional. It accepts a bounded set of named WIR
modules, a selected target/catalog/profile identity, the concrete target data
model, and selected startup facts. It produces one `WirRuntimeProgram` only
after the entire link set passes preflight.

## Preflight and initialization

Preflight performs these operations in order:

1. validate each mapped image or validate its container through
   `WirBufferedReader`;
2. consume a content-bound `WirRuntimeVerificationProof`, or structurally verify
   the image when no proof is supplied;
3. compare exact target, catalog, and profile identities;
4. validate module names and duplicate exports;
5. resolve each active `WIR_MODULE` import to exactly one named export and reject
   duplicate import records;
6. compute a dependency-first, lexical-tie-broken initialization order; and
7. bind each input against the selected target using one reused workspace.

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
multiplication on legacy-memory hosts; the measured counts for the standard library are
recorded with the B9.6 stage (open item row 2).

## Calls between linked modules (B9.6, slice A)

After `linkWirRuntimeModules` each module's context holds the edges the link resolved. A call
to an imported function of a `WIR_MODULE` import runs the provider's exported function in the
provider's own context, as a nested run: arguments and the result are the call's `long`
registers, so a pointer means the same address in both modules. The nested run uses the
caller's instruction budget, cancellation and deadline (`lendRuntimeExecutionControl`), so one
run stops at one limit across modules. `WirRuntimeProgram.createExecution(index)` enters any
module of the program. Debugging and replacement stay single-module.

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
the dependency graph, so a provider is initialized before its consumers and a cycle is `LINK_CYCLE`.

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

## Planned changes (B9.3)

The loader will be extended, not replaced, by B9.6; the contract is
`journals/MODULE_LOADING_CONTRACT.md` in the beta repository. It adds the link checks of
its section 5.3 (the shape check and the global imports and exports are done; the module name and interface
fingerprint checks are open), flag formulas evaluated for the whole link,
errors that name consumer and provider, and replaces the v1 limits above with sizes taken
from the inputs (its section 11).
