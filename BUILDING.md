# Building Camp from source

Camp is written in Camp, so building it from a clone needs a `campc` to start with. Each release therefore carries the
toolchain as generated C, `camp-TAG-c99.tar.gz`, which only a C compiler is needed to build.

## What you need

- Linux: GCC or Clang, and GNU make 3.81 or later.
- macOS: Apple's command line tools.
- Windows: Visual Studio with its C++ tools.

Python is needed only to make the package (`tools/package-c-source.py`), not to build from it.

## Build the toolchain from C

Download `camp-TAG-c99.tar.gz` and its `.sha256` file from the release, check it, and unpack it.

On Linux and macOS:

```sh
sha256sum -c camp-v0.1.0-c99.tar.gz.sha256     # macOS: shasum -a 256 -c
tar -xzf camp-v0.1.0-c99.tar.gz
make -C camp-v0.1.0-c99 -j8
```

On Windows, from a Visual Studio developer prompt:

```bat
certutil -hashfile camp-v0.1.0-c99.tar.gz SHA256
tar -xzf camp-v0.1.0-c99.tar.gz
camp-v0.1.0-c99\build.bat
```

Compare `certutil`'s line with the `.sha256` file.

The folder then holds the tools in `bin/` and the standard library in `lib/std/std.wir`, the layout of a release.
`campc` finds the library beside its own `bin` folder, so no environment variable is needed. `make` chooses the target
from the C compiler, and `build.bat` from the developer prompt. `make CC="gcc -m32"` builds the
32-bit tools on 64-bit Linux.

## Build a clone

Check out the commit that the package's `VERSION` file names, or a later one, and build with the `campc` you just built:

```sh
camp="$PWD/camp-v0.1.0-c99/bin/campc"
cd fresh/projects/camp-compiler/modules/campc
"$camp" build campc.campbuild --target host --profile RELEASE
```

The new compiler is under `fresh/projects/camp-compiler/bin/`, in the folder named for your target and `RELEASE`. From
there, `tools/build-release.sh` (`tools\build-release.ps1` on Windows) builds and installs all the tools, with
`CAMP_BOOTSTRAP_TOOL` set to the compiler you built from C.

## Ship your own library as C

Any Camp library can be shipped the same way, to people who have a C compiler and no `campc`:

```sh
campc build mylib.campbuild --target c99 --profile RELEASE
```

`campc` writes the C tree to `bin/c99/<module-name>/` below the project, with its `Makefile`, `build.bat`, public header
and a `README.md` that says how to build it. Each module that the library uses, `std` included, has a C tree of its
own, which the library's build files reach by a relative path; `README.md` lists their libraries. Archive those folders
with yours, at the same places relative to each other. For a library whose only dependency is `std`:

```sh
tar -czf mylib-1.0-c99.tar.gz LICENSE bin/c99/mylib bin/cache/std-*/c99/std
```

Whoever unpacks it runs `make -C bin/c99/mylib`. `zip -r` works too.

Libraries that share a dependency build it in that dependency's folder, so don't run two such builds at the same time.
