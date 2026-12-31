# Waystone command-line contract

The initial `waystone` executable is a thin frontend over callable `Wstn`
library APIs. `--help` writes usage to standard output and exits 0. Argument
errors write usage/diagnostics to standard error and exit 2. A command failure
writes a `waystone:` diagnostic to standard error and exits 1. Successful
non-running commands exit 0. `run` returns the interpreted program's integer
result when execution succeeds.

`verify` has no success output. `inspect-metadata` and `metadata-json` write to
standard output unless `-o/--output` is supplied. No other successful command
writes ordinary data to standard error. Structured library results retain the
underlying `WirDiagnosticCode`; the CLI renders only stable consumer-facing
terms and numeric details in the current command contract.

File-producing commands never overwrite an existing destination. They create
`<destination>.waystone-tmp` exclusively, complete and close it, then rename it
to the destination without overwrite. A failed write or rename removes the
temporary file when possible. The destination therefore becomes visible as a
complete file, and an existing destination remains byte-for-byte unchanged.
An existing stale temporary path is also treated as a failure instead of being
deleted implicitly.

For `assemble` and `disassemble`, the input or output path may be `-` for
standard input or standard output. Binary WIR bytes are written without text
conversion. Named outputs retain the atomic no-clobber policy; stdout cannot be
rolled back after a downstream pipe closes.

Commands and relevant options:

```text
waystone assemble -o FILE INPUT.wirs
waystone verify INPUT.wir
waystone disassemble -o FILE INPUT.wir
waystone inspect-metadata [--set ID] [--table ID] [-o FILE] INPUT.wir
waystone metadata-json [--set ID] [--table ID] [--expand]
                       [--max-depth N] [--max-rows N] [--pretty]
	                   [--max-bytes N]
                       [-o FILE] INPUT.wir
waystone run [--entry FUNCTION] [--target host] INPUT.wir
waystone debug [--entry FUNCTION] [--target host] INPUT.wir
waystone package-exe -o FILE INPUT.wir
waystone package-lib -o FILE INPUT.wir
waystone targets [--extension FILE]
waystone target inspect [--extension FILE] [--variant NAME=VALUE] TARGET
waystone materialize [--extension FILE] --target TARGET
                     [--variant NAME=VALUE] [--profile debug|release|aot]
                     -o FILE INPUT.wir
```

Both package commands generate C adapters that link the matching static Waystone
runtime and include its generated static-library `wstn-runtime.h`; they do not embed another
interpreter. `package-exe` opens the embedded image with the host `printf` import
when needed, invokes `main` with zero arguments or `argc`/`argv`, closes the
handle, and returns the program result. Open failures and traps print their
status to stderr and exit with status 1.

For `package-lib`, the input file stem supplies the module name `P`, sanitized
to a C identifier (punctuation becomes `_`, leading digits gain `p_`). The
library declares `P_open(options, &runtime)`, `P_close(runtime)` and
`P_last_error(runtime)`. Every generated export returns an integer status, takes
the package handle first, and takes a result pointer last when it returns a
value. A result is written only on success. The host supplies imports and
allocator options at open, uses only the package operations on that handle,
and uses one thread at a time per handle. Globals persist between calls;
several handles have independent state. Callbacks are synchronous during an
invoke; a callback trap fails that invoke and becomes the handle's last error.

Only package entry points may be exported from the shared library. On Windows
the generated adapter marks those functions with `dllexport`; do not export all
archive symbols. On ELF, hide archive symbols when linking, for example with
`-Wl,--exclude-libs,ALL`; on macOS use an exported-symbol list containing the
package operations and generated exports. This keeps the linked static runtime
private to each packaged library.

Set, table, and entity IDs are unsigned 32-bit values. Lossless disassembly is
the CLI default so metadata-only images, unknown producer schemas, explicit IDs,
references, indexes, and extension bytes survive reassembly. JSON is compact by
default; `--pretty` selects deterministic line breaks. Bounds that stop JSON
early still produce a valid document marked `"incomplete": true`.

Target listing and inspection use the stable version-1 line formats defined in
`target-materialization.md`. Materialized images are explicitly nonportable and
carry machine-queryable provenance and fingerprints. `materialize` follows the
same atomic no-clobber rule as the other file-producing commands.

`debug` is the deliberately small debugger frontend: it loads and verifies the
image, creates one debugger execution, and runs it to its deterministic terminal
result or first configured stop. It reports the numeric stop reason, function
and instruction, source-file identity with line and column, and a trap code when
one occurred. The callable result retains the same debugger data. This is not an
interactive production debugger: native imports cannot be paused while
executing, WIR execution is not sandboxed, and a memory fault ends the process. An
access through a null pointer is the exception: it stops the program as a trap.
`run` and `debug` interpret only the host target; `--target` naming any other
target is a diagnostic.

## Waystone AOT prototype

`waystone-aot emit-asm [--target TARGET] -o FILE INPUT.wir` selects catalog
facts for the NASM assembly prototype. The default is the host target.
This backend accepts `macos-x64` and `linux-x64-glibc`.

`waystone-aot emit-c -o FILE INPUT.wir` is the generated C prototype. Target
selection for immediate C compilation belongs to the toolchain invocation.
