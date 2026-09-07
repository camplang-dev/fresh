# wstn-runtime

`wstn-runtime` provides Waystone's persistent interpreter substrate. It depends
on the reader, verifier, binder, emitter, and target-model modules listed in its
`.campbuild` file.

The Camp ownership API begins with `WirRuntimeInstance.begin()`, loads a
`WirLoadedModule`, and creates `WirExecution` objects only for independent
execution lifetime. See
[`../../docs/runtime/ownership.md`](../../docs/runtime/ownership.md) for the
retaining-edge and release table. The older one-shot functions remain
convenience adapters while beta callers migrate.

`linkWirRuntimeModules` performs transactional proof/verification, compatibility
checking, active module-import resolution, binding, and dependency-ordered
initialization for mapped or buffered inputs. See
[`../../docs/runtime/loader.md`](../../docs/runtime/loader.md) for the preflight
contract, inspection records, and bounded fragment behavior.

The interpreter executes WIR calls with an explicit bounded frame array rather
than recursive host-language calls. Maintained module tests enumerate the
released opcode surface and its invalid-input behavior.

Compiler and embedder requests can use cooperative cancellation, instruction,
allocation, and frame limits, plus an optional host deadline probe. These are
request-control facilities, not hostile-code isolation; see
[`../../docs/runtime/execution-control.md`](../../docs/runtime/execution-control.md).

`WirExecution` also supports exact source, instruction, and function
breakpoints; cooperative pause; and step-in, step-over, and step-out. Paused
views are guarded by stop leases. See
[`../../docs/runtime/debugging.md`](../../docs/runtime/debugging.md).

Native imports can be dispatched through an immutable target context. The
marshalling shapes, stable failures, callback behavior, and the explicit warning
that native calls run with host-process authority are documented in
[`../../docs/runtime/native-ffi.md`](../../docs/runtime/native-ffi.md).
