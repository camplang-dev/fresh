# campc

The `campc` executable dispatches commands, handles command-line-only options, and prints results and
diagnostics. It uses the distributed Camp API in `camp-lib` and the distributed Waystone API.
`camp-scenarios` runs the installed executable.

Build with `campc build campc.campbuild --target host` and add `--profile RELEASE` for a release build.
`tools/build-debug.sh` places the Debug compiler in `projects/camp-compiler/bin/`.
`tools/build-release.sh` installs the release compiler and its shared libraries in `bin/` below the repository root.

## Build and run options

`build` and `run` accept a `.campbuild` project or Camp source files. `run`
also accepts a saved `.wir` image and looks for its compiled providers beside
the importing image and in the `--runtime-path` directories. Use
`--project-reference PATH.campbuild:static` or `:shared` for a source project,
and `--reference FILE.wir` for an already compiled provider.
A `--reference` is static unless `:shared` follows the file (`FILE.wir:shared`);
`:static` may be written and changes nothing. The file's name does not decide the kind.

`--natural-min BYTES` and `--natural-max BYTES` take 2, 4, or 8. They default
to 4 and 8. A command-line width overrides the corresponding build-file value.
The range affects what conversions the compiler accepts. A portable image
retains its assumptions and refuses a target outside them.

`--sourcefile-root PATH` can be repeated to select roots for relative
`caller(sourcefile)` paths. `--sourcefile-paths absolute` captures the source's
absolute path. If two files in one module capture the same relative path,
Camp reports both sources and that path. `--budget BYTES` sets the compiler
service's memory budget for a command.

## Tests and coverage

`test --list` discovers declarations without compiling their bodies. Normal
interpreted test runs can reuse a compiled harness when the build inputs are
unchanged. Changing a `--filter` selection does not rebuild it. `clean` removes
the harness with the other build outputs.

`cover --coverage-subject self` measures the project's production code. A
cover run can use a compatible compiled test harness. Coverage reports can
be written as `json`, `lcov`, or both with `--coverage-format json,lcov`.

## Test command parity

`tools/run-test-parity.sh` compares Fresh and Bootstrap using the fixtures in
`tools/test-parity-fixtures/`. It checks stdout, stderr, exit status, and parsed
manifest and result files. It ignores timing, harness artifact paths and other
compiler-specific fields documented by the runner. The fixtures cover test
outcomes, factory discovery and filtering, duplicate and long names, and
rejection of factory `out` parameters. The maintained CLI scenarios exercise
the installed compiler's command output and generated files.
