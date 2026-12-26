# Package dependencies

A Camp module can consume another module directly:

```text
--project-reference ../text/text.campbuild:static
```

It can consume a restored package by identity and version request:

```text
--use textlib@1.2
```

Project and package references select the static view by default. This view
admits public and exported declarations under their source names. Select
`:shared` to bind to the producer's exported declarations, evaluated using
the producer's configuration. Its private dependencies and flags stay in its
own scope. The compiler supports that view when building WIR and in the
editor, in addition to native builds. Running a project with shared references
still requires a native target.

The portable `packages.ini` lock selects the exact artifact:

```ini
[textlib]
identity=textlib
version=1.2.0
sha256=<64 lowercase or uppercase hexadecimal digits>
```

A program can load only one version of a `:shared` package, on every platform.
The program, each of its shared libraries and each of its static modules has a
lock of its own. When two of them lock different versions, or one version with
different contents, the build is refused. It doesn't choose a version or change a
lock. Lock the same version from the same source in both, then run
`campc restore`. A package that a module links statically isn't affected,
because its code belongs to that module's own binary.

Ordinary build and editor operations are read-only. They do not discover,
download, restore, rewrite a lock, generate JSON, or generate an API header.
Those mutations belong to explicit package commands.

Before a WIR dependency contributes any declaration, the compiler verifies its
WIR content hash, lock identity and version, Camp metadata schema, language and
runtime capabilities, complete-interface marker, and embedded dependency
closure. A metadata-only WIR is the normal portable interface companion; an
executable artifact is not accepted as a dependency when its Camp runtime or
interface metadata is incomplete.

Unknown compatible metadata remains available to generic Waystone tooling and
is ignored by Camp readers that do not understand it. Unsupported major schema
versions and invalid references are errors.
