# campc

The `campc` executable: one source file whose `main` hands the process arguments to `runCampCliArgs` of
[`camp-cli`](../camp-cli/README.md), the command-line library, and returns its exit code. It exists apart
from the library so that tests (`camp-scenarios`) link the commands without relinking a test build of the
executable.

Build with `campc build campc.campbuild` (add `--profile RELEASE` for the release binary); `tools/build-debug.sh`
builds the library first, then this project, and puts the Debug result in `projects/camp-compiler/bin/`;
`tools/build-release.sh` builds the release binary and installs it as `bin/campc` below the repository root.
