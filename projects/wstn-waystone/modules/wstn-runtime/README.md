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
contract, inspection records, and bounded fragment behavior. A module whose requirement
(`MODULE_REQUIREMENT` records, `../../docs/wir/conditions-v1.md`) is false under the selected facts fails the link with
`REQUIREMENT_UNSATISFIED`; the failure detail holds the requirement and each false contribution.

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

`WirLoadedModule.enableCoverage()` counts executed instructions and jumps per
function without changing the image; see
[`../../docs/runtime/coverage.md`](../../docs/runtime/coverage.md).

One loaded module has one mutable interpreter context, so only one call or
debugger run segment owns it at a time. A competing call or replacement returns
its structured busy outcome; a paused debugger frame is not a running segment.

```text
execution facade -> execution storage -> loaded module -> runtime instance
                                              ^
stable slot / active frame -> immutable version -> generation owner -> candidate module
```

`WIR_RUNTIME_IMPLEMENTATION_VERSION` identifies this interpreter contract for
embedder reports. It is intentionally separate from WIR container and target
extension ABI versions.

Native imports can be dispatched through an immutable target context. The
marshalling shapes, stable failures, callback behavior, and the explicit warning
that native calls run with host-process authority are documented in
[`../../docs/runtime/native-ffi.md`](../../docs/runtime/native-ffi.md).

The small version 1 static embedding ABI is documented in
[`../../docs/runtime/static-c-api.md`](../../docs/runtime/static-c-api.md).
Its generated public header accompanies the static archive and the generated
C tree with its provider closure. Interpreted callbacks currently require x64;
x86 rejects them with diagnostic 31 before native invocation.

## Long stress and sanitizer qualification

`B615PersistentRuntimeStress` remains a Camp `@test` in this module. It is
enabled explicitly with `--configure B615_STRESS` and is excluded from ordinary
test runs. The test owns all load, call, replacement, debug, lifetime, and
steady-state memory assertions.

An optional sanitizer run has one external-boundary exception: the current
bootstrap compiler has no native sanitizer option or portable extra C/linker
flags. Qualification can therefore run the same `@test` on the implementation
host with an ignored temporary `CAMP_HOME` whose copied macOS target definition
adds AddressSanitizer and UndefinedBehaviorSanitizer compile/link flags. No alpha
target or compiler file is changed. The bootstrap harness timeout is shorter
than this test's required duration, so `campc test --list` first builds and
validates the single-test selection, then qualification invokes that generated
Camp test executable directly with its event-file argument. Runtime maintainers
own this exception; replace it with an ordinary configurable-timeout
`campc test --sanitize ...` invocation when the compiler exposes the required
sanitizer and test-timeout surfaces.

## Module loading contract (B9.3)

The contract is [`design/MODULE_LOADING_CONTRACT.md`](../../../../design/MODULE_LOADING_CONTRACT.md).
B9.6 adds to this module: calls through an import into the provider module, the shape and
interface-fingerprint checks, the module name read from the image, errors that name
consumer, provider and link name, flag formulas evaluated once for the whole link, and input-sized
tables in place of the fixed limits (sections 5, 7 and 11). Global imports and exports
also touch `wstn-core`, `wstn-emit` and `wstn-bind`.
