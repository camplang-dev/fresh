# Compatible replacement and runtime events

Waystone can replace compatible interpreted function bodies in a loaded
`WirLoadedModule`. This is the physical runtime mechanism used by later
source-language edit-and-run workflows; it does not define source-language
reload rules or migrate program state.

## Replacement contract

`replaceFunction` changes one stable function slot and `replaceModule` changes
all compatible slots as one generation. Both operations require a candidate
module loaded by the same `WirRuntimeInstance`.

The loaded module keeps its `moduleId` for its full lifetime. Every successful
replacement advances `generationId`. A function slot selects an immutable
function-version record, so a newly entered call observes the new generation
without rebuilding the runtime or reloading unrelated modules.

Replacement is allowed while the module is idle or an execution is paused. It
returns `BUSY` while an interpreter segment is running. A paused frame retains
its original function version, instruction bytes, and source mapping. When that
frame later performs a direct WIR call, the callee resolves its stable slot and
therefore may enter the newer generation.

The interpreter has one mutable execution context. Calls and debugger run
segments acquire that single owner before touching it; a second run and a
replacement request receive their structured busy result. Replacement acquires
its transaction owner before compatibility preflight and retains it through
commit or rejection, so its checked slot snapshot cannot be invalidated by a
second replacement.

The candidate is fully checked before a slot changes. A replacement requires
identical selected target and materialization facts, bound type/field layouts,
global contracts and initializers, rodata, imports, exports, function set, and
materialized function signatures. Function bodies, local/register layout,
callsites, switches, and debug mappings may change. Any incompatible change
returns `RESTART_REQUIRED` with bounded `WirRuntimeReplacementIssue` records;
the preceding generation remains runnable.

Compatible replacement never reruns initialization or migrates globals. A
global/type layout, initialization, import/export ABI, or signature change
requires a new runtime/module generation chosen by the embedder. The separate
`WirExecution.reloadDebugModule` operation remains a hard debugger switch: it
invalidates its current stop lease and rebinds breakpoints rather than applying
compatible replacement.

## Event retrieval

Each loaded module retains a fixed ring of 256 `WirRuntimeEvent` records. Events
 identify the module, generation, function/version when available, execution
thread identity, typed execution and debugger reasons, trap data, and a WIR
code location. The current event
kinds cover execution start, normal completion, traps, cancellation/resource
stops, successful replacement, and rejected replacement.

Call `copyEvents(after, destination)` with zero to read from the oldest retained
event, or pass the most recently processed event ID as `after`. The caller owns
the destination buffer. Results report the retained oldest/newest IDs, written
count, cumulative dropped-event count, a gap when the requested cursor fell
behind the retained window, and an invalid-cursor flag for a future cursor.

When the ring is full, Waystone replaces the oldest event and increments the
dropped-event count. Event IDs never wrap: after the 32-bit ID space is
exhausted, the event stream becomes saturated and further omitted events are
counted explicitly.

Event records are copied under the runtime's event-access transition, so a
reader never receives a partially written record. Provenance comes from the
immutable function version entered by the event's execution, never from a later
lookup of the current stable slot. This preserves old generation/source identity
across a successful replacement.

## Lifetime

`WirLoadedModule` owns stable slots and their current immutable versions. An
active or paused frame retains the version it entered, so closing a candidate
facade after a successful replacement does not invalidate that frame. A paused
snapshot remains valid until its execution resumes, closes, completes, traps,
or is explicitly debug-reloaded; ordinary compatible replacement does not make
the snapshot stale.
