# camp-dap-main

The `camp-dap` executable: the debug adapter of `../camp-dap/` over the process's standard input and output. It holds no
logic of its own. Build it with `tools/build-debug.sh camp-dap-main`; `tools/build-release.sh` installs the Release build
as `bin/camp-dap` (`bin\camp-dap.exe` on Windows) after `tools/smoke-dap.sh` has driven it over real pipes.

## Shape

- `camp_dap_main.camp`: `main` and its loop. It reads standard input (blocking: the adapter has no timer), gives what it
  read to `feed`, and writes what the adapter queued. It ends with the adapter's exit code (0 after `disconnect`), and with 1
  when the input ended first.
- `camp_dap_main_posix.camp`: macOS and Linux, `read` and `write` on the standard descriptors.
- `camp_dap_main_windows.camp`: Windows, `ReadFile` and `WriteFile` on the standard handles. Only pipes are supported.

The two platform files have distinct function names and `main.camp` picks one with `configured(...)`, because `requires`
is an annotation, not a fence: both files are always compiled.

The program that is debugged runs in this process and would share the protocol's streams, so `main` first duplicates
standard input and output to private descriptors (handles on Windows) and points descriptors 0 and 1 at the null device
and at standard error. The program reads end-of-file and its output lands on the adapter's standard error; if the streams
cannot be moved the adapter exits with code 1 instead of risking a corrupt protocol. The adapter writes nothing on the
protocol channel besides the protocol. Run the editor against it by naming the executable as
the debug adapter and launching with `project` set to a `.campbuild` or `.camp` file.
