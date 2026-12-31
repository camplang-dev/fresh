# Camp compiler

The Camp compiler, written in Camp. This project builds three programs and the library behind them:

- `campc`, the command-line compiler: it builds, runs, tests and measures the coverage of Camp projects, prints their
  syntax, analysis and metadata, and works with packages;
- `camp-lsp`, the language server for editors;
- `camp-dap`, the debug adapter;
- the `camp` library, the public API for compiling, analyzing, running and debugging Camp programs, which all three
  programs use.

## Using it

Install a release, or build from source as below. `campc help` lists the commands.

```sh
campc run hello.camp                      # compile and run one file
campc build app.campbuild --target host   # build a native program
campc test app.campbuild                  # run a project's tests
```

## What the debugger shows

`camp-lib`'s `DebugSession`, and the `camp-dap` adapter on it, show and step through the user's own source:

- A function with none of the user's statements in it isn't listed in the stack: an interface thunk, a constructor
  wrapper, the test runner. A stop with no other frame lists them all.
- A library function whose source isn't part of the project stays in the stack, without a file or a line. The adapter
  marks it `subtle`, so that an editor greys it.
- A step stops only at a statement of the user's. Step into goes over library code, and stops in a function of the
  user's that the library calls back. After 50,000 instructions in code the user didn't write, it returns from that
  code instead.
- A step into a function stops at its first statement, not at its signature or opening brace, and a breakpoint on those
  lines moves to that statement.
- The Globals scope shows the stopped module's globals and static fields, adding their namespace when names clash.
  Expressions can use globals, static fields, constants, and enum values visible at the stopped source line.
- A debugged test prints its result as `campc test` does, in place of the harness's records.
- A failed `assert` or `fail` in a debugged test stops the program on the line that made it, with its message, whether
  or not the test catches it. A continue goes on with the run. The adapter's `traps` exception filter covers it.
- A memory fault stops the program as a trap, with its stack and variables readable. `camp-dap` built for Windows on
  x86 doesn't do this: there the fault ends the adapter.
- The adapter keeps the compiled project, the symbols and breakpoints, and the interpreter's frames and registers in
  one block of memory, apart from everything the program may write. A write through a pointer into that block stops the
  program at its line. Reads aren't checked. An app that uses `camp-lib` gets the same by
  allocating from a `DebugMemory` and calling `DebugSession.protectMemory`. With an allocator of its own there is no such check.

## Building and testing

[`BUILDING.md`](../../BUILDING.md) says what you need and how to get a first `campc`. Then, from the repository root,
with `CAMP_BOOTSTRAP_TOOL` set to it:

```sh
tools/build-debug.sh                      # Debug builds, for everyday work
tools/build-release.sh                    # install the release tools into bin/
tools/run-tests.sh module camp-semantics  # one module's unit tests
tools/run-tests.sh golden 12              # one group of language tests
tools/run-tests.sh scenario cli           # command-line scenarios
```

The language tests and scenarios use the tools in `bin/`, so run `build-release` before them. On Windows use the `.ps1`
scripts of the same names. [`TESTING.md`](../../TESTING.md) says which kind
of test to write and how to run it.

## Layout

`modules/` holds one folder per module, each with its own `.campbuild` file. A module is a build boundary, not a
namespace: the whole compiler is in the `Camp` namespace.

The compiler pipeline, roughly from source to program:

| Module | What it does |
| --- | --- |
| `camp-core` | IDs, source locations, shared statuses and limits |
| `camp-build` | Reads `.campbuild` files into a module graph |
| `camp-syntax` | The lexer, and syntax trees that keep the whole source text |
| `camp-symbols` | The index of declarations |
| `camp-target` | The compiler's read-only view of target platforms |
| `camp-target-waystone` | The boundary to Waystone's target catalog |
| `camp-semantics` | Types, overloads, conversions, lifetimes and availability |
| `camp-expansion` | The expanded ABI view of source declarations |
| `camp-lowering` | Target-independent lowering of function bodies |
| `camp-wir` | Writes and runs portable Waystone IR (WIR) |
| `camp-metadata` | Writes and reads the metadata stored in a `.wir` image ([format](docs/metadata/camp-metadata-v1.md)) |
| `camp-packages` | Packages, restore and locked dependencies ([guide](docs/packages/dependencies.md)) |
| `camp-workspace` | Source text, edits and incremental queries |
| `camp-diagnostics` | The diagnostic messages, generated from `diagnostics/diagnostics.def` |
| `camp-frontend` | Drives a compilation from sources to output |

The library and programs:

| Module | What it does |
| --- | --- |
| `camp-lib` | The `camp` shared library and its public API |
| `camp-identity` | The build identity that `campc` and `camp-lsp` share |
| `campc` | The command-line compiler |
| `camp-lsp`, `camp-lsp-main` | The language server, and the program that runs it |
| `camp-dap`, `camp-dap-main` | The debug adapter, and the program that runs it |

Tests:

| Module | What it does |
| --- | --- |
| `camp-testsuite` | The numbered language tests, under `goldens/` |
| `camp-scenarios` | Command-line, target and editor scenarios |
| `camp-test-support` | Code the test modules share |

`modules/camp-lib/clients/` holds C programs that use the generated C headers of the libraries;
`tools/run-tests.sh c-clients` compiles and runs them on macOS and Linux.
