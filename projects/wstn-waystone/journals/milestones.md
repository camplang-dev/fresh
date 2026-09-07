# Waystone milestones

| Milestone | Revision | Lasting outcome | Qualification |
|---|---|---|---|
| B2 gate | `89489f7` | Versioned WIR container, metadata tables, verification, streaming JSON, lossless WIRS, and initial CLI | macOS, Windows, Linux |
| B3 gate | `d5220e1` | Immutable target catalogs, extension vocabulary, target binding, materialization, and combined Waystone library | macOS, Windows, Linux |
| B4 gate | `eebaaa9` | Persistent interpreter/runtime and complete released WIRS command workflow | macOS, Windows, Linux |
| B6.11 | `9e18465` | Cooperative cancellation; instruction, allocation, and frame limits; optional deadline polling | macOS, Windows, Linux |
| B6.12 | `aad5087` | Exact breakpoints and stepping, cooperative pause, reload resolution, and stop-scoped leases | macOS, Windows, Linux |
| B6.13 | `7e423cf` | Stop-scoped physical inspector snapshots, bounded value/raw-memory views, and read-only WIR evaluation validation | macOS |
| B6.14 | `3c13d15` | Compatible stable-slot replacement with retained old frames and bounded runtime event observation | macOS |
| B6.15 | `35d0b48` | Runtime/debug documentation and readiness gate, including deterministic ownership, replacement, inspection, CLI debug, and cross-platform stack safety | macOS 405/405; Windows 404/404; Linux 405/405 |

Canonical plan checkboxes and commits carrying `Beta-Stage` trailers remain the
authoritative stage-completion record.

B6.11 qualification used bootstrap `4de9071c1a129e70f8e6be0a24bf26e6c913b938`.
On each host, `campc test wstn-runtime.campbuild --filter '*B611*'
--test-result-format json` reported 7 passed, 0 failed, 0 invalid, and 0 errors:
macOS (`clang-macos-x64`), Windows (`msvc-windows-x64`), and WSL Linux
(`gcc-linux-x64`). The focused suite intentionally excludes the unrelated
10,000-call persistent-runtime fixture; the complete runtime gate remains B6.15.

B6.12 qualification used bootstrap `d40b4d2c64188694e46079bf735ce5cbe1402551`.
The complete macOS runtime suite passed 63/63, and the six focused B6.12 Camp
`@test`s passed on macOS (`clang-macos-x64`), Windows (`msvc-windows-x64`), and
WSL Linux (`gcc-linux-x64`). The focused set covers exact mapped stops, nested
and recursive stepping, reload resolution, native-call pause safety, and 1,000
pause/continue cycles; the macOS `wstn-tool` downstream build also passed.

B6.15 qualification used bootstrap `9d14aa738220b3dd374f1243ee8a7705075054ac`
at beta revision `35d0b48`. The 17-module matrix passed 405/405 on macOS
(`clang-macos-x64`), 404/404 on Windows (`msvc-windows-x64`; one POSIX-only
test is absent), and 405/405 on WSL Linux (`gcc-linux-x64`). After correcting
two Windows stack-portability defects, only affected runtime tests were rerun;
the Windows runtime total is the exact union of non-overlapping filtered Camp
`@test` batches. All hosts reported runtime implementation version 1, target
extension ABI version 1, and target catalog version 1 with 10 targets and one
loaded extension. The `wstn-lib` and `wstn-tool` builds, WIRS documentation and
interruption launchers, and CLI debug smoke passed on every host.
