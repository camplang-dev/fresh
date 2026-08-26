# Waystone

Waystone is a Camp implementation of Waystone IR: a compact binary IR (`.wir`),
an assembly syntax (`.wirs`), a verifier, an interpreter, an early C99 frontend,
prototype AOT output, and packaging stubs.

The project is written in Camp under the `Wstn` namespace. It is independent of
the Camp compiler source tree.

## Build

Use the development Camp compiler from a sibling `dev` checkout:

```sh
../dev/bin/campc test src/waystone-core/waystone-core.campbuild
```

Restore source-only package dependencies from each package-dependent project
directory. `packages.ini` and `cache/` belong beside that project's
`.campbuild` file:

```sh
(cd src/waystone && ../../../dev/bin/campc restore waystone.campbuild)
(cd src/waystone-cli && ../../../dev/bin/campc restore waystone-cli.campbuild)
(cd src/waystone-lib && ../../../dev/bin/campc restore waystone-lib.campbuild)
```

Build all current command-line/shared-library deliverables into ignored `bin/`:

```sh
tools/build-deliverables.sh
```

Run the full package test suite:

```sh
for build in src/*/*.campbuild; do
  project="$(dirname "$build")"
  file="$(basename "$build")"
  (cd "$project" && ../../../dev/bin/campc restore "$file") || exit 1
  (cd "$project" && ../../../dev/bin/campc test "$file") || exit 1
done
```

Run the repeatable smoke/profiling flow:

```sh
tools/profile-waystone.sh
```

## Usage

After `tools/build-deliverables.sh`, the main tools are available through
convenience links in `bin/`:

```sh
bin/waystone assemble -o program.wir program.wirs
bin/waystone verify program.wir
bin/waystone run program.wir
bin/waystone disassemble -o program.out.wirs program.wir

bin/waystone-c99 compile -I include/waystone-c99 -DNAME=VALUE -o program.wir program.c

bin/waystone-aot emit-c -o program.c program.wir
bin/waystone-aot emit-asm -o program.asm program.wir

bin/waystone package-exe -o program-package.c program.wir
bin/waystone package-lib -o program-lib.c program.wir
bin/waystone-package-native exe program-package.c program
bin/waystone-package-native lib program-lib.c libprogram.dylib
```

Current AOT assembly output is deterministic NASM-style x64 text for the flat64
scalar subset. Current package commands emit generated C stub source that embeds
the `.wir` image plus manifest sidecars; library packages also emit headers.
`waystone-package-native` compiles those generated sources into native
executables or shared libraries with `CC` or `cc`.

`waystone-c99 compile` prints caret-style source diagnostics for compilation
failures. Exit code `0` means success, `1` means compilation failed, `2` means
invalid command-line arguments, and `3` means an internal I/O or tool failure.

## Source Tour

- `docs/`: draft specification, public API notes, binary format notes, and
  frozen segment plans.
- `include/waystone-c99`: minimal C99 header overlay used by the current
  preprocessor-era frontend.
- `src/waystone-core`: shared format constants, ids, opcodes, diagnostics, and
  semantic vocabulary.
- `src/waystone-read` and `src/waystone-write`: low-level in-memory binary
  reader/writer.
- `src/waystone-verify`: structural verifier.
- `src/waystone-emit`: higher-level WIR emitter.
- `src/waystone-wirs`: `.wirs` assembler/disassembler.
- `src/waystone-bind`: target binding and derived layout/import metadata.
- `src/waystone-target-flat64` and `src/waystone-target-avr`: current target
  descriptors.
- `src/waystone-runtime`: interpreter, persistent runtime module API,
  debugging hooks, checks, profiling counters, and replacement support.
- `src/waystone-c99`: early custom C99-to-WIR frontend.
- `src/waystone-aot`: native-C and x64 assembly AOT emitters.
- `src/waystone-pack`: package stub generation and callback catalog validation.
- `src/waystone-cli`, `src/waystone`, `src/waystone-c99-cli`, and
  `src/waystone-aot-cli`: command-line surfaces.
- `src/waystone-lib`: shared-library build surface.
- `tools/`: helper scripts for deliverables, native packaging, and profiling.

Tests are colocated with packages under `src/<package>/tests`.

For contributor/agent-specific guidance, see `AGENTS.md`.
