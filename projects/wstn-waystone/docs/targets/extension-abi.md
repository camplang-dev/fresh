# Target extension ABI revision 2

Waystone target extensions are trusted libraries built for the compiler host.
They export the natural Camp ABI symbol `Wstn_registerTargetExtension`. There is
no separately designed C API. Non-Camp libraries can implement the same lowered
transport layout when they conform exactly to this revision.

## Handshake

The host opens the image, resolves the entrypoint, and passes ABI revision 2 and
its `TargetExtensionHostArchitecture`. The entrypoint fills one
`TargetExtensionAbiDescriptor`. Before invoking any target callback, the host
checks, in order:

1. entrypoint success, exact ABI revision and descriptor byte size;
2. host architecture;
3. bounded entity and specification entry counts and non-null pointer/count pairs;
4. all mandatory callback pointers;
5. bounded nonempty extension identity; and
6. fixed record sizes and pointer/count pairs.

The descriptor and entity records contain only `uint32` values, native callback
or data pointers, and explicit `uint32` byte lengths. They contain no Camp class,
interface, delegate, array, string, allocator, exception, or generic layout.
Enum carriers appearing in these records are explicitly 32-bit because they are
foreign transport fields.

The mandatory callback groups are the health/lifetime probe, runtime value
conversion, FFI invocation, and native compile/link service. Runtime conversion
uses `TargetRuntimeConversionRequest`/`TargetRuntimeConversionResult`; FFI uses
`TargetFfiInvokeRequest`/`TargetFfiInvokeResult`. Both receive an opaque
extension-owned 32-bit plan key selected from the frozen rule table. The request
records contain native buffers and function addresses, not Camp type-system
objects. Native compile/link requests use the same bounded transport shape when
those services are implemented.

Entity kinds 1–6 declare facts, specs, targets, variants, and target facts.
What a specification or conversion does on a target is not an entity: the
descriptor has a second array for it, of `TargetExtensionAbiSpecEntry` records.
[Target specifications](specs-and-conversions.md) describes them. Revision 1 had
entity kinds for this instead, and an extension built for it is refused with
the ABI mismatch status.

## Native artifact planning

Entity kind 7 declares a target data layout. Kind 8, `AOT_PLANNER`, names
the target served by the extension's compile/link slot. Its semantic key is
the provider's dispatch key, and its flags carry `TARGET_AOT_PLANNING_ABI`.
One provider can register a planner for each target. Hosts invoke the slot
with the `TargetAotPlanCallback` signature only after this declaration
selects the callback and verifies its planning ABI.

The host verifies portable WIR and supplies the target configuration
fingerprint. The extension declares every requirement, tool, and named output
through `TargetAotPlanWriter` before artifact writing begins. Tool paths and
concrete object and linker choices belong to the extension. Declaration
order is preserved. Outputs carry a size when known, and can name earlier
outputs they depend on. Unsupported, invalid, conflicting, exhausted, and
cancelled plans expose a diagnostic and no publishable outputs.

The request distinguishes a plain shared library, an unnamed raw linker
input, and a framework. The raw inputs retain their order. A shared library
input identifies the library itself, which lets the selected extension
plan any additional import artifact it needs. Interpreter `@import`
metadata plays no part in AOT input selection. Camp uses the operation
predicate `BUILD_AOT` in native import conditions. It is true for native
publication and false for interpretation, so `--import{!BUILD_AOT}` keeps an
import interpreter-only.

The publication sink stages the complete output list and accepts byte
chunks, including streams for relocatable objects. A failed or cancelled
operation aborts the transaction. Backend failures can identify the
legalization, emission, or linking phase and carry a WIR and source origin.
The built-in macOS x64 planner can declare the explicit generated-C output.
Native object and linker providers add their supported plans as they land.

`publishWirAotDelivery` stages the whole portable C tree first. The generated-C
plan declares each staged file by its project-relative path and exact byte
count, with declaration storage sized from the staged files. One existing
artifact-sink transaction publishes all declared files. A staging or planning
failure leaves the sink unopened.

## Registration and lifetime

After the handshake, Waystone translates transport records into
`TargetExtensionRegistration` and calls the same transactional copied-record
path used by statically linked extensions. The builder never retains the
descriptor or its strings. It does retain callback addresses in immutable
catalog generations.

Waystone deliberately exposes no extension unload operation and never calls
`dlclose` or `FreeLibrary`. Every successfully opened image therefore remains
resident until process termination. This process-wide rule is independent of
builder/catalog/context reference counts and keeps callbacks valid when copied
into runtime or compiled-result owners.

## Stable failures

`TargetCatalogStatus` distinguishes image-open failure, missing entrypoint,
wrong ABI, wrong host, truncated descriptor/record, missing callback, callback
failure, malicious count, duplicate identity, and each aggregation conflict
category. ABI and shape failures occur before the probe or target callbacks.
