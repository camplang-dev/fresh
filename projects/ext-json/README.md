# Ext JSON

Compact JSON parsing and writing for Camp programs, in the `Ext` namespace.

`JsonWriter` writes JSON with up to 260 nested containers, escaping quotation marks, backslashes and control characters.
Create one across a module boundary with `initJsonWriter(out writer, output, format)`: a fixed struct cannot be returned
or copied by value.

## Using it

Reference the source from your project, or use the package:

```sh
campc build app.campbuild --project-reference path/to/ext-json/ext-json.campbuild:static
```

With packages, run `campc restore` and name it with `--use ext-json@0.16`.

## Building and testing

With a `campc`, from this folder:

```sh
campc test ext-json.campbuild
campc package package.campbuild     # build the package
```

## Layout

`src/` is the source, `tests/` its tests. `ext-json.campbuild` builds the library; `package.campbuild` and `package.ini`
describe the package.
