# camp-testsuite

This independent test-only module owns the permanent numbered semantic
goldens and their discovery/comparison harness. Its in-scope IDs and purposes
are maintained in [CHECKLIST.md](CHECKLIST.md); excluded IDs remain reserved
without fixtures. Each of the 24 group folders starts with code-free skipped
placeholders. Active source and project fixtures are added only after their
behavior and expected output have been reviewed.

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
in a printed declaration (conformance). `api` goldens have no bootstrap oracle.

Every `api` golden also has a `// Covers:` line. `tools/validate-projection-coverage.sh` (part of
`tools/validate.sh`) joins those lines and fails when an entry of
`projects/camp-compiler/modules/camp-metadata/projection-coverage.txt` (every declaration kind, modifier,
parameter mode, type form, attribute and value kind the printer can write) appears in none of them. An entry
that no approved golden covers yet carries a deferred reason, which the script prints, and the script fails
once such an entry becomes covered. When the printer learns a new form, add its entry and a golden that
covers it.

Language goldens do not select targets or use Waystone facts as stand-ins for
Camp configuration. Use one project root with, for example,
`-d DECLARED_TRUE=true` and `-d DECLARED_FALSE=false` when a fixture needs
custom facts; current beta build syntax uses `true`/`false`, not numeric
`1`/`0`. A case that requires a specific target or target layout remains
skipped. Give independently compiled
cases separate permanent golden IDs rather than sibling `.campbuild` variants.
New error goldens must assert a cause-specific, helpful diagnostic and exact
offending-token coverage; `SEMANTIC_INVALID` is not an acceptable new expected
result. `validate-structure.sh` enforces this, with a fixed allowlist for
pre-existing transcripts pending diagnostic migration. Multiple related
invalid literals may share one golden when the single source deliberately
tests the same rule family.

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

Run its tests from the beta repository root with:

```sh
"$CAMP_BOOTSTRAP_TOOL" test projects/camp-compiler/modules/camp-testsuite/camp-testsuite.campbuild
```

A project golden may supply same-stem `.camp` and `.campbuild` helpers. Helper
builds must be reachable through ordinary project references from the single
golden root; they do not become additional test children. The harness sorts
helpers and supplies a bounded in-memory input graph with no filesystem
fallback. Target and variant selection is forbidden in both roots and helpers.
