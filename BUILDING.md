# Building Camp from source

Camp is written in Camp, so building it from a clone needs a `campc` to start with. **To build `master` you need the
pinned compiler or a later one:** tag `pin/2026-12-23` (Fresh `cb8988b0f`), built as `TESTING.md` section 7 says. From
Camp's first release on, you need that release or a later one, or its C release built with a C compiler. This line moves
whenever the pin does.

If `master`'s compiler can't build itself, start again from the last release, with the `campc` in its archive for your
platform or one built from its C release as below.

Each release carries, beside its platform archives, the same release as generated C: `camp-TAG-c99.tar.gz`. It has the
layout of the others, with `src/` in place of `bin/`, and only a C compiler is needed to build it.

## What you need

- Linux: GCC or Clang, and GNU make 3.81 or later.
- macOS: Apple's command line tools.
- Windows: Visual Studio with its C++ tools.

Python is needed only to make the package (`tools/package-c-source.py`), not to build from it.

## Build the toolchain from C

Download `camp-TAG-c99.tar.gz` and its `.sha256` file from the release, check it, and unpack it.

On Linux and macOS:

```sh
sha256sum -c camp-v0.16.1-c99.tar.gz.sha256     # macOS: shasum -a 256 -c
tar -xzf camp-v0.16.1-c99.tar.gz
make -C camp-v0.16.1-c99/src -j8
```

On Windows, from a Visual Studio developer prompt:

```bat
certutil -hashfile camp-v0.16.1-c99.tar.gz SHA256
tar -xzf camp-v0.16.1-c99.tar.gz
camp-v0.16.1-c99\src\build.bat
```

Compare `certutil`'s line with the `.sha256` file.

The build writes the tools to `bin/`, beside the standard library in `lib/std/std.wir`, which the release already
carries. `campc` finds it beside its own `bin` folder, so no environment variable is needed. `make` chooses the target
from the C compiler, and `build.bat` from the developer prompt. `make CC="gcc -m32"` builds the 32-bit tools on 64-bit
Linux.

To put `bin` on your path, run `extras/addpath.sh`, or on Windows `extras\addpath.cmd`.

## Build a clone

In a clone of the Camp repository, check out the commit that the release's `VERSION` file names, or a later one, and
build with the `campc` you just built:

```sh
camp="$PWD/camp-v0.16.1-c99/bin/campc"
cd fresh/projects/camp-compiler/modules/campc
"$camp" build campc.campbuild --target host --profile RELEASE
```

The new compiler is under `fresh/projects/camp-compiler/bin/`, in the folder named for your target and `RELEASE`. From
there, `tools/build-release.sh` (`tools\build-release.ps1` on Windows) builds and installs all the tools, with
`CAMP_BOOTSTRAP_TOOL` set to the compiler you built from C.

## Ship your own library as C

`campc build mylib.campbuild --target c99 --profile RELEASE` writes a library's C tree to `bin/c99/<module-name>/`, with
a `Makefile`, a `build.bat` and a `README.md`. Each module that it uses, `std` included, has a tree of its own, which
the library's build files reach by a relative path, so archive those folders with it at the same places. Two libraries
that share a dependency build it in the same folder, so don't run two such builds at once.

The tree's build takes these:

- `TARGET=<name>`: the target to build for, when the one the C compiler reports isn't it. Both `make` and `build.bat`
  take it.
- `OPT=<flag>`: the optimization flag, for `make`, as in `make OPT=-O1`.
- `FLAGS="NAME=1 OTHER=0"`: values for the library's own build flags, for both, as in
  `make FLAGS="NAME=1 OTHER=0"` and `build.bat FLAGS="NAME=1 OTHER=0"`. The tree's `README.md` lists the flags.
  Code that includes the library's header needs the same values, as `-DNAME=1`, since the header declares what the
  flags select.
- `VARIANT=ansi` or `VARIANT=unicode`: the character set of the Windows targets, for both `make` and `build.bat`. The
  tree's default is `unicode`, or `ansi` when the library's build file or sources select it; `--variant` on the command
  line that writes the tree doesn't change it. Code that includes the library's header needs the same choice, as
  `-D<MODULE>_UNICODE=0` for `ansi` or `=1` for `unicode`; the tree's `README.md` names the macro.

A flag that the Camp build set with `-c` keeps that value in the tree. Every other flag starts at its declared default.
`FLAGS` can't change three kinds of flag, and the C compile stops with a message if you try: one that its module sets
itself, one that the Camp build set with `-c`, and one that chose a type or an array length when the tree was written.
For the last two, change the value with `-c` in the Camp build and write the tree again.

A flag can't have the name of a macro that the tree defines for a module, such as `MYLIB_OS_WINDOWS` in a library
named `mylib`. Camp refuses it when it writes the tree.

## Versions

A version is `0.<minor>.<patch>`, with no stage marker such as `-beta`, and the major is 0 for now. A release's tag is
its version after a `v`, such as `v0.16.0`.

A significant or breaking change in behaviour bumps `<minor>`, and a smaller or non-breaking change bumps `<patch>`.
Which of the two a change is, is a judgement call.

0.16.0 is this compiler's first version. Bootstrap, the .NET compiler that came before it, ends at 0.15.
