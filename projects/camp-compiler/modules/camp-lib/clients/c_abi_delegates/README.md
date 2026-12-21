# Generated C header: delegates and by-value structs

This fixture checks that a C caller can use the shared library `delegates` from its generated header alone: delegate
function pointers typed with their context in every form (parameter, struct field, result, array, `thrown`, `out` and
optional parameters), a `const void*` parameter, enumerations and integer newtypes as typedefs with their constants, delegate newtypes as function-pointer typedefs, and a struct passed and
returned by value. It has to compile a C translation unit under a strict C compiler and run it, so it is not a plain
`@test` fixture.

From this folder, with a host `campc` (macOS or Linux):

```sh
./run.sh /path/to/campc
```

The script builds the shared library, compiles `client.c` with `-std=c99 -pedantic-errors -Wall -Wextra -Werror`
against the generated header and runs it. It prints `ok` and exits 0 when every form works.

The same check runs inside `camp-cli`'s `cliUnqualifiedNativeProvider` test (`checkCampCliDelegateHeaderClient`) on macOS
and Linux, so it runs with the unit tests; `run.sh` is the same steps by hand.

Owner: Camp library maintainers; revisit when the test runner can run a foreign C caller as an `@test` fixture.
