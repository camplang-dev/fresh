# Camp

This folder is one release of the Camp tools. `VERSION` names the release, the commit it was built from, and the
platform, or `c99` for the C source download.

- `campc` is the compiler, `camp-lsp` the language server and `camp-dap` the debug adapter.
- `lib/std/std.wir` is the standard library. `campc` finds it beside its own `bin` folder, so no environment variable is
  needed. If `CAMP_HOME` is set, `campc` takes the library from there instead.
- `extras/editors/` installs editor support; see `extras/editors/README.md`.

## 1. Get the programs

**The macOS, Linux and Windows downloads** have them in `bin/`, ready to run. Keep the files in `bin/` together: the
programs load the libraries beside them.

**The C source download** has their C in `src/`, and you build them with a C compiler:

- **Linux and macOS:** run `make -C src`; `make -C src -j8` builds faster. You need GNU make 3.81 or later, and GCC or
  Clang (on macOS, Apple's command line tools). On 64-bit Linux, `make -C src CC="gcc -m32"` builds 32-bit tools.
- **Windows:** run `src\build.bat` from a Visual Studio developer prompt.

The build writes the tools to `bin/`.

## 2. Add `bin` to your path

Run `extras/addpath.sh` on Linux and macOS, or `extras\addpath.cmd` on Windows. Then open a new terminal and check the
install:

```sh
campc --version
```

## 3. Run a program

Save this as `hello.camp`:

```camp
export int main()
{
	Console.writeLine("HELLO WORLD");
	return 0;
}
```

Then run it:

```sh
campc run hello.camp
```

Running a program this way needs no C compiler. Building a native program, with `campc build` and `--target host`, needs
one: Visual Studio's C++ tools on Windows, GCC on Linux, or Apple's command line tools on macOS.

On Windows, Visual Studio 2022 is the better choice, and Camp takes it when it is installed. Visual Studio 2026's
compiler miscompiles code built with stack protection, so with 2026 alone, programs are built without that protection
and Camp says so.

`campc help` lists the commands. `BUILDING.md` in the Camp repository says how to build Camp itself from a clone.

## License

Camp is licensed under the MIT License; see `LICENSE`. `TRADEMARKS.md` says how Camp's names and logo may be used.

Programs compiled with Camp are not considered derivative works of Camp merely because they were compiled with Camp,
linked with the Camp standard library/runtime, or contain compiler-generated support code.
