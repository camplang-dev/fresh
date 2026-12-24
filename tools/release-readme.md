# Camp

This folder holds one release of Camp for one platform. `VERSION` names the release, the commit it was built from and
the platform.

- `bin/campc` is the compiler, `bin/camp-lsp` the language server and `bin/camp-dap` the debug adapter. Keep the files
  in `bin/` together: the programs load the libraries beside them.
- `lib/std/std.wir` is the standard library. `campc` finds it beside its own `bin` folder, so no environment variable is
  needed. If `CAMP_HOME` is set, it wins.
- `extras/editors/` installs editor support; see `extras/editors/README.md`.

Add `bin` to your path, with `extras/add-to-path.sh` on Linux and macOS or
`powershell -ExecutionPolicy Bypass -File extras\add-to-path.ps1` on Windows, then check the install:

```sh
campc --version
```

Building native programs needs a C compiler: Visual Studio's C++ tools on Windows, GCC on Linux, or Apple's command
line tools on macOS.

Camp is licensed under the MIT License; see `LICENSE`. `TRADEMARKS.md` says how Camp's names and logo may be used.

Programs compiled with Camp are not considered derivative works of Camp merely because they were compiled with Camp, linked with the Camp standard library/runtime, or contain compiler-generated support code.
