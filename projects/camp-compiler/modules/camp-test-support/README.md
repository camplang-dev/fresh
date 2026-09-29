# camp-test-support

`camp-test-support` owns representation-neutral support for discovery-based
factorytest golden fixtures: deterministic immediate-file discovery, fixture
name and directive validation, mode/extension selection, UTF-8/LF-normalized
file loading and writing, and the expected/actual comparison lifecycle. It
knows nothing about tokens, CST, compiled output, or diagnostics; that
representation-specific work belongs to the owning module. `camp-syntax` is
its current consumer, for its own module-local token/CST goldens.
`camp-service`'s former module-local output/error goldens were fully migrated
into the independent `camp-testsuite` language suite and their runner
retired; `camp-testsuite` implements its own discovery/comparison harness
(`src/camp_testsuite_*.camp`) rather than consuming this project.

See `beta/journals/standards/factorytest-golden-testing.md` for the complete
fixture, mode, directive, and expected/actual lifecycle contracts this project
implements, and `beta/AGENTS.md` for the guarded shared-source exception this
project exists under.

## The shared-source exception

This project has no production declarations: every declaration in `src/*.camp`
is guarded by the file-level `requires (TEST_MODULE);` that beta requires of
every maintained test source. A consuming module never adds a
`--project-reference` to `camp-test-support.campbuild`. Instead, exactly one
line is added to the consuming module's own `.campbuild`:

```text
../camp-test-support/src/*.camp
```

That line directly includes this project's guarded `src/*.camp` files as
sources of the consumer's own test-mode build, so `camp-test-support`'s
declarations become ordinary test-only declarations of the consuming module.
A consumer never includes `../camp-test-support/tests/*.camp`; those files are
this project's own tests, not shared support.

This is the one narrow, mechanically enforced exception to beta's normal rule
against sharing source files between modules (`camp-coding-style.md` §3.1).
`beta/tools/validate-structure.sh` allowlists exactly this pattern and rejects
every other cross-module Camp source inclusion, and separately confirms every
file under this project's `src/` begins with the required guard.

Because direct inclusion does not inherit this project's own `.campbuild`
references, and this project declares none, shared support here may use only
the standard library, available identically to every consumer. It must not
depend on `camp-syntax`, `camp-service`, or any other compiler module.

## Layout

```text
camp-test-support.campbuild
src/
  camp_factorytest_discovery.camp   discovery, name/lane/number validation, sorting
  camp_factorytest_directive.camp   mode enum, `//!expected MODE` parsing, path composition
  camp_factorytest_text.camp        CRLF/CR normalization, file load/write/delete
  camp_factorytest_compare.camp     expected/actual comparison and lifecycle
tests/
  camp_factorytest_support_tests.camp
```

## Running its own tests

```sh
campc test camp-test-support.campbuild
```

from this directory. Tests use disposable paths under the repository-ignored
`tmp/` root and clean up after themselves.
