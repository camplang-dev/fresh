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
project helpers, and ambiguous standalone/project roots before running any
active child. Discovery and helper input order are deterministic.

An active standalone `.camp` begins with `//!expected output|errors|tokens|cst`.
An active project root `ID-name.campbuild` begins with
`# //!expected output|errors`, a normal build-file comment. It explicitly
names same-stem local helpers such as `ID-name-main.camp`; the harness only
supplies those local files to the closed in-memory workspace, and production
build collection chooses which sources to compile. Project token/CST
projection is not currently supported. Expected/actual files sit beside the
source or root and follow the existing no-blind-blessing lifecycle.

An executable project root may use the ordinary `--target` build argument;
the suite reads it through the production build model and forwards that target
to the service request. For output or error cases needing several explicit target executions,
add same-stem `ID-name-variant.campbuild` helpers. Each variant is an ordinary
build root with its own `--target` and source list, not a separate Checklist
child. The suite runs the canonical root first, then variant helpers in sorted
filename order, and prefixes each transcript with `TARGET target-name` before
comparison. All variants draw from the same closed helper-source universe.

The module links `camp-service` as a native shared project. Its harness source
under `src/camp_testsuite_*.camp` is a separate compilation from the older
`camp-test-support` module, which remains unchanged during migration. No
production module references this suite.

Run its tests from the beta repository root with:

```sh
../dev/bin/campc test projects/camp-compiler/modules/camp-testsuite/camp-testsuite.campbuild
```

On Linux, the shared-service dependency currently needs the isolated PIC
target documented in
[`camp-service/tests/shared_consumer`](../camp-service/tests/shared_consumer/README.md)
because of bootstrap BUG-175. The built-in GCC target is not fixed by this
suite.
