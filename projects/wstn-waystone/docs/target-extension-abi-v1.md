# Target extension ABI revision 1

Waystone target extensions are trusted libraries built for the compiler host.
They export the natural Camp ABI symbol `Wstn_registerTargetExtension`. There is
no separately designed C API; the C fixture mechanically implements the same
lowered transport layout so the ABI can be tested before Camp shared-library
production is self-hosted.

## Handshake

The host opens the image, resolves the entrypoint, and passes ABI revision 1 and
its `TargetExtensionHostArchitecture`. The entrypoint fills one
`TargetExtensionAbiDescriptor`. Before invoking any target callback, the host
checks, in order:

1. entrypoint success and descriptor byte size;
2. exact ABI revision and host architecture;
3. bounded entity count and non-null pointer/count pairs;
4. all mandatory callback pointers;
5. bounded nonempty extension identity; and
6. fixed entity-record sizes and pointer/count pairs.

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
objects. Native compile/link request records remain assigned to the later AOT
stage.

Entity kinds 1–6 declare facts, specs, targets, variants, and target facts.
Kinds 7–11 declare type-spec behavior, call-spec behavior, conversion
availability, conversion behavior, and pointer qualifier requirements. They use
the same atom/subject/dimension/key/flags transport record; no additional ABI
pointer graph is introduced.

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

## Fixture workflow

On POSIX hosts:

```sh
./tools/build-extension-fixtures.sh
../../../../../dev/bin/campc test wstn-target.campbuild
```

On Windows, run `tools/build-extension-fixtures.ps1` from a Visual Studio native
tools environment, then run the same module through `campc.exe test`.
