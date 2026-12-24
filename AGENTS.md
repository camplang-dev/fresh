# Instructions for coding agents

These instructions apply to the whole repository. A project's own `AGENTS.md` adds to them.

## Where things are

- `projects/` holds the compiler, Waystone, the standard library and the Ext packages. Each project's `README.md` lists
  its modules.
- `docs/semantics/` is the language reference. Check it before you decide how the language behaves; if it does not
  settle a question, ask instead of guessing.
- `docs/contributing/` holds the coding rules, and `TESTING.md` the testing rules. Read them before you write code or
  tests. Where this file disagrees with one of them, that one is right.
- `BUILDING.md` says how to build, and `tools/README.md` what each script does.
- Each `docs/` folder is for published documentation. Keep notes, plans and logs out of it.

## Building and testing

- Use `tools/build-debug.sh` for everyday work, and `tools/build-release.sh` to install the tools in `bin/`. On Windows
  use the `.ps1` scripts.
- While you work, run only the tests that the change affects. Do not repeat a suite whose inputs did not change.
- Expand an existing golden or scenario before you add a new test (`TESTING.md` section 2).
- Test platform-specific code in the standard library, Waystone and the scripts on Windows, Linux and macOS, or say
  which of them you could not test.
- Report results as they are. Do not call work complete when a test it needs has failed or was not run.

## Code

- Treat file-private visibility (no modifier) as the default. `internal` is a deliberate API within a module: use it
  only when another source file, which may be a test, needs the declaration. `public` and `export` are choices about
  consumers and the ABI, never conveniences.
- Treat every `.campbuild` as a module boundary. Use another module through `--project-reference PATH:static`; do not
  add its source files to your build. Shared references are for the Camp and Waystone libraries.
- The one exception is `camp-test-support`: a test module may include its `src/*.camp`, and never its tests.
  `tools/validate-structure.sh` checks this.
- Production modules never reference `camp-testsuite` or `camp-scenarios`.
- Begin every `tests/*.camp` source that a `.campbuild` includes with `requires (TEST_MODULE);`. Files under
  `tests/assets/` are test inputs and do not need it.
- Write `within (allocator) call(...)`. `within` is not an argument modifier.
- In code that takes an allocator, use it for everything the call allocates, returned or temporary, and for the matching
  cleanup. Do not use `within (default)` to get around it.
- An object that owns allocations made with the caller's allocator captures that allocator and uses it when destroyed. A
  method's `within` parameter is already the active context, so do not wrap ordinary calls, `new` or `delete` in it.
- Keep IDs at 32 bits or fewer.
- Give every public API a short doc comment. Comment non-trivial code where it helps, and do not narrate obvious code.

## Repository

- Keep the READMEs in step with the layout, the dependencies and the commands they describe.
- Keep generated output in the ignored folders `bin/`, `pub/`, `cache/` and `tmp/`, and machine-specific settings in the
  ignored folder `local/`.
- Never commit credentials, host names, private paths or anything else that identifies a person's machine.
- Keep other people's uncommitted changes, and avoid destructive Git commands.
