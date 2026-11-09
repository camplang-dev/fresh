# Golden group 24: completion and closure plan

Status: written 2026-11-09. Removal trigger: delete this file when every item in Section 8 is checked.
Scope: `beta/projects/camp-compiler/modules/camp-testsuite/goldens/24-attributes/` and the rows of group 24 in
`camp-testsuite/CHECKLIST.md`. This plan lists what is left to do, not what was done.

## 1. Definition of done

Group 24 has 68 rows. It is complete when each row is in exactly one of these states:

| State | Rows now | Meaning |
|---|---|---|
| PASSING | 21 | An active golden passes on beta, and on the bootstrap where an oracle applies. |
| EXCLUDED (A) | 21 | Evidence belongs to an owning module's tests (list in 7.1); the row stays for traceability. |
| To finish | 23 | Placeholders to author (Sections 4 to 7). |
| Blocked | 3 | `24-7-01`, `24-7-02`, `24-7-09` (O2, Section 6.2). |

The group closes when the 23 are PASSING or have been moved by an owner decision (Section 2) to EXCLUDED or to a
recorded blocker with a ticket, the three blocked rows are resolved the same way, the projection coverage list has no
deferred entry except ones with a named blocking ticket (Section 7.2), and the closure items in Section 8 are done.

## 2. Owner decisions needed

Only decisions that change what has to be built. Each has a recommendation.

| ID | Decision | Recommendation |
|---|---|---|
| O1 | **Test-mode goldens (24-5-02).** The rule that a `@test` function may not be called or have its address taken (semantics 13, "Test And Coverage Diagnostics") is reported only by the bootstrap's `campc test` command. In a plain build the same call reports the availability error of 24-5-03 instead. The golden harness has no test-mode control. | Move 24-5-02 to EXCLUDED (runner and tooling evidence). The alternative is a new harness control that compiles in test mode; that is a harness feature, not a golden. |
| O2 | **Executable and library output (24-7-01, -02, -09).** The root of a golden cannot be compiled as a library or as an executable by choice, so the entry-point diagnostics cannot be shown target-neutrally. | Keep the three rows SKIPPED with a ticket for artifact-kind selection on a golden root, or move them to EXCLUDED. Do not build a harness control only for them. |
| O3 | **24-4-07 (a warning does not fail the program).** Warning goldens already exist: `10-1-12-unnecessaryUnsafeWarning`, `18-1-20` to `18-1-22` and `24-3-10`, each with output after the warnings. | Close the row by reference to those goldens, naming them in the row. If the owner wants a dedicated one it needs an approved ID and one more documented warning, not a copy of these. |
| O4 | **Owner rule for `export` with `requires` (ticket `7770`).** Beta rejects an `export` declaration whose requirement is not a tautology, and reports it as a bare `SEMANTIC_INVALID`; the bootstrap accepts it. No language document states the rule. | Rule it, because an `api` golden that uses `requires` on `export` cannot be written until then (Section 7.3). |
| O5 | **Lifetimes in `camp.api` (ticket `4748`).** The metadata records only a parameter's `escaped` bit. It records no `escaped` result, no `scoped(...)` or `unscoped(...)`, and no anchors. The storage choice (callable flag bits and parameter flags, or a row) is an open schema ruling. | Rule it before 24-2-03 is written (Section 5). |
| O6 | **Projection rule P4-1.** At the `export` level a member prints only when its own visibility is `export`; a `public` member of an exported type does not print, because it is not on the external boundary (a struct's fields still print as its layout). Golden 24-3-01 shows it. | Confirm, or overrule and change 24-3-01 with the printer. |
| O7 | **Closing with `decl.projection` deferred.** The coverage entry for export projections cannot be covered until beta analyzes `export X as Y` (tickets `72ed`, `3290`; they also block group 01 rows `01-1-14` to `01-1-17`). | Close group 24 with that one entry deferred and the tickets named. |
| O8 | **Value `api` golden IDs.** The owner approved new value `api` goldens on 2026-11-08 without naming IDs. | Take the next free `24-3-` IDs at authoring, and confirm the names then (Section 7.2). |

## 3. Working rules for the remaining goldens

- A new golden ID needs the owner's approval. The 23 placeholders already have reserved IDs; any extra case (one ID is
  one independently compiled case) or any new row does not.
