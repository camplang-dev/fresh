# Camp CLI

`camp-cli` is the command-line library: every `campc` command, option and message. The `campc`
executable is the small project `../campc/`, which only calls `runCampCliArgs`; `camp-scenarios` links this
library and runs command lines in process. It is a thin Camp client of
the exported `camp-service` API: it creates a finite `BATCH_LEGACY` service,
opens a workspace, and projects syntax, compilation, and diagnostic queries.

## Editor analysis

`analyzeCampCliProject` (`src/camp_cli_editor.camp`) is the analysis `campc build` runs, with the text of open editor
documents in place of the files on disk, and it returns a `CampCliEditorProject` that holds the `ProjectAnalysis`. The
language server (`camp-lsp`) is its consumer; `campCliProjectListsFile` says whether a build file lists a source file.

## Debugger entry

`openCampCliDebugProgram` (`src/camp_cli_debug.camp`) is the build a debug adapter needs: it runs `run PROJECT` (or `test
PROJECT --filter ID` for one test) with debugging on through the same command code as `campc`, and, instead of running
the result, hands the compilation to a `CampCliDebugProgram` together with the service and workspace it was built in and
the path on disk of each source of the build. `findPhysicalPath` and `findLogicalPath` translate between the build's paths
and the editor's. The program owns all of it; the debug session over its compilation must be destroyed first. `camp-dap`
is its consumer.

A project that references other projects builds each of them with debugging too: a referenced build is always rebuilt (no
up-to-date shortcut), writes its module `.wir` as any build does, and keeps its compilation in the program, with its sources'
paths and the module name it is loaded under (`getReferenceCount`, `getReferenceCompilation`, `getReferenceName`).
`addReferences(session)` hands them to the debug session, which maps the frames of those modules to source. The debugger keeps
at most `DEBUG_MODULE_LIMIT` referenced builds.

## Build and run

```sh
campc build PROJECT.campbuild            # writes bin/wir/NAME.wir (see `--target` below)
campc build -o OUTPUT.wir PROJECT.campbuild
campc run PROJECT.campbuild [-- ARG ...]
campc test PROJECT.campbuild --list
campc run hello.camp
campc --version
```

### What a command works on

`build`, `run` and `test` work on the same inputs the bootstrap's twins take (steering 54):

- **A build file:** `PROJECT.campbuild`, as above.
- **Source files:** one or more `.camp` files or patterns in place of a build file. The project is the files, built with
  the implicit standard library, named after the stem of the first one (`sources` when every one is a pattern); it is
  the build file `NAME.campbuild` that exists only as text, in the current directory (the directory of the first file
  when it is an absolute path), so the patterns are relative to that directory and `bin/` and the test result files go
  beside it. A name that is a pattern matches what the build file's pattern would.
- **Build files are response files** (dev docs 02, "`.campbuild` Files"). A `.campbuild`, bare or as `@file`, expands in
  place with the paths inside it rebased to its own directory, and combines with `.camp` sources and other build files
  in any order: `campc run app.campbuild extra.camp`, `campc run extra.camp @app.campbuild`. The command line becomes
  one build file that exists only as text, `@app.campbuild` and `extra.camp` on two lines, so `@other` and `@?optional`
  includes, the implicit library and every rule of a build file apply to it. `@?file` on the command line is an
  optional include. A build file named twice (`p.campbuild ./p.campbuild`) counts once. The first build file named is
  where `bin/`, `bin/references` and the test result files go (`sub/bin` for `sub/app.campbuild extra.camp`), as the
  bootstrap's do; a lone `.campbuild` or `@file` is the input itself, as before. The paths of one command line are all
  relative to the current directory or all below the directory of the first one, when that is absolute. A `.wir` or
  any other file named with them is refused (the bootstrap ignores it).
- **A named file that does not exist is an error** (`the build file X was not found`, `the source file X was not
  found`). The bootstrap agrees for a missing `.camp` file (`Source file 'X' could not be found.`, since dev BUG-627
  was fixed), but it still ignores a missing `.campbuild` and a missing `@file` on the command line (dev BUG-633); beta never does.
  `@?file` may be missing.
