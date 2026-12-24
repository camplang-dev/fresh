# Ext AnsiTerm

Terminal control for Camp programs, in the `Ext` namespace: colors and styles, cursor movement, terminal input and
output, and parsing of input events. `AnsiTerminal.Stdout` and `AnsiTerminal.Stderr` are the entry points; public types
start with `Ansi`. [`docs/api-surface.md`](docs/api-surface.md) describes the API.

## Using it

Reference the source from your project, or use the package:

```sh
campc build app.campbuild --project-reference path/to/ext-ansiterm/ext-ansiterm.campbuild:static
```

With packages, run `campc restore` and name it with `--use ext-ansiterm@0.16`.

## Building and testing

With a `campc`, from this folder:

```sh
campc test ext-ansiterm.campbuild
campc package package.campbuild     # build the package
```

## Layout

`src/` is the source, `tests/` its tests. `ext-ansiterm.campbuild` builds the library; `package.campbuild` and `package.ini`
describe the package.
