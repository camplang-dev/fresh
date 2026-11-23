# Design note: native imports in a `.wir`

Written for steering 44 section 4a. **Approved by the owner (steering 45, Q-63) with every
recommendation of section 8.** It answers what an image records about the native libraries its module needs, and how
`campc` binds them when it loads the image. Where it differs from `journals/MODULE_LOADING_CONTRACT.md`
the contract is corrected as section 3 says.

**Built (ticket 5189).** Where the build differs from the text below: the providers an image selects are decided when a
*session* starts, in `camp-service` (`compilationSelectImageImports`, beside the only code that reads target facts),
and `campc run FILE.wir` does the same for the program's own image; `campc` itself only prints the sentence. Only
`c`, `m` and `kernel32` are logical names a build can write today, since any other name in a build file is a file; so
any other library is recorded as a `PATH` line. The PATH test is in `cli-03-02`, not `cli-05`. Conditions over the
image's own flags are decided from the flag formulas the image records.

## 1. What exists today (read at beta `bea45115`)

- **A build file selects native providers.** `--import [NAME=]LIBRARY` (`-i`), optionally guarded
  as `--import{FORMULA}`, names a provider for the interpreter. `NAME` is the alias; omitted, it is
  the library's basename through its first dot. The library is `c`, `m` or `kernel32` (loaded by
  name from the host), or a path relative to the build file (`camp_cli_compile.camp`,
  `appendCampCliBuildNativeImport`). `std-beta.campbuild` has two lines:
  `--import{STD_FILE} c` and `"--import{STD_FILE && OS_WINDOWS}" kernel32`.
- **`run` and `test` select directives at start.** After the final configuration is resolved,
  `campc` walks the directives of every module of the build graph (the root and every
  `--project-reference`), keeps those whose formula is true for the configuration and the selected
  target's facts, and passes the result to the session as providers (`camp_cli_run.camp`, around
  line 430). A build (`campc build -o`) selects no target, so it evaluates nothing and records
  nothing.
- **An image names the alias a native call uses, nothing more.** Each native call in a `.wir`
  carries a provider string (the alias in `@import("name")`, or `__camp_unqualified` when the extern
  has none) and the native symbol (`camp_wir_emit.camp`, around line 2576). No library name, no
  `--import` line and no condition about a provider is in the image.
- **So a library that is loaded as an image loses its providers.** A project reference is built from
  its build file, whose directives are in the graph, so it works. A `-r` image has no graph. The
  implicit `std` is an image since B9.R, so `campc` adds `c` and `kernel32` for it itself
  (`appendCampCliStandardLibraryImports`, Q-61 item 1). Any other `-r` library fails at its first
  native call, and so does `campc run FILE.wir` of a program that calls a native function (README of
  camp-cli: "accepts no `--import` provider").
- **Documents.** Language 17 and 19 and semantics 11 describe `@import("name")` as provider
  metadata on an extern declaration and say that the bootstrap has no `--import` option at all. The
  option is beta's (B7.8, `camp-build` README). There is no `--import` pragma in source.
  `MODULE_LOADING_CONTRACT.md` section 10 says a `.wir` never contains "a resolved native library",
  and PC-4 scans an image for host paths.
- **Flags are already recorded.** `camp.flags` (metadata set `CFLG`, schema 1.0, table `FLAG`) holds
  each flag's name and formulas as text, and since B9.R the consumer declares them for the image
  (`compilationCollectImageFlags`). A formula over those flags and target facts can therefore be
  evaluated for an image the same way as for a build file.

## 2. The design

**D1. The image records its build's `--import` lines, as written, in a new metadata set.**

