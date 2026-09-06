# Waystone milestones

| Milestone | Revision | Lasting outcome | Qualification |
|---|---|---|---|
| B2 gate | `89489f7` | Versioned WIR container, metadata tables, verification, streaming JSON, lossless WIRS, and initial CLI | macOS, Windows, Linux |
| B3 gate | `d5220e1` | Immutable target catalogs, extension vocabulary, target binding, materialization, and combined Waystone library | macOS, Windows, Linux |
| B4 gate | `eebaaa9` | Persistent interpreter/runtime and complete released WIRS command workflow | macOS, Windows, Linux |
| B6.11 | `Beta-Stage: B6.11` | Cooperative cancellation; instruction, allocation, and frame limits; optional deadline polling | macOS, Windows, Linux |

Canonical plan checkboxes and commits carrying `Beta-Stage` trailers remain the
authoritative stage-completion record.

B6.11 qualification used bootstrap `4de9071c1a129e70f8e6be0a24bf26e6c913b938`.
On each host, `campc test wstn-runtime.campbuild --filter '*B611*'
--test-result-format json` reported 7 passed, 0 failed, 0 invalid, and 0 errors:
macOS (`clang-macos-x64`), Windows (`msvc-windows-x64`), and WSL Linux
(`gcc-linux-x64`). The focused suite intentionally excludes the unrelated
10,000-call persistent-runtime fixture; the complete runtime gate remains B6.15.
