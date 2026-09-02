# wstn-runtime

`wstn-runtime` provides Waystone's persistent interpreter substrate. It depends
on the reader, verifier, binder, emitter, and target-model modules listed in its
`.campbuild` file.

The Camp ownership API begins with `WirRuntimeInstance.begin()`, loads a
`WirLoadedModule`, and creates `WirExecution` objects only for independent
execution lifetime. See
[`../../docs/runtime-ownership.md`](../../docs/runtime-ownership.md) for the
retaining-edge and release table. The older one-shot functions remain
convenience adapters while beta callers migrate.

`linkWirRuntimeModules` performs transactional proof/verification, compatibility
checking, active module-import resolution, binding, and dependency-ordered
initialization for mapped or buffered inputs. See
[`../../docs/runtime-loader.md`](../../docs/runtime-loader.md) for the preflight
contract, inspection records, and bounded fragment behavior.
