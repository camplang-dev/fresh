# Camp testsuite — permanent numbered inventory

This permanent inventory retains all stable IDs and purposes. Completion state incorporates BETA-012 through Phase 12 and its corrections; BETA-013 continues Phase 13 onward.

Semantic-source tags such as `L04` and `S12` name documents of the bootstrap's
documentation set; the Sources section lists each by its path inside that set.

State convention: unless explicitly marked PARTIAL, ARTIFACT GAP, consolidated, or obsolete, an unchecked in-scope entry with no `GAP:` note is an unimplemented skipped placeholder; a checked entry with `PASSING` is an active, verified child; an unchecked entry with `GAP:` is a documented compiler or specification gap. A `PARTIAL` entry has an active passing child but remains unchecked because its full purpose is not yet met. `EXCLUDED` entries are reserved but never receive suite fixtures. The BETA-013 matrix records migration disposition; its concise progress report records new work. Checked items reflect reported verification and committed changes, not a fresh orchestrator test run.

# Semantic golden checklist — migration status

This is the complete ID-assigned Semantic Golden Checklist, originating in `beta-basic-feature-audit.md` as read on 2026-09-28. The source documentation baseline is dev `1d8161566ec8620fc36113381f6b2748f072b2a2`; existing-fixture evidence is beta `cdd94fcf9266ac0620de64fcdbaf693755cf246b`. The root audit is not modified by this packet.

## Contract and numbering

- 768 reserved entries: 688 original entries plus 80 narrowly scoped additions. 742 are language/syntax or Camp-source-projection candidates; 26 are excluded artifact/API/documentation checks, retained only for traceability. Excluded entries have **no fixture** in this suite. Five 24-3 entries (01, 04, 05, 06, 07) were reclassified from excluded to M on 2026-11-08 (see the evidence codes), and 24-5-02 from E to excluded on 2026-11-09.
- Group/section/test identifiers are permanent, not recalculated from future document order. Append within a section; never recycle or renumber. Existing unsectioned groups use section 1. File pattern is `##-#-##-camelCaseName[.skip].camp`.
- Initial placeholder creation is complete; do not recreate or reset existing fixtures. Unimplemented entries retain skipped, code-free placeholders with `// Purpose:` and no required expected output. Optional `//!expected` mode is only a hint; do not force a future project test into a single-source shape.
- Active golden headers follow `handoffs/beta-handoff-onboarding.md` and
  `standards/factorytest-golden-testing.md`: stable verb-first
  `// Purpose:`, optional brief `// Regressions:` and `// Incomplete:` bullet
  lists, and one-line Purpose only for skipped placeholders. Read code before
  setting Purpose; keep it synchronized with this inventory when scope changes.
  A PASSING entry may have Incomplete bullets without a status downgrade;
  retain explicit PARTIAL/GAP decisions for unmet Checklist contracts. The
  2026-09-30 audit left 22 token/CST golden headers unchanged because they
  are part of expected output.
- Only IDs referenced by the migration matrix, plus separately compiled case splits needed to fulfill those mapped purposes, may be activated in this handoff. All other placeholders remain future work. A referenced ID still requires its full purpose, then any additional facts needed to replace old rows; adjacency in this document does not authorize extra tests.
- O = executable output and exit status; E = expected compile diagnostics; T = token text; C = minimal source-oriented CST; P/O or P/E = same evidence across files/projects; W = warning/output transcript; R = deferred runtime failure. M = the Camp source projection of a module's exported or public metadata, in `api` mode, with its self-checks (a projection printed as Camp declarations, not a table or WIR snapshot; no bootstrap oracle). A = excluded artifact/API evidence. No AST, semantic, lowering, metadata-table or WIR snapshots in this suite.
- Named syntax-only additions in groups 20–23 may run without implementing their deferred runtime behavior. Original runtime entries in those groups stay deferred unless an explicitly mapped bounded diagnostic can be implemented without broad feature work.
- Test purposes are specifications to implement, not support claims. Verify semantics before authoring. Do not interpret a stale accepted/rejected old fixture as normative. The conflict register at the end remains binding.
- Additions are marked with old-fixture provenance. Their source-visible contracts use the group's semantic sources and existing approved compiler intrinsic/test standard where applicable; provenance is not a claim that an old fixture was adequate. Break unrelated failure boundaries apart; do not copy legacy dense syntax bags verbatim.
- Golden files go under `beta/projects/camp-compiler/modules/camp-testsuite/goldens/<group-folder>/`. Non-language checks stay with API owners, not in suite tests disguised as integration coverage.
- Language goldens are target-neutral: no `--target`, target variant, host-OS branch, or Waystone fact as a substitute for a Camp configuration test. Use custom `-d` facts in one `.campbuild` when configuration is required. The build selects no target, so a case whose result depends on the target the image runs on, rather than on a flag or a natural-width range, is deferred.
- One golden ID represents one independently compiled case. A project golden has at most one root `.campbuild`; additional cases receive distinct permanent IDs, not same-stem variant build files.

## Groups

Each group keeps its own checklist beside its goldens, with every ID and its history. Entries are listed as `[x]` checked or `[ ]` open; IDs are permanent.