- A beta ticket needs the owner's approval. A bootstrap bug is filed in `dev/tests/OutstandingBugs.md` after confirming
  it, one commit each, and a fixed bug is never amended.
- Run each new golden through the bootstrap (`dev/bin/campc`) before beta, and never bless an expected file that omits a
  fact the compiler should report. Where the two disagree, re-read the semantic documents and ask; do not guess.
- Language goldens are target-neutral. Use the `_targettype` and `_targetcall` forms, not `_near` and `_far`. Use `-d`
  in the project root's build arguments for configuration facts.
- Language features get goldens, never unit tests. Run macOS targeted groups only (`testsuite24Attributes` and the group
  a change touches); full sweeps, Windows and Linux are the owner's call. Run one `campc` test or build job at a time.
- Commits are local and omit a `Co-Authored-By` line. Move unwanted files to a tmp folder instead of deleting them.
- A diagnostic code in beta touches five places: the code in `camp_body_types.camp`, the two enums and the message
  switch in `camp_service_diagnostics.camp`, the mapping in `camp_service_compilation.camp`, and the name in
  `camp_service_diagnostic_format.camp`. A body diagnostic the service does not map falls back to a whole-function
  `SEMANTIC_INVALID` (this was the defect behind 24-4-01).

## 4. Symbols and attributes (24-1)

Probed 2026-11-09 against the bootstrap and against beta (`campc analyze`): the bootstrap implements every rule below
except 24-1-05; **beta has none of the `@symbol` or `symbolof` diagnostics** (no such code exists in camp-semantics or
camp-service). `campc analyze` accepted a `@symbol` on an alias, a parameter and a class
field, any argument shape, a reserved or invalid name, and two declarations with one symbol. So 24-1-01, -02 and -09 are
beta features to build, with the bootstrap as oracle. The bootstrap's own fixtures are the starting point:
`dev/tests/Diagnostics/symbol_override_invalid`, `namespace_symbol_collision`, `namespace_global_symbol_collisions`,
`lifecycle_helper_symbol_collisions` and `symbolof_runtime_expression`. Reference: semantics 11, "Symbol Names", "Symbol
Collisions" and "`@symbol`"; semantics 13, "Multi-Diagnostic Situations".

| Row | Show | Notes |
|---|---|---|
| 24-1-01 symbolAttributePlacement (E) | `@symbol` is accepted on enums, enum values, classes, structs, interfaces, newtypes, globals (including inline constants), static fields (including inline), struct instance fields and functions and methods; and rejected on aliases, parameters, generic parameters and class instance fields, at the attribute. | The golden contains the rejected cases; the accepted cases ride along in the same file so a false rejection fails it. |
| 24-1-02 symbolIdentityCollision (E) | Two declarations that emit one native symbol get the ordinary duplicate-symbol error at the later declaration's name: two `@symbol("Same")` functions, an explicit symbol equal to another declaration's default symbol, a user function that equals a generated lifecycle helper (`Counter_create`), and a global `dup` against `@symbol("dup")` in a namespace. | The bootstrap word is "Duplicate symbol name 'X'.". Generated-helper collisions name the owning source declaration. |
| 24-1-09 attributeArgumentValidation (E) | The `@symbol` argument must be exactly one string literal or a `configured(...)` conditional string; zero arguments, two arguments and a non-string are rejected, as are a non-identifier string and a C reserved word. A Camp reserved word is allowed as the string. | Add the `@summary` and `@category` argument cases only if the bootstrap diagnoses them; it did not on 2026-11-09 for `@category(1)` and `@summary(1)` written on a declaration. If that is still true, ask before treating it as a bootstrap bug. |
| 24-1-03 symbolofMetadataUse (P/O) | `symbolof(X)` in a metadata attribute argument resolves the declaration, including a member and a child declaration. The only observer is the projection: `@summary("Calls %s.", symbols: { symbolof(target) })` must project as a doc comment that names `target`. | **Beta gap:** the projection printed `/// Calls %s.` and dropped the symbol list, with no unspelled-fact count. Fix the translation of direct documentation attributes (`camp_documentation_bind.camp`) to resolve `symbols:`. This row is an `api` golden, not P/O as written: change the evidence code with the owner's approval of the row text. Language chapter 19, "Links And `symbolof`". |
| 24-1-04 symbolofRuntimeRejected (E) | `symbolof(...)` in a function body, a constant expression and a global initializer is rejected at the expression with a cause-specific diagnostic. | Beta rejects it in a body with the generic `INVALID_EXPRESSION`; give it a specific code. The bootstrap reports a second error at a global initializer; compare before fixing the expected file. |
| 24-1-05 symbolofUnresolvedTarget (E) | An unresolved `symbolof(missing)` is reported at the `symbolof` expression. | Semantics 11 requires it. **The bootstrap does not report it** (`build` and `run`, 2026-11-09). Confirm, then file a bootstrap bug before beta implements the rule; no golden until the bootstrap agrees. |

