# Build files and configuration — `cli/05-build-files/`

- [x] **cli-05-01-configurationFailures** — Names the cause and the build-file line of each failure of build-file configuration: an unknown fact, a flag configured twice, one configured but never declared, formulas that refer to each other in a cycle and a malformed definition.
- [x] **cli-05-02-commandLineInput** — A command that names no input works on the only .campbuild of the current directory, as the bootstrap does: a directory with loose .camp files, with no .campbuild or with several is refused with the bootstrap's message, an explicit build file wins in every directory, and `campc --version` prints one line without a project.
