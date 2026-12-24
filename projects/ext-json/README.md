# Ext JSON

JSON reading and writing for Camp programs, in the `Ext` namespace.

- `JsonView` reads JSON text in place: values, array elements and object properties.
- `JsonWriter` writes compact or indented JSON, with up to 260 nested containers. Create one with `initJsonWriter`.

## Using it

To use the source, add this line to your `.campbuild` file:

```text
--project-reference path/to/ext-json/ext-json.campbuild:static
```

To use the package, add `--use ext-json@0.16` instead, and restore it from the package source that has it:

```sh
campc restore app.campbuild --use-source local path/to/packages
```

## Building and testing

With a `campc`, from this folder:

```sh
campc test ext-json.campbuild                             # run the tests
campc package package.campbuild                           # build the package
campc package publish PACKAGE.zip --to path/to/packages   # add it to a package source
```

## Layout

- `src/` is the source and `tests/` its tests.
- `ext-json.campbuild` is the build file.
- `package.campbuild` and `package.ini` describe the package.