## 5. Producer and consumer contracts (24-2)

All seven are project goldens in the pattern of `24-2-02` and `24-2-08`: a producer `.campbuild` referenced with
`--project-reference producer.campbuild:static`, and a consumer root that observes the result (P/O), or that fails to
compile (P/E). Write each through the bootstrap first. Reference: semantics 11, "API Header Model" and "Generic Contracts
Across Compilation Boundaries". Expect beta defects; record each with a repro instead of adjusting the golden.

| Row | Show |
|---|---|
| 24-2-01 apiNamespaceReconstruction | The consumer reaches producer declarations by qualified lookup and through its own `using`; the producer's own `using` directives do not apply in the consumer. |
| 24-2-03 apiCallableContracts | Imported defaults, `constof` relationships and lifetime anchors behave as in a source call. **Lifetimes beyond `escaped` are not in the metadata (O5).** Probe a consumer that violates a `scoped` anchor; if beta accepts it, either rule O5 and fix it first, or narrow the row to defaults and `constof` and record the rest as blocked by ticket `4748`. |
| 24-2-04 apiInterfaceDispatch | Dispatch through an imported interface uses the producer's slots, interface bases, optional slots and default functions. |
| 24-2-05 apiRetainedAllocator | A consumer deletes a producer-created retaining class without naming or reaching the private allocator. |
| 24-2-06 apiInlineConstants | Imported scalar, enum, newtype and null constants fold in the consumer's constant expressions with no runtime definition. **Avoid an imported inline text constant:** `camp.api` has no value for one (ticket `0f2b`), so the consumer cannot use it. |
| 24-2-07 apiEnumIdentity | Imported enums keep their explicit and implicit values, underlying type and nominal identity (the value is not interchangeable with another enum of equal values). A rejection of the mismatch needs its own approved P/E ID. |
| 24-2-09 apiGeneratedVisibility (P/E) | The consumer cannot name generated helpers or bookkeeping as source: a lifecycle helper, interface and vtable members, an iterator state type, a lambda's hidden callable. Each use is an unknown-name error. |

## 6. Diagnostics, test attributes, entry points and extern wrappers

### 6.1 Diagnostic precision (24-4)

