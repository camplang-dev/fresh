# Waystone

Waystone is a portable instruction format, WIR, with the tools and libraries to assemble, verify, run and compile it.
The Camp compiler uses it to run programs, to store compiled libraries and to produce native programs. Waystone is
written in Camp, but its formats are not tied to the language, and it has its own versions.

It builds these programs and a library:

- `waystone`: assemble, verify, disassemble, run, inspect and package WIR images;
- `waystone-aot`: turn a WIR image into C or assembly;
- `waystone-c99`: compile a subset of C99 to WIR;
- the `waystone` shared library, the public API for everything here except the C99 compiler.

## Using it

You need a `campc`, from a release or built as [`BUILDING.md`](../../BUILDING.md) describes, and a C compiler. From the
repository root:

```sh
campc build projects/wstn-waystone/modules/wstn-tool/wstn-tool.campbuild --target host
```

This writes `waystone` below `projects/wstn-waystone/bin/`, in a folder named for the target and the profile.
[`docs/wirs/examples/`](docs/wirs/examples/) has programs to try, such as `hello-world.wirs`:

```sh
waystone assemble -o hello.wir hello-world.wirs
waystone verify hello.wir
waystone run hello.wir
waystone disassemble -o hello-again.wirs hello.wir
waystone targets
```

The [command reference](docs/commands/cli.md) lists every command and its exit codes. No command overwrites an existing
file.

## Building and testing

From the repository root, with `CAMP_BOOTSTRAP_TOOL` set as [`BUILDING.md`](../../BUILDING.md) describes:

```sh
tools/run-tests.sh module wstn-runtime    # one module's unit tests
tools/build-debug.sh wstn-lib             # build one module
```

On Windows use the `.ps1` scripts of the same names. [`TESTING.md`](../../TESTING.md) says which kind
of test to write and how to run it.

## Layout

- `modules/` holds one folder per module, each with its own `.campbuild` file. Module names are build boundaries; the
  code is in the `Wstn` namespace.
- [`docs/`](docs/) documents the WIR and WIRS formats, the runtime, targets and the C99 subset.
- `include/waystone-c99/` holds the standard C headers that `waystone-c99` uses.
- `tools/` holds build, packaging and profiling scripts.

| Module | What it does |
| --- | --- |
| `wstn-core` | The WIR format: IDs, instructions and diagnostics |
| `wstn-read` | Reads WIR images |
| `wstn-write` | Writes WIR images |
| `wstn-verify` | Checks that an image is well formed |
| `wstn-metadata` | Language-neutral metadata tables inside an image |
| `wstn-emit` | Builds WIR from code |
| `wstn-wirs` | The text form: assembler and disassembler |
| `wstn-target` | The catalog of target platforms |
| `wstn-target-flat64` | The plain 64-bit target |
| `wstn-target-avr` | The AVR target |
| `wstn-bind` | Works out an image's type layouts, constraints and imports for one target |
| `wstn-materialize` | Makes the image for one target, dropping what that target does not use |
| `wstn-runtime` | The interpreter |
| `wstn-aot` | Compiles WIR to C or assembly |
| `wstn-toolchain` | Plans how an installed C toolchain builds the generated C |
| `wstn-companion` | Describes a native library's interface, and checks the library before linking |
| `wstn-pack` | Packages an image as a program or a shared library |
| `wstn-c99` | The C99 subset compiler |
| `wstn-intrinsic-shim` | The logging functions for native programs that cannot use WIR's `LOG` |
| `wstn-lib` | The `waystone` shared library and its public API |
| `wstn-cli`, `wstn-tool` | The command line, and the `waystone` program |
| `wstn-aot-cli` | The `waystone-aot` program |
| `wstn-c99-cli` | The `waystone-c99` program |
