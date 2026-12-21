# camp-identity

The build identity of the installed compiler, shared by the `campc` and `camp-lsp` executables. Both pass it to the
compiler service so that a build reference one of them made is reused, not rebuilt, by the other.

The identity is a SHA-256 over the `camp` and `waystone` libraries beside the running executable (the executable itself is
left out), or the value of `CAMP_COMPILER_IDENTITY` when a harness sets it. It reads both libraries, so a process computes it
once and keeps it. The module is a static library of plain functions; it adds nothing to the `camp` library's API.
