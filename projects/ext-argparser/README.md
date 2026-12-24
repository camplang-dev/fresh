# Ext ArgParser

Command-line argument parsing for Camp programs, in the `Ext` namespace. Call `parseArgs` with the arguments and a
callback that matches each option by name. Its public types start with `Arg`.

## Using it

To use the source, add this line to your `.campbuild` file:

```text
--project-reference path/to/ext-argparser/ext-argparser.campbuild:static
```

To use the package, add `--use ext-argparser@0.16` instead, and restore it from the package source that has it:

```sh
campc restore app.campbuild --use-source local path/to/packages
```

## Building and testing

With a `campc`, from this folder:

```sh
campc test ext-argparser.campbuild                        # run the tests
campc package package.campbuild                           # build the package
campc package publish PACKAGE.zip --to path/to/packages   # add it to a package source
```

## Layout

- `src/` is the source and `tests/` its tests.
- `ext-argparser.campbuild` is the build file.
- `package.campbuild` and `package.ini` describe the package.
