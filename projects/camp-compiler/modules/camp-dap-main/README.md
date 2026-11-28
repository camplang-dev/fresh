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
standard input and output to private descriptors (handles on Windows), points descriptor 0 at the null device and points
descriptors 1 and 2 at temporary files that disappear with the process. The program reads end-of-file; the adapter reads
the two files back after every command and sends the text to the client as `output` events (`DapMainProgramOutput`).
If the streams cannot be moved the adapter exits with code 1 instead of risking a corrupt protocol. Because the program
runs inside the adapter, its output arrives when the command ends (at a stop or at the end of the run), not while it runs,
and one command's worth is capped at 256 KB with a note that the rest was dropped. The adapter writes nothing on the
protocol channel besides the protocol. Run the editor against it by naming the executable as
the debug adapter and launching with `project` set to a `.campbuild` or `.camp` file.
