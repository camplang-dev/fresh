# Camp Target Waystone Bridge

`camp-target-waystone` is the compiler-internal bridge from `camp-target` to
`wstn-target`. Its public module surface uses opaque owned handles and bounded
descriptors only, keeping Waystone behavior tables, callbacks, and native
target details inside this boundary. `camp-target` owns the compiler-facing
read-only façade.

The bridge loads built-ins followed by requested extensions, then freezes the
catalog. Its test-only fixture registers a compact extension in Camp so
extension vocabulary tests run through `@test` on every host without a shell
script or platform-specific fixture binary.
