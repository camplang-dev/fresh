# Camp Build Model

`camp-build` parses caller-supplied `.campbuild` documents into a deterministic,
acyclic beta module graph. It depends on `camp-core` for compact identities and
the beta-owned `ext-argparser` package for directive option parsing.

The model accepts a closed, caller-provided source universe rooted at beta. It
does not search the host filesystem or resolve packages, so every source and
direct project reference is validated against that universe before graph
construction. Syntax, target resolution, and package loading remain separate
responsibilities. Source-set directives for native inputs are preserved, while
the graph's source descriptors identify only Camp documents for frontend work.

The same `ext-argparser`-backed directive parser recognizes command arguments,
`.campbuild` lines, and source-directive adapters. `-d` declares a symbolic
module flag/default; `-c` configures an already declared flag. The resolver
retains formulas, scope, documentation, and provenance without mutating
imported Waystone facts.

`--requires EXPRESSION` adds a written condition to the module requirement (several combine with `&&`); a name in it
must be a target fact or a visible module flag, so a stdlib flag such as `STD_FILE` resolves only where the stdlib's
flags are part of the build. `--explicit-requires` and `--implicit-requires` select the requirement mode (kinds
`EXPLICIT_REQUIRES`, `IMPLICIT_REQUIRES`); they are one group like the within options, so two different values at one
level are `BUILD_CONFLICTING_OPTION`. The configuration keeps the written requirements (`getRequirement`); the proof and
the modes are camp-service's and camp-semantics's, and publishing belongs to the later BETA-029 parts.

`--project-reference PATH:static` contributes a direct source-module edge. The link kind is `:static` or left out
(beta links no other way; `:shared` and any other kind are `PROJECT_REFERENCE_LINK_UNSUPPORTED`), and the path is a
relative path to a `.campbuild` file, which may climb out of the build file's tree. The CLI resolves the other forms
(absolute, a directory, no `.campbuild`) to that one before the model reads the text, and a build file outside every
`projects/NAME` directory is a project named for its own directory.
`--use PACKAGE@VERSION` is preserved as a package request for the read-only
package resolver; the build model does not restore or mutate package state.

`--natural-min BYTES` and `--natural-max BYTES` set the width range, 2, 4 or 8 bytes with the minimum not above
the maximum, that a compilation assumes for plain `nint` and `nuint` (default 4 to 8). They are compiler options, not
`-d` configuration, so `requires` and `configured(...)` never see them, and they change diagnostics only. The
directive kinds are `NATURAL_MIN` and `NATURAL_MAX`; a condition on either is rejected, and the combined range is
checked by the compilation (design note 4.8; `nint-width-and-carrier-rules.md`).

Every named build argument except `-d`/`--declare` may use a
`{CONFIGURATION_EXPRESSION}` suffix. The model retains that expression and only
evaluates it after every declaration and configuration has resolved; a false
selection must be discarded before source globbing or provider work. The early
argument-file grammar is `@path.campbuild` or
`@{TARGET_EXPRESSION}path.campbuild`; its predicate can name only target facts,
because it runs before any flag exists. A build selects no target, so the
predicate is evaluated with every target fact false: `@{OS_WINDOWS}windows.campbuild`
is never read by a build, and `@{!OS_WINDOWS}posix.campbuild` always is. There is no
diagnostic and no target verification here; if a program is wrong for a target,
other diagnostics report it. A tool that shows which alternatives are active passes
its own fact values and the predicate is evaluated against those. `--import`/`-i`, `--link`/`-l`, `--framework`/`-f`,
`--reference`/`-r`, `--use`, and `--include` have stable parsed directive
records. A selected `--import` supplies a native provider after final
configuration evaluation. An inactive directive requires no provider or path
work. `BUILD_AOT` applies only to native import conditions. It is true when
building a native artifact and false when interpreting. Use
`--import{!BUILD_AOT} NAME=LIBRARY` for an interpreter-only provider.
A compile records the root module's `--import` lines as written in its image
(`camp.imports`). The consumer of that image selects the directives.
See *Native providers of an image* in the camp-cli README.
`--link` and `--framework` remain B10 AOT
placeholders. Reference directives are checked at load, with a code and the directive's location: `--project-reference` takes only a `.campbuild` file (a `.wir` is named as the wrong kind), `--reference` only a `.wir` file (a project or a native library is named as the wrong kind), a referenced build file that cannot be read is `MISSING_REFERENCE`, a well-formed `--reference` of a `.wir` is kept as a directive (the compiler reads the file when it builds), and a well-formed `--use` is reported as not yet available (B10P).

### `#build` lines (B10P.4)

`loadBuildGraph` reads the `#build` lines of the prelude of every source a module selects, from the text of the source's input (a caller
that supplies none gets none): `camp_build_pragma.camp`. Each line is one `.campbuild` line (`parseBuildArguments`, the grammar of build
files and the command line); its directive joins the selecting module's directives with `ConfigurationProvenance.SOURCE_DIRECTIVE`
(`BuildDirectiveDescriptor.provenance`) and a location in the source document, so a diagnostic names the source file and the line. A
source may write `--declare`/`-d`, `--configure`/`-c`, `--requires`, `--use`, `--reference`/`-r`, `--nostdlib`, `--artifact`,
`--explicit-requires` and `--implicit-requires`; any other option or a positional source is
`PRAGMA_OPTION_NOT_ALLOWED` (`BUILD_PRAGMA_OPTION_NOT_ALLOWED`), and a `#build` line after the first token that is not a comment or
a `#` line is `LATE_DIRECTIVE` (`BUILD_LATE_DIRECTIVE`). The lines are a level below the build file and the command line. For `--artifact`
and the requirement mode, two lines of one module with different values are `CONFLICTING_PRAGMA_OPTION`, and once all directives of a module
are read, an unconditional build file value drops the unconditional lines of that option, so a consumer sees only the value in force. A
source never conflicts with its build file. The command line's requirement mode is not a graph directive: the compiler lets it override a
`SOURCE_DIRECTIVE` one.

## Module loading contract (B9.3)

The contract is [`journals/MODULE_LOADING_CONTRACT.md`](../../../../journals/MODULE_LOADING_CONTRACT.md). This module will own, from B9.5: the graph rules for module names
(unique names, no project-reference cycles, a flag declared once and configured at most
once), the kind checks of `--project-reference` and `-r`, and the inputs of the build
fingerprint (sections 3, 7 and 9). Nothing of it is implemented yet.
