# Ext AnsiTerm

Terminal control for Camp programs, in the `Ext` namespace: colors and styles, cursor movement, and keyboard and mouse
events. Start with `AnsiTerminal.Stdout` or `AnsiTerminal.Stderr`; public types start with `Ansi`. The
[API guide](docs/api-surface.md) has examples.

## Using it

To use the source, add this line to your `.campbuild` file:

```text
--project-reference path/to/ext-ansiterm/ext-ansiterm.campbuild:static
```

To use the package, add `--use ext-ansiterm@0.16` instead, and restore it from the package source that has it:

```sh
campc restore app.campbuild --use-source local path/to/packages
```

## Building and testing

With a `campc`, from this folder:

```sh
campc test ext-ansiterm.campbuild                         # run the tests
campc package package.campbuild                           # build the package
campc package publish PACKAGE.zip --to path/to/packages   # add it to a package source
```

## Layout

- `src/` is the source and `tests/` its tests.
- `ext-ansiterm.campbuild` is the build file.
- `package.campbuild` and `package.ini` describe the package.
