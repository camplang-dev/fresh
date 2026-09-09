# wstn-target

`wstn-target` owns Waystone's target-catalog lifecycle. It depends only on
`wstn-core` and provides the mutable builder, immutable catalog snapshots, and
selected immutable contexts used by later binding, runtime, and AOT modules.

`getBuiltInHostTargetName()` maps the current native Camp host configuration to
Waystone's built-in target vocabulary. Native Linux builds currently expose OS
and architecture facts but no libc fact, so the implicit Linux host is glibc;
either musl target remains available by explicit name. Unknown host
configurations return an empty name rather than silently selecting another
platform.

The builder starts with the statically linked built-in extension identity.
Trusted shared libraries use the fixed-width revision-1 transport ABI, after
which their records enter the same copied registration path as built-ins.
Accepted images are intentionally never unloaded.

See `../../docs/targets/catalog-lifecycle.md` for ownership and thread-safety
rules and `../../docs/targets/extension-abi-v1.md` for the native handshake.
Generated tests, fixture libraries, and binaries remain in ignored `bin/`.

Build fixture libraries before the extension tests:

```sh
./tools/build-extension-fixtures.sh
```

Windows uses `tools/build-extension-fixtures.ps1` from a Visual Studio native
tools environment.
