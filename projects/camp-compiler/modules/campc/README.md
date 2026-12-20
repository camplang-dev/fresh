# campc

The `campc` executable dispatches commands, handles command-line-only options, and prints results and
diagnostics. It uses the distributed Camp API in `camp-lib` and the distributed Waystone API.
`camp-scenarios` runs the installed executable.

Build with `campc build campc.campbuild --target host` and add `--profile RELEASE` for a release build.
`tools/build-debug.sh` places the Debug compiler in `projects/camp-compiler/bin/`.
`tools/build-release.sh` installs the release compiler and its shared libraries in `bin/` below the repository root.
