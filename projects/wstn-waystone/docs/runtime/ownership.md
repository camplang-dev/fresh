# Waystone runtime ownership

The persistent runtime API uses ordinary Camp objects and natural Camp ABI
lowering. It does not expose a separate C handle protocol. A host may close an
owning facade deterministically, while a garbage-collected wrapper may invoke
the same close path from its finalizer.

## Ownership table

| Public object | Retaining edge | Borrowed children | Release operation |
|---|---|---|---|
| `WirRuntimeInstance` | facade → runtime generation | ownership snapshot | `close()` or destructor |
| `WirLoadedModule` | facade → loaded-module storage → runtime generation | image/binding caches and ownership snapshot | `close()` or destructor |
| `WirExecution` | facade → execution storage → loaded-module storage | `WirRuntimeThreadView`, `WirRuntimeValueView` | `close()` or destructor |
| `WirRuntimeRetainedView` | facade → execution storage | detached scalar identity | `close()` or destructor |
| `WirRuntimeThreadView` | none; borrowed from one execution | none | expires with its owner/stop generation |
| `WirRuntimeValueView` | none; borrowed from one execution | none | expires with its owner/stop generation |

Retaining edges only point toward a parent:

```text
retained view -> execution -> loaded module -> runtime generation
```

Compatible replacement adds one acyclic retained edge for each changed
generation:

```text
stable slot / active frame -> immutable function version -> generation owner -> candidate module storage
```

All changed slots and active frames retain the same generation owner. Closing a
candidate facade therefore cannot invalidate an old frame, and a module with
many changed functions does not retain candidate storage once per slot.

There are no owning back edges, so a public ownership cycle cannot be formed.
`share()` is used only when consumers require independent module ownership.

The loaded module copies and pins its WIR bytes, owns its bound tables, globals,
rodata, lookup caches, and debugger state, and releases them after
the final module/execution/view owner. Releasing the runtime facade first does
not invalidate a loaded module. Releasing a module facade first does not
invalidate an execution or retained view.

Reference acquisition fails with `REFERENCE_LIMIT` before the counter can wrap.
Closing an already closed facade is harmless. Calling through a closed facade
returns a stable runtime trap rather than touching released storage.

## Garbage-collected wrappers

A managed wrapper owns one Camp facade pointer. Its finalizer deletes that
facade, invoking the same idempotent close path as deterministic disposal.
Routine callers do not retain/release borrowed threads or values and do not need
manual disposal merely to prevent native leaks. A wrapper may still offer
deterministic close for a large module.

The retained-cache estimate consists of the owned image and the host memory that
holds the module's globals and read-only data. Repeated calls do not reload,
reverify, rebind, or reallocate that memory. `WirRuntimeOwnershipSnapshot` exposes cumulative load
and call counts, live descendants, and the retained-cache estimate.

`WIR_RUNTIME_IMPLEMENTATION_VERSION` identifies the persistent interpreter
contract used for a report. It is not a WIR container or target ABI version.
