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

`TargetNativeImportSession` is the interpreter-only provider owner. It opens
the final selected libraries atomically, closes them with the session, and
caches explicit and unqualified symbol bindings. An unqualified symbol is valid
only when exactly one active provider exports it; absent provider, absent symbol,
and ambiguity are separate target outcomes. No provider handle or host path is
part of portable WIR or an AOT link contract.

See `../../docs/targets/catalog-lifecycle.md` for ownership and thread-safety
rules and `../../docs/targets/extension-abi-v1.md` for the native handshake.
Generated tests, fixture libraries, and binaries remain in ignored `bin/`.

Build fixture libraries for the test executable's architecture before running
the extension tests. On Linux, run `./tools/build-extension-fixtures.sh x64`
or `./tools/build-extension-fixtures.sh x86`. On macOS, pass `x64` or `arm64`.

```powershell
powershell -File tools/build-extension-fixtures.ps1 -Architecture x64
```

On Windows, pass `x64` or `x86`. The script locates the Visual Studio C tools
and configures its own child environment. Both scripts default to `x64` and
write to `bin/fixtures/<architecture>/`.

The scripts also build `camp-catalog`, which Camp's target, semantics,
metadata and service tests load through the public catalog builder.
