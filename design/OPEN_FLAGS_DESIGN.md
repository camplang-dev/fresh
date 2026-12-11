# Open project flags in a WIR image

Status: design for review (camp/hq#774). Nothing here is implemented. It records the owner's decisions of
2026-12-03 and 2026-12-05 as rules (R1-R9 below keep the numbers of the ticket), says how each rule is built,
and lists what the code and the other documents must change. When it is accepted, the documents named in
section 9 get their text changes and this file becomes the reference for them.

## 1. What changes, in one paragraph

A project flag (`--declare`) is today a constant by the time a `.wir` is written: the producer substitutes each
flag's formula (or default) into every predicate, so the image holds only target facts. After this work the
flag stays an atom of the image. A library is built once and ships one `.wir`; the program that loads it
settles every flag's value, once, before anything runs; a native build settles it when the C tree is built
and writes the value into the build recipe (camp/hq#804). Waystone does not learn what a flag is: to it, a flag is a
fact whose value the embedder supplies, the same as `OS_WINDOWS`.

## 2. What exists today (probed at fresh `0ac03928`)

- `campc build -d FAST=false` and `-c FAST=true` write different images (exit 3 and 7 for
  `export int main() => configured(FAST) ? 7 : 3;`). `campc run a.wir -c FAST=true` ignores the `-c`.
- A WIR module already carries a list of the *fact names* its predicates use
  (`getConditionFact(index)`, `getConditionFactCount()` in `camp-wir`; `FACT` nodes name a `WirFactId`). The
  embedder gives a value for each name (`WirFactAssignment { fact; value }`); a name it cannot give is
  `PREDICATE_UNKNOWN_FACT`, never false. Today the embedder looks the names up in the target's catalog
  (`camp_wir_execution.camp`).
- Std declares three flags (`STD_FILE`, `STD_TIMER`, `STD_PLATFORM_HOOKS`) and configures two of them with
  formulas over target facts. They are used only in `requires (...)` and `configured(...)` of functions and
  blocks (about 80 sites in `std_io*.camp`, `std_time_platform.camp`), never in a type alias.
- No other library of the repository declares a flag. Tests and scenarios do: the scenarios `03-01` and `04-01`,
  the CLI and build unit tests, and the golden corpus (`TEST_TRUE`, `TEST_FALSE`, `ALIAS_TRUE`, `FLAG_A`..`FLAG_C`
  and others, set by the golden's build line).
- Constructs on a *target-selected* integer alias today (the same constructs on a flag-only alias are
  accepted, because the alias collapses at build time to one type). Probe results, `campc run`:

  | Construct on `alias Real = configured(X): short, int;` | `X` a flag | `X` a target fact |
  |---|---|---|
  | struct field, positional initializer, method receiver and result, lambda parameter | accepted | accepted |
  | `overload` parameter chosen by the alias | accepted | `SEMANTIC_ALIAS_TARGET_*`: needs one concrete type |
  | `/` on arms of mixed signedness (`short`, `uint`) | accepted | sign-dependent diagnostic |
  | floating-point arms (`double`, `float`) | accepted | "floating-point type ... not supported yet" |

  So the rows of the third and fourth lines are the code that stops compiling when a flag-only alias stops
  collapsing. In the repository the flag-dependent aliases are in the golden corpus and the unit tests; the list
  is in section 8.

## 3. Rules and how they are built

### R1. A flag is a fact the embedder supplies

Recommendation, answering the open question on the ticket: **yes, an open flag reuses the fact machinery, and
nothing else is added to Waystone.**

- The predicates of an image may name a flag atom. It is an ordinary entry of the module's fact-name list; the
  name is the flag's name exactly as declared. A flag name cannot be a catalog fact (declaring one already
  fails today), so no spelling can collide, and a name is unique inside one link scope (hq#803), so no module
  qualifier is needed in the predicate.
- The fact record needs to say *open flag* as against *target fact*, so that an embedder that settles
  flags knows which names to settle and which to look up in the catalog. It is one bit of the existing fact
  record or one new column; the choice belongs to the format work (step 3 of the order) and is a change of
  `conditions-v1.md` and `predicates-v1.md` of Waystone. The `PREDICATES` pool itself, its opcodes and its
  evaluation do not change.
- Both arms of every `configured(...)` choice and every declaration under `requires` that names a flag are
  kept with their conditions, exactly as for target facts (`PORTABLE_BUILD_OUTPUT_DESIGN.md` 4.4). Each library
  is analyzed once against all of its own flags.
- **Proofs.** `requirementProves` treats a flag as one more atom of its truth table (still 16 atoms over the two
  predicates compared). A flag has no value at build time, so a use that needs `FLAG` to be true is proven by
  the context only. One thing keeps the standard library compiling: a module's *own* configuration of a flag is
  an axiom while that module is analyzed (`STD_TIMER` is configured as `STD_FILE`, and `STD_FILE` as a formula of
  target facts). The analysis may rewrite the flag by its formula **inside the proof only**; the image still
  holds the flag atom. A configuration made by a consumer is never an axiom of the library (the library does not
  know it). *Question A for the reviewer.*

### R2. A configuration is recorded by the module that makes it

The module's `camp.flags` set (`camp-metadata-v1.md`) keeps its row per declared flag and gains one row per
*configuration of a flag it does not declare*: declaring module, flag name, formula text, and the module that
configures. The row of an own flag that the module configures stays as it is. The declaring library's image
never changes. A configuration is a requirement of the configuring module: it becomes part of that module's
own availability, not of its dependency's.

### R3. Configurations must agree

- *Settled flags.* Collect every configuration of the flag across the loaded graph (the root's command line
  counts as one, named `<command line>`). If there is none, the value is the declared default.
- *Agree* means the formulas are equivalent: the same truth table over the atoms they mention (target facts and
  other flags). `requirementProves` already does this (`ARCH_X86 && true` agrees with `ARCH_X86`; equal values on
  today's target are not enough). Two formulas that mention more than 16 atoms together are refused with a
  diagnostic naming both, as a proof is today.
- *Disagree* is an error that names both configuring modules, their formulas and the flag. It is found at build
  time when one build sees both and at load time otherwise. This replaces dev semantics 12's "at most once,
  even with the same value" for WIR.
- *Cycles.* A flag whose formula (through other flags) names itself is `configuration cycle`, an error as today.
- *Where it runs.* The settle step and the agreement check are Camp's, not Waystone's: they read `camp.flags`
  and the formula language. They live in `camp-service` (the build, with `settleOpenFlags`) and in the loader
  that `campc run`, the language server and the test runner already use to start a program
  (`camp-wir` execution). Waystone receives final values as fact assignments, and its own loader and AOT
  never read `camp.flags`. This keeps Waystone free of Camp (owner ruling 2026-11-18).

### R4. Defaults

A flag nobody configures takes its declared default when it is settled. A default is a literal; a flag cannot
default to a formula.

### R5. Settling points

- **Interpreted:** the embedder settles every flag of the loaded graph once, before the first module
  initializer, from the `camp.flags` rows of all loaded modules plus the command line's `-c`, then hands the
  values to the loader as part of the fact assignment. Every module sees the same result.
- **Native and C99:** the C tree is generated once per module and folds nothing (hq#804, amendment of
  2026-12-05): each flag atom becomes a preprocessor condition on a macro named exactly as declared; the build
  recipe gives the value. A configurable flag gets `#ifndef NAME / #define NAME <default> / #endif`; a flag its
  own module fixes gets its value plus an `#error` when defined from outside. Native target folders keep their
  flags part, one per flagset (hq#805). Until hq#804 lands the C generator receives the settled value as it
  does today, as a fact assignment.

### R6. Command line

- `campc build -c NAME=value` records the configuration in the root image, under the name `<command line>`'s
  module (the root's name). The image differs from an unconfigured build and runs with that value without
  repeating `-c`.
- `campc run app.wir -c NAME=value` configures, for that run only, flags no module configured. A `-c` that
  agrees with a configuration already in the program is allowed (owner, Q2); one that disagrees is an error
  under R3. The silent ignore ends.
- `campc run project.campbuild -c ...` builds and runs as today.
- A flag declared in a referenced project can be configured from the root's command line. Today `-c` goes to every
  project and fails as "never declared" in the others; after this change a `-c` names the flag's declaring
  module by looking it up in the graph, so only an unknown flag is an error.

### R7. Fingerprints

A library's interface fingerprint covers its declared flags with their defaults and *its own* configurations
(the declared-flags item of `MODULE_LOADING_CONTRACT.md` section 8 stays), never a consumer's. A library's build
fingerprint no longer covers a consumer's configuration (item 3 of section 9 loses "any configuration of its
flags by a consumer"): a referenced project is built once, whatever its consumers configure. A consumer's
fingerprints cover the configurations it records, as its own directives.

### R8. Output layout

Every `.wir` goes in `bin/NAME.wir`, the root included, with no `wir[_<flags>]` folder; a referenced library image
has no flags part. camp/hq#744 moves the layout now. Native and C99 folders keep a flags part where the
flagset differs (hq#805).

### R9. Unchanged

Native static and shared libraries and executables settle their flags as semantics 12 says. A shared native
library built from WIR is a binary boundary: all its flags, declared flags and target facts alike, are settled
inside it and are invisible to consumers. `TEST_MODULE` stays fixed by the build mode; target-owned flags cannot be
configured; unknown flags, duplicate declarations and configuration cycles remain errors.

## 4. Flag-dependent type choices (the blocker)

Today `alias Real = configured(FAST): double, float;` is resolved at build, so it works. With R1 it is a
choice the loader makes, so the *type* must be a bound type whose arm the embedder selects. Section 4.7 of
`PORTABLE_BUILD_OUTPUT_DESIGN.md` does this for integer arms only (`BOUND_INT`/`BOUND_ARM`, selected "as `nint`
is"). The owner requires every arm type to work (Q4). The staged plan:

1. **Generalize the record.** `BOUND_INT` and `BOUND_ARM` become `BOUND_TYPE` and `BOUND_ARM` whose arm names *any*
   type id, not only a primitive; the arm list, its source order, its fallback arm and the selection rule do not
   change, and the binder still replaces the head by the arm it selects before layout, so nothing downstream
   sees a bound type. A struct arm uses the layout the binder already computes at startup.
2. **Bind category by category**, each with its tests in interpreted and native output, in this order, each
   an independent commit: integers of mixed signedness with flag conditions (existing code, new input), then
   characters, `bool`, floating point, strings, pointers (also inside a compound type), fixed and ordinary
   structs, callable newtypes. Classification of operations stays as 4.7 states it for integers, extended to
   "typed against every arm, emitted once": an operation that has one result type on all arms is accepted;
   otherwise a diagnostic lists the arms and asks for narrowing or a cast.
3. **Interim.** Until a category lands, a flag-dependent choice of that category is the existing
   `SEMANTIC_ALIAS_TARGET_CHAIN_UNSUPPORTED`, now naming the flag. It is temporary and must be gone when the
   ticket closes (owner, Q4).

Two points need a ruling before step 2 is written (*Question B for the reviewer*):

- **Floating point, `bool` and pointers.** Dev semantics 12 lists seven categories (integer, character, string,
  fixed struct, ordinary struct, function newtype, delegate newtype) and says "diagnose mixed categories and
  floating-point arms". The ticket (Q4) says every arm type must work, including floats, `bool` and pointers.
  These cannot both hold for the bootstrap. I propose Fresh follows the ticket and the difference is an INFO
  ruling (a deliberate difference), with the language docs updated by their owner. Which one is wanted?
- **Narrowing.** Semantics 12 requires narrowing for methods, overload selection, constructors, positional
  initializers, interface conversions, lambdas and `typenameof` on a still-bound type. My probe (section 2) shows
  Fresh accepts struct fields, positional initializers, methods and lambda parameters on a bound *integer*
  already, which is more than semantics 12 allows. Under R1 every flag alias is a bound type, so the same
  question applies to existing flag users. I assume Fresh keeps today's behavior (accepting what it accepts for
  target aliases) and only the constructs it already refuses stay refused.

## 5. Top-level arrays

`fixed int[configured(OS_WINDOWS) ? 4 : 8] value = { 1, 2, 3, 4 };` is a late constant (B9.4 slice D) and works as a
local. As a top-level declaration it is refused ("not a compile-time constant expression"), for a target fact and
also for a flag-only formula, which folds today. Under R1 both are late. The loader computes startup constants
for top-level globals already (struct layouts, `sizeof`); the array length joins them. This is part of step 3.
The bootstrap rejects `configured(...)` in every fixed-array length; not this work, to be filed as a bootstrap bug
if the owner confirms.

## 6. Costs and risks (as ruled)

1. *Errors appear later.* A library build analyzes every arm, so type errors are found there, but an inactive arm
   need not verify its imports and layouts, so an untried configuration may first fail when a consumer loads or
   builds. Mitigation: the author's own tests per configuration. No `--each-configuration` option (owner, Q6).
2. *Proof size.* A truth table has up to 16 atoms over two predicates; flags add atoms only to checks that
   mention them. The 16-atom limit stays in `probe-limits`.
3. *Image size and startup.* Both arms of each flag choice are carried; the loader evaluates more conditions. Small,
   and native builds fold it away (hq#804).
4. *Std.* Std's three flags become open. Every host that runs Std (`campc run`, the language server, the test
   runner, the scenarios) must go through the settle step, or Std fails with `PREDICATE_UNKNOWN_FACT`. The settle
   step is one function used by all of them; the test for it is the existing Std scenarios.

## 7. Code, by module

| Module | Change |
|---|---|
| `camp-service` | Stop substituting; record configurations per module; `settleOpenFlags`; the build-time agreement check |
| analysis (`camp-semantics`) | Flags are atoms of the proof; a module's own configurations are axioms of the proof only; drop the PC-1 entries for `buildValues` and `requirementHoldsInBuild` |
| `camp-wir`, verifier | Open-flag mark of a fact record; the generalized bound type records |
| `camp-metadata` | `camp.flags` rows for configurations of other modules' flags; `active_formula` no longer substituted into the WIR |
| execution loader (`camp-wir`) | Call the settle step and give the values as fact assignments |
| `camp-cli` | `-c` on `run`; the root's `-c` finds a flag's declaring module |
| C generator | One macro per flag atom, as hq#804 says; until then the settled value |
| Waystone | Only the fact record bit and its documents; no loader or AOT logic about flags |

## 8. Probe list (risk 3)

The constructs of section 2 stop compiling for a flag alias, so the uses are listed before any change. Search:
every `alias X = configured(...)` whose condition names a flag, over `std-lib`, `projects/*/modules`, the golden
corpus and the scenarios.

- **Std:** none. Its nine aliases name target facts only; its flags appear only in `requires` and `configured`
  of functions and blocks.
- **Golden corpus (13 files, with the flags the golden's build line sets):** `01-1-18-ordinaryAliases`,
  `01-1-42-aliasArmsRejected`, `01-1-43-aliasCallsRejected`, `02-1-14-conditionalAliasOrder-main`,
  `02-1-17-knownUnavailableSpecifier`, `02-1-18-guardedTargetSpecifier`, `03-1-37-structEqualityRejected`,
  `03-2-06-literalTextFamilies`, `03-3-04-enumValuesAndUnderlyingType`, `10-1-19-aliasPointerQualifierAddition`,
  `24-3-06-metadataTypeDetails`. They use struct, function and integer arms, a floating-point arm in none.
  These goldens are the first tests of the type work: each must give its expected output with the alias kept
  open, or the difference is a ruling. The shared corpus runs on the bootstrap too, so a changed expected file
  needs the owner (goldens are not edited here without approval).
- **Unit tests:** `camp-semantics` `camp_availability_semantics_tests` and `camp_spec_semantics_tests` (alias
  arms over `FEATURE_A`, `FEATURE_B`), `camp-metadata` source model tests, `camp-service` compilation tests (a
  50-flag alias formula). Those that assert a *build-time* choice of arm change to assert the open choice.
- **Scenarios:** `targets/02-aliases/02-01-targetSelectedAliasChecks/rejected-flag` states the rule that a configured
  alias matches only the same alias in an interface or an override, "yet the build flag picks `uint`". It
  already holds for open flags, since the alias is never replaced by its arm; its comment changes, its result
  does not.

The probe of section 2 is repeated per category when each category lands.

## 9. Documents changed on acceptance

| Document | Change |
|---|---|
| `MODULE_LOADING_CONTRACT.md` section 7 rule 7, section 9 item 3 | The embedder settles flags; consumers may configure a `.wir` reference; agreement; the consumer-configuration fingerprint item goes |
| `PORTABLE_BUILD_OUTPUT_DESIGN.md` 4.4, 4.7 | No substitution; flag atoms in predicates; the generalized bound type |
| `camp-metadata-v1.md`, `camp.flags` | Rows for configurations of other modules' flags; `active_formula` not substituted |
| Waystone `conditions-v1.md`, `predicates-v1.md` | The open-flag mark of a fact record |
| `hq/plans/B10N-native-artifacts.md` | WIR output in `bin/` with no flags part (owner of the plan edits it) |

Semantics 12 is not edited. Goldens that configure a flag through an artifact reference differ from the bootstrap,
which keeps the native rule; each is a deliberate difference that needs an INFO ruling.

## 10. Order of work

1. This document and the probes (one design commit, reviewed before code).
2. The generalized bound type, category by category (section 4).
3. Producer, metadata, the fact record bit, the settle step and loader, `-c` on `run`, agreement checks, top-level
   array lengths.
4. Fingerprints and the flag-free layout of referenced images.

Done when: a `.wir` library with flags is built once; two consumers configure it differently and each runs with
its own value from the same image; two modules that disagree fail with both named; agreeing configurations pass;
`campc run app.wir -c NAME=value` applies, agrees or fails as R6 says; flag-dependent type choices of every category work
in interpreted and native output; top-level fixed arrays with a flag- or target-dependent length work; and the
documents of section 9 describe the result.
