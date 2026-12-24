# Ext Argument Parser

Declarative command-line parsing for Camp programs, in the `Ext` namespace. Call `parseArgs` with the arguments and a
function that matches each option; its public types start with `Arg`.

## Using it

Reference the source from your project, or use the package:

```sh
campc build app.campbuild --project-reference path/to/ext-argparser/ext-argparser.campbuild:static
```

With packages, run `campc restore` and name it with `--use ext-argparser@0.16`.

## Building and testing

With a `campc`, from this folder:

```sh
campc test ext-argparser.campbuild
campc package package.campbuild     # build the package
```

## Layout

`src/` is the source, `tests/` its tests. `ext-argparser.campbuild` builds the library; `package.campbuild` and `package.ini`
describe the package.