- One row per `--import` directive of the module's own project: the root build file and the files
  it includes (`@file`), in the order read. Not recorded: a directive of a referenced project (that
  project's own image records it), a directive of a `-r` image (same), and an `--import` on the
  command line (that is the consumer's own say, section D4).
- A row holds the **alias** (the `NAME`, with the default already applied), the **library** as
  written, the **condition** as the formula text of `--import{...}` (empty: unconditional), the
  position (`ordinal`) and flags.
- **Source pragmas do not exist**, so none are recorded. `@import("name")` stays what it is: the
  alias a call uses, already in the image's call records. It binds nothing.
- **Which table.** A new set `camp.imports` (`CIMP`, `0x43494D50`), schema 1.0, one table `IMPORT`
  (`0x4001`), beside `camp.flags`. Not `camp.api`: it is build information, not interface, so the
  interface fingerprint (contract section 8) does not cover it and `camp.api` stays at 1.7.
  Rows:

  | Column | Type | Meaning |
  |---|---|---|
  | `alias` | `STRING32` | Provider name the module's native calls use |
  | `library` | `STRING32` | Library as written when it is a logical name; empty when the build wrote a path (flag below) |
  | `condition` | `STRING32` | Formula text; empty means always |
  | `declaring_module` | `STRING32` | Name of the module whose build wrote the line (the image's own name, so a merge of rows stays attributable) |
  | `flags` | `U32` | Bit 1 `PATH`: the build named a file, which the image does not keep |
  | `ordinal` | `U32` | Position among the module's lines |

- **No host path is ever recorded** (contract section 10, PC-4). A library written as a path
  relative to the build file (`--import cairo=libs/cairo.dll`) is recorded as alias `cairo`, empty
  library, flag `PATH`: the image says "this alias needs a provider" and the consumer supplies it
  (D4). A logical name (`c`, `m`, `kernel32`, `cairo`) is kept as written.

**D2. Conditions stay formulas and are decided when the program starts.** The text is the
`--import{...}` grammar, the one `camp.flags` formulas use. `campc` evaluates it with the evaluator
it already runs over build-file directives, against the consumer's final configuration (the image's
flags are declared in it since B9.R) and the selected target's facts. This follows the owner's
2026-11-19 ruling (configured facts and flags are bound at startup) and keeps one `.wir` for every
host: `STD_FILE && OS_WINDOWS` is recorded whole, and neither half is chosen when the image is built.
A build cannot decide it: it selects no target (camp-build README). Waystone's own `CONDITIONS`
section (`conditions-v1.md`, domain "metadata record") could carry the predicate as a DAG instead;
section 9 asks.

**D3. `campc` turns each selected row into a provider, before anything runs.**

1. After resolving the configuration, `run` and `test` read `camp.imports` of every image they load
   (the implicit `std`, each `-r`, and the built `.wir` of each project reference as a check against
   the build graph; the graph stays the source for a project reference's providers).
2. A row whose formula is true is a provider `alias = library`, entering the same list as an
   `--import` line (`appendCampCliBuildNativeImport`). A logical name `c`, `m` or `kernel32` is
   resolved by the host loader as today. **Any other logical name** is looked up by the platform's
   library naming (`libX.dylib`, `libX.so`, `X.dll`) in the loader's standard search path only,
   never relative to a build file.
3. **A library that cannot be found** is reported at session creation, before any initializer runs,
   not as a trap at the first call:

   ```
   campc: native library 'cairo' for alias 'cairo' was not found (required by module 'draw'): <loader message>
   ```

   exit 1. A row with flag `PATH` and no provider from the consumer reports the same line with
   "has no library: pass --import cairo=PATH".
4. `campc run FILE.wir` reads the image's own rows the same way, so a program built to a `.wir` runs
   with no flag (today it traps on its first native call).

**D4. The consumer's say.** Providers have a rank, highest first: the command line, the root's build
files, referenced projects' build files, images' `camp.imports`.

- A consumer adds any alias it likes.
- For one alias, a **higher rank replaces** a lower rank's library: the program's owner may bind
  `c` to another C library, or give a `PATH` alias its file.
- Two sources of **equal rank** that select the same alias with different libraries are an error
  naming both, unless a higher rank names the alias (D5).
- The same alias with the same library from several sources is one provider (today's rule).

**D5. Several images.** Two images that both select alias `a`: with the same library, one provider;
with different libraries, `campc: native alias 'a' is bound to 'x' by module 'm1' and to 'y' by
module 'm2'; pass --import a=LIBRARY to choose` and exit 1 before running. Different conditions are
no conflict unless both are true. An alias whose rows are all false is never opened (today's rule for
build files: "an inactive directive causes no provider or path work").

## 3. What it replaces and what else changes

- **Goes:** `appendCampCliStandardLibraryImports` and its target-fact test in `camp_cli_run.camp`.
  `std`'s two lines in `std-beta.campbuild` become the source of truth, recorded in `std.wir` by the
  library build (`build-debug`, `build-release`), so a stale image at an old layout is refused (D6).
- **Contract:** `MODULE_LOADING_CONTRACT.md` gains a section "native providers" (an image records its
  `--import` lines; the consumer decides) and its section 1 and 10 are corrected in place; section 9
  (the build fingerprint) says the recorded rows are part of the image, and the build file's
  directives already join the fingerprint (item 2 of its list), so no reuse rule changes.
- **READMEs:** camp-cli (the `std` paragraph that names the stopgap; "`run FILE.wir` accepts no
  `--import`"), camp-build (what a recorded `--import` is), camp-metadata (the new set), std-lib.
- **Tests that change:** no unit test names the stopgap; the camp-cli tests that run the real library
  (`camp_cli_standard_library_tests.camp`, which copies the library's build file to keep its provider
  selection) and the `cli-04` scenarios exercise it, and keep passing. The `cli-04-01` missing-library
  message is unchanged.
- **Docs of the bootstrap** (language 17, 19, semantics 11) are `dev`'s and are not edited: they say
  the bootstrap has no `--import`, which stays true of the bootstrap.

## 4. Format

- A new metadata set only. The WIR container, `camp.api` (1.7) and `camp.flags` (1.0) are unchanged.
- **Older images** have no `camp.imports` and read as "no rows", as today. An image of `std` built
  before this lands has none, so the stopgap must go in the same commit as the rebuilt image
  (`build-release` and `build-debug` rebuild `std.wir`; a missing row for `std` is the clear
  failure the message in D3 gives).
- **Older compilers** reading a new image must skip an unknown set. To confirm in the first slice
  (a reader that rejects unknown sets would make this a WIR minor-version change, and the note would
  then ask the owner).

## 5. Tests (`TESTING.md`: expand, then add)

- **Scenario `cli-03-02-compiledWirReferences`:** add steps for a `-r` library whose build has
  `--import` and calls `abs` through it: the consumer runs with no flag (fails today with "execution
  failed with status 10"); the same library with `--import{OFF} ...` and the flag off; a library
  that names a library which does not exist, expecting the D3 line and exit 1.
- **Scenario `cli-04-02-realStandardLibrary`:** unchanged steps now prove `std.wir` carries its
  providers (the Hello World step passes with the stopgap removed).
- **A conflict step in `cli-03-02`:** two images, one alias, two libraries: the D5 line; then the
  same with `--import a=c` on the command line: it runs.
- **`cli-05-build-files`:** one step: `--import` with a `PATH` library built to a `.wir`, and the
  consumer's `--import` supplying it.
- **Unit tests:** `camp-metadata` (write and read `camp.imports`; the PC-4 scan finds no path in it),
  and `camp-cli` (rank and conflict rules, in the harness that already tests `--import`).
- **`host/` scenarios** (none exist yet): one at the B9.10 gate that runs the same `.wir` on
  Windows and WSL and compares the providers it selects (`kernel32` there, not on macOS).
- No new IDs are needed for any of these; each expands an existing scenario.

## 6. Order of work

1. Schema, encoder, reader and `metadata json` output for `camp.imports`; the service records the
   build's rows; metadata tests; the unknown-set check.
2. `campc`: read rows, evaluate, rank, conflict and missing-library messages; remove the stopgap;
   `run FILE.wir` reads its own rows.
3. Scenarios, READMEs, contract.

## 7. Risks and what is not designed

- A library written as a path is not portable by nature. D1 keeps the alias and leaves the file to
  the consumer; whether that is enough for the packages of B10P is for that stage.
- Opening a library eagerly at session creation may differ from today's lazy resolution of some
  providers; the first slice measures it (`std` opens `c` already).
- No sandbox or trust story: running an image runs the libraries its rows name, as running the
  program's own `--import` does today.
- Not designed: AOT (`--import` has no AOT meaning, camp-cli README); `--link` and `--framework`
  (B10N).

## 8. Open questions for the owner

1. **Table or predicate.** Keep the condition as formula text in `camp.imports` (as `camp.flags`
   does), or attach it as a Waystone predicate DAG to the metadata row (`conditions-v1.md`)?
   *Recommend text:* `campc` already evaluates that grammar, Waystone never reads Camp's sets, and one
   evaluator serves build files and images.
2. **A library written as a path.** Record alias only and let the consumer supply the file (D1), or
   refuse such a build when it produces a `.wir`? *Recommend record the alias:* a `.wir` is a build
   output a consumer may well run with its own copy of the file.
3. **Other logical names.** Resolve `cairo` by the platform's naming in the loader's search path (D3),
   or only `c`, `m`, `kernel32` and let anything else come from the consumer's `--import`? *Recommend
   the platform naming:* it is what a package would need, and it never reads a file beside a build.
4. **Precedence.** Command line over root over referenced projects over images, with an error for
   a clash at equal rank (D4, D5)? *Recommend yes:* the program's owner always has the last word, and
   a silent first-wins would make results depend on reference order.
5. **Programs.** Should an executable's own `.wir` record its lines too, so `campc run FILE.wir`
   needs no flag? *Recommend yes:* the same rows, no extra format.
6. **Missing library at startup.** Fail before any code runs (D3), or only at the first call as
   today? *Recommend before:* a trap deep in a run names neither the library nor the module.