- **Nothing:** the only `.campbuild` of the current directory, when it holds exactly one and no loose `.camp` file. A
  `.camp` file is never selected, so a directory with `p.campbuild` and the `x.camp` it lists is refused; with the
  sources in a subdirectory the one build file is used. The refusals are, with exit code 1 and the bootstrap's words:
  no `.campbuild` ("Specify a .campbuild file or source file. The current directory does not contain a .campbuild
  file."), loose `.camp` files ("Specify a .campbuild file or source file. The current directory contains .camp source
  files, so no implicit .campbuild target was selected.") and several `.campbuild` files ("Specify a .campbuild file.
  The current directory contains multiple .campbuild files."). `parse`, `analyze` and `metadata` take the same rule
  when they name no input (`analyze` takes only a source file, so it then says so); `api compare` always names two.

A source that several inputs reach counts once, as in the bootstrap: `main.camp` listed in two build files, in a build
file and again on the command line, twice in one build file, or matched by a pattern and named, is one source, and so
is one file written two ways (`main.camp`, `./main.camp`, `sub/../main.camp`, or `../main.camp` from a build file in a
subdirectory). Beta no longer reports `duplicate source` for any of these; the diagnostic remains only for a loader
that is handed one document twice. An absolute path and a relative path to the same file are different inputs here
(the command line refuses mixing them), and the bootstrap does not join them either (its message is `Duplicate symbol
name`).

Single-valued options (`--name`, `--out-dir`, `--sourcefile-paths`, `--target`, `--explicit-within` against
`--implicit-within`, `--explicit-requires` against `--implicit-requires`, and beta's `--natural-min` and
`--natural-max`) take one value at one level. Two different
unconditional values are the diagnostic `BUILD_CONFLICTING_OPTION` (exit code 1), whether they are in one build file,
in a build file and what it includes with `@`, or in build files named together on the command line; the message
names the two options (`--name conflicts with --name given earlier at the same level: ...`) and the related location
is the earlier value. The same value twice is accepted. A command-line `--explicit-requires` or `--implicit-requires` and
one in the build file named on the command line are at one level too, so different modes are `BUILD_CONFLICTING_OPTION`
(the bootstrap rejects them the same way); a command-line `--requires` joins the module requirement of the build file's own.
The same precedence applies to `--explicit-within` and `--implicit-within`. They select the root module's default
allocation policy; a per-file `#within` overrides that default. Each dependency and the standard library keeps its own policy.
A command-line `--sourcefile-paths` is at the same level as
the build file's, so a different style conflicts too (`campc: --sourcefile-paths conflicts with --sourcefile-paths
from the build file`). `--test-output-dir` and `--test-result-format` may be given twice: the same value is accepted
and two different values are an error (`campc: --test-output-dir conflicts with --test-output-dir given earlier on
the command line`, exit code 1, after the input is chosen), the values compared as written, so `r` and `./r` differ,
as in the bootstrap; any other repeated command-line option is still refused by the parser, even with the same value
(exit code 2). `--artifact` is last-wins, as in the bootstrap (dev `b040d823` says so), and the list options
(`--declare`, `-c`, `--sourcefile-root`, ...) accumulate. A value in a conditional directive (`--target{OS_WINDOWS}
...`) is not compared. The `#build` level below these is described under "Build options in a source". The
bootstrap's message is `command line: --name conflicts with --name from command line.`; for build files named
together on the command line beta's carries no file location. `--out-dir` values are compared rebased to the
directory of their build file, so `a` and `./a` are the same value, as inside one build file in the bootstrap, and
build files named together on the command line agree (the bootstrap compared them as written until dev BUG-629 was
fixed). Paths that leave the
current directory with `..` in a source pattern are refused by the build model, in a build file as well.

Beta keeps its own design where it differs from the bootstrap: a build with no `--target` writes a portable `.wir`, to
`bin/NAME.wir` unless `-o OUTPUT.wir` names the file (source files as for a build file), so `campc build hello.camp` does not write
`bin/<target>/hello`; `run` interprets the program, so it writes nothing under `bin/`; and the bootstrap's `dump`, `restore` and
`package` commands have no beta twin.

`campc --version` prints one line, `v<version>+<commit>`, and needs no project and no `CAMP_HOME`. The version number
is `campCliVersionNumber()` in `src/camp_cli_compiler_identity.camp` (`0.1.0-beta`); the commit is the first word of
`campc.stamp` beside the compiler (`tools/stamp-compiler.sh`; `+dirty` is kept), and `dev` when there is no stamp or it
says `unknown`. `campc help` lists the option.

`build`, `rebuild` and `clean` print progress by default. `run`, `test` and `cover` print it only with
`--verbose` (`-v`). Progress goes to standard error as steps start: local `HH:mm:ss`, the
artifact's module name, and `compile`, `generate C`, `C compiler (N files)`, `archive`, `link`, `run tests`, or
`up to date`. One file uses `(1 file)`. The last line says `done in 1.2s` or `failed after 1.2s`; a failure
before any step has no last line. `run` prints its build summary before the program starts, so the program's
exit status does not turn a successful build into a failed build summary. Tests print the summary after results.
Same-named results acquire their artifact-directory suffix when the second one appears. `--quiet` (`-q`)
suppresses progress and the summary throughout project references; diagnostics, test results and program output
are preserved. `--verbose` also prints generated-file notices; `-q -v` keeps those notices while hiding progress.
The root command controls presentation throughout its project references. Editor and package clients request
quiet when invoking the build library internally.

`build`, `run`, `test` and `cover` accept `--timing`, off by default. The final report goes to standard error,
starting `Timing: cli ... <seconds>s success` (or `failed`), followed by each module's load, parse, bind, lower and
WIR-emission times. Native builds also report C generation, native preparation, actual C-compiler children,
archives and links; execution is reported separately for programs and tests. Only phases that ran are listed;
a reused project lists load and `up to date`. Times are monotonic elapsed wall time, to three decimal places.
Module times exclude work in nested dependency builds; the command total also includes setup and cleanup.
The flag changes no build identity or output artifact and is independent of progress and `--quiet`. An unavailable host clock
or timing storage reports `Timing: unavailable` without changing the command result.

`build`, `run`, `test` and `cover` also accept `--verify`. Ordinary commands trust producer-written content hashes;
they retain container bounds, version checks, missing-file errors and target/ABI compatibility checks.
`--verify` requests content re-hashing, WIR verification and complete Camp metadata validation for inputs and outputs.
The invocation retains successful checks with its immutable captures. Package restore, install/upgrade and
`package verify` always request full checks. Generated-C content edits are ignored by ordinary reuse; a missing
file or completion stamp still requires regeneration.

`build` loads the closed static project graph through the existing build-model
loader, compiles the closed project, and writes portable WIR by
first writing a sibling temporary file and then replacing the requested output.
A static project reference receives the final flag formulas for its own dependency
closure, including choices in the parent's build file. Target atoms stay symbolic;
parent and sibling flag declarations stay outside the child's visible declarations.
Compilation or writing failure preserves any previous output and removes the
temporary file it created. A pre-existing sibling temporary file causes a safe
failure and is never removed as though this invocation owned it. `build` never
restores packages.

Managed WIR outputs carry their build facts in the optional 192-byte `BUILD_RECORD`
container section, published atomically with the image. Its combined compile key
includes dependency APIs; its full-input key supports `rebuild`. Unchanged `build`
reads only the header, section directory and record. A dependency-body change can
refresh those facts without recompiling the consumer or changing its program
content hash. An absent, damaged or obsolete record requires compilation. There
is no WIR `.campc-build` sidecar. The interpreted test cache uses the same WIR container and record.

For a native target, source project references select their own checked native
publications for the consumer's target and profile. Static edges retain the
scope's final symbolic flag formulas. A shared edge starts a separate scope and
binds the producer's selected companion; private dependencies and flags stay
inside that scope. Unchanged valid publications are reused before C-tree
regeneration. Changed own code or dependency APIs require compilation; changed
link inputs require linking. `--verify` refuses damaged publications with an explicit producer-build recovery instruction.
The selected closure's required file presence is checked before linker and archiver
children; successful content checks belong to the invocation's immutable captures. Shared runtime files are copied beside the executable. This runtime
copying and the current runtime search-path policy are temporary until after the B10N gate.

A native library has one folder for each final configuration: its module, target, final flag values, artifact kind
and profile name it, and no folder under `bin/` is a hash. Two scopes that reach the same final values hold one
library, not two: the first one built serves them all, and no diagnostic is needed because nothing differs. They
share the folder and the files in it, so a library built for the outermost scope is the one an inner scope links
whenever their final values agree. Two different producers that would publish into one folder and file are refused
with a message naming both, never moved into a second folder. Reuse compares stored identities; `--verify` also
checks the publication's contents.

For a native build, static portable WIR references also build or reuse checked
native libraries. Each image keeps its producer's recorded flag formulas;
consumer definitions do not configure it again. Selected code imports determine
the provider order and check recorded interface identities before generation.
Missing providers and cycles name the consumer and required inputs.

For native targets, package `:shared` prepares a shared library from a private
closure of locked WIR dependencies. The consumer binds its selected root
interface. Private dependency declarations and flags stay inside that closure;
its static dependencies belong to the shared library. A separately selected
static instance in the consumer has independent data. Required shared runtime
files are copied beside the executable.

Installed WIR keeps its recorded flag formulas in every scope. Consumer
`--configure` does not rewrite an installed image or use optional package
sources. Parent-formula inheritance applies to source projects compiled in the
scope. Locked payloads and package manifests remain inputs to native preparation.

`--api-only` declares that a module supplies declarations and no implementation.
Use it in the producer's build file or on its build command. A normal build
writes the module's WIR interface. `campc build --target c99` writes its C header
instead. Both builds reject implementation declarations, and the compiler
rejects requests to run the module or produce a native artifact from it.
A native consumer can use the installed WIR interface to obtain the C header
for its selected build without rebuilding the producer.

Package references also accept `:api`. Their interfaces take part in ordinary
type and import checking, with an explicit declaration-only role retained by
the compiler service. C declarations use the canonical static dependency-header
ABI, including function conventions and data qualifiers. No package definition,
initializer, archive or automatic link input is generated. A native program
that uses the API supplies its implementation explicitly with `--link PATH`;
without it the C linker reports the missing implementation. Project references
continue to refuse `:api`.

API preparation itself invokes no C toolchain and writes nothing: a `:api` reference reads its declarations
straight from the package's `.wir`, builds no library and creates no folder. The current source recomputes its typed
associations and naming plan from that image. Portable C preparation retains conditional API declarations rather
than selecting the current host.

Use `--reference FILE.wir` with a saved declaration-only interface and
`--link PATH` with its existing native library when the producer sources are
unavailable. Keep bindings used by one project in its ordinary source, or
publish reusable declarations from an `--api-only` module.

Native builds of everything the build's own projects do not make go side by side in one flat folder of the root
consumer's target folder: `build/deps/<module>[_<version>]_<static|shared>/`. An installed package adds its version, a path-named `.wir` or the bundled library adds none. Nothing nests, so a
shared package's private dependencies sit beside it rather than inside it. A folder is the artifact directory itself:
its files are the library, its `.wir`, manifest and input record directly, with the toolchain work in `build/`.
Bundled Std builds in the compiler installation's `lib/std/bin/<native target>[_<flags>]_static_<PROFILE>/`; if that
installation is read-only it falls back to `build/deps/std_static/` of the consumer. Package sources, payloads and
locks are not build outputs.
The native C tree and canonical header are under `build/src/<module-name>/`.
Every build that writes a native target folder (programs, static and shared libraries) and every `clean` of it takes the lock
`build/publish.lock` in the folder's work folder; a read of a finished publication does not. The file names its owner by process
identifier and start time. A second process waits while the owner lives, and after a few seconds says on the error stream which
process it waits for. A lock whose owner is gone, or whose identifier a newer process now has (the start times differ), is taken
over at once; a lock is never taken over for its age. A folder that cannot be written (a read-only installation) is built without a
lock. `clean` removes the lock with the folder.
A module's static library for a flagset lives once in the module's own folder, `bin/<target>[_<variants>][_<flags>]_static_<PROFILE>/`,
and every consumer with that flagset links it. The folder name carries the settled flag names, not their formulas. The compiled
objects are kept under the digest of the generated C tree, the toolchain and the target's facts: a consumer that writes
`FAST=true||false` where another wrote `FAST=true` regenerates the C (its image differs), finds the same tree and reuses the objects;
only the archive and the manifest are written again. A formula over target facts (`FAST=SYSABI_DARWIN`) writes
those facts into the tree's per-target settings, so its tree is a different one even where the value is the same.
With `--verify`, a damaged native publication refuses reuse. Rebuild a source producer explicitly;
for a fixed portable image, remove its derived cache directory and rebuild the
consumer. The original image and package payload stay intact.

Portable project builds read the producer's saved API summary before loading its image. An unchanged managed
output is checked for presence; compilation or execution loads the images it needs. Within one command,
reference collections borrow immutable cached images and the bundled standard library is captured once.

An interpreted `run` builds or reuses the root project's portable WIR by the same compile-key rules as
`build`. Its build record compares stored keys and requires the output to exist; `--verify` checks its contents. The current invocation
supplies the selected dependency images. The compiler service selects the host target, creates one
persistent in-memory Waystone execution session, starts it with the program arguments, and resumes
that same session through paused events until the entry completes. The entry may return `int` or
`void` and take no parameters or one `string[]` parameter. For a string-array entry, `args[0]`
is the spelling of the input on the command line. Subsequent entries are the arguments after `--`,
including empty strings and values that begin with `-`. The separator itself is omitted.
This invokes no C compiler or
Waystone process. The whole language the compiler lowers is runnable; a source error, an
unsupported entry signature or a target that lacks a capability produces
structured compiler diagnostics before an artifact or session is published.

`Console.writeLine` comes from the synchronized standard library (see
[The standard library](#the-standard-library)) and writes through the host's
native providers; program output is streamed to process stdout rather than
retained in a CLI result. Compiler diagnostics and command failures are written
to stderr.
A completed `int main()` result is the process exit status (`42` for the
canonical program); compiler or runtime failure is `1`, and command misuse is
`2`.

`--target` selects what a command produces (`build`, `run` and `test` take it; `parse`, `analyze`, `metadata` and
`api compare` reject it, and the message names `waystone materialize --target`, which shows another target's layout):

- No `--target`, or `--target wir`: portable WIR. `build` writes the `.wir`, `run` and `test` interpret it.
- `--target c99`: `build` generates the portable C tree of the program and prints the path; no toolchain runs. The tree is
  `bin/c99[_<flags>]/<name>/` in the output root (below). Each module owns its complete tree, so modules can share an
  output root. `<flags>` are the program's configured flags joined by `_`; Camp has no
  profile yet, so there is no profile part. These per-flagset C trees, including the current naming for formula settings,
  are temporary until after the B10N gate. Beside the files of the tree it keeps a `stamp` (the SHA-256 of the images, the
  commit of the compiler and the digest of the tree's manifest). A later build reuses the tree when the stamp still names the
  same stored image identities and compiler and the manifest's files exist; `--verify` also checks their contents. A compiler of unknown identity always writes the tree
  again. The tree is complete when its stamp exists: it is written beside the final directory and moved into place, and the
  stamp is removed before regeneration and written last. A build never writes an object or a log into it. `-o` does not apply and `run --target c99` has nothing to
  run. Source delivery supports static references. A shared reference is refused with a diagnostic naming hq#801,
  which tracks portable delivery of separate shared scopes.
- `--target host` or a native target: a native program or library. A native target names its C compiler and its platform,
  as the bootstrap spells it: `clang-macos-x64`, `clang-macos-arm64`, `gcc-linux-x64`, `gcc-linux-x86`,
  `gcc-linux-x64-musl`, `gcc-linux-x86-musl`, `msvc-windows-x64`, `msvc-windows-x86`, `msvc-win16-x86` and `wasm32-wasi`.
  `host` is the host's default compiler. A plain platform name such as `macos-x64` is refused with the name to use:
  `target 'macos-x64' names no C compiler; use clang-macos-x64`. The catalog, the C trees' `settings/<target>.h` files and
  `--variant` lookups keep the platform names. `build` makes the tree as above, compiles and links
  it with the target's C toolchain and puts a program at the top of `bin/<native target>[_<flags>]_<PROFILE>/` (`-o` names the
  file instead). The objects, the libraries of referenced modules and the tool logs are in that folder's `build/`, and the
  artifact is built in `build/product/` and moved to its place when the toolchain has succeeded, so a module may be named
  `lib` or `obj`; one named `build` is refused, because its file would be that folder. A program is `<name>` (`<name>.exe` for
  Windows). A library (`--artifact static` or `shared`) uses a separate
  `bin/<native target>[_<flags>]_static_<PROFILE>/` or `bin/<native target>[_<flags>]_shared_<PROFILE>/` folder.
  Native flag suffixes use the selected target's facts when comparing final values with their defaults.
  It is `lib<name>.a` (`<name>.lib` for Windows), `lib<name>.dylib` or
  `lib<name>.so` (`<name>.dll`, with its import library `<name>.lib`). Its one public header is
  `build/src/<name>/<name>.h` inside that artifact directory, with no copy beside the binary. Package the desired binary with that header.
  For a static C consumer, uppercase the module name, replace non-ASCII letters/digits with `_`, prefix `_` for a
  leading digit and append `_STATIC`; define that macro before including the header.
  Windows shared imports are the default. The generated build instructions name the exact flag.
  This header location and `<NAME>_STATIC` convention are temporary until after the B10N gate.
  Libraries retain their portable source image at `build/<name>.wir` inside the artifact directory and publish matching `<name>.static.wir` /
  `<name>.shared.wir` companions and `.manifest` sidecars beside the native files. The manifest identifies the exact
  source, selected target/flags, C compiler/profile, native file bytes and relative canonical-header path/digest.
  The `.inputs` sidecar binds tracked producer inputs to that manifest and header. Publication stages the native
  files and sidecars, commits the manifest last, and restores prior files if commit fails or is cancelled.
  This companion and manifest arrangement is temporary until after the B10N gate.
  Static and shared outputs coexist without rewriting one another's publication; header bytes depend only on source and flags.
  Explicit `-o PATH` and direct `--out-dir path/.` destinations keep their exact locations. If the binary folder is
  outside the C-tree output root, its manifest omits the optional header row and no `.inputs` cache record is kept.
  Automatic graph references use computed in-root publications with both; a missing record requests a producer build.
  A shared library holds its selected static closure. A static library holds one image; its consumers link its dependencies
  separately, and no merged archive of a program's modules is published. A C program that links a multi-module Camp
  program statically links every module's library from that module's own `static` folder, the standard library
  included, with each module's header: the library of a module that uses another comes before the other's, and
  `std` comes last. The portable C tree's `README.md` lists its provider archives in link order.
  The immediate native build of a static C tree publishes the requested module's archive. Build each provider
  as its own module and supply its archive to the consumer after the archives that depend on it.
  `run` builds a program and runs it with this process's streams;
  its exit status is the command's. A failed or cancelled build leaves no artifact there, and a missing toolchain is an error
  that names `campc run`, which runs the program without one. Not available yet (B10N.8): a target other than the host's,
  `--arg`, `-f`, and `test` and `cover` for any native target.

On Windows, run `vcvarsall.bat x64` or `vcvarsall.bat x86` in your shell before building for that MSVC target.
Fresh uses that environment when `VSCMD_ARG_TGT_ARCH` (or `Platform` when the former is blank) matches the target
and `cl`, `link` and `lib` are on `PATH`. An x86 build from an x64 prompt needs x86 setup. Fresh can run setup
for its child tools as a convenience, but warns because setup is slow and may be repeated on every command.
Within one command, modules and Debug/Release selections share the discovered tools and compiler banner for
the same target; their profile identities and build flags remain distinct.

The output root is `bin` beside the build file, or the build file's `--out-dir`. `clean` removes the folders a build
writes, recognized by their names alone; direct destinations preserve unrelated files. Every target has a folder in it:

- `bin/wir[_<flags>]/` holds a project's portable `NAME.wir` when `build` has no `-o`, and the ordinary root image
  reused by interpreted `run`. Portable output has no profile and no link kind. Each project reference keeps its own
  result beside its own build file, with its selected configuration. `-o` names only the root project's output.
  A read-only project artifact directory uses the same-named folder under the root project's output root.
- `bin/c99[_<flags>]/<name>/` holds each module's C tree and `bin/<native target>[_<flags>][_static|_shared]_<PROFILE>/` the
  native program or library, as above, with `build/deps/` holding the dependency libraries it needs.
- `campc run` and `campc test` use referenced projects' own portable artifact directories, and write test files to
  `bin/wir[_<flags>]_TEST/` (`campc cover`: `..._COVER/`; see "Artifact directory").

A direct output folder (`--out-dir path/.`) has no shared root: the project's `NAME.wir`
and program go in that folder. Native work is separated by target,
flags, artifact kind and profile under `build/`; each work directory holds its
C tree in `src/<name>/`. Standalone C99 delivery keeps its own tree under
`build/c99[_<flags>]/<name>/`.

Compilation reuse has a key for the module's own sources, compiler program identity, target, configuration and
dependencies' published Camp APIs. Documentation and private dependency bodies do not change that API key;
declaration order remains significant. A separate complete-input key lets `rebuild` recompile a consumer after
a transitive body change. An ordinary `build` recompiles that dependency and relinks programs without compiling
unchanged consumers. Static archives contain their own objects and are not rewritten for dependency body changes.

Native object compilation, linking and the unchanged root action keep their checked decisions together in
`build/inputs.stamp` inside each native target/profile folder, including static and shared library folders.
Entries distinguish modules and stages; replacing or invalidating one preserves the others. No root-action
receipt is written beside the program. A missing or invalid object entry recompiles; a missing final output or
invalid link entry relinks with the retained valid objects. The C source-delivery tree keeps its completion stamp.
Shared-runtime copies are checked by content even when compilation and linking are reused, including beside an
explicit `-o` executable. Private producer input records may be discarded before provider selection. Missing
publications fail the build; content damage is checked with `--verify`.

Artifact folders are recognized from native targets, the build graph's flag names, library kind and profile; no folder
carries a hash or an ownership marker. `clean --target X` removes `bin/X…/` whole, including partial output and any user
files placed inside it. A bare `clean` removes every recognized folder of the project graph, then the output root if
nothing else is left in it. Unrelated folder names and arbitrary nested folders are preserved.
For `--out-dir path/.`, `path` itself and unrelated files there are preserved. The module's own files there (the
program or library, its `.wir`, manifest and input record, and its portable image) are removed by name; its named
native work folders under `path/build/` and its module's `path/build/c99[_<flags>]/<name>/` tree are derived folders:
`clean` deletes each selected folder whole. It removes `path/build/` only when empty, preserving another module's C
tree and unrelated files under `build/`. A file named with `-o` on the `clean` command line is removed too.
A `cache/` folder of an older layout beside the artifact folders is never read or removed: `clean` reports it once
and leaves it. The dependency folders are inside the target folder, so they go with it.

`clean` reads the project-reference graph without compiling sources and removes every recognized target/profile variant
unless the command line explicitly selects a target. It does not implicitly clean installed packages or bundled
libraries. Cleaning a bundled library's own project also removes its `lib/std/bin` build folders.

`-p`/`--profile DEBUG|RELEASE` (default `DEBUG`) is the profile of the C toolchain for a native program, and ends its folder's
name. `--target host` no longer means "interpret on this machine".

Both commands accept repeatable `--waystone-extension PATH`,
repeatable `--import [NAME=]LIBRARY`, `-d`/`--declare NAME=EXPRESSION`,
`-c`/`--configure NAME=EXPRESSION`, and `--budget BYTES`. `--import` supplies
a native provider. An omitted name defaults to the basename through its first
dot, and a build-file import is selected only when its final configuration
predicate is true. `BUILD_AOT` applies only to native import conditions.
It is true when building a native artifact and false when interpreting.
Use `--import{!BUILD_AOT} NAME=LIBRARY` in a build file for an interpreter-only
provider. Interpreted execution opens providers once per session. A foreign
`@import("name")` selects a provider, while an unqualified foreign symbol must
exist in exactly one active provider. Native Windows builds inspect DLL exports to generate import libraries;
POSIX builds pass the selected libraries to the linker without loading them and report its link failures.
Portable WIR records the logical import for selection by its consumer.
For native builds, repeatable `--link`/`-l PATH` passes an explicit object,
archive or import-library file to the linker without inspecting DLL exports or
adding a language-level import. Command-line paths are relative to the working
directory; build-file paths are relative to that build file and conditional
directives use its final configuration. Selected raw-file contents join native
build fingerprints. The option requires a native target.

Repeat `--runtime-path DIRECTORY` on the command line, in a build file, or in a `#build` directive to search for
WIR modules in that order. The same option adds loader search directories to native executables and shared
libraries on Linux and macOS. Paths starting with `$ORIGIN`,
`@loader_path`, or `@executable_path` pass through to the linker. Other relative paths are resolved from the working
directory, build file, or source file that supplies the option. The generated C99 Makefile carries the same explicit
paths for Linux and macOS. Loader-relative forms apply to their corresponding platform. Windows uses these
directories for WIR modules only.
A native build warns once for each external shared-library path it cannot reach through the output's loader search.
On macOS this check uses the library's install name. If no inspection tool is available, use verbose output to see
that the check was skipped.

The build-argument grammar also reserves `--framework`/`-f`, `--reference`/`-r`,
and `--include`; each currently gives an explicit owning-stage
diagnostic rather than being ignored (`-f`: B10N). `-r`/`--reference` binds a compiled `.wir` (below). In a build file the same
checks are reported at the directive as `file(line,column): error: message`: `--project-reference` takes only a
`.campbuild`, `-r` only a `.wir`, and a missing referenced build file is named. `--project-reference` takes the forms
the bootstrap documents (dev docs 02, "Project References In Build Files"): the `.campbuild` file, the path without
`.campbuild`, a directory (the build file named for it, else its only `.campbuild`), an absolute path, and any number
of `..`, with `:static` or no link kind; `camp_cli_reference_paths.camp` rewrites the other forms to the relative
`.campbuild` path as a build file is read. A reference that climbs out of the logical `beta` root makes the load start
again with anonymous ancestors (`above/__up/...`) above `beta`; only such builds carry them in their logical paths.
On the command line of `build`, `run` and `test` it is a line of the text that stands for the inputs, so it needs an
input (a `.campbuild` or `.camp` files). In build files, named options may carry
`{CONFIGURATION_EXPRESSION}` (except `--declare`); quote compound expressions.
Argument-file edges in `.campbuild` processing use `@path.campbuild` or
`@{TARGET_EXPRESSION}path.campbuild` and are evaluated before project flags. No target is selected
when a build is read, so every target fact is false in `TARGET_EXPRESSION`:
`@{OS_WINDOWS}windows.campbuild` is never read and `@{!OS_WINDOWS}posix.campbuild` always is.
Request cancellation is injected through the CLI adapter/service boundary; it
is not a separate user-facing command-line option.

`--variant NAME` selects a variant of the target for `build`, `run` and `test`: on Windows, `unicode` (the
default, as in the bootstrap) or `ansi`. Repeat it to give one for each group of variants. It is also a build-file option and a `#build` option; the
command line's names replace the build file's, which replace those of `#build` lines. The names are looked up on the
selected target (`--target`, else the host); an unknown name, or two different names of one group, is an error. The root
project's choice applies to every project it references, whose own `--variant` is not read. A `--variant` takes no
condition. Portable WIR is the same for every variant, so a `.wir` build only checks the names. A native build with a
variant that is not the default has its own folder, `bin/<native target>_<variant>[_<flags>]_<PROFILE>/`; naming the default
is the same as naming nothing. `build --target c99` writes one tree for every target, so its names are looked up among
the variants of all targets and apply to each target that has them; a name that is every such target's default changes
nothing, and any other puts the tree in `bin/c99_<variant>[_<flags>]/` and records it in the tree's stamp (`variants
<names>`), so switching variants never reuses the other's tree. `clean` accepts the option and removes every variant's folders.

`--natural-min BYTES` and `--natural-max BYTES` (2, 4 or 8; default 4 and 8) set the width range a compilation
assumes for plain `nint` and `nuint`, on every command that compiles. A conversion into `nint` must hold for the
minimum and one out of it for the maximum. The options change diagnostics, never layout or execution, and a
command-line value wins over the root build file's directive of the same name. The range is written into the `.wir`
as bound constraints (`sizeof(nint)` at least the minimum, at most the maximum, and at least `sizeof(void*)`), so a
target whose natural integer lies outside it is refused when the image is bound, at `run`, `test` or any later load,
and the refusal names the options that set it. The width range a check used for a type specifier (`_far`, for
example) is recorded the same way, and a target that gives the specifier a width outside it is refused too. Each image
is checked on its own. A default build
therefore refuses a 16-bit target; build with `--natural-min 2` to target one.

`caller(sourcefile)` captures each source's path relative to the directory of the `.campbuild` that owns it
(semantics 14, "Caller Capture"). `--sourcefile-root PATH` (repeatable, on the command line for the root module and
in any `.campbuild`) replaces that directory with the given roots; the longest root that holds a file wins, a file
outside every root has no capture (so `caller(sourcefile)` at a call in it is rejected like any argument that cannot
be supplied), and two files of one module that capture the same text are an error. `--sourcefile-paths absolute`
captures absolute paths and ignores roots; `relative` is the default. Command-line values are relative to the
working directory, build-file values to their build file. A referenced project keeps its own policy, as it does in
the bootstrap, where it is a separate build: the command-line options reach only the root module. Paths are
compared lexically (no symbolic-link or case folding), and a `{CONFIGURATION_EXPRESSION}` on either option is not
evaluated. The compile call passes the text as `CompilationOptions.sourceCaptures`; without it the capture is the
document's logical path, as before.

## Help and init

`campc help` lists the commands; `campc help COMMAND` and `campc COMMAND --help` list one command's options. An
option that is accepted but not available yet says so and names the stage that delivers it. `campc init NAME`
creates the new directory `NAME` with `NAME.campbuild`, `src/main.camp` and `src/tests.camp` (one `@test`), and
never overwrites: an existing `NAME` is reported and left alone. The project runs and tests with
`campc run NAME.campbuild` and `campc test NAME.campbuild`.

### Restore (B10P.2)

`campc restore PROJECT.campbuild [--use-source NAME LOCATION]... [--upgrade [NAME]] [--offline] [--dry-run]` is the one command that
installs packages. It reads the root module's `--use` directives from the build file and source preludes (a conditional `--use{FORMULA}` counts too, so the lock serves
every configuration), keeps what `packages.ini` already locks unless `--upgrade` names it, and for every other package selects the
highest unyanked version a directory feed lists. It checks the ZIP hash and verifies the image and package manifest,
then installs the directory at `packages/NAME/VERSION/` and writes `packages.ini` last. The built image is at
`bin/wir/NAME.wir` inside that directory. Restore follows the manifest's `use` list. A source-only ZIP needs to be
published again with fresh so it includes the image. `--offline` uses only the project's installed packages.
`--dry-run` writes nothing. Build, run and test consume installed packages.
A missing or mismatched entry names this command. `--use-source NAME LOCATION` takes two arguments on the command line.
In a build file or `#build` line, omit `LOCATION` to refer to an already configured source. Feed declarations accumulate.
Relative locations resolve from the file containing them, or from the working directory on the command line.
`https://` URLs keep their spelling. The CLI currently supports directory feeds (queue Q-12).

### Package (B10P.3)

`campc package PROJECT.campbuild [-o DIR] [--dry-run]` builds `NAME_VERSION.zip`, in `bin` beside the project
by default. The ZIP contains project files and `bin/wir/NAME.wir`, whose `camp.package` metadata keeps the
manifest and doc comments. The project needs files under `src/` so the bootstrap can install it from the same ZIP.
Packing excludes generated `bin/`, `cache/`, `pub/`, `packages/` and `packages.ini`. It sorts paths and uses fixed
timestamps. The authoring `package.ini` records `name`, `version` and optional `identity`, `description`, `license`
and `source-url`. An unknown or repeated authoring key is refused. Fresh mints a missing identity and records it
after packing. A package may not reference a project or image outside itself. The project's `--name` must match
the package name.

`campc package verify FILE.zip` checks the ZIP and image as restore does. `campc package publish FILE.zip --to DIR`
writes the ZIP and then updates the bootstrap-compatible `versions.ini` under the feed's publish lock. A published
version is never replaced.
`campc package yank NAME VERSION --reason TEXT --in DIR` and `unyank NAME VERSION --in DIR` (both take `--dry-run`) mark a version, which blocks only new selection; locks that already
name it keep working. `https://` feeds are not available yet (queue Q-12).
The scenario group `camp-scenarios/cli/06-packages` runs these commands end to end (pack, publish, restore, consume, refusals, yank).

### Build options in a source (B10P.4)

A source prelude can give several build-file options on one line, for example
`#build --nostdlib --declare FLAG=true`. Relative paths resolve from the source file.
Source paths and `@` response-file includes belong in build files or on the command line.
Each option keeps its source location, and a pragma after the prelude is a diagnostic.

The build file and command line override single-valued source options. Conflicting
source values report both locations, and repeatable options accumulate.

### Differences from the bootstrap `campc`

- A diagnostic whose position lies in the interface of a referenced module, whether a project reference or a `-r` `.wir`, reads `<interface of NAME>(line,column): error: message [declaration 'X' of module 'NAME']`: the position is measured in the interface text that `campc metadata camp` prints for that module, not in any source file.
- `-r`/`--reference PATH.wir` (and a root build file's relative `--reference`)
  binds the interface a compiled `.wir` records. Calls become module imports;
  the file is never rebuilt. Missing, corrupt, incompatible or nameless images,
  a project passed to `-r`, and duplicate module names are errors naming the
  input and the fix. Its module dependencies resolve from explicit `--reference` files,
  then beside the importing image, then in each `--runtime-path` directory. The image
  records module names and interface versions. Project references and restored packages
  supply their own paths. Content hashes join build fingerprints. `run` and `test`
  load implementation references beside the program; API-only references supply
  declarations and are excluded from executable loading.
- `--use NAME[@VERSION][:static|:shared|:api]` binds a locked installed package. The CLI
  reads `packages.ini` beside the build file and compares the installed
  `packages/NAME/VERSION/bin/wir/NAME.wir` package's identity, version and stored image hash, together with its
  Camp/API-schema/WIR contracts. Reading never restores or downloads a package;
  an unavailable or invalid package names `campc restore`. A conditional
  `--use{FORMULA}` is read only when its final configuration selects it.
  The manifest's `use` dependencies come from the same lock, each image once.
  A command-line `--use` becomes a directive in the command line's build text;
  its lock is in the working directory. Restore reads build files, so record
  that use in a build file before restoring it. `--framework` still waits for B10N.
- There is no `check` command: use `build -o`.
- `build` writes portable WIR to `bin/wir[_<flags>]/NAME.wir` in the output root (the project's `--out-dir`, or `bin` beside the build file); `-o FILE.wir` names the file instead.
- `init` has no `--template` or `--list`: it writes the one starter project.
- A source file is not accepted where a build file is expected; the message shows the build file to write.

## Test

`campc test PROJECT.campbuild` compiles the project with `TEST_MODULE` true for the root module only, so its
`@test` and `@testonly` declarations take part and every referenced module stays a production build.
`--list` stops after discovery and prints each selected test's id (its namespace-qualified name), one per
line. A plain run writes the bootstrap's `camp.test-manifest` (version 2) and the results file into the project's
artifact directory (below); the manifest gives each test's source file and line, `@summary`, `@skip` reason and
whether its signature is one the runner can call. `--list` writes the manifest only with `--test-output-dir`. `--result-format` is not accepted by `test`, as in the bootstrap. `--filter PATTERN` (repeatable) selects tests by id or simple name, where `*` matches any run, `?` any one
character and `^` any one upper-case letter; the text after a `/` is a factory-test child filter and is not part
of the selection.
The JSON manifest lists `@factorytest` declarations separately in `factoryTests`, including the
`testNameParameter` field. Text listing includes top-level tests only.

A `@factorytest` that is a selected test runs once and reports one child per call of the factory, listed under
its parent as `> passed: NAME` (or `failed`, `skipped`, `invalid`); a duplicate child name gets a `.1`, `.2`, ...
suffix. The summary counts the children and does not count a parent's outcome derived from them; a parent's own failure
(its body fails, outside a factory call) is independent of its children and is counted as one more failed result
even when every child passed. A parent's own failure, or a failed child, makes the exit status non-zero. `--filter parent/child` selects children by their final display name (`*`, `?` and `^`
apply); a parent chosen only by a child pattern that matches none of its children is dropped. A call that no
pattern selects does not run its body (semantics 01, Factory-Test Lowering And Runtime Parent Context). A child
pattern is tried against the call's `@testname` value and against that name followed by `.N`, where N is the
call's number among the calls of that name under the parent (counting the calls that were left out); the report
gives the repeated names those numbers. The parent is still reported as `parent/name.1` when only one call has
the name and the pattern is `name.1`. This is the bootstrap's behavior.

Without `--list`, the command runs every selected test in source order, each in an interpreter session of its own
with its own state, and prints one result per test: `passed: ID`, `failed: ID` followed by `  at FILE:LINE MESSAGE`,
`skipped: ID` or `invalid: ID`, then `test summary: P passed, F failed, S skipped, I invalid, E error, T total`.
A test that declares `within` gets a tracking allocator that fills fresh blocks with `0xA5`; a block still live
when the test ends fails it as a memory leak, and a free of a pointer the allocator did not hand out, or a second
free, fails it as a memory error. `--ignore-leaks` lets a leaking test pass and prints a `  leak:` line for it. A
test that traps fails. The exit status is zero only when every selected test passed or was skipped; the test's
own log output goes to the error stream. An `assert(...)` in a test body, or in a library function it calls, fails
the test with the message and the file and line of the call. `--test-result-format text|json|text,json` (default
`text,json`) chooses the stdout report (`text`) and whether the results file is written (`json`);
`--test-output-dir DIR` writes `NAME.camp-test-manifest.json` and `NAME.camp-test-results.json` to `DIR`
instead of the artifact directory, in the bootstrap's formats. Without it, the default results file is
`NAME.camp-test-results.json` in the artifact directory `bin/<artifact directory name>` beside the build file (see
"Artifact directory"), where `NAME` is the build file's name without its extension; `camp-lsp`'s `camp.test.importResults`
command with no argument reads that file. A test project can be the project that holds the tests or a separate
project that references the production project; only the root module sees `@test` and `@testonly`.

The complete test harness, discovery catalog, coverage mapping and admission data are saved in
`NAME.wir` beside the default test reports. This is an ordinary WIR container: test data occupies
optional sections, and the common `BUILD_RECORD` section is published atomically with the image.
Unchanged `test` and `cover` invocations share that build; filters, leak policy and report destinations
are run inputs. Current dependency implementations are loaded for each invocation, and each test still
gets fresh interpreter state. Changed build inputs or missing, obsolete or incomplete output rebuild it.
`--list` can save a declaration-only catalog, which cannot replace an executable test build.
`campc clean` removes the test build. It has no adjacent build-record file.

### Artifact directory

A plain `campc test` writes its result files into `bin/<name>/` beside the build file, where `<name>` is
`wir[_flags]_TEST` (`_COVER` for `campc cover`). The target of a WIR build is `wir`, the reserved name of portable
output (`--target wir`, the default); WIR is portable, so a target condition in a build file never changes the name,
and portable output has no link-kind or profile part.
Configured flags follow the target as the bootstrap names them: in ordinal name order, a flag whose final
value differs from its default and whose declaring module did not configure it adds `NAME` (true) or `NAME-false`.
Examples: `bin/wir_TEST/` and `bin/wir_FAST_TEST/`. The name comes from one
function, `campCliArtifactDirectoryName`; `campc build`, `campc test` and `campc cover` use it.

### Test command parity

`tools/run-test-parity.sh` runs the fixtures in `tools/test-parity-fixtures/` through this `campc` and the
bootstrap and compares stdout, stderr, exit status and the parsed result files. Intended differences:
every test runs in an interpreter session of its own (the bootstrap shares one process); a trapping test is a
`trap` failure (the bootstrap's harness crashes with exit 139); `durationMs` is always 0; reusable test output uses
the private format described above rather than `.camp-test-cache.json`, and the artifact directory is named
for beta's target (below), not the bootstrap's C toolchain.
A factory test's calls are reported by a wrapper that lowering builds (tix 5136), so every valid declaration shape
is covered: unnamed parameters, `in` parameters, comments in the parameter list, expression bodies, and a
`@testname` that is a `string` or a character view. A nested factory call stops the outer body at its next call, as the
bootstrap's does (BUG-580). Test harnesses reject factory `out` parameters, following the bootstrap; the
rejection fixture checks both compilers' failure and cause, allowing their diagnostic text to differ.
Factory call counts and names use growing storage; names are preserved in full, including when the caller
reuses its backing buffer. The storage fixture compares long names, duplicates, filters and over 256 calls.

## Cover

`campc cover PROJECT.campbuild` is `campc test` with source coverage: it takes every option of `test` and the three
below, runs the same pipeline (one compiler path, the same sessions, results, traps and cleanup), and counts the
instructions each test runs. Counting is off in every other command; a run with counting on returns the same results
as one with it off. The text output ends with the bootstrap's line after the test summary:
`coverage summary: 3/4 lines covered (75.0%), 1/2 functions covered (50.0%)`.

| Option | Meaning |
|---|---|
| `--coverage-format` | `json` (default), `lcov` or `json,lcov`; the same value twice is accepted, two different values conflict. |
| `--coverage-output-dir` | Directory of the coverage files; default is the artifact directory (see "Artifact directory"). |
| `--coverage-subject` | `self`, the project's own production code. Any other subject is refused (see differences). |

`NAME.camp-coverage-results.json` (`camp.coverage-results`, version 1), `NAME.camp-coverage-map.csv` and `lcov.info` are
written beside the other result files (the map with either format). A line counts when an instruction placed on it ran; its count is the largest count among its
instructions inside one function, added over the functions that share the line, and the parameter copies a function
does before its body belong to no line. A function counts as covered when it was entered. The denominator is the code
the build lowered: the project's own sources, minus `@test`, `@factorytest` and `@testonly` declarations and the
generated harness, and minus code the final configuration removed. A function nothing calls stays in the denominator
as not run. A conditional branch has two outcomes, jumped and fell through, which `BRDA` lines report as branch 0
and branch 1. The merge of runs is exact: counts add and stop at the largest 32-bit value, and the records of
a merge come out in path, line, kind order whatever order the runs were added in. The records keep the origin of the
code: authored, expanded (generated from a declaration, such as a constructor) or implementation (a compiler
helper). The summary and every file entry count authored code only, as the bootstrap does.

Differences from the bootstrap's `cover`, all intended:

- Only `--coverage-subject self` is accepted. A shared project reference as subject needs the referenced module
  instrumented as its own linked module; beta does not do that yet.
- `NAME.camp-coverage-map.csv` is written in the bootstrap's format (`v,1`; `p` rows for files, `n` rows for functions, `c`
  rows for the line and function counters), so an editor that decorates lines from the results and the map works on
  beta's output. Beta binds counters when a module is loaded, so the map is written from the records of the finished run,
  not beside a counter file: its counter ids number the records of the run, and it lists only the authored code of files
  that have a line or function in the denominator.
- The results file adds a `branch` metric to the summary and to each file, and an `origins` object to the summary.
  Percentages are written with the standard double format (`80.000000`, not `80`); they are numbers either way.
- LCOV adds `BRDA`, `BRF` and `BRH` for branches, between `FNH` and `DA`.
- A line is a source line that has an instruction, which is not the bootstrap's sequence-point set; a statement the
  bootstrap counts on a line of its own may share a line here, and the numbers can differ by such lines.
- The leak message of `test` still says to run `campc cover` for allocation locations; beta's `cover` reports no
  allocation checkpoints.

## The standard library

Every module that does not opt out references the standard library `std` as a compiled module, as if the build
named its image with `-r`, and sees its declarations through the implicit root import of `Std` (an explicit
`using Std;` replaces the implicit import). A module opts out with `--nostdlib` in its own build file; the option is
not forwarded to the projects it references, and a module that references `std-lib.campbuild` itself, as a project,
gets no second reference. The library is never built by `run`, `test` or `build`, and no `bin/references/std.wir` is
written: the image is read as a `-r` file is, validated, and its flags and interface are bound at startup.

The CLI finds the library's image, `std.wir`, in this order:

1. `lib/std/std.wir` below the installation root named by the `CAMP_HOME` environment variable;
2. otherwise the `wir` path of the `[std]` section of a `campc.ini` beside the running executable, relative to that
   file (written by `tools/build-debug.sh` beside a Debug compiler);
3. otherwise `lib/std/std.wir` of the installation the running `campc` belongs to, the root beside the executable's
   `bin` directory.

`tools/build-release.sh` (run by `tools/install.sh`) installs the image there, so a user sets no variable. A
build that needs the library and finds no image, or one that does not load, fails with a message that names every place
looked and says to run `tools/build-release.sh` or `tools/build-debug.sh`, set `CAMP_HOME`, or pass `--nostdlib`.
No tracked file names a machine path. The library's sources are not installed; source locations inside the library
are later work.

A consumer sees every flag the library declares (`STD_FILE`, `STD_TIMER`,
`STD_PLATFORM_HOOKS`) with the value the library was built with, and names them
in `requires` and `configured` without declaring them. Declaring a flag that a
referenced library or a referenced image already declares is a build diagnostic. The library's own
build file selects its native providers with `--import`; the host C library `c`
and the Windows `kernel32` library are loaded by name, and the same provider
named twice is one provider. A `.wir` records the `--import` lines of its own build in `camp.imports`
(see *Native providers of an image* below), so the standard library supplies its providers itself and `campc` adds none.

`run` starts the program's entry without arguments. The entry forms are the four of semantics 02 (`int` or
`void` result, no parameters or one `string[]`); a `main` of any other shape, such as `int main(int)`, is no entry
and the build reports `ENTRY_INVALID`. A `string[]` entry is not started by `run` yet and reports the same code.

## Parse

```sh
campc parse INPUT.campbuild --result-format json --diagnostics
```

For a Camp source input, the default text result identifies its document and
root syntax ID. For a `.campbuild` input, the CLI discovers the input module and
the transitive static-reference modules, loads that closed document universe
through `Workspace.loadBuildModel`, and reports every selected Camp source using
the same syntax projection. Native source directives remain part of the build
model but are not parsed as Camp documents. JSON wraps the Camp source documents
with bounded project/module/source counts. Each document's `syntax` property is
the canonical recursive node/token hierarchy from `camp-syntax`'s own CST JSON
projector (`camp_syntax_json.camp`) — the same projector the factorytest golden
`cst` fixtures use — never a second, CLI-owned serializer. It does not expose
parser tables or other compiler internals. `--diagnostics` adds stable
diagnostic code/severity/message and primary/related locations to either result
shape.

`parse` accepts repeated `--waystone-extension PATH`,
`--budget BYTES`, `-d`/`--declare NAME=EXPRESSION`,
`-c`/`--configure NAME=EXPRESSION`, and `--syntax-detail minimal|verbose`
(default `verbose`) to select the JSON `syntax` property's detail level. All extensions are supplied before
service creation. The CLI uses GNU option spelling on every host so command
lines are portable between macOS, Windows, and Linux.

Direct static references: `camp-core`, `camp-syntax`, `camp-build`,
`camp-target`, `camp-service`, `ext-argparser`, and `ext-json`. Build-source
discovery uses the standard library's directory iteration and no-follow
directory probe; the module has no native source of its own. It does not
reference Waystone modules; the service remains the target boundary.

## Semantic and metadata queries

```sh
campc analyze INPUT.camp --result-format json --cache-stats --dependency-trace
campc metadata emit INPUT.camp --output OUTPUT.wir
campc metadata json INPUT.camp [--identity NAME]
campc metadata camp INPUT [--visibility public|export] [--no-docs] [--identity NAME] [--output FILE]
campc api compare BASELINE.wir CANDIDATE.wir [--identity NAME] [--conditions] [--source-projection [--visibility public|export]]
```

`analyze` publishes one immutable source snapshot and reports its semantic
summary and structured diagnostics. `--cache-stats` appends only bounded totals;
`--dependency-trace` streams the completed body-query observations and is never
enabled implicitly. Neither option changes the semantic result.

`metadata emit` writes a complete metadata-only WIR artifact containing the
versioned `camp.api` and `camp.wir-map` sets. `metadata json` opens the same
artifact shape from source or WIR and writes its deterministic JSON projection
only to the requested output stream; after the declarations it lists the `camp.flags` rows (name, default, configured and active formula, declaring and configuring module) and the `camp.imports` rows (alias, library, condition, declaring module, whether the build named a file) as the arrays `flags` and `imports`, empty when the image has none. `metadata json --max-declarations COUNT`
and `--max-bytes BYTES` bound that projection. `metadata camp` prints the same metadata as
Camp source: the declarations a consumer can see, in source order, as `extern` forms without
bodies, to standard output or to `--output FILE`. `--visibility export` prints only exported
declarations and the default prints public and exported ones. Its input is a source file, a
metadata WIR image, or a `.campbuild` project, whose root module is projected as a build sees it;
a project is analyzed without selecting an entry, so a library needs no `main`. A fact the
projection cannot spell is marked in the text with a comment, and the command then exits with `3`.
`api compare` accepts source or WIR inputs
and reports bounded stable-key API differences through the same compiler-service
operation used by direct clients. A source input names its module by its path, so two
sources are different modules unless `--identity NAME` gives both the same name; the
metadata commands accept the option too. `--conditions` also compares availability
conditions. `--source-projection` compares only the declarations the Camp source projection
prints at `--visibility`, and ignores what the projection leaves out by design (the `extern`
form and `@awaitwith` and `@noawait`), so a source can be compared with its own projection.

When an input source cannot be bound, the metadata commands and `analyze` exit with `1` and report
source positions, severity and the same diagnostic text as a build. `analyze` keeps its text or JSON
summary on standard output and writes body diagnostics to standard error. Source metadata commands
refuse body errors before emitting an interface; declaration-only projection through the service API
remains available from an analysis with diagnostics.

The commands use these exit codes: `0` for a completed conforming operation,
`1` for invalid input, I/O, or semantic diagnostics, `2` for command misuse, and
`3` when `api compare` completed successfully but found API differences or `metadata camp`
printed a fact it could not spell.

## External command-boundary smoke

The maintained `camp-cli` behavior suite is Camp `@test` coverage over
`runCampCliArgs`, where it can directly prove command planning, argument parsing,
diagnostics, output ownership, atomic writes, host selection, and result mapping.
The OS boundary that `@test` cannot own is delivery of OS argument vectors to
exported `main`, process exit status, and separate stdout/stderr streams.
`tools/run-cli-parity.sh` checks it against the installed Release `campc`: every
camp-testsuite output golden (one per group by default, `PER_GROUP=all` for all of
them) must print the expected log lines and exit status, and five smokes cover
Hello World through a native import, `--arg`, a trap, `build -o`, and running a
WIR file. Compiler maintainers own it (see `tools/README.md`). Revisit and remove
this exception when the Camp test runner can launch an installed executable with
controlled OS arguments and captured streams without a host script.

`campc run FILE.wir [-- ARG ...]` uses the entry recorded by the compiler in the image. Rebuild
images that lack the entry record with the current compiler. A saved program accepts the same
arguments as a project run. Each imported module resolves from the files named with `--reference`, beside the image
that imports it, or in the `--runtime-path` directories in order. An import of `std` can also use the installation lookup
above (`CAMP_HOME`, `campc.ini`, the installation beside `bin`). It reads the `camp.imports` lines of the image and of every module it loads, and accepts
`--import` for the consumer's providers; see *Native providers of an image*. A run that ends in a trap prints the trap's
sentence after the status line, as `run PROJECT` does.

## Native providers of an image

An image records the `--import` lines of its own build (the root build file and the files it includes) in the metadata
set `camp.imports`: the alias with its default applied, the library when it is a bare name,
the condition as formula text, and a `PATH` flag when the build named a file, which the image never keeps. A `run` or
`test` adds the providers its images select when the session starts; the build files of the project and of the
projects it references name theirs themselves, so only the standard library and the `-r` files bring lines.

- **Conditions** stay formulas. They are decided on the host the session runs on, from the final configuration (the
  images' flags are declared in it) and the facts of the target the session runs on, so one `.wir` serves every host.
- **Rank**, highest first: the command line, the root's build files, referenced projects' build files, images'
  lines. A higher rank replaces a lower one for an alias: `--import natlib=c` supplies a line that named a file, and
  replaces one that named a library.
- **Two images** that select one alias with different libraries are an error naming both modules; pass
  `--import ALIAS=LIBRARY` to choose. The same library twice is one provider. A line that is not selected opens nothing.
- **A line whose build named a file** needs the consumer's `--import ALIAS=...`, or the run stops before it starts:
  `campc: native alias 'a' of module 'm' has no library: pass --import a=LIBRARY`.
- **A library the host cannot open** stops the session before any initializer runs:
  `campc: native library 'x' for alias 'a' was not found (required by module 'm')`.
- **A missing symbol** is reported when the program reaches the call. The message names the symbol, provider alias,
  and library, and identifies the extern by its source file and line or by its Camp declaration and module.
- **`campc run FILE.wir`** reads the program's own lines in the same way.

A name without a directory or extension, such as `user32`, is a library name. The host loader finds it as
`user32.dll` on Windows, `libuser32.so` on Linux, or `libuser32.dylib` on macOS. `c`, `m`, and `kernel32` retain
their system-library mappings. A name with a directory or extension is a file and is recorded as a `PATH` line.
Conditions over a flag that no image or build declares are an error naming the module.

## Module loading contract (B9.3)

The contract is [`design/MODULE_LOADING_CONTRACT.md`](../../../../design/MODULE_LOADING_CONTRACT.md). From B9.6 `run` and `test` load the root, every
`--project-reference` and every `-r` as separate modules through Waystone's `linkWirRuntimeModules`
(sections 3 and 7); the library still compiles into the root until it is its own module. A project the root
references is built apart, silently, into `bin/references/NAME.wir` beside the root's build file (a `build` puts it beside the root's `.wir`, in `bin/wir[_<flags>]/`) and is rebuilt
only when its build fingerprint changed; it is built as production code, so its `requires (TEST_MODULE)` files are
not part of it. A program that calls through an interface of another module, or uses a static variable of one,
waits for global imports (B9.6, slice D). `run x.wir` runs the function the image exports as `main`
(B9.5), else a function named `main`, else function 1; it still runs through the single-module path.

`build -o x.wir` writes the module image: the code of the project and, in the same file, its
metadata (`camp.module` with the name its `--name` gives, `camp.api`, the declarations a consumer may bind).
The `.wir` therefore needs no companion file, and `campc metadata json|camp x.wir` reads it (B9.5). A
build file with no `--name` is named for its first root source file, with each character that is not a letter or digit
replaced by `_` (`plain.camp` gives `plain`), and that name is both the module file's name and the name in `camp.module`.
