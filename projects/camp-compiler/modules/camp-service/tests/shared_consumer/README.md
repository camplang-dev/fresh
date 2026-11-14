# Shared service consumer

This independent Camp test project references `camp-service` as a native
shared library. It verifies exported service construction, transient
build-input compilation and execution, intrinsic log delivery, and compiler
diagnostics through the shared boundary. It is excluded from the production
module manifest; the CLI and other compiler modules retain static references.

From the beta repository root, run:

```sh
"$CAMP_BOOTSTRAP_TOOL" test projects/camp-compiler/modules/camp-service/tests/shared_consumer/shared-consumer.campbuild --filter 'sharedService*'
```

The caller supplies the entire logical build/source universe in memory. No
fixture requires a host path or package restore.

On Linux the bootstrap compiler's default `gcc-linux-x64` target builds static
dependencies as position-independent code, so the same command works without a
derived target.
