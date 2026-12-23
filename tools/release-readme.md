# Camp

This folder holds one release of Camp for one platform. `VERSION` names the release, the commit it was built from and
the platform.

- `bin/campc` is the compiler, `bin/camp-lsp` the language server and `bin/camp-dap` the debug adapter. Keep the files
  in `bin/` together: the programs load the libraries beside them.
- `lib/std/std.wir` is the standard library. `campc` finds it beside its own `bin` folder, so no environment variable is
  needed. If `CAMP_HOME` is set, it wins.
- `extras/editors/` installs editor support; see `extras/editors/README.md`.

Add `bin` to your path, then check the install:

```sh
campc --version
```

Building native programs needs a C compiler: Visual Studio's C++ tools on Windows, GCC on Linux, or Apple's command
line tools on macOS.
