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
