# Camp standard library

The library every Camp program can use: text and strings, formatting and parsing, lists, maps and sets, streams, files
and paths, the console, the environment, time and atomics, in the `Std` namespace.

## Using it

A program uses the library with no setting: `campc` loads it from `lib/std/std.wir` beside its own `bin` folder. Pass
`--nostdlib` to build without it. A release already contains it, and needs no C compiler to run Camp programs in the
interpreter.

```camp
export int main()
{
	Console.writeLine("HELLO WORLD");
	return 0;
}
```

## Building and testing

`tools/build-release.sh` (from the repository root, see [`BUILDING.md`](../../BUILDING.md)) builds the library with the
new compiler and installs it as `lib/std/std.wir`. The image names no platform, so the same file serves every target.

With a `campc`, from this folder:

```sh
campc test std-lib.campbuild                 # run the library's tests
campc build std-lib.campbuild -o std.wir     # build the image by itself
```

## Layout

- `src/` is the library source, one file per area.
- `tests/` is its test suite.
- `std-lib.campbuild` is the build file.
- `std-beta.campbuild` turns on the file and timer support for each platform and names the native libraries they come
  from: the C library, and `kernel32` on Windows.
