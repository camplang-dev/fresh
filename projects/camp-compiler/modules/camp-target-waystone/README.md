# Camp Target Waystone Bridge

`camp-target-waystone` is the compiler-internal bridge from `camp-target` to
`wstn-target`. Its public module surface uses opaque owned handles and bounded
descriptors, keeping Waystone behavior tables, callbacks, and native target
details inside this boundary. It can lend a target context as a borrowed opaque
`nuint` for a live resolved-target handle; it never transfers ownership or
exposes the raw `TargetContext` type. `camp-target` owns the compiler-facing
façade.

The bridge also forwards Waystone's built-in host target name so `camp-target`
can resolve it without owning a second platform mapping.

The bridge loads built-ins followed by requested extensions, then freezes the
catalog. Its test-only fixture registers a compact extension in Camp so
extension vocabulary tests run through `@test` on every host without a shell
script or platform-specific fixture binary.

Direct static references: `camp-core`, `wstn-core` and `wstn-target`.
