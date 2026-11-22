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

The v1 link set is bounded to eight modules, 64 resolved edges, 64 selected
facts, and 256 startup values. These limits prevent accidental whole-program
workspace multiplication on legacy-memory hosts. Large future graphs can raise
or page these limits after measurement rather than changing the transactional
contract.

## Calls between linked modules (B9.6, slice A)

After `linkWirRuntimeModules` each module's context holds the edges the link resolved. A call
to an imported function of a `WIR_MODULE` import runs the provider's exported function in the
provider's own context, as a nested run: arguments and the result are the call's `long`
registers, so a pointer means the same address in both modules. The nested run uses the
caller's instruction budget, cancellation and deadline (`lendRuntimeExecutionControl`), so one
run stops at one limit across modules. `WirRuntimeProgram.createExecution(index)` enters any
module of the program. Debugging and replacement stay single-module.

## Planned changes (B9.3)

The loader will be extended, not replaced, by B9.6; the contract is
`journals/MODULE_LOADING_CONTRACT.md` in the beta repository. It adds the link checks of
its section 5.3, global imports and exports, flag formulas evaluated for the whole link,
errors that name consumer and provider, and replaces the v1 limits above with sizes taken
from the inputs (its section 11).
