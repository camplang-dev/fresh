# Recovering Fresh

The `recovery-3c44da22` release in `camp/fresh` was made from
`3c44da2230f188980dc367e970b9bb2cbd8bbeb9`. Download the native archive
for your x64 host from Releases into a new working directory. Each
archive keeps the compiler and its matching Std together under one directory.
Use Apple Command Line Tools on macOS, GCC on glibc Linux, or an x64 Visual
Studio developer shell on Windows.

## Build Fresh with the released compiler

On macOS or Linux, choose the matching `kit` value and replace
`<fresh-clone-url>` with the clone URL for `camp/fresh`.

```sh
kit=campc-macos-x64                      # Linux uses campc-linux-x64
tar -xzf "$kit-3c44da22.tar.gz"
kit="$PWD/$kit"
git clone --no-checkout '<fresh-clone-url>' fresh
git -C fresh checkout --detach 3c44da2230f188980dc367e970b9bb2cbd8bbeb9
(
  cd fresh/projects/camp-compiler/modules/campc
  env -u CAMP_HOME "$kit/bin/campc" build campc.campbuild --target host --profile RELEASE
)
```

On Windows, run PowerShell from the x64 developer shell.

```powershell
tar.exe -xzf campc-windows-x64-3c44da22.tar.gz
$kit = (Resolve-Path .\campc-windows-x64).Path
Remove-Item Env:CAMP_HOME -ErrorAction SilentlyContinue
git clone --no-checkout '<fresh-clone-url>' fresh
git -C fresh checkout --detach 3c44da2230f188980dc367e970b9bb2cbd8bbeb9
Push-Location fresh\projects\camp-compiler\modules\campc
& "$kit\bin\campc.exe" build campc.campbuild --target host --profile RELEASE
Pop-Location
```

The new executable is under `fresh/projects/camp-compiler/bin/` in the
host-specific `_RELEASE` directory. Keep the release's `lib/std/std.wir` when
replacing its compiler with the rebuilt executable.

## Build the compiler from generated C

A release's C source package is built as [`BUILDING.md`](BUILDING.md) says. This section is for the `3c44da22` kit.

Download `campc-c99-3c44da22.tar.gz` into the same working directory as the
unpacked native archive. The C archive includes the compiler and the C source
and build files for its providers, including Std and Waystone.

```sh
tar -xzf campc-c99-3c44da22.tar.gz
PATH=/usr/bin:/bin:/usr/sbin:/sbin make -j4 -C campc-c99
mkdir -p recovered/bin recovered/lib/std
cp campc-c99/build/campc recovered/bin/
cp "$kit/lib/std/std.wir" recovered/lib/std/
```

The generated build files also provide `build.bat` for an x64 Visual Studio
developer prompt. Run it inside `campc-c99` and copy
`build\campc.exe` and the Windows archive's `lib\std\std.wir` into the
same installation layout shown above.

On macOS x64, verify the C-built compiler with its installed Std.

```sh
compiler="$PWD/recovered/bin/campc"
mkdir smoke
cd smoke
printf '%s\n' '--name smoke' '--artifact exec' 'smoke.camp' > smoke.campbuild
printf '%s\n' 'export void main() { Console.writeLine("HELLO WORLD"); }' > smoke.camp
env -u CAMP_HOME "$compiler" build smoke.campbuild --target host --profile RELEASE
./bin/clang-macos-x64_RELEASE/smoke
```

The program prints `HELLO WORLD`.