- [01. Source structure, lookup, visibility, and static containers](goldens/01-structure/CHECKLIST.md) — 70 entries, 63 checked
- [02. Availability and target-dependent language rules](goldens/02-availability/CHECKLIST.md) — 43 entries, 41 checked
- [03. Literals, scalar expressions, constants, and nominal values](goldens/03-values/CHECKLIST.md) — 62 entries, 59 checked
- [04. Arrays, optionals, grouped values, and expanded storage](goldens/04-storage/CHECKLIST.md) — 77 entries, 74 checked
- [05. Calls, named arguments, defaults, output slots, and discards](goldens/05-calls/CHECKLIST.md) — 47 entries, 41 checked
- [06. Overloads, receivers, extensions, and receiver-relative types](goldens/06-extensions/CHECKLIST.md) — 37 entries, 37 checked; explicit mutable getter receivers covered by 06-1-10/11 (hq#947)
- [07. Named properties, index-aware calls, and ranges](goldens/07-properties/CHECKLIST.md) — 28 entries, 25 checked
- [08. Prepared results](goldens/08-prep/CHECKLIST.md) — 31 entries, 27 checked
- [09. Interpolated text](goldens/09-interpolation/CHECKLIST.md) — 27 entries, 25 checked
- [10. Conversion categories and raw fences](goldens/10-conversions/CHECKLIST.md) — 54 entries, 54 checked; stored scoped base accessors (hq#791) and generic receiver to interface pointer refusals (hq#945) covered
- [11. Dependent constness and signature compatibility](goldens/11-constness/CHECKLIST.md) — 22 entries, 21 checked; bound typed delegates preserve their scoped context result (hq#954); source slots and null/default facts across documents, prep/async and await with catch, shifted source `.call` contracts and argument-map word boundaries (hq#948)
- [12. Lifetimes and retained state](goldens/12-lifetimes/CHECKLIST.md) — 39 entries, 39 checked; callable lifetime contracts (hq#892), Fresh-only result/out conversion guards (hq#954), escaped struct conformance rejected (hq#790), escaped results reject borrowed input data (hq#1042), independent bare results and receiver/lambda/callable contracts in 12-1-04/05/06/32/39 (owner hq#902)
- [13. Generics, capabilities, and materialized results](goldens/13-generics/CHECKLIST.md) — 65 entries, 64 checked
- [14. Callable values and explicit ascription](goldens/14-callables/CHECKLIST.md) — 40 entries, 39 checked; escaped callable receiver compatibility verified (hq#41); anonymous callable defaults rejected (hq#926)
- [15. Interfaces, ascription, slot precedence, and conformance](goldens/15-interfaces/CHECKLIST.md) — 44 entries, 42 checked; explicit escaped-interface struct slot/accessor (hq#790), generic conversion refusal (hq#945), and fixed null/default table storage (hq#941) covered
- [16. Abstract and virtual class hierarchies](goldens/16-hierarchies/CHECKLIST.md) — 39 entries, 39 checked
- [17. Construction, storage, deletion, and allocators](goldens/17-lifecycle/CHECKLIST.md) — 57 entries, 55 checked; constructor argument conversions included; declared default slots, partial/named within supply and ABI order in 17-1-25 (hq#926); receiver-specific argument preparation (hq#978); active-context generated destroy and owning delete in 17-1-40 (hq#1035)
- [18. Shadow classes](goldens/18-shadow/CHECKLIST.md) — 28 entries, 27 checked
- [19. Ordinary statements and explicit error channels](goldens/19-statements/CHECKLIST.md) — 33 entries, 33 checked
- [20. Deferred: structured error handling and cleanup control flow](goldens/20-cleanup/CHECKLIST.md) — 25 entries, 25 checked
- [21. Deferred: lambdas and owned callable contexts](goldens/21-lambdas/CHECKLIST.md) — 44 entries, 44 checked
- [22. Deferred: async, await, resumers, and postpone](goldens/22-async/CHECKLIST.md) — 54 entries, 54 checked
- [23. Deferred: iterator types, generators, and iterator foreach](goldens/23-iterators/CHECKLIST.md) — 48 entries, 48 checked
- [24. Attributes, diagnostics, API contracts, and non-language boundaries](goldens/24-attributes/CHECKLIST.md) — 79 entries, 50 checked; explicit executable/library selection, public/exported visibility and valid void entry covered (hq#296, hq#1034)

## 25. Specification conflicts, review boundaries, and source coverage

Resolve these before approving expected files for the disputed case. A compiler's current output is not a resolution.

1. **Erased by-value parameters (settled by proposal 026):** a direct void-represented `T` input is always rejected, even with sizeof, a witness or both, and an integer-represented `T: R` may be passed by value. The generic guide's by-value choose example is stale. Keep the direct-parameter rejection, explicit-storage and sizeof-operation distinctions in §13; do not repair the signature by adding a capability.
2. **Generic iterator guide examples:** [L14] contains implicit generic locals/foreach variables that conflict with its explicit stackalloc example and stricter erased-storage rules in [S06]. Derive fixtures from the storage/capability rules, not those inconsistent examples.
3. **typenameof persistence (settled by proposal 026 and semantics 06):** a class constructor with a `typenameof(T)` slot retains the name capability like size and witness capabilities, and structs retain nothing; the generated name `typenameof_T` is the evidence. A basic expression behavior and class retention are covered (13-1-51, 13-1-52). Composed operands such as `typenameof(T[])` stay with ticket 9b76.
4. **Once reuse enforcement:** ownership and cleanup semantics are documented, but a one-use contract does not by itself establish a compile-time use-after-call diagnostic. Do not invent one without a normative enforcement rule.
5. **Permitted diagnostic alternatives:** where a supplement permits either warning or error (for example allocator misuse), settle the intended beta diagnostic policy before freezing a severity-specific golden.
6. **Backend versus language contract:** bootstrap-specific C emission and metadata representation details are not authority to impose that implementation architecture on beta. Source-visible behavior and consumer contracts remain the parity goal.

### Completeness cross-reference

This map accounts for every semantic supplement, including non-language infrastructure sections. It is a documentation-derived requirements inventory, not a claim that these fixtures exist, pass, or exhaust every possible interaction. During implementation, compare each fixture against its cited normative subsection; additional independently meaningful interactions may justify another small test.

| Semantic source | Primary checklist sections | Remaining boundaries accounted for |
|---|---|---|
| S01 binding/analysis/lowering | 1–2, 5–7, 19, 24 | test attributes, diagnostics, phase/backend invariants |
| S02 expanded forms/ABI | 4–9, 13–17, 23 | consumer and native ABI checks in 24 |
| S03 conversions/raw carriers/fences | 10 | callable/lifetime distinctions in 11–14 |
| S04 constof/signature compatibility | 6, 11, 14–16 | lambdas deferred in 21 |
| S05 lifetime/flow facts | 4, 8–9, 12–13, 17–18 | suspension and capture in 21–23 |
| S06 generics/capabilities | 13, 15, 17 | suspension persistence in 23; conflicts above |
| S07 callable lowering/contexts | 5–6, 8, 14–16 | owned lambdas/async/iterators in 21–23 |
| S08 async/resumption | 22 | imported surface in 24; intentionally deferred |
| S09 interfaces/vtables | 15–17 | callable/constof/lifetime constraints in 11–14 |
| S10 construction/destruction | 12, 15–18, 20 | async/generator ownership in 22–23 |
| S11 metadata/API/symbols | 1–2, 6–8, 13, 18, 24 | artifact-only evidence explicitly identified |
| S12 targets/C emission | 2–4, 10, 24 | native-only infrastructure separated from WIR |
| S13 diagnostics/ranges | rejection fixtures throughout, 24 | LSP/runner/driver representation separately identified |
| S14 core expressions/statements/access | 3–9, 16, 19–20 | source-visible access and flow contracts |
| S15 shadow/foreign extension | 18 | allocator/interface/lifetime interactions in 12, 15, 17 |

The guide was used only to index/fill source-surface descriptions: basic values/operators, import spelling, ordinary control flow, cleanup syntax, iterator protocol, and attributes. Standard-library APIs, project-file configuration, and unspecified language extensions are not additional language features inferred from guide examples.

### Sources

Paths are relative to the root of the bootstrap's documentation set.

- `L04`: `language/04-everyday-types-values-text-arrays-and-optionals.md`
- `L06`: `language/06-functions-methods-and-callables.md`
- `L09`: `language/09-errors-cleanup-and-ownership-flow.md`
- `L10`: `language/10-names-imports-visibility-and-symbols.md`
- `L11`: `language/11-enums-newtypes-and-inline-constants.md`
- `L14`: `language/14-iterators-foreach-and-generated-sequences.md`
- `L18`: `language/18-expressions-statements-and-operators-reference.md`
- `L19`: `language/19-attributes-documentation-comments-and-metadata-hints.md`
- `S01`: `semantics/01-binding-analysis-and-lowering-pipeline.md`
- `S02`: `semantics/02-expanded-forms-and-abi-shapes.md`
- `S03`: `semantics/03-conversions-raw-carriers-and-fence-casts.md`
- `S04`: `semantics/04-constof-and-signature-compatibility.md`
- `S05`: `semantics/05-lifetime-analysis-and-flow-facts.md`
- `S06`: `semantics/06-generics-erasure-and-capabilities.md`
- `S07`: `semantics/07-callable-lowering-and-context-ownership.md`
- `S08`: `semantics/08-async-resumption-lowering.md`
- `S09`: `semantics/09-interface-vtables-and-dynamic-dispatch.md`
- `S10`: `semantics/10-construction-destruction-and-allocation.md`
- `S11`: `semantics/11-metadata-api-surface-and-symbols.md`
- `S12`: `semantics/12-target-capabilities-and-c-emission.md`
- `S13`: `semantics/13-diagnostics-source-ranges-and-error-quality.md`
- `S14`: `semantics/14-core-expression-statement-and-access-semantics.md`
- `S15`: `semantics/15-shadow-classes-and-foreign-extension.md`
