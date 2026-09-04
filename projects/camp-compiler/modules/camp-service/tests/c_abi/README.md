# Generated C API fixture

This fixture is intentionally outside the Camp `@test` runner because it must
compile and execute a C translation unit that consumes generated Camp ABI
headers and symbols. A Camp `@test` can cover the same service behavior, but it
cannot validate that generated C declarations, C calling conventions, and C
destruction entry points compose correctly.

Build the fixture with the host `campc` from this module directory:

```text
campc build tests/c_abi/camp-service-c-abi.campbuild
```

Run the emitted `camp-service-c-abi` artifact from `tests/c_abi/bin` using the
host's normal executable invocation. The build emits all headers below the
ignored `tests/c_abi/bin/build` directory; the C source includes only those
generated headers and links only normal static project references. This is the
same invocation model on macOS, Windows, and Linux; only the host executable
suffix and launch syntax differ.

Owner: camp-service maintainers. Revisit this exception when the Camp test
runner can compile and execute a foreign C caller as an `@test` fixture; until
then, this boundary test remains required by B5.9.