| Row | Show | Notes |
|---|---|---|
| 24-4-02 invalidMemberRange (E) | A missing member, a missing static member and a call with no applicable overload are reported at the member name or call surface, not at the enclosing declaration (semantics 13, "Source Ranges"). | Same defect class as 24-4-01: check that the service maps the body code; otherwise it falls back to a whole-function `SEMANTIC_INVALID`. |
| 24-4-05 primaryErrorSuppression (E) | After an unknown type or failed lookup, later uses of the same value report nothing further (semantics 13, "Analysis Diagnostics"). | **The bootstrap cascades**: after an availability error it also reports `String literal cannot implicitly convert to mutable type '#ERROR'`. Semantics 13 says to suppress that. File a bootstrap bug after confirming; the golden follows the document, and the row records the disagreement. |
| 24-4-06 expandedSourceRange (E) | A failure inside generated code (an iterator yield, an async frame, a lambda capture, an interface thunk) is reported at the authored declaration or expression. | Pick cases the bootstrap also rejects, so ranges can be compared. |
| 24-4-07 warningDoesNotFailProgram (W) | See O3. | |

### 6.2 Test attributes (24-5) and entry points (24-7)

The placement and shape rules are ordinary compile diagnostics in build mode (semantics 13, "Test And Coverage
Diagnostics"; language chapter 19, attribute table). **Beta validates none of them**: `campc analyze` accepted a
`@test` on a struct field, a public `@test`, `@factorytest` on a method and two `@testname` parameters. Build these in beta
with the bootstrap as oracle (probed 2026-11-09):

| Row | Show | Bootstrap result |
|---|---|---|
| 24-5-01 testAttributePlacement (E) | `@test` is valid only on a top-level function with no visibility modifier; `@testonly` only on a private or `internal` top-level declaration; `@skip` only with `@test` or `@factorytest`; `@factorytest` with `@test` is rejected. | Each is an error at the attribute or declaration. |
| 24-5-06 factoryDeclarationPlacement (E) | `@factorytest` on a member or out-of-scope static member, and with a visibility modifier, is rejected; a runner signature problem is not a compiler error. | "`@factorytest` is valid only on top-level functions, not methods or out-of-scope static members." |
| 24-5-09 testnameParameterRules (E) | At most one `@testname`; it must be an ordinary parameter (not `within` or `thrown`) of type `string` or `const char[]`; `@testname` outside a `@factorytest` is rejected. | See `dev/tests/Diagnostics/factorytest_testname_invalid`. |
| 24-5-03 testonlyProductionIsolation (P/E) | A production declaration that uses a `@test`, `@testonly` or `@factorytest` declaration is an error. | In a build the bootstrap reports it as the unproven `TEST_MODULE` availability requirement (`dev/tests/Diagnostics/factorytest_production_dependency`). Beta needs the test attributes to imply `requires (TEST_MODULE)` with the flag false in a build. Do not copy the bootstrap's second `#ERROR` line (24-4-05). |
| 24-5-02 testFunctionNotCallable (E) | See O1. | |

Rows 24-7-01, -02 and -09 (entry diagnostics) wait on O2. Row 24-7-08 externWrapperCall (O): a generic wrapper that
forwards erased values into a named native function through an explicit `@symbol`. The only providers a golden can bind
are the harness's `__intrinsic_log_*` functions, so use those as the named function (as 24-7-07 does) and carry integer,
`long`, pointer and carrier arguments through the wrapper with explicit casts. The retired original used `T: integer`,
which is not a Camp constraint, and passed an erased `T` to an `int` parameter without a cast; do neither. Beta's binder
accepts `T: integer` as an undocumented alias. That is a defect to ticket if none exists.

## 7. Projection (24-3) and the excluded rows

### 7.1 Excluded rows (no work; keep the rows)

24-1-06, -07, -08; 24-3-02, -03; 24-4-08, -09; 24-5-04, -05, -07, -08, -10, -11, -12; 24-6-01 to -07. The owning modules
hold the evidence: native symbol spelling, generated-symbol derivation, reserved names, source/ABI separation, stable
IDs, diagnostic fields and LSP mapping, test discovery and factory behavior, targets and native emission. At closure
confirm that each owning module has a test for its row's purpose; if one has not, file a ticket for that module rather
than adding a suite golden.

### 7.2 Remaining `api` goldens (the coverage list)

`camp-metadata/projection-coverage.txt` lists every form the printer can write, and `tools/validate-projection-coverage.sh`
(run by `tools/validate.sh`) fails when an entry is not covered by the `// Covers:` lines of the `api` goldens. It has
95 entries; four are deferred and the script fails if a deferred entry becomes covered, so remove the reason when you add
the golden.

| Deferred entry | Work |
|---|---|
| `decl.static_field` | A value `api` golden with static fields (O8). |
| `decl.global` | The same golden or a second one, with globals. |
| `value.residual` | An inline constant whose value depends on the target or a configuration fact, which keeps its expression form (for example `export inline nuint WORD_BITS = sizeof(nuint) * 8;`), and a foldable part that is still folded. |
| `decl.projection` | Blocked by O7. |

### 7.3 Authoring constraints for any new `api` golden

These are traps the existing goldens avoid; each has an open ticket.

- Put `requires` on `public`, not `export` (O4, `7770`).
- Do not write an `inline` text constant (`0f2b`: no metadata value, so the golden fails as unspelled), and do not write
  an `inline` array, optional or delegate constant (`d5d9`: beta accepts it, the language does not).
- A direct documentation attribute argument is capped at 96 characters (`366c`).
- An `@awaitwith` or `@noawait` attribute is omitted from the projection by design.
- Do not rely on `= default` versus `= null` on an optional interface slot: both project as `= null`.
- Parameter names inside a callable type and inside `iter(int value, thrown Fault error)` are not recorded (`5006`); the
  projection prints them without names, which is valid.
- A constructor or destructor written with a visibility modifier is named after the modifier in the metadata (`9ce5`); the
  projection names it after its type and is unaffected.
- A changed `configured(...)` condition on an alias choice is not reported by `api compare` (`5879`), so self-check 3 is
  blind to it.
- Every `api` golden has a `// Covers:` line, states "no bootstrap oracle", and is run through its three self-checks
  (re-analysis, idempotence, conformance); a failed self-check is not blessable.

## 8. Closure items

- [ ] The 23 rows are PASSING or moved by O1 to O3 (24-7-01, -02, -09 by O2), and each CHECKLIST row states its state.
- [ ] Bootstrap bugs from Sections 4 and 6.1 are filed, or confirmed not to be bugs.
- [ ] Coverage list has no deferred entry except `decl.projection` (O7), and the CHECKLIST rows for 24-3 match the goldens.
- [ ] `tools/validate.sh` passes; targeted macOS runs pass: `testsuite24Attributes`, the camp-metadata, camp-service,
      camp-cli and camp-packages suites, and each group a beta change touched.
- [ ] Remove dangling references to the two retired plans: the comment in `tools/validate-projection-coverage.sh`, the
      comment in `projection-coverage.txt`, and the sentence in `journals/plans/3-camp-compiler-architecture-plan.md`
      that points at the projection plan. Replace each with the camp-metadata README and the golden standard.
- [ ] Windows, Linux and the full-suite runs are the owner's call; record whether they were done.

## 9. Carried elsewhere (no group 24 work)

- **`void[]` as a generic argument** is a valid type argument (owner ruling 2026-11-09, stored erased as `void<void[]>`).
  Beta accepts it. The bootstrap rejects it until BUG-546 is fixed, and its documents (semantics 06, language chapter 4)
  still say it is not one until then; ticket `88f7` adds the output golden afterward. `const void*` as a parameter is
  ticket `c0a0`.
- **Unticketed loose ends** to file or drop: the conformance hash does not project hidden annotations in field, value and
  relationship types (add the level when a golden shows it); a residual expression's overflow is checked against the selected
  target only, not against every catalog target; top-level functions have callable kind `METHOD` in `camp.api`; the beta
  CLI has no implicit standard library, so a real module project such as `ext-json` cannot be projected.
- **Ticketed and not blocking group 24:** `9f55` (print the message in `analyze` and `metadata`; until then map a bare code to
  its enum member by hand), `b969` (a member written `inline` is recorded twice, and the printer takes the constant row),
  `3290` and `72ed` (export projections).
