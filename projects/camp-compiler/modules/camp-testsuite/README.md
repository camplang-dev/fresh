# camp-testsuite

This independent test-only module owns the permanent numbered language
goldens and their discovery/comparison harness; the policy for writing them is
[`TESTING.md`](../../../../TESTING.md). Its in-scope IDs and purposes are
maintained in [CHECKLIST.md](CHECKLIST.md) (the numbering contract and a summary of the groups) and in one `CHECKLIST.md` per group folder; excluded IDs remain reserved
without fixtures.

Each group has one parent `@test`; canonical children use the stable
`##-#-##-lowerCamelCase` stem. `.skip.camp` and `.skip.campbuild` children
report a fixed skip reason without opening the source, and require no expected
file. The parent rejects malformed or duplicate IDs, orphan expectations and
project helpers, multiple build roots for one ID, and ambiguous standalone/project roots before running any
active child. Discovery and helper input order are deterministic.

An active standalone `.camp` begins with `//!expected output|errors|tokens|cst|api|api export`.
An active project root `ID-name.campbuild` begins with
`# //!expected output|errors|api|api export`, a normal build-file comment. It explicitly
names same-stem local helpers such as `ID-name-main.camp`; the harness only
supplies those local files to the closed in-memory workspace, and production
build collection chooses which sources to compile. Project token/CST
projection is not currently supported. Expected/actual files sit beside the
source or root and follow the existing no-blind-blessing lifecycle.

An `api` golden projects the metadata of its module as Camp source (`api export` projects the
exported declarations only) and compares the text with the expected file. A standalone source projects
itself; a project projects its root module, whose named `.camp` sources the self-checks replace, and the
modules it references stay in the input universe so the types it uses still resolve. The module need not
have a `main`. Every `api` golden runs three self-checks, which fail it with their own message before the
expected file is read: the projected text analyzes in place of the module's sources (re-analysis), projects
to itself (idempotence), and `api compare` of the original with the re-analyzed module finds no difference
in a printed declaration (conformance). The leading file-level `requires (...);` line (the module requirement) is left out of the
source that is re-analyzed and of the idempotence comparison: it comes from the written `--requires` and from the bodies, and the
projection has neither bodies nor, read back, a way to tell it from a file requirement. `api` goldens have no bootstrap oracle.

Every `api` golden also has a `// Covers:` line. `tools/validate-projection-coverage.sh` (part of
`tools/validate.sh`) joins those lines and fails when an entry of
`projects/camp-compiler/modules/camp-metadata/projection-coverage.txt` (every declaration kind, modifier,
parameter mode, type form, attribute and value kind the printer can write) appears in none of them. An entry
that no approved golden covers yet carries a deferred reason, which the script prints, and the script fails
once such an entry becomes covered. When the printer learns a new form, add its entry and a golden that
covers it.

`validate-structure.sh` enforces the golden rules of `TESTING.md` section 3
(no target selection, cause-specific error diagnostics, headers), with a fixed
allowlist for pre-existing transcripts pending diagnostic migration.

The module links `camp-service` as a native shared project and `camp-build`
statically for production build-model inspection. Its harness source under
`src/camp_testsuite_*.camp` is an independent implementation, not a consumer
of the now-removed `camp-test-support` module: `camp-service`'s and
`camp-syntax`'s own former asset-based module-local golden fixtures and
discovery runners were both fully migrated/retired before this suite took
over their coverage, leaving `camp-test-support` with no remaining consumer
(BETA-013 removed it; see `journals/standards/factorytest-golden-testing.md`
to reinstate the pattern if a future module needs it). No production module
references this suite.

`TESTING.md` is the testing policy: which kind of test to write, the golden
files, headers and modes, the bootstrap oracle, how to run one group or one
golden, and how to accept a result. This README keeps only what is about the
harness's internals.

A project golden may supply same-stem `.camp` and `.campbuild` helpers. Helper
builds must be reachable through ordinary project references from the single
golden root; they do not become additional test children. The harness sorts
helpers and supplies a bounded in-memory input graph with no filesystem
fallback. Target and variant selection is forbidden in both roots and helpers.

A cross-module golden is a folder named with its ID (`TESTING.md`, section 4): its root build file and
expected file are named like the folder, and each module is a subfolder with its own build file. The
harness (`src/camp_testsuite_crossmodule.camp`) loads the folder into one closed in-memory universe, plans
the projects below the root in dependency order, and runs the root once for each reference kind:

- `source`: every helper project is built as a library with `CompilationReferenceSet.build` (camp-service)
  into an in-memory `.wir` with its interface, in dependency order; the root is compiled against those
  modules and run with them linked, as `campc run` does;
- `wir`: the same, with the `--project-reference` lines removed from the build files, so the helpers
  reach the root only as built modules.

A helper build sees only its own folder and the folders of the projects it references, so a consumer's
errors never fail the build of its library. Discovery treats a dot-less directory name as a golden folder
and skips `bin`. Each kind's transcript is compared with the one expected file, and a failure names the kind.
