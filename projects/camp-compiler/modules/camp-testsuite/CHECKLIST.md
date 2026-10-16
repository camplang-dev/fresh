# Camp testsuite — permanent numbered inventory

This permanent inventory retains all stable IDs and purposes. Completion state incorporates BETA-012 through Phase 12 and its corrections; BETA-013 continues Phase 13 onward.

Semantic-source links point to the sibling `dev/docs/` checkout when the
repositories share a workspace. In a beta-only checkout, use the documented
dev revision below to locate those sources.

State convention: unless explicitly marked PARTIAL, ARTIFACT GAP, consolidated, or obsolete, an unchecked in-scope entry with no `GAP:` note is an unimplemented skipped placeholder; a checked entry with `PASSING` is an active, verified child; an unchecked entry with `GAP:` is a documented compiler or specification gap. A `PARTIAL` entry has an active passing child but remains unchecked because its full purpose is not yet met. `EXCLUDED` entries are reserved but never receive suite fixtures. The BETA-013 matrix records migration disposition; its concise progress report records new work. Checked items reflect reported verification and committed changes, not a fresh orchestrator test run.

# Semantic golden checklist — migration status

This is the complete ID-assigned Semantic Golden Checklist, originating in `beta-basic-feature-audit.md` as read on 2026-09-28. The source documentation baseline is dev `1d8161566ec8620fc36113381f6b2748f072b2a2`; existing-fixture evidence is beta `cdd94fcf9266ac0620de64fcdbaf693755cf246b`. The root audit is not modified by this packet.

## Contract and numbering

- 766 reserved entries: 688 original entries plus 78 narrowly scoped additions. 736 are language/syntax candidates; 30 are excluded artifact/API/documentation checks, retained only for traceability. Excluded entries have **no fixture** in this suite.
- Group/section/test identifiers are permanent, not recalculated from future document order. Append within a section; never recycle or renumber. Existing unsectioned groups use section 1. File pattern is `##-#-##-camelCaseName[.skip].camp`.
- Initial placeholder creation is complete; do not recreate or reset existing fixtures. Unimplemented entries retain skipped, code-free placeholders with `// Purpose:` and no required expected output. Optional `//!expected` mode is only a hint; do not force a future project test into a single-source shape.
- Active golden headers follow `handoffs/beta-handoff-onboarding.md` and
  `journals/standards/factorytest-golden-testing.md`: stable verb-first
  `// Purpose:`, optional brief `// Regressions:` and `// Incomplete:` bullet
  lists, and one-line Purpose only for skipped placeholders. Read code before
  setting Purpose; keep it synchronized with this inventory when scope changes.
  A PASSING entry may have Incomplete bullets without a status downgrade;
  retain explicit PARTIAL/GAP decisions for unmet Checklist contracts. The
  2026-09-30 audit left 22 token/CST golden headers unchanged because they
  are part of expected output.
- Only IDs referenced by the migration matrix, plus separately compiled case splits needed to fulfill those mapped purposes, may be activated in this handoff. All other placeholders remain future work. A referenced ID still requires its full purpose, then any additional facts needed to replace old rows; adjacency in this document does not authorize extra tests.
- O = executable output and exit status; E = expected compile diagnostics; T = token text; C = minimal source-oriented CST; P/O or P/E = same evidence across files/projects; W = warning/output transcript; R = deferred runtime failure. A = excluded artifact/API evidence. No AST, semantic, lowering, metadata or WIR snapshots in this suite.
- Named syntax-only additions in groups 20–23 may run without implementing their deferred runtime behavior. Original runtime entries in those groups stay deferred unless an explicitly mapped bounded diagnostic can be implemented without broad feature work.
- Test purposes are specifications to implement, not support claims. Verify semantics before authoring. Do not interpret a stale accepted/rejected old fixture as normative. The conflict register at the end remains binding.
- Additions are marked with old-fixture provenance. Their source-visible contracts use the group's semantic sources and existing approved compiler intrinsic/test standard where applicable; provenance is not a claim that an old fixture was adequate. Break unrelated failure boundaries apart; do not copy legacy dense syntax bags verbatim.
- Golden files go under `beta/projects/camp-compiler/modules/camp-testsuite/goldens/<group-folder>/`. Non-language checks stay with API owners, not in suite tests disguised as integration coverage.
- Language goldens are target-neutral: no `--target`, target variant, host-OS branch, or Waystone fact as a substitute for a Camp configuration test. Use custom `-d` facts in one `.campbuild` when configuration is required. A case that actually requires a selected target is deferred.
- One golden ID represents one independently compiled case. A project golden has at most one root `.campbuild`; additional cases receive distinct permanent IDs, not same-stem variant build files.

## 01. Source structure, lookup, visibility, and static containers — `01-structure/`

Sources: [S01] — Source Files, Prelude, Namespace Context, Analysis Scopes, Declaration Collection/Validation; [S11] — API Header Model, Filtering, Symbol Names; [S14] — Static Class Member Access. Selective imports and projection surface syntax: [L10].

### 01-1. Source and lookup

- [x] **01-1-01-filePreludeBoundary** (C, PASSING) — Preserve prelude directives, file metadata, and ordinary declarations in their correct syntactic positions.
- [x] **01-1-02-legacyPreprocessorRejected** (E, PASSING) — Rejects legacy conditional directives and source-local define mutation with migration diagnostics. Ticket a2f8: all six directives (`#if`, `#elif`, `#else`, `#endif`, `#define`, `#undef`) report at their directive names with guidance toward `requires`/`configured(...)` or `--declare`/`--configure` and `#build`; supported `#build` and `#within` prelude directives remain accepted. The bootstrap confirms the same six rejected names and migration guidance.
- [x] **01-1-03-namespaceReplacement** (O, PASSING) — Ensures namespace blocks replace the file namespace and global blocks remain root. Ticket 07fc: a source with file namespace `App`, a replacement `Tools` block and root blocks prints `11, 22, 33, 11, 11, 22, 33` with exit status 0 on bootstrap and beta. Bare calls inside each scope select that scope's function, declarations after blocks return to the file default, and qualified calls from root reach each distinct declaration. Namespace collection now roots every declared path and canonicalizes `global` as the absence of a namespace; type identity is independently covered by 01-1-07.
- [x] **01-1-04-namespaceBlockRestrictions** (E, PASSING) — Reject nested namespace blocks and prelude-only declarations inside a namespace block. Ticket f66c: the golden reports a stray semicolon, a nested namespace block, a `using` declaration and a namespace statement inside a block, each at its exact token with its own cause (SYNTAX_EXPECTED_DECLARATION details NAMESPACE_BLOCK_NESTED, NAMESPACE_BLOCK_USING, NAMESPACE_BLOCK_STATEMENT; the nested and statement forms are told apart by the final token of the parsed construct). The bootstrap rejects the same four at the same positions. A file metadata attribute inside a block is not covered: the bootstrap accepts an ordinary declaration attribute there and the documented file-metadata spelling was not checked.
- [x] **01-1-05-qualifiedLookup** (O, PASSING) — Qualified and global-qualified names reach the intended declaration without a using import. Tickets bc57, BUG-211 (fixed): with no using declaration, `Util::twice(3)`, `Util::Pair`, `Util::Mode.ON` from a second source file resolve, and `global::rootValue()` inside namespace App reaches the root function rather than the shadowing `App::rootValue`; the bootstrap and beta print the same five lines. A qualified name written directly as a call argument now parses as a positional argument (`id(Util::twice(4))`, nested `id(Util::Deep::add(2, 3))`, `isOn(Util::Mode.ON)`, `id(global::rootValue())`), as a named argument's value (`id(value: Util::twice(5))`) and inside parentheses; ticket ec41 (beta) and BUG-214 (bootstrap, fixed). Both print the same eleven lines.
- [x] **01-1-06-lexicalLookupPriority** (O, PASSING) — Ensures locals and parameters shadow ordinary outer names while instance fields use explicit qualification. A top-level stored variable is read from a free function and an instance method, shadowed by a parameter and by a local, and a bare name never reads a same-named instance field; the bootstrap and beta print the same nine lines (ticket a85f: a top-level variable is now a static field that no type owns).
- [x] **01-1-07-namespaceTypeIdentity** (E, PASSING) — Same simple type names in different namespaces are distinct resolved types. Ticket bc57: a declaration initializer and an assignment that move an `A::Box` into a `B::Box` (and back) each report `SEMANTIC_INCOMPATIBLE_TYPES` naming both qualified types. The bootstrap rejects the same two lines since BUG-212 was fixed (`Declaration initializer cannot convert 'ABox' to 'BBox'`, `Assignment cannot convert ...`), naming the types by their emitted C names. Only struct types get the cause-specific diagnostic; other nominal mismatches still report `semantic analysis failed`.
- [x] **01-1-08-importForms** (O, PASSING) — Ordinary, aliased, and selective imports expose precisely their documented source names. Tickets 1b40, bc57: the project golden calls functions through an ordinary import (`using Shapes;`), an alias (`using Geometry::Metrics as M;` then `M::perimeter`) and a selective import (`using Util { twice, Pair, Mode };`), and uses an imported struct and enum through each form (`Box`, `Kind.B`, `M::Frame`, `Pair`, `Mode.ON`) declared in a second source file; the bootstrap and beta print the same eight lines. Beta now resolves names through an import-aware resolver (camp_name_resolution.camp) and reports a name from an unimported namespace with `SEMANTIC_NAME_NOT_IMPORTED`, an unresolved local type with `SEMANTIC_UNRESOLVED_TYPE`, and a name matching declarations in two imported namespaces with `SEMANTIC_AMBIGUOUS_NAME` (ticket 878e). The negative cases are covered by 01-1-24-importVisibility, which rejects `thrice` after `using Util { twice };`, an unqualified `perimeter` and `Metrics::perimeter` after the alias import, and a function (`area`) and type (`Box`) from a namespace the file never imports, each with `SEMANTIC_NAME_NOT_IMPORTED` or `SEMANTIC_UNRESOLVED_NAME`; no extra id was needed. Qualified names without an import are covered by 01-1-05 and ambiguous imported calls and types by 01-1-09. Also fixed here: a function declared in a namespace failed to lower with a generic SEMANTIC_INVALID because the executable binder gave it an implicit `this` of the namespace's type.
- [x] **01-1-09-ambiguousImport** (E, PASSING) — Conflicting imported names require disambiguation. Tickets f01d, BUG-213 (fixed): two imported namespaces that both declare `same` and `Shared` make the unqualified call `same(1)` report `SEMANTIC_AMBIGUOUS_CALL` and the unqualified type `Shared` report `SEMANTIC_AMBIGUOUS_NAME`, while `Left::same(1)`, `Right::same(1)` and `Left::Shared` in the same body are accepted; the bootstrap reports the same two positions (`Multiple candidates found for call target 'same'`, `Type name 'Shared' is ambiguous`). Beta's ambiguous-type message does not name a namespace (value names do).
- [x] **01-1-10-forwardDeclarationLookup** (O, PASSING) — A call or type reference resolves declarations collected later in the source. Every use precedes its declaration: a function call, a struct local with field writes, an enum member, a declaration alias used as a local type, and a method call on a struct declared later. The bootstrap and beta print `42, 34, 7, 9, 7` with exit status 0.
- [x] **01-1-11-duplicateDeclarations** (E, PASSING) — Duplicate source identities fail at the owning declaration rather than producing ambiguous lowering. Extended with a cross-kind (class vs. function) duplicate pair, retiring SYM003's unconditional case.
- [x] **01-1-12-visibilityAcrossFiles** (P/O, PASSING) — Internal declarations work across module files while public declarations work for the intended consumer. The project golden declares `internal` and `public` functions, structs, enums and inline constants in one source file and uses them from another; the bootstrap and beta print the same eight lines. NOT covered: a second statically linked module consuming a `public` declaration (a golden is a single module), Top-level variables (an `internal` and a `public` one, read and written) are covered as well.
- [x] **01-1-13-privateVisibilityBoundary** (P/E, PASSING) — File-private and module-internal declarations remain inaccessible beyond their documented boundaries. A function, struct, enum, inline constant and top-level variable with no visibility are rejected from another source file, while an `internal` function that uses them in its own file is callable (the same lines are rejected by the bootstrap and beta). Ticket 0f85: beta resolved a call to a file-private function from another file; the call layer now treats a file-private candidate from another document as invisible. NOT covered: an `internal` declaration hidden from another module (needs a second module).
- [ ] **01-1-14-exportProjectionSelection** (P/O) — A consumer calls only selected projected members through their projected names.
- [ ] **01-1-15-projectionDoesNotAliasSource** (E) — Export renaming does not introduce the projected name into producer source lookup. BLOCKED (ticket 72ed): the bootstrap fix for BUG-225 is in and rejects use of a projected function, inline constant, alias and struct name with 'Export projection name ... is only used by the exported API surface' (probe kept in `tmp/bs/p15/g.camp`), but beta has no projection support, so it rejects the `export X as Y;` lines themselves (`SEMANTIC_INVALID`) and never reaches the uses; the placeholder stays skipped until 72ed lands.
- [ ] **01-1-16-projectionDependencies** (E, PARTIAL) — Reject missing exported signature types, duplicate projections, and invalid projection entries; variants share projection validation. The active golden rejects an exported signature exposing an unexported type with a cause-specific diagnostic; duplicate projections, invalid entries, and shared variant validation remain unverified broader gaps outside BETA-013.
- [ ] **01-1-17-projectedInterfaceView** (P/O) — A projected class exposes exactly the selected interface/base relationships to a consumer.
- [x] **01-1-18-ordinaryAliases** (O, PASSING) — Type and declaration aliases resolve to their original semantic target without creating a new nominal type. A primitive alias, an alias chain, a struct alias (member reads and writes), alias-typed struct fields and a function alias each behave as their target; the bootstrap and beta print `7, 7, 7, 7, 12, 42, 20` (ticket a5c8). Beta limits: a declaration alias must name a function declared in the same file, and an alias of an alias to a function is not followed.
- [x] **01-1-19-aliasCycleRejected** (E, PASSING) — Reject cyclic declaration aliases when resolving the alias rather than silently accepting unusable declarations. A used cycle (`Left value = 0;` over `alias Left = Right; alias Right = Left;`) now reports `SEMANTIC_ALIAS_CYCLE` at the local's type; an unused cycle stays lazy and unreported. Only local declarations report the cause-specific diagnostic (ticket 5cb8); a parameter of a cyclic alias type still reports a generic invalid-parameter failure and a field is not checked. SYM005 was retired because its duplicate declaration failed before its alias cycle could be exercised; duplicate rejection is already covered by `01-1-11`.
- [x] **01-1-20-missingFunctionBody** (E, PASSING) — Reject a function or method declared without a body unless it is extern or abstract. A bodiless free function, instance method, virtual method and static method are each reported with `SEMANTIC_MISSING_BODY` (new signature check); `extern` functions and methods, an `abstract` method and an interface member are accepted. The bootstrap rejects the same five lines.
- [x] **01-1-21-reservedWordAsName** (E, PASSING) — Reject every reserved word (Camp keyword, C99/C11 keyword, or the compiler-defined `_targetcall`/`_targettype`) as a declared name: type, alias, function, method, field, parameter, local, label, foreach variable, lambda parameter, generic parameter, enum value, destructured name. Contextual words (`prep`, `shadow`, `caller`, `sourceof`, `copyable`, `implements`, `any`) are not reserved. Expression uses of `base` stay parseable for the future `base(...)`/`base.member` forms. Word list: `~/Projects/camplang/reserved-words.md`. Ticket 7735 adds `_targetcall`/`_targettype` as alias, struct, function, field, parameter, generic parameter, enum value and newtype names; a local variable with either name is accepted by the bootstrap but rejected by beta, so the golden does not cover it (owner decision pending).
- [x] **01-1-22-contextualWordsAsNames** (O, PASSING) — Contextual words (`prep`, `shadow`, `caller`, `sourceof`, `copyable`, `implements`, `any`, and the `caller` selectors) work as ordinary type, field, function, parameter and local names, including in a file that also uses them as generic constraints.
- [x] **01-1-23-exportedApiShapeRejections** (E, PASSING) — A constructor with a `thrown` parameter, which the compiler API convention forbids, is rejected with `SEMANTIC_THROWING_CONSTRUCTOR` (previously generic `SEMANTIC_INVALID`). Escaped class, public interface, concrete `in int`, `in` pointer, generic `in T`, `within allocator`, const-pointer and `out` parameter forms alongside it are accepted at the signature level (bodies are not analyzed once a declaration fails). Retires the throwing-constructor assertion of the old API unit tests. An earlier version also rejected `in` on a non-pointer, non-generic public parameter; neither the docs nor the bootstrap have that rule, and it was removed (ticket f861). The bootstrap does not enforce the throwing-constructor rule (it is a beta API convention), so this golden diverges from it. An exported `Std::` type leak cannot be covered here: the harness has no Std package, so `Std::Allocator` is an unresolved type; that one assertion stays a unit test. The accepted-forms `within allocator` line is unknown to the bootstrap under `--nostdlib`.
- [x] **01-1-24-importVisibility** (E, PASSING) — A name from a namespace the file does not import is rejected with the namespace named. Ticket 878e: one project compile reports a function left out of a selective import, an unqualified function after an alias import, an alias used as a namespace name, a never-imported function and a never-imported type; the bootstrap rejects the same five lines (`is declared in namespace ... but is not imported by this file`, and `could not be found` for the alias qualifier).
- [x] **01-1-25-knownSpecifierNameRejected** (E, PASSING) — Reject an ordinary type, function, global, field or parameter named after a call or type specifier the target declares (`_far`, `_near`, `_pascal`, `_cdecl`, `_stdcall`), whether or not it is available on the selected target, while accepting spec-shaped names no target declares and a parameter named after its typespec slot is filled (`int* _targettype _value`). Ticket cbe6, new id approved by the owner. Incomplete: the bootstrap reports reserved type names in an earlier phase than other declarations, so the two groups were checked separately against it (BUG-228 fixed there); a local named after a specifier is reported by both compilers only when no declaration error exists, so it is left out. Beta checks the name wherever a symbol, parameter or local is declared.

### 01-2. Static containers

- [ ] **01-2-01-staticContainerAccess** (O, PARTIAL) — Qualified static functions, fields, constants, and named properties work without a receiver. The active golden proves a qualified static method; scalar and pointer static fields declared in a static class, in an ordinary class or struct body, and with the extension-qualifier form (`static int Container.counter = 5;`), including constant initializers (an `inline` constant folds into one), zero default, qualified and unqualified reads and writes (the unqualified form is rejected inside a static class), compound assignment, address-of, a shared counter across struct instances, and layout of a struct that mixes static and instance fields; and `06-1-18` proves static property sugar. Static fields are one global slot each (ticket e712). Also covered now: qualified `inline` constants in a static class and an ordinary class (`Limits.OK`, `Shelf.SIZE`, including as call arguments), and static fields of struct and fixed-array type (member reads and writes, element reads, writes and compound assignment, zero default); the bootstrap and beta print the same 31 lines. Beta stores such a field as inline global storage reached by address, and `Container.items[i]` on a static field now keeps its index (the executable binder used to drop it). Whole-aggregate assignment to a static struct field copies the bytes (`Shelf.corner = incoming;`, a later change to `incoming` does not show) and `= default` zeroes a struct or fixed-array static field in place, and `Limits.slots = [5, 6];` fills it from an array literal (the unlisted element becomes zero); beta used to compile the struct copy as a scalar store and silently read back zero. A generic container has one static slot for every instantiation, reached through the bare type name: `Cache<int>` and `Cache<long>` share `Cache.hits` and `Cache.LIMIT` (the bootstrap and beta agree). The rejections are in `01-2-08`. Not covered: an initializer on a struct or fixed-array static field, which beta reports as unsupported, and named static properties (`06-1-18`).
- [x] **01-2-07-staticThisRejected** (E, PASSING) — Static methods in either static containers or ordinary types cannot declare this. Five static declarations each report the new cause-specific `SEMANTIC_STATIC_THIS_PARAMETER` at the `this` parameter: in-body `static int sized(Image* this)` in a class and `static void closeAll(int this)` in a static class, and out-of-scope `static int Image.getWidth(Image* this)`, `static void Console.shut(int this)` and `static int Console.size(int this, int extra)`. A top-level instance extension `int height(Image* this)` in the same file is accepted. The bootstrap rejects the same five lines (the in-body forms as `Parameter name 'this' is reserved` / `Static class method ... may not declare a 'this' parameter`, the out-of-scope forms as `Static method '...' may not declare a 'this' parameter`). Beta previously reported the out-of-scope forms only as generic `SEMANTIC_INVALID` and accepted the in-body form; the check now covers every static callable. Not covered: `this` after another parameter is a reserved parameter name in the bootstrap.
- [x] **01-2-08-staticFieldDeclarationRules** (E, PASSING) — Reject a static field or top-level variable whose initializer is not a compile-time constant (`static int computed = runtimeValue();`, `int globalComputed = runtimeValue();`) and a static field or method typed by a type parameter of its generic container (`static T* shared;`, `static T* make()`, `static void take(T* value)`). Beta used to report the initializer with the inline-constant message; it now reports the cause-specific `SEMANTIC_FIELD_INITIALIZER_NOT_CONSTANT`, and the type-parameter case reports the new `SEMANTIC_STATIC_MEMBER_GENERIC_PARAMETER` (beta used to accept it). The bootstrap reports the same three declarations. A static method whose return type or parameter uses the container's `T` is rejected the same way; an independent method type parameter (`accept<U: any>(U* value)`) is accepted.
- [x] **01-2-09-fixedArrayInitializationRejected** (E, PASSING) — Reject a fixed-size array copied by value (`fixed int[2] duplicate = source;`, `target = source;`, `Shelf.pair = source;`, `frame.cells = source;`, each `SEMANTIC_FIXED_ARRAY_COPY`; beta used to accept them silently), a brace initializer written for an array (`{ 1, 2 }` for a fixed array or slice, `SEMANTIC_ARRAY_BRACE_INITIALIZER`; beta used to fail with "semantic analysis failed" and no location), and an array literal with more elements than the fixed array holds (`SEMANTIC_ARRAY_LITERAL_TOO_LONG`). `[a, b]` initializes or assigns a fixed array (new in beta), fewer elements than the array holds are allowed, and `default` is accepted; those forms follow the errors in the same file. The bootstrap rejects the same lines, with its own wording.

### 01-3. Lexical coverage additions

- [x] **01-3-01-lexicalTrivia** (T, PASSING) — Preserve whitespace, line/block/doc comments, and trailing trivia as distinct lexical items. Addition preserving SYN001,SYN003.
- [x] **01-3-02-lexicalKeywordsAndMarkers** (T, PASSING) — Distinguish keywords, identifiers, attribute markers, and punctuation without requiring valid declarations. Addition preserving SYN004,SYN010.
- [x] **01-3-03-lexicalLiteralForms** (T, PASSING) — Preserve numeric, escaped, raw-string, and character token spellings and boundaries. Addition preserving SYN009,SYN010.
- [x] **01-3-04-lexicalUnterminatedRecovery** (T, PASSING) — Keep unterminated literal tokens and recoverable following source visible without inventing successful compilation. Addition preserving SYN011.
- [x] **01-3-05-lexicalUtf8Spans** (T, PASSING) — Preserve multibyte character/string token text; assert byte spans through minimal CST only where needed. Addition preserving SYN022.
- [x] **01-3-06-inactiveLexicalSource** (T, PASSING) — Tokenize unavailable source without erasing malformed punctuation from the lexical stream. Addition preserving SYN020.

### 01-4. Grammar and recovery additions

- [x] **01-4-01-declarationGrammar** (C, PASSING) — Preserve namespace, alias, enum, newtype, projection, attribute, and aggregate declaration boundaries. Addition preserving SYN002,SYN012.
- [x] **01-4-02-typeParameterGrammar** (C, PASSING) — Preserve type wrappers and parameter modifiers, including receiver and capability argument syntax. Addition preserving SYN013. Tickets f7ca and cbe6 (proposal 023): the callable field now reads `fn _cdecl prep char[](overload int value, in int input) _near nativeCallback;`, with the callspec directly after `fn` and the typespec after the parameter list; every specifier occurrence is a `SPECIFIER` node, and the old two-slot `fn _cdecl _near` form is gone. The bootstrap parser accepts the new field.
- [x] **01-4-03-statementGrammar** (C, PASSING) — Preserve ordinary statement nesting, labels, blocks, loops, and jump syntax without requiring execution. Addition preserving SYN014.
- [x] **01-4-04-expressionGrammar** (C, PASSING) — Preserve precedence, postfix access, named/output arguments, initializer and cast expression boundaries. Addition preserving SYN015. A postfix chain nests one step per node: a member with the generic arguments and call or index that directly follow it, or a lone call, index, or increment; the golden's `target.member<int>(...)[index]` is a postfix whose primary is the call.
- [x] **01-4-05-recoveryGrammar** (C, PASSING) — Recover malformed declarations, functions, and expressions while retaining subsequent syntax boundaries. Addition preserving SYN007,SYN016.

- [x] **01-1-26-erasedModulePointer** (P/O, PASSING) — A separate source-project consumer transports producer-private annotated pointers through the opaque calling surface: mutable and const pointers, array pointer/length components, in/out storage, a `bool` plus `out` lookup result (absence leaves the storage unread), an erased-array result, an exported callback with an opaque parameter, a private `void<PrivatePoint>` result arriving in consumer storage after the visible arguments, and a private `long<PrivateColor>` carrier seen as `long` (value, parameter and pointer). The producer reads its private members. Bootstrap and Beta print `79, 89, 89, 1, 189, 34, 0, 34, 12, 1, 41, 1`. BETA-015 Phase 6 addition; BUG-275 is fixed; migrated to the single-layer optional model in BETA-016 Phase 6.
- [x] **01-1-27-erasedModuleMemberRejected** (P/E, PASSING) — A separate consumer cannot access a member named by the producer's private erased annotation: the opaque pointer reports `SEMANTIC_UNRESOLVED_NAME` at the exact member identifier and naming the private `PrivatePoint` type reports `SEMANTIC_UNRESOLVED_TYPE`; the producer retains typed access. BETA-015 Phase 6 addition; extended in BETA-016 Phase 6.
- [x] **01-1-28-annotatedCarrierView** (P/O, PASSING) — A producer exports `long<Shade>` and `void<Spot>` while keeping `long<Hidden>` and `void<Secret>` private. The consumer sees `long<Shade>`/`Shade` and a visible `void<Spot>` result, a private carrier as plain `long`, and a private `void<Secret>` result as caller storage supplied after its visible arguments. Bootstrap and Beta print `1, 1, 56, 1, 11, 7`. Addition for BETA-016 Phase 6.

## 02. Availability and target-dependent language rules — `02-availability/`

Sources: [S14] — Configuration Queries; [S11] — Availability Requirements; [S12] — Configuration Flags, Type/Call Specs, Requirement-Aware Emission, Natural Integers. Conditional alias syntax: [L10].

### 02-1. Core contracts

- [x] **02-1-01-configuredBooleanGrammar** (O, PASSING) — Declared flags, `true`/`false`, negation, conjunction, disjunction, XOR and parentheses yield the documented bool values. Seventeen `configured(...)` queries over a build-declared true flag and false flag print the same values in the bootstrap and beta; every mixed expression is parenthesized because the documents do not state operator precedence.
- [x] **02-1-02-configuredInvalidQuery** (E, PASSING) — Unknown flags, wrong arity, type arguments, and bare flag identifiers are rejected by the configuration-query rules. Eight rejections, one per line, matching the bootstrap's lines and columns: an undeclared flag (alone and inside `KNOWN && NOT_DECLARED`), `configured()`, `configured(KNOWN, KNOWN)`, `configured<int>(KNOWN)` (the name `configured` does not resolve), a bare flag used as a value, and a non-flag argument (`1`, `KNOWN + KNOWN`). The bootstrap also reports the argument of the type-argument form as a bare flag; beta stops at the unresolved name.
- [x] **02-1-03-cumulativeRequirements** (O, PASSING) — File, enclosing-group, and declaration requirements combine by conjunction.
- [x] **02-1-04-guardedAndProof** (O, PASSING) — The left configured condition makes a gated call available in the right operand and guarded body. Covers `configured(A) && gated()`, a chain of two queries before a call needing both, and a body guarded by two queries. Both flags are build-declared true so the bootstrap can run it; beta proves the references symbolically and needed `&&` support in its availability projector (the lexer emits `&&` as two tokens). The bootstrap and beta print `1 24 2 1`. Unproven forms are rejected in `02-1-06`.
- [x] **02-1-05-guardedOrProof** (O, PASSING) — Each disjunct may use its own guarded declaration. `(configured(A) && useA()) || (configured(B) && useB())`, the same with the operands swapped inside an `if`, and the unparenthesized form (`&&` binds tighter than `||`) are accepted. Both flags are build-declared true: the bootstrap cannot emit a guarded call to a declaration that is inactive for the target (BUG-226). The bootstrap and beta print `1 2 1`.
- [x] **02-1-06-orDoesNotProveOneArm** (E, PASSING) — The body of a disjunction cannot assume one particular flag is true. `if (configured(ONLY_F) || configured(ONLY_G))` proves neither flag, so both gated calls in its body report `SEMANTIC_UNAVAILABLE_REFERENCE`; nested `if (configured(ONLY_F)) { ... }` guards inside the same body are accepted. Both flags are build-declared false. A further three lines cover the right operand of `||` (`configured(F) || gated()`), `&&` followed by `||` (`configured(F) && gated() || gated()`) and a negated query (`!configured(F) && gated()`), none of which prove the flag. The bootstrap and beta report the same five lines.
- [x] **02-1-07-negativeBranchProof** (O, PASSING) — Direct configured conditions supply negated proof to else and conditional-expression false arms.
- [x] **02-1-08-nestedRequirementProof** (O, PASSING) — Nested guards combine with declaration requirements to prove a narrower available branch.
- [x] **02-1-09-flagsNotExclusive** (E, PASSING) — Reject an else branch that assumes OS/configuration exclusivity without a sufficient enclosing requirement. Under `requires (FLAG_A || FLAG_B)` the else of `configured(FLAG_A)` proves `FLAG_B` and the call is accepted; under `requires (FLAG_A || FLAG_B || FLAG_C)` the same else proves nothing and is rejected, as is an else of an unrelated `configured(FLAG_C)` that calls an `FLAG_A`-only function. Beta gained proof for unbraced `if`/`else` bodies and `else if` chains in this change (it only understood braced bodies); the bootstrap rejects the same two lines.
- [x] **02-1-10-noPostIfNegativeProof** (E, PASSING) — A terminating if without else does not create the unsupported negative availability inference. `if (configured(ALWAYS_ON)) return 1; return whenOff();` and `if (!configured(ALWAYS_ON)) return 1; return whenOff();` each report the call to a `requires (!ALWAYS_ON)` function; an explicit `else` and a `configured(!ALWAYS_ON)` guard are accepted. The flag is build-declared true so the gated function needs a proof the bootstrap and beta must both reject.
- [x] **02-1-11-requirementDefiniteReturn** (O, PASSING) — Requirement-covered terminating branches satisfy return analysis for every available configuration. Functions under `requires (A || B)`, `(B || C)`, `(A || B || C)` and `(A && (B || C))`, plus a method, return from `if (configured(...))` / `else if` branches with no trailing return. Output `11 34 33 44 11`. A single-case requirement is not covered, and neither is a requirement a branch leaves out; beta reports those as a missing return.
- [x] **02-1-12-unavailableReference** (E, PASSING) — A reference whose current context cannot prove availability is diagnosed at the use.
- [x] **02-1-13-inactiveNativeReference** (O, PASSING) — A selected target executes the active branch without resolving/emitting the inactive foreign dependency. Activated with a build-declared `DECLARED_FALSE` fact rather than a real platform fact; retires LOW031 (and LOW026, whose only obligation here this already satisfies).
- [x] **02-1-14-conditionalAliasOrder** (O, PASSING) — Ordered matching alias cases choose the first applicable declared configuration and otherwise use the documented fallback. Extended with a `NativeWord` alias used as an actual parameter/return type (not just inside `sizeof`), retiring SEM059 with a build-declared `ALIAS_TRUE` fact instead of a real target fact.
- [ ] **02-1-15-gatedSlotConformance** (O, PARTIAL) — Gated interface/virtual slots and implementations participate under the matching requirement. The active custom-fact golden covers guarded containing types, lifecycle, conversion, generic dispatch, and virtual override. GAP: individually gated interface/virtual members fail semantic binding; keep this purpose unchecked.
- [x] **02-1-16-implementationTooNarrow** (E, PASSING) — An implementation cannot be less available than its slot or omit requirements needed by signature types. Ticket ad43: beta rejects an interface implementation or override available in fewer configurations than its slot (`SEMANTIC_NARROW_IMPLEMENTATION`, a symbolic check of the slot's and the implementing type's requirements against the member's) and a type named outside its requirement in a field, parameter, result, pointer, array, enum or base-class position (`SEMANTIC_UNAVAILABLE_REFERENCE`); an implementation as available as or broader than its slot, a member inside a gated type, a gated interface listed by an ungated implementer and a use under a matching `requires` are accepted. The bootstrap reports the same lines, plus a second "does not implement" error at each implementing type. Not covered: a type named inside a body (the bootstrap reports it only when no declaration error exists), an alias of a gated type (BUG-242) and a generic argument naming a gated type (ticket 23ab).
- [x] **02-1-17-knownUnavailableSpecifier** (E, PASSING) — Reject a call or type spec that is neither compiler-defined, target-declared nor an alias, in every position where one is recognized, and malformed specifier aliases, while accepting `_targetcall`/`_targettype` unguarded. Rewritten to the proposal 023 grammar (ticket f7ca): `_unknown` is reported as a leading callspec on a function, after `fn`, after a pointer, after a callable's parameter list, on a field and on a parameter; a nameless parameter ending in an unknown spec adds the `_targettype _name` hint; a specifier alias with no unguarded fallback, an unknown target and a two-alias cycle are each reported once at the alias name. Incomplete: the bootstrap reports the alias declarations first and the uses only after they are fixed, so the two halves were checked separately against it (positions match). The known-but-unproven case is target-dependent, so it is covered by unit tests (`semanticsKnownButUnprovenSpecifiers`), not a golden.
- [x] **02-1-18-guardedTargetSpecifier** (O, PASSING) — `_targetcall` and `_targettype` are accepted unguarded in each recognized position, directly and through plain, chained and `configured(...)` ordered aliases, with the effective ABI and identity of an omitted spec. Rewritten to the proposal 023 grammar (ticket f7ca): aliases use spec-shaped names (`_plain_call`, `_chained_type`), callables put the typespec after the parameter list (`fn _targetcall int(int) _targettype`), a leading `_targetcall` sits on a struct and a class, and a nested `int* _targettype * _targettype` gives each pointer layer its own slot. The bootstrap prints the same output. A target-specific spec used under its `requires` guard is target-dependent and is covered by unit tests (`semanticsSpecifierAliasSelection`, `semanticsKnownButUnprovenSpecifiers`).
- [ ] **02-1-19-targetNaturalWidths** (O; GAP: requires target selection, deferred by language-golden policy) — The same source observes selected-target natural-integer and pointer-domain widths rather than host widths.
- [ ] **02-1-20-unsupportedPrimitive** (E) — A target that disallows a primitive diagnoses its source use before emission.
- [x] **02-1-21-specifierCarrierPlacement** (E, PASSING) — Reject a specifier placed where its kind or carrier cannot take it, a repeated specifier, and a leading specifier on a field or global, while accepting each default spec in its position. Rewritten to the proposal 023 grammar (tickets f7ca, cbe6): a callspec after `fn*`, a pointer, `nint`/`nuint` or in a parameter; a typespec after `untyped`, `int`, `bool`, a struct, enum, newtype, alias, generic instantiation or fixed array; a typespec after `fn` or `delegate`; two callspecs on a callable, two typespecs on a callable, pointer or `nuint`; a leading `_targetcall` on a global and a field, and a leading `_targettype` on a function and a class. Positions match the bootstrap, whose messages differ. Incomplete: a leading specifier on a local is reported by both compilers only when no declaration error exists, so it is left out (BUG-227 is fixed in the bootstrap).
- [ ] **02-1-22-targetConversionPolicies** (E) — Distinct documented target policies select the required conversion category; use separate target executions, not host-OS assumptions.

### 02-2. Requirement syntax and declaration variants

- [x] **02-2-01-requirementSyntax** (C, PASSING) — Preserve requirement precedence and nested declaration/member/body regions without claiming active-region execution. Addition preserving SYN017,SYN018,SYN019.
- [x] **02-2-02-conditionalAliasSyntax** (C, PASSING) — Preserve ordered target-conditioned alias alternatives and configured initializer expressions. Addition preserving SYN021.
- [x] **02-2-03-inactiveRequirementSyntaxError** (E, PASSING) — Reject malformed requirement grammar even within unavailable declarations. Addition preserving ERR007.
- [x] **02-2-04-unknownRequirementFlag** (E, PASSING) — Reject unknown requirement flags at their source use. Addition preserving SEM009.
- [x] **02-2-05-conditionalDeclarationCollision** (E, PASSING) — Reject duplicate identifiers even under mutually exclusive `requires` guards; use `configured()` for variant behavior. Addition preserving SYM004. Extended with a cross-kind (class vs. function) guarded pair, retiring SYM003's guarded case.
- [x] **02-2-06-conditionalDeclarationSelection** (O, PASSING) — Distinct-named declarations, including a generic overload, are selected under disjoint `requires` guards and remain independently callable. Activated with a build-declared `DECLARED_TRUE` fact rather than real Windows/non-Windows target facts, retiring SEM074 without needing two golden-target builds.

## 03. Literals, scalar expressions, constants, and nominal values — `03-values/`

Sources: [S14] — Character Literals, Conditions; [S11] — Inline Constants, Enum Metadata; [S12] — Primitive C Spelling; [S10] — Fixed Structs. Basic scalar/operator syntax not exhaustively specified in supplements: [L04], [L11], [L18].

### 03-1. Scalars and expressions

- [x] **03-1-01-integerLiteralTargets** (O, PASSING) — Literal target typing preserves signed/unsigned boundary values and fixed integer widths without selecting a target.
- [ ] **03-1-02-integerLiteralOverflow** (E, PARKED) — A literal outside its target range is rejected without truncation. Owner ruling: out-of-range is an error. Beta rejects them (`SEMANTIC_INTEGER_LITERAL_OUT_OF_RANGE`) in a declaration, an assignment, an argument, a return and an expression body, for decimal and `0x` literals, and the golden is written as `03-1-02-integerLiteralOverflow.skip.camp` with 16 expected errors, but the bootstrap accepts and truncates these literals (BUG-233), so it stays parked with no expected file until the bootstrap rejects them. Not covered: negative literals for `sbyte`/`short`, which both compilers reject as an int-to-narrow conversion even in range.
- [x] **03-1-03-floatingExpressions** (O, PASSING) — Float/double arithmetic and comparison produce discriminating values; log comparisons if no floating logging intrinsic exists. Already fully covers RUN009's content (float multiply, widen to double, add, `(int)` conversion) plus comparisons; RUN009 retired with no changes needed here.
- [x] **03-1-04-numericArithmetic** (O, PASSING) — Runtime operands exercise unary and arithmetic operators independently of constant folding; repeated unary signs (`- -x`, `+ +x`, `- +x`) leave their operand unchanged (ticket 38f7; matches the bootstrap since its BUG-207 fix).
- [x] **03-1-05-integerBitOperations** (O, PASSING) — Bitwise operations and shifts preserve selected-width/signedness semantics. The active golden observes signed `-8 >> 1` as `-4`, unsigned `8 >> 1` as `4`, and combined bitwise results.
- [x] **03-1-06-numericComparisons** (O, PASSING) — Equality and ordering produce booleans for `int`, `uint`, `long`, `ulong`, `double` and narrow `byte`/`sbyte` operands, where signedness decides (`-1 < 1` but `uint.MAX < 1` is false) and narrow operands are promoted to `int` (`200 + 100 > 255`). Output matches the bootstrap (ticket e572).
- [x] **03-1-07-shortCircuitAnd** (O, PASSING) — False left operand suppresses the right-hand side effect. The active golden proves the boolean truth table, that a false left operand never runs an effectful right side, that a true one runs it exactly once and after the left, and that chains short-circuit at the first false. Logical operators lower as control flow unless the right operand is side-effect-free and non-trapping.
- [x] **03-1-08-shortCircuitOr** (O, PASSING) — True left operand suppresses the right-hand side effect. The active golden proves the boolean truth table, that a true left operand never runs an effectful right side, that a false one runs it exactly once and after the left, and that chains short-circuit at the first true.
- [x] **03-1-09-conditionalExpression** (O, PASSING) — Exactly one arm evaluates and common/target result typing preserves its value. The active golden proves runtime true/false scalar selection and array-view component selection (retiring RUN014 and RUN024), and that only the selected arm executes: call-count checks on effectful scalar arms, a guarded dereference whose unselected arm would fault, effectful array-view arms preserving pointer and length, and a conditional as the right operand of an addition. A conditional whose arms are both side-effect-free and non-trapping keeps the eager select form, since evaluating the unselected arm is unobservable. Lazy logical operators are covered by 03-1-07/03-1-08.
- [ ] **03-1-10-nullCoalescing** (RESERVED; obsolete unsupported-language entry) — Preserve the ID without activating it. This operator was removed from the language/compiler; this is not an outstanding implementation requirement.
- [x] **03-1-11-operatorPrecedence** (O, PASSING) — Mixed precedence and parentheses give different results across multiplicative, additive, shift, bitwise, relational, equality, logical, conditional and chained assignment operators, including unary operators and `~`. Output matches the bootstrap. Not covered: bitwise operators with a `bool` operand, which belong to 03-1-18 (ticket 1221).
- [x] **03-1-12-assignmentExpressionValue** (O, PASSING) — Assignment and compound assignment yield the assigned value for locals, chains, `long`, `bool`, array elements, pointer targets and struct fields, and a side-effecting target (`values[next()] = v`, `*pick(&a) *= 2`) is evaluated once. Output matches the bootstrap. Not covered: `++`/`--` on globals, elements and fields (ticket c70e).
- [x] **03-1-13-compoundAssignment** (O, PASSING) — Read/modify/write through a pointer, field, or array-element lvalue evaluates its address/receiver/index once. Fixed in Phase 20C: `camp_scalar_lowering.camp`'s non-local assignment-store path (field/element/dereference targets) never checked the assignment's operator, so `+=` through any of them just stored the raw right-hand side, discarding the prior value -- exactly like the local-variable path already did correctly. Added the same read-combine-then-store logic used for locals. Array elements (BETA ticket 1456): plain and compound indexed writes crashed or wrote to the wrong slot because the element-store path converted the stored value after appending the `ELEMENT_STORE` operands, so the conversion's own operand split the run and the value landed in the stride slot; it now converts first. The golden covers a side-effecting index evaluated once for both `=` and `+=`.
- [x] **03-1-14-prefixPostfixValue** (O, PASSING) — Prefix and postfix increments/decrements yield distinct old/new values and leave the expected storage value, on locals, globals, struct and fixed-array fields, elements, and dereferenced pointers (including `(*p)++`), evaluating the operand once.
- [x] **03-1-15-readonlyAssignmentRejected** (E, PASSING) — Reject assignment, compound assignment and increment of const locals, fields of const structs, storage behind a pointer to const, and getter-only properties (`Total = 3`, `Total -= 1`), while writes to a pointer-to-const itself and through a const pointer stay legal. Beta used to reject those legal writes and to accept `(*view)++` and `++*view` through a pointer to const (ticket to follow). Incomplete: prefix `++`/`--`, elements of const array views, `Total++` and inline constant assignment are accepted by the bootstrap (BUG-229 to BUG-232), so they are not in the golden yet.
- [x] **03-1-16-typedDefaultAndNull** (O, PASSING) — Destination typing selects scalar defaults, null pointers, and empty optionals correctly. The golden proves scalar default initialization (retiring LOW015's default case), null and default pointers, pointer comparison against `null` in either operand position, and that `default` gives an unspecified optional (ticket 2da5).
- [x] **03-1-17-autoInferenceIsStatic** (E, PASSING) — An inferred local keeps its type and rejects a later incompatible assignment: nine rejected assignments to locals inferred from an int, double, bool, char, string, struct, pointer and call result, including `null` to an `int` (beta used to accept `null` for every non-pointer type). Also `auto` with no initializer, with `null`, with `default` or with a brace list is rejected with the generic `SEMANTIC_AUTO_TYPE_NOT_INFERRED` (owner ruling); the bootstrap has no analysis diagnostic for these (BUG-234; it fails in C emission or clang), so only beta's diagnostics are recorded.
- [x] **03-1-18-boolConditionsOnly** (E, PASSING) — Non-bool conditions (integer, floating, pointer, raw `nint`, callable, enum, optional, string, struct) are rejected in `if`, `while`, `do`, `for` and conditional expressions; `!`, `&&` and `||` take only bools; and a bool does not convert to or from an integer, is rejected as an arithmetic, bitwise or shift operand, with unary `-`, `+`, `~` and `++`, and when compared with an integer (ticket 1221, new `SEMANTIC_INVALID_OPERATOR_OPERAND`; 38 errors, same lines as the bootstrap). Incomplete: casts between bool and int and a conditional expression mixing bool and int branches are rejected by the bootstrap but not by beta (tickets 9206, f1c3); prefix `--flag` and `flag &= other` are accepted by the bootstrap (BUG-236, BUG-237) so they are not in the golden.
- [x] **03-1-19-pointerAliasMutation** (O, PASSING) — Address-of and dereference designate the same local storage before and after an ordinary write, and chained dereferences in one expression (`**p`, `***p`, `-**p`) read, assign and compound-assign through each pointer level in expression bodies, block bodies and `main`. Output matches the bootstrap (ticket 38f7). Addition preserving SEM014.
- [x] **03-1-20-postfixIndexMemberChains** (O, PASSING) — A chain that indexes a value and then reads, writes, or calls a member of the element resolves step by step: a local array of structs, a field array of structs, an index between two members, and compound assignment through them. Added for ticket 78ae; the increment form is not covered because `++`/`--` lower only for locals.
- [x] **03-1-21-postfixCallResultChains** (O, PASSING) — A chain continues from a method or function call result with a member, a method call, or an index, including calls returning a struct, a class pointer, or an array view. Added for ticket 78ae.
- [x] **03-1-22-postfixNestedOperands** (O, PASSING) — Calls and indexes nested inside the call arguments and index operands of a longer chain evaluate and bind independently of the outer chain. Added for ticket 78ae.
- [x] **03-1-23-postfixChainAssignment** (O, PASSING) — Assignment and compound assignment through a member whose receiver is produced by a call or an index earlier in the chain. Added for ticket 78ae.

### 03-2. Character and text literals

- [x] **03-2-01-characterScalarInference** (O, PASSING) — ASCII, BMP non-surrogate, and supplementary literals infer char, wchar, and uchar respectively.
- [x] **03-2-02-characterTargetWidening** (O, PASSING) — A valid explicit wider character target preserves the code point.
- [x] **03-2-03-characterTargetFit** (E, PASSING) — One golden rejects non-ASCII char/achar and supplementary wchar literal targets with three precise diagnostics.
- [x] **03-2-04-invalidCharacterScalar** (E, PASSING) — Empty, multiple-scalar (ASCII, non-ASCII, base plus combining mark, two escapes), digit-less `\x` escape, surrogate and above-U+10FFFF literals fail scalar validation, for explicit targets and `auto`, with a new `SEMANTIC_INVALID_CHARACTER_LITERAL` (before, beta reported them as a target range error). Same ten lines as the bootstrap. Incomplete: malformed escapes under the C# rules (owner ruling) are rejected by beta (`'\q'`, `'\u12'`, `'\U00041'`, `'\1'`; `\e` and `\x` with one to four digits are valid, and string literals follow the same rules with `SEMANTIC_INVALID_STRING_LITERAL`) but the bootstrap accepts them or copies them to C (BUG-239, BUG-240), so they are not in the golden yet.
- [x] **03-2-05-nonAsciiCharacterValue** (O, PASSING) — BMP/supplementary values retain their numeric value across compilation, independent of native character-literal spelling.
- [x] **03-2-06-literalTextFamilies** (O, PASSING) — string/astring/wstring and compatible counted literal views preserve the documented code units and termination, including per-element astring/wstring code-unit content. Addition preserving RUN029.
- [x] **03-2-07-literalStorageConstness** (E, PASSING) — Literal storage cannot become a mutable character view implicitly.
- [ ] **03-2-08-characterAcharTargetFit** (E, RESERVED; intentionally skipped) — Covered by 03-2-03. Consolidated into passing `03-2-03`; this reserved skipped ID needs no duplicate implementation.
- [ ] **03-2-09-characterWcharTargetFit** (E, RESERVED; intentionally skipped) — Covered by 03-2-03. Consolidated into passing `03-2-03`; this reserved skipped ID needs no duplicate implementation.

### 03-3. Constants, enums, and newtypes

- [x] **03-3-01-inlineConstantGraph** (O, PASSING on macOS/Linux; Windows finding below) — Earlier constants, casts, parentheses, and supported integer operators evaluate to the expected typed constant. Implemented `(TypeName)` cast parsing/truncation in the inline constant evaluator (`camp_constant_bind.camp`), previously unsupported. Extended with `sizeof(uint)`-initialized and multiplication-dependent inline constants, retiring SEM035 without its former target-selected alias (both arms resolved to the same width, so the alias added nothing; SEM035's `02-1-19` natural-width obligation was dropped as not genuinely required). **20O final gate finding:** `WIDENED = (int)(short)-1` (pre-existing content from Phase 20D, not this session's addition) evaluates correctly to `-1` on macOS and Linux but produces `0` on the Windows native target — a real, reproducible, Windows-specific sign-extension defect in short→int widening, not a fixture issue. Not fixed here (native-codegen investigation is out of scope for a closeout gate); see the outstanding-findings table.
- [x] **03-3-02-inlineConstantRejections** (E, PASSING) — Reject an inline constant whose initializer is an ordinary runtime function call, part of a dependency cycle, a division by zero, or an arithmetic overflow of its typed integer, and one whose type the evaluator cannot fold (float/double, cause-specific `SEMANTIC_UNSUPPORTED_CONSTANT_TYPE`), while a valid constant in the same file is unaffected. Each failing constant reports its own cause-specific diagnostic (`SEMANTIC_CONSTANT_NOT_CONSTANT`, `SEMANTIC_CONSTANT_CYCLE`, `SEMANTIC_CONSTANT_DIVISION_BY_ZERO`, `SEMANTIC_CONSTANT_OVERFLOW`, `SEMANTIC_UNSUPPORTED_CONSTANT_TYPE`). A shift by a negative or 64-or-more amount reports `SEMANTIC_CONSTANT_SHIFT_OUT_OF_RANGE`. Merged from the former `03-3-02` (runtime call), `03-3-03` (cycle), `03-3-09` (division by zero), `03-3-10` (overflow) and `03-3-11` (unsupported type) goldens, which were separate only because one compile reported a single diagnostic (ticket 9d9c). History of the unsupported-type case: the constant evaluator previously accepted `inline float X = 3;` silently, misinterpreting the value as if the declared type were an integer of the same width -- confirmed via `constantValueFitsType`'s width-only range check, which does not distinguish float/double from same-width integers. The bootstrap rejects the runtime call, cycle and division but not the overflow, the out-of-range shift or the float constant.
- [ ] **03-3-03-unused** (available for reuse) — Formerly `03-3-03-inlineConstantFailure (inline constant cycles, with 03-3-10)`. Merged into `03-3-02-inlineConstantRejections`; this ID has no golden and can take a new one.
- [ ] **03-3-09-unused** (available for reuse) — Formerly `03-3-09-inlineDivisionByZero (Phase 08 SEM036 split)`. Merged into `03-3-02-inlineConstantRejections`; this ID has no golden and can take a new one.
- [ ] **03-3-11-unused** (available for reuse) — Formerly `03-3-11-unsupportedConstantTypeForm`. Merged into `03-3-02-inlineConstantRejections`; this ID has no golden and can take a new one.
- [ ] **03-3-10-unused** (available for reuse) — Formerly `03-3-10-inlineArithmeticOverflow (Phase 08 SEM037 split)`. Merged into `03-3-02-inlineConstantRejections`; this ID has no golden and can take a new one.
- [x] **03-3-04-enumValuesAndUnderlyingType** (O, PASSING) — Default uint and explicit integral underlying types preserve computed enum values: implicit numbering from zero and from an explicit value, a negative `sbyte` start, initializers using a sibling value and an inline constant, `ushort`/`sbyte`/`long`/`int` underlying types checked with `sizeof`, and qualified `Color.BLUE` access as an argument, initializer, assignment, comparison operand and return value. Output matches the bootstrap (ticket 5fd2).
- [ ] **03-3-05-targetTypedEnumLookup** (O) — Unqualified enum members bind from the expected enum type; explicit qualification disambiguates.
- [x] **03-3-06-enumNominalBoundary** (E, PASSING) — Equal underlying representation does not make distinct enum types implicitly interchangeable: an enum does not convert to or from another enum with the same underlying type, an integer (variable or literal), a wider integer or an enum with a different underlying type, in a declaration, assignment, argument, return or expression body, and a comparison across enum types or with an integer is rejected (new `SEMANTIC_INVALID_COMPARISON`, ticket 7e42; beta used to accept the comparisons). The same enum and explicit casts to and from the integer are accepted. Same lines as the bootstrap. Not covered: arithmetic on enums (the bootstrap types `color + 1` as the enum, which is not documented).
- [x] **03-3-07-valueNewtypeRoundTrip** (O, PASSING) — Explicit carrier conversion preserves a newtype value and its receiver method dispatch: `uint`, `long`, `nint`, `int*` and `void*` carriers round-trip through casts, methods read the value through `this`, and the value survives a copy, a call, a struct field and an array element, with `==` and `!=`. Output matches the bootstrap. Beta fixes (tickets 6ff7, 1a1b): carriers now match the bootstrap (integer, floating-point and character primitives, and pointers to any type including struct, class and interface; bool, string, array and struct carriers are rejected with `SEMANTIC_INVALID_UNDERLYING_TYPE`, which has no golden yet), a pointer carrier (`newtype Cell: int*`) was bound as its pointee type and `void*` failed analysis, `(long)5000000000` and `(Offset)5000000000` truncated the literal to `int` first, and `(int*)null` could not be lowered. Incomplete: a pointer-receiver function called on a newtype local (`id.bump()`) crashes in beta (ticket 0863).
- [x] **03-3-08-newtypeNominalBoundary** (E, PASSING) — Distinct newtypes do not become interchangeable merely because their carrier is identical: a newtype does not convert to or from another newtype with the same carrier, its carrier (variable or literal) or a wider carrier, in a declaration, assignment, argument, return or expression body, and comparisons across newtypes or with an integer are rejected (`SEMANTIC_INVALID_COMPARISON`). The same newtype and an explicit cast from the carrier are accepted. Same lines as the bootstrap. Incomplete: a cast between two distinct newtypes is rejected by the bootstrap but not by beta (ticket 9206); arithmetic on newtypes is accepted by the bootstrap and not covered. Newtype arithmetic, ordering, bitwise, shift, unary, `++` and compound assignment are rejected by beta (`SEMANTIC_INVALID_NEWTYPE_OPERATION`, owner ruling: only `==` and `!=` are defined) but accepted by the bootstrap (BUG-238), so they are not in the golden yet.

### 03-4. Lexical rejection additions

- [x] **03-4-01-malformedNumericLiteral** (E, PASSING) — Reject malformed hexadecimal spelling as a lexical error, not a numeric range error. Addition preserving ERR009.

## 04. Arrays, optionals, grouped values, and expanded storage — `04-storage/`

Sources: [S02] in full, especially Component Naming, Arrays, Fixed Arrays, Optionals, Grouped Params, struct(T), Expanded Returns, Generic Forms; [S03] — Prepared Result Boundary; [S10] — initialization. Text/view distinctions: [L04].

### 04-1. Core contracts

- [x] **04-1-01-arrayViewComponents** (O, PASSING) — elements and length describe the same backing storage; copying the view aliases elements without copying them. Addition preserving SEM023.
- [x] **04-1-02-arrayParameterTransport** (O, PASSING) — A passed array retains both components and modifications affect the intended backing array. Addition preserving RUN033,SEM023.
- [x] **04-1-03-arrayReturnTransport** (O, PASSING) — Returning a valid-lived view preserves pointer, length, and contents. Addition preserving RUN031. Also proves `result` is not a reserved parameter name: the first result component travels in the return slot, so a scalar-returning or array-returning function may take a parameter named `result`.
- [x] **04-1-04-arrayFieldTransport** (O, PASSING) — Store/reload a view through an aggregate field after the producing call returns.
- [ ] **04-1-05-arrayNamedComponents** (O) — Whole-value and documented visible component named arguments map to the correct source/ABI slots. Blocked on ticket e7b8: beta discards argument names, so reordered named arguments miscompile. The bootstrap exposes no component names (`items_length:` and `o_specified:` report 'No parameter named ... exists for this call'), so the golden is whole-value named arguments only; beta wrongly accepts the component names.
- [ ] **04-1-06-expandedArgumentDuplicate** (E) — Supplying a whole expanded parameter and one of its components does not bypass duplicate-slot checking.
- [x] **04-1-07-expandedDefaults** (O, PASSING) — Omitted/default array or optional arguments initialize every component consistently. Covers `= default` for an array and an optional, a `"hey"` text default, leading plus trailing defaults, an explicit `default` argument, and a method. Incomplete: an optional with a payload default (`int? o = 7`) is not covered because the bootstrap drops the specified component at omitted call sites (BUG-245). Beta now accepts string-literal defaults. Named arguments are not used (ticket e7b8).
- [x] **04-1-08-expandedNameCollision** (E, PASSING) — User names colliding with generated length/specified/context components identify the owning source binding. The active golden rejects an `int result_length` parameter on an array-returning function with `SEMANTIC_GENERATED_NAME_COLLISION` at the declaration. Only components that become parameters collide; the return-slot component does not.
- [x] **04-1-09-fixedStorageIsInline** (O, PASSING) — Local and field fixed arrays retain independent inline elements and known length. Verified for both local and field forms: `.length`, `.elements` pointer identity, indexed reads and writes (including through the `.elements` pointer, which is legal to index), element addresses (`&a[i]`, `&holder.items[i]`) that observe and modify the element in place, and independent storage between two locals and two struct instances. Ticket cd1e: a fixed-array local now takes its full byte size in Waystone (it was sized as a pointer, so indexing past the first two ints trapped), a fixed-array field is inline byte storage in the WIR struct, `holder.items[i]` indexes the field value (postfix chains that index after a member previously ignored the index), and a fixed-array field or element lowers to its address. Addition preserving SEM023.
- [x] **04-1-10-fixedArrayViewReceiver** (O, PASSING) — A fixed array supplies a compatible ordinary array receiver/view without becoming a legal fixed-array parameter. Addition preserving RUN026.
- [x] **04-1-11-fixedPointerDereference** (O, PASSING) — Dereferencing a fixed-array pointer permits indexing, slicing, and view conversion of the storage object. Covers a pointer to a local and to a struct field: indexed reads and writes, a slice that aliases the storage, `*p` as a view local and argument, `.length`, and a callee that mutates through the pointer. Ticket a0a3: beta dereferenced the pointer into a load of the bytes and trapped; a dereferenced fixed array now yields its storage address.
- [ ] **04-1-12-fixedPointerNotView** (E) — Those operations cannot implicitly treat an undereferenced fixed-array pointer as an array view.
- [ ] **04-1-13-fixedArrayInitializerRules** (E) — Reject unsupported fixed-array initialization and direct fixed-array parameter forms.
- [x] **04-1-14-optionalStateTransport** (O, PASSING) — Empty/present optionals preserve payload and specified bit across a call and return. Covers `default`, positional and named brace initializers, a plain payload returned or assigned as a present optional, `.specified`/`.value` reads, direct and `fn` calls and returns, copy and reassignment, and an unspecified optional that still carries its payload (ticket 2da5). `??` is not a supported Camp operator and must not be used. LOW011/RUN012 retired with no replacement: their optional facts were never actually observed (a dead local). Beta reads but does not assign `.specified`/`.value`; the language documents only reads.
- [x] **04-1-15-optionalExpandedPayload** (O, PASSING) — An optional whose payload needs inline storage preserves the complete payload. Uses a multi-field struct payload through returns, calls, `fn` values, locals, fields, copies and reassignment, with independence from the source struct, and a struct value returned directly from an optional-returning function. Extended for BETA-015 Phase 3 with array and delegate payloads through results, parameters, copies, reassignment and struct fields (an optional delegate is called directly). Ticket 4910: beta rejected struct payloads and aliased the source; a local optional now owns inline payload storage.
- [x] **04-1-16-optionalShapeConversion** (E, PASSING) — A cast cannot reinterpret only the payload while losing the specified bit: `(int)` of an `int?` and `(int[])` of an `int[]?` report `SEMANTIC_INVALID_OPTIONAL_CAST` at the cast, while `(long?)` of an `int?` stays valid. The bootstrap rejects the same two casts. Activated for BETA-015 Phase 3; the `(int?)` of an `int??` row was retired with nested optionals (BETA-016 Phase 4; 04-2-16 rejects the type).
- [ ] **04-1-17-groupedParamsTransport** (O) — A documented params/grouped value passes and returns its components in source order.
- [x] **04-1-18-materializedArrayAddress** (O, PASSING) — A `stackalloc void<int[]>` local is one object holding a whole array, and a `void<int[]>*` to it addresses that stored value rather than distributing over components. Covers reading `.length` and elements through the local and the pointer, dereferencing to the array, a `const void<int[]>*` parameter, and replacing both components through the pointer while the source array is unchanged. Rewritten for BETA-015 (proposal 024) from the retired `struct(T)` form.
- [x] **04-1-19-materializedExpandedElement** (O, PASSING) — A `void<int?>[]` from `stackalloc void<int?>[4]` keeps adjacent elements distinct, each with its own payload and specified bit. Covers element writes (including `default`), `.specified`/`.value` reads, element addresses as `void<int?>*`, writes through one element's pointer, and a slice aliasing the elements it covers. Rewritten for BETA-015 (proposal 024) from the retired `struct(T)` form.
- [x] **04-1-20-expandedGenericStorage** (O, PASSING) — Substituting an expandable type for erased T makes T* and T[] address whole `void<A>` storage objects: exchanging and filling through `T*` moves the payload and specified bit or elements and length together, and indexing a `void<int?>[]` through `T[]` reads each whole element. Activated for BETA-015 Phase 4 (erased results and references).
- [ ] **04-1-21-expandedCarrierSpec** (O) — A target spec on an array decorates its carrier components, unlike a spec on pointer elements.
- [ ] **04-1-22-arrayElementConversionNoTunnel** (E) — A permitted pointer-domain value conversion does not rewrite the element type of an array.
- [x] **04-1-23-terminatedVsCountedText** (O, PASSING) — A counted view includes an embedded zero and suffix while a primitive string view ends at the terminator. Addition preserving SEM034.
- [ ] **04-1-24-arrayLiteralStorageLifetime** (E) — An array literal/view cannot escape the lifetime of its backing storage.
- [ ] **04-1-25-allocatedArrayInitialization** (O) — Explicit initialized allocation produces the required elements; do not read unspecified uninitialized bytes.
- [ ] **04-1-26-expandedReturnLifetime** (E) — Returning an expanded value checks the logical value's lifetime, not merely its scalar components.
- [x] **04-1-27-distributiveComponentAddress** (O, PASSING) — A pointer to an ordinary array or optional addresses every component and rebuilds, reads and replaces the logical value. Covers `&` of locals and struct fields, dereference as a view or optional (`.length`, indexing through a local and directly as `(*p)[i]` including a compound write, `.specified`/`.value`), writes through the pointer that replace both components, parameters of pointer-to-array and pointer-to-optional type (including `const` pointees and a second pointer level), `default` stored through an optional pointer, out-parameter addresses, `&*p`, static array/optional storage, and deeper single-layer pointers (`int?**`, `int[]?*`, `int[]?**`) through a returned pointer and a callable. The nested-optional pointer rows (`int??*`) were retired with nested optionals (BETA-016 Phase 4).
- [x] **04-1-28-erasedOpaquePointer** (O, PASSING) — A `void<Point>*` reads and writes the members of the `Point` it addresses (including through a `const void<Point>*` parameter); `void<P>*` and `P*`, and `void<P>[]` and `P[]`, convert both ways for a non-expandable `P` and share storage; a `void*` is recovered as `void<V>*` or `const void<V>*` only with an explicit cast. Also verifies that `typenameof` of `void<V>` names `V` (`Int`, `IntArray`, `Point`) and that an erased extension receiver is an ordinary function. Addition for BETA-015 Phase 2 (opaque annotated pointers), expanded in Phase 6 and BETA-016 Phase 6.
- [x] **04-1-29-optionalMembers** (O, PASSING) — An optional keeps one specified bit reached through `.specified` and `.value`, including an absent optional that still holds a payload (`{ 7, false }`); an `int[]?` is read through `.length`, `.elements`, indexing, slicing and `.value`, and an optional delegate is called directly and through `.value`. Addition for BETA-015 Phase 3, renamed from nestedOptionalMembers for BETA-016 Phase 4 (the nested layers `int??`, `int???`, `int[]??` were retired). Not covered: `.call`/`.context` of an optional delegate, which beta does not yet expose on any delegate.
- [x] **04-1-30-optionalTransport** (O, PASSING) — Optionals and optionals of arrays and delegates keep payload and bit through results (absent, absent with a payload, present), parameters, struct fields filled in another frame, copies, reassignment, distributive pointers (`int?*`, `int[]?*`) that read and replace the whole value, and callable values typed `fn int(int?)` and `fn int(int[]?)`. Addition for BETA-015 Phase 3, renamed from nestedOptionalTransport for BETA-016 Phase 4 (the nested layers were retired). Incomplete: calling an optional delegate field directly (`box.action(21)`) is accepted by the bootstrap but not lowered by beta, so the golden copies the field to a local first.
- [x] **04-1-31-integerCarrierStorage** (O, PASSING) — Each of the nine integer carriers `byte<V>` … `nint<V>` stores its operand at the carrier's own width and reads back as `V`: sizes, locals, fields (one per carrier over enum, newtype, integer and pointer operands), parameters and results, a pointer target, a read-only pointer target (`const long<Color>*`, bootstrap fix for BUG-293), an array element, `auto` inference at the top and behind `*` and `[]`, an explicit cast to the carrier, comparison, and a carrier used as a generic argument (`exchange<long<Color>>`, `pick<long<Color>>`). Addition for BETA-016 Phase 1 (carrier types and layout); no existing golden covers an integer carrier, so this is not a coherent expansion of one. Not covered: unqualified enum members through a carrier (`long<Color> c = RED;`), which waits on target-typed enum lookup (03-3-05).
- [x] **04-1-32-writtenErasedResult** (O, PASSING) — A written `void<V>` result returns its `V` through caller-provided storage: scalar, struct (including `default` and a method), array, optional (an unspecified value keeps its payload) and delegate payloads, an authored parameter before the result and a `sizeof` slot after it, a forwarded `return seven();`, and `fn void<V>()` values called through the same storage. A call reads as `V` directly and through `auto`. Addition for BETA-016 Phase 2; no existing golden covered a written erased result. Not covered: a `void sevenOut(out int)` filling `fn void<int>()` (removed in Phase 3).
- [x] **04-1-33-erasedPointerExpansion** (O, PASSING) — A `void<V>*` of an optional or array `V` expands implicitly into the distributive `V*`: one pointer per component, all addressing the one storage object. Covers a call argument, a local initializer, an assignment, a field assignment and read, aliasing in both directions (a write through the components is visible in the storage), a const component pointer, a single evaluation of the source pointer (`pick(&slot)` runs once) and a returned pointer carried through a local and returned directly, a brace initializer of a distributive pointer field from `&slot`, and a `const void<V>*` source expanding to the const component pointer (the bootstrap fixes for BUG-290..292 landed). Addition for BETA-016 Phase 5; no existing golden covered the expansion.
- [x] **04-1-34-erasedStorageWrites** (O, PASSING) — An explicit erased cast is a storage write: it initializes a stackalloc void<V> local, is assigned to one, and is passed to an in void<V> parameter, and a plain V converts the same way. Storage declared in a loop is allocated once, so every iteration sees the same address, while its initializer runs on each iteration and the declared value is rewritten. Addition for BETA-016 Phase 5.
- [x] **04-1-35-integerCarrierEncoding** (O, PASSING) — An integer carrier encodes every value of its operand in all of the carrier and decodes it back: signed payloads sign-extend, unsigned, bool and char payloads zero-extend, float and double payloads keep their exact bits with zero fill, a default is the complete zero carrier, a same-carrier copy keeps initialized unused bits while a conversion re-encodes, and `==` and `!=` compare every carrier bit (`+0` differs from `-0`, NaN patterns compare by bit pattern). The same transport holds through represented generic parameters (value, result, pointer, `in`, `out`, `default`, equality), a constructed class field (`EncBox<float>`), data pointers, strings, interface pointers and a newtype of a pointer through `nint`, and `sizeof(T)` is the size of the carrier. Addition for BETA-017 Phase 2, flagged for owner review; output equals the bootstrap. Incomplete: a negative 64-bit literal and a comparison of a 64-bit value with a wide hexadecimal literal are truncated by beta and are not covered; operators applied directly to a concrete integer-payload carrier are not covered (handoff decision 8).

### 04-2. Representation validity additions

- [x] **04-2-01-recursiveValueLayout** (E, PASSING) — Accept pointer recursion while rejecting recursive inline value layout. Addition preserving SEM058.
- [x] **04-2-02-materializedParameterRejected** (E, PASSING) — Reject a `void<V>` written as a by-value parameter type (`SEMANTIC_ERASED_BY_VALUE` at the parameter). Addition preserving SEM056; rewritten for BETA-015 (proposal 024) from the retired `struct(T)` form.
- [x] **04-2-03-aggregateFieldMutation** (O, PASSING) — Independent aggregate fields preserve assigned values through subsequent reads and local aliases. Addition preserving LOW033,SEM066. Ticket 786c: a struct value stored into a struct-typed field (from a local, a call result and a brace initializer; directly, through a struct pointer and into a class object) is copied, not aliased, and leaves the neighbouring field alone; reading the field into a local, an argument and a return value copies only that field.
- [x] **04-2-04-constPointerFieldRead** (O, PASSING) — Fields, a getter-named method and scalars are readable through a pointer to const: struct and class receivers, `const int*`, `const long*` (indexed) and `const bool*` parameters, a `const int*` local, a `const int*` result read through a local, and `int* const*` and `const int* const*` parameters (postfix `const` as in C). Tickets 1a2e and 84d9; writes through the same pointer are rejected by 06-1-11. Output matches the bootstrap in full since BUG-208 and BUG-209 were fixed, including `*view(&number)` dereferenced directly. Ticket 4c5c: struct and class fields read through a top-level const pointer (`Pair* const`, `const Pair* const`, `Counter* const`, and a dereferenced `Pair* const*` and `Counter* const*`) as parameters and locals, getter-named methods called through `const T* const`, and a field written through `Pair* const`; the bootstrap prints the same lines (BUG-210 fixed). Methods called through `Pair* const` (parameter and local), `Counter* const` (local) and a dereferenced `Pair* const*` and `Counter* const*` are covered since BUG-216 was fixed in the bootstrap.
- [x] **04-2-05-optionalInitializerRejected** (E, PASSING) — An optional brace initializer that omits a component (`{ 5 }`), gives too many (`{ 5, true, 1 }`), or names a member other than `.value` and `.specified` reports `SEMANTIC_INVALID_OPTIONAL_INITIALIZER` at the offending initializer, item, or designator (ticket 2da5). The bootstrap rejects the same three initializers.
- [x] **04-2-06-erasedSpellingRejected** (E, PASSING) — The retired `struct(V)` spelling (`SEMANTIC_STRUCT_TYPE_REPLACED`) and a `void<V>` whose `V` is `void` or another erased type (`SEMANTIC_INVALID_ERASED_ARGUMENT`) are rejected at the written type. Addition for BETA-015 Phase 2 (type rejection families).
- [x] **04-2-07-erasedPlacementRejected** (E, PASSING) — A `void<V>` stored by value as a field, a by-value generic argument or a callable-type parameter (`SEMANTIC_ERASED_BY_VALUE`), are rejected at the offending type; a written `void<V>` result of a declaration or callable type is accepted (proposal 025 §3). Addition for BETA-015 Phase 2 (type rejection families); revised for BETA-016 Phase 2, where the bare-result rejection became positive transport coverage in 04-1-32.
- [x] **04-2-08-erasedLocalRejected** (E, PASSING) — A `void<V>` as an ordinary local or a fixed-array element is rejected (`SEMANTIC_ERASED_BY_VALUE`), a `void<V>?` local reports `SEMANTIC_INVALID_OPTIONAL_PAYLOAD`, and `struct(V)` on a `stackalloc` local is rejected. Addition for BETA-015 Phase 2 (type rejection families); the optional row changed code for BETA-016 Phase 4.
- [x] **04-2-09-erasedPointerConversionRejected** (E, PASSING) — No implicit conversion from a distributive pointer to an expandable value (`&nullable`, `int[]*`) into erased storage, from a pointer of another family into a `void<V>*`, from `const void<V>*` to `void<V>*`, or from a `const void<V>*` of an expandable `V` to a mutable distributive pointer (the forward expansion of a mutable `void<V>*` is positive coverage in 04-1-33). Addition for BETA-015 Phase 2 (type rejection families, opaque annotated pointers); const-dropping row added in BETA-016 Phase 5.
- [x] **04-2-10-erasedOverloadSelectorRejected** (E, PASSING) — A `void<V>` or integer carrier overload selector, also behind a pointer or array, is rejected (`SEMANTIC_ERASED_OVERLOAD_SELECTOR`) because its annotation contributes no symbol type fragment. Addition for BETA-015 Phase 2 (names and collisions), extended in BETA-016 Phase 6.
- [x] **04-2-11-expandableArrayElementRejected** (E, PASSING) — An array or fixed-size array element cannot be expandable: `fixed int?[4]`, `int?[]`, `delegate int(int)[]`, `int[]*[]` and `char[][]` report `SEMANTIC_EXPANDABLE_ARRAY_ELEMENT` at the written array type. The bootstrap rejects the same types at the same positions. Addition for BETA-015 Phase 3 (type rejection families).
- [x] **04-2-12-noncopyableOptionalPayloadRejected** (E, PASSING) — An optional payload must be copyable: a fixed struct, a direct class type and a fixed-size array report `SEMANTIC_NONCOPYABLE_OPTIONAL_PAYLOAD` at the written optional type, while pointers to each remain valid payloads. The bootstrap rejects the same three. Addition for BETA-015 Phase 3 (type rejection families).
- [x] **04-2-13-optionalComponentNameCollision** (E, PASSING) — The ABI component names of an optional follow its member path (proposal 025 §1) and are reserved: a parameter `b_specified` beside `int? b` reports `SEMANTIC_GENERATED_NAME_COLLISION`. Like 04-1-08, beta reports at the declaration that owns the components, where the bootstrap names the colliding parameter. Addition for BETA-015 Phase 3 (names and collisions), renamed from nestedComponentNameCollision for BETA-016 Phase 4 (the nested path was retired). Incomplete: the bootstrap reports every collision (`a_length`, `a_specified` of an `int[]?`), while beta reports the first of a compilation.
- [x] **04-2-14-integerCarrierOperandRejected** (E, PASSING) — Rejects an integer carrier whose operand is wider than the carrier (a `float` in a `short`, a `double` in an `int`), is a data pointer or string in a carrier other than `nint` and `nuint`, is not an integer, bool, char, float, double, enum, newtype or (for nint and nuint) pointer, or is void, erased, expandable or another carrier. Addition for BETA-016 Phase 1; revised for BETA-017 Phase 2, where `nint<float>` became valid (float, double, bool, char and pointer payloads are now eligible) and the row now rejects `short<float>`, `int<double>`, `long<byte*>` and `int<string>`. The diagnostic lines and columns match the bootstrap.
- [x] **04-2-15-integerCarrierLiteralRejected** (E, PASSING) — A literal stored into a carrier is checked against the carried type: an out-of-range integer or a value that is not a member of the enum is rejected, and the in-range values are accepted. Addition for BETA-016 Phase 1; no existing golden covers carrier literals.
- [x] **04-2-16-optionalPayloadKindRejected** (E, PASSING) — An optional whose payload is an optional (`int??`, `int[]??`), a type parameter (`T?`), a `void<V>` (`void<V>?`, `in void<V>?`, `out void<V>?`) or an integer carrier (`long<Color>?`) reports `SEMANTIC_INVALID_OPTIONAL_PAYLOAD` at the written optional type, while an array, delegate and pointer payload stay valid. Addition for BETA-016 Phase 4 (single-layer optionals); the families were not covered by an existing golden.
- [x] **04-2-17-stackallocLocalRejected** (E, PASSING) — A stackalloc local is storage of unspecified size, so it is valid only for an erased type parameter or a void<V>. A type of specified size (a scalar, a struct, an integer carrier or a representation type parameter) is declared as an ordinary local, void<T> of a void-represented type parameter forwards the parameter and so is a valid stackalloc local, and auto never infers new storage from an erased cast. Addition for BETA-016 Phase 5.
- [x] **04-2-18-annotatedReceiverRejected** (E, PASSING) — A `void<V>`, a `long<Color>` or a pointer or array of either as a receiver reports `SEMANTIC_ERASED_RECEIVER` at the receiver parameter; an ordinary `int` receiver stays valid. Addition for BETA-016 Phase 6.
- [x] **04-2-19-integerCarrierOperationsRejected** (E, PASSING) — Rejects the operations an integer carrier does not define: ordering, compound assignment and update on a type parameter represented by an integer; compound assignment and update on a carrier of floating-point or pointer bits; `==` between carriers of different representations or carried types and between unrelated parameters; and a pointer or `out` argument that is not exactly the parameter's carrier (`SEMANTIC_INVALID_CARRIER_OPERATION`, `SEMANTIC_INVALID_CARRIER_EQUALITY`, `SEMANTIC_INVALID_CARRIER_STORAGE`). Equality of the same carrier and of a carrier against an ordinary value is accepted. Addition for BETA-017 Phase 2, flagged for owner review; the eleven diagnostic lines and columns match the bootstrap. Incomplete: operators applied directly to a concrete integer-payload carrier are not covered (handoff decision 8).

## 05. Calls, named arguments, defaults, output slots, and discards — `05-calls/`

Sources: [S02] — Source/ABI Surface, Thrown Slots, Expanded Returns; [S07] — Anonymous Parameter Names, Defaults and Source Capture, Thunks; [S14] — Source Capture, Omitted out, Intentional Discard, Aggregate Arguments. Call syntax overview: [L06], [L18].

### 05-1. Ordinary argument binding

- [ ] **05-1-01-namedArgumentReordering** (O) — Reordered named arguments reach the declared slots while written expressions evaluate in source order.
- [ ] **05-1-02-mixedArgumentBinding** (O) — Positional plus named arguments bind once and omitted defaults fill only unprovided slots.
- [ ] **05-1-03-unknownNamedArgument** (E) — An unknown argument name is rejected at the name.
- [ ] **05-1-04-duplicateNamedArgument** (E) — Repetition and positional-plus-named duplication of one slot are rejected.
- [x] **05-1-05-missingRequiredArgument** (E, PASSING) — A missing required ordinary argument is diagnosed without invented storage/defaults. Ticket f01d: reports `SEMANTIC_NO_APPLICABLE_CALL` at the called name (previously generic `SEMANTIC_INVALID`). Beta reports an inapplicable call only when no declaration of the name can accept the argument count, or a struct, class or class-pointer argument is certainly the wrong kind; an argument that overload resolution rejects but a literal adaptation or callable conversion could repair is still resolved by the executable binder.
- [ ] **05-1-06-functionAnonymousArgNames** (O) — Unnamed fn parameters use arg0-based indices even when other parameters have explicit names.
- [ ] **05-1-07-delegateAnonymousArgNames** (O) — Context-bearing callable parameters start at arg1; hidden context is not a source argument.
- [ ] **05-1-08-callableAssignedNameCollision** (E) — Compiler-assigned argX/context names collide deterministically with explicit names/components rather than being renamed.
- [ ] **05-1-09-hiddenContextArgumentRejected** (E) — A delegate caller cannot supply the compiler-owned context slot by name.
- [ ] **05-1-10-defaultUsesStaticSurface** (O, PARTIAL) — Calling the same implementation through concrete, interface, and callable-newtype surfaces uses each surface's own defaults. Covers concrete and interface surfaces for a struct implementer and a class implementer, plus a virtual class method whose statically selected base surface supplies the default (ticket ec1a: the reported class-method default crash no longer reproduces). GAP: callable-newtype ascription (`fn(...) : Name` on a function declaration) fails semantic analysis outright, so the newtype surface is untested. Addition preserving SEM064.
- [ ] **05-1-11-defaultThunkForwarding** (O) — A callable adapter preserves ordinary defaults plus out/thrown/within slots and generic substitutions.
- [x] **05-1-12-aggregateInArgument** (O, PASSING) — An aggregate initializer passed to in T materializes valid temporary storage. Ticket bc8d: a designated and a positional brace initializer each supply an `in Box` argument and a by-value `Box` argument; an omitted field reads as zero in the callee. Beta builds the struct in a hidden local (`SemanticExecutableValueKind.AGGREGATE`) and the bootstrap prints the same four lines.
- [x] **05-1-13-aggregateConstPointerArgument** (O, PASSING) — A const T* argument receives a temporary containing the initialized fields. Ticket bc8d: a designated and a positional brace initializer passed to a `const Box*` parameter give the callee a pointer to the hidden local holding the fields; the same parameter still takes `&kept` of an ordinary local.
- [x] **05-1-14-aggregateMutablePointerRejected** (E, PASSING) — An aggregate initializer cannot satisfy a mutable T* parameter. Ticket bc8d: `fill({ 1, 2 })` for a `Box*` parameter reports `SEMANTIC_INVALID_AGGREGATE_POINTER` at the initializer; the bootstrap rejects the same call (`Aggregate initializer cannot be passed directly to mutable pointer parameter`). The same diagnostic covers a brace initializer used as a pointer in a declaration, assignment or return.
- [x] **05-1-15-inParameterForms** (O, PASSING) — `in` parameters of ordinary copyable, enum, array, pointer, const pointer and generic types receive the caller's value: `in int`, `in bool`, an enum, a struct, `int[]`, `int*`, `const int*`, `int**`, struct and class pointers, `any` and `copyable` T with `sizeof(T)`, a defaulted `in` parameter, and `in` on public and exported functions. Output matches the bootstrap (ticket f861). Pointer arguments are passed as `&x` directly (verified on a bootstrap with the BUG-204 fix). The enum and `in const int*` cases were added with tickets 5fd2 and 84d9. An `in` parameter alongside a separate scalar `out` parameter and a direct `**value` read are covered (tickets 4e80, 38f7).

### 05-2. Source-capture defaults

- [ ] **05-2-01-callerFileAndLine** (O) — A call captures its mapped source file and one-based source-statement line.
- [ ] **05-2-02-callerFunctionNames** (O) — Function/qualified names preserve namespace, owner, and concrete overload identity.
- [ ] **05-2-03-callerLifecycleNames** (O) — Constructor/destructor bodies report create/destroy, not lowered helper names.
- [ ] **05-2-04-callerPropertyName** (O) — Recognized getter/setter bodies supply the property name without accessor prefix.
- [ ] **05-2-05-callerPropertyOutsideAccessor** (E) — Omitting that default outside a recognized accessor fails; explicit ordinary arguments remain legal.
- [ ] **05-2-06-sourceOfArgumentText** (O) — Captured caller text removes comments and normalizes whitespace without changing literals or merging tokens.
- [ ] **05-2-07-sourceOfOmittedArgument** (O) — Capturing another omitted/defaulted argument yields the empty string.
- [ ] **05-2-08-captureBeforeRewriting** (O) — Capture of a range/property/expanded argument uses written source, not lowered temporaries or component names.
- [ ] **05-2-09-captureThroughBoundCallable** (O) — A bound delegate/newtype invocation captures its invocation site without a hidden-context index shift.
- [ ] **05-2-10-captureThroughInterface** (O) — Interface dispatch receives already-inserted caller defaults; the thunk does not recapture its own location.
- [ ] **05-2-11-captureInConsumer** (P/O) — Imported API defaults remain deferred until the downstream call.
- [ ] **05-2-12-invalidCaptureIntrinsic** (E) — Reject invalid selectors, wrong arity, arbitrary sourceof expressions, and missing parameter anchors.
- [ ] **05-2-13-callerNameOutsideDefaults** (O) — The contextual name caller follows ordinary lookup outside the intrinsic default-expression shape.

### 05-3. out and discard

- [x] **05-3-01-explicitOutStorage** (O, PASSING) — Calls write caller-provided out storage with the declared converted value: an array slot, and scalar slots read after the call and later in the same expression, forwarded through another `out` parameter, written by compound assignment and increment, read back in the callee, reached through `out *pointer`, and written through virtual and interface dispatch (ticket 4e80). Output matches the bootstrap, including the virtual and interface cases since its BUG-205 and BUG-206 fixes. Not covered: a conversion to the declared type, and `out` to a field or element (beta reports it as unsupported). Addition preserving RUN033.
- [ ] **05-3-02-outDeclarationBinding** (O) — Omitted trailing out slots synthesize storage for an immediate declaration result.
- [ ] **05-3-03-outDeconstructionBinding** (O) — Deconstruction binds multiple results in declared order.
- [ ] **05-3-04-outImmediateComponent** (O) — Supported immediate member/component selection reads the corresponding synthesized result.
- [ ] **05-3-05-outResultNotTuple** (E) — Unsupported storage/passing of omitted-out results is rejected instead of creating a general tuple type.
- [ ] **05-3-06-outBindingAmbiguity** (E) — Ambiguous overload/generic inference does not guess a result shape.
- [ ] **05-3-07-outProducedConstLifetime** (E) — An explicit/omitted result cannot lose substituted constness or lifetime requirements.
- [ ] **05-3-08-discardExpressionSideEffect** (O) — Assigning an expression to _ still evaluates the expression exactly once.
- [ ] **05-3-09-discardOutIsolation** (O) — Multiple out discards use independent storage and do not alias a retained result.
- [ ] **05-3-10-discardCatchAndDeconstruction** (O) — Ignored error/result slots do not overwrite the non-discarded slots.
- [ ] **05-3-11-discardReadRejected** (E) — Reading _ or declaring it as an ordinary reusable local is rejected.
- [ ] **05-3-12-discardStillTypeChecks** (E) — A discard does not suppress an invalid call/slot type.

## 06. Overloads, receivers, extensions, and receiver-relative types — `06-extensions/`

Sources: [S04] — Overload Selector Shape; [S06] — Receiver-Relative Types, Static Members; [S07] — Method References; [S11] — Symbol Names; [S14] — Accessors/Overload Selection. Source selector forms: [L06].

### 06-1. Core contracts

- [x] **06-1-01-overloadIndependentSelector** (O, PASSING) — A typed selector chooses distinguishable concrete entries independently of the desired result type. Addition preserving SEM042. The surrounding expression asks for `long` while the selector picks the `int` overload (no `bool`-to-`int` cast, which is not valid).
- [x] **06-1-02-lateOverloadSelector** (O, PASSING) — Stable leading key/index parameters do not move the selector's declared position. Addition preserving SEM050.
- [ ] **06-1-03-outOverloadSelector** (O) — A typed out selector chooses the proper declared overload entry.
- [ ] **06-1-04-untypedSelectorRejected** (E) — Null/default/aggregate values cannot choose a family without a cast or concrete callable name.
- [ ] **06-1-05-concreteOverloadName** (O) — Explicit concrete callable selection resolves otherwise target-typed selector values.
- [ ] **06-1-06-overloadFamilyShape** (E) — Reject selector count/name/position and pre-selector name/modifier/type/annotation mismatches.
- [ ] **06-1-07-overloadDefaultRejected** (E) — An overload selector cannot default or combine with prep.
- [ ] **06-1-08-ordinaryAndOverloadMismatch** (E) — Ordinary declarations cannot silently satisfy overload-family contracts.
- [x] **06-1-09-receiverValueAndPointer** (O, PASSING) — Receiver calls on documented value/pointer shapes reach the same intended member without changing storage identity. Covers the SEM011 class-pointer state and SEM042 receiver lookup; array-view receiver also retains its source state. An array-view receiver followed by several explicit arguments (`values.scaleAll(2, 1)`) is proven too (ticket 66a8).
- [ ] **06-1-10-getterImplicitConstThis** (O) — A getter-named method without explicit this is callable on a const receiver.
- [x] **06-1-11-constReceiverMutation** (E, PASSING) — An implicit/explicit const receiver cannot mutate receiver storage. The golden verifies (tickets 63c0, 1a2e) a `SEMANTIC_CONST_RECEIVER_MISMATCH` at the member name when a mutating ordinary method (implicit `this`) is called through a `const` pointer receiver, and a `SEMANTIC_INVALID_ASSIGNMENT_TARGET` when a field is assigned through it, while a getter-named method and a field read through the same receiver stay accepted. Not covered: escaped receivers and property setters or indexers through a const receiver.
- [x] **06-1-12-extensionReceiverFamilies** (O, PASSING) — Out-of-scope receiver methods bind on primitive, array, optional, and delegate receiver forms. Covers primitive (`string`) ordinary-argument/receiver/return/indirect-call conversion and the SEM045 optional/delegate calls; optional payload inspection remains independently deferred. Addition preserving LOW028,RUN028,SEM045,RUN020.
- [x] **06-1-13-genericExtensionInference** (O, PASSING) — Receiver type supplies generic inference before argument/result substitution, and an explicit constrained call reaches the same body. Addition preserving SEM043,RUN021.
- [x] **06-1-14-extensionNamespaceLookup** (P/O, PASSING) — Extension visibility follows an imported declaring namespace across two same-stem source files. Addition preserving SEM048.
- [ ] **06-1-15-extensionCollision** (E) — Receiver-based symbol naming obeys ordinary collision rules; no alternative name is silently invented.
- [x] **06-1-16-staticExtensionCall** (O, PASSING) — Out-of-scope static owner access calls without an implicit receiver. Covers class, struct, newtype and primitive owners; addition preserving SEM028,SEM047,RUN020.
- [x] **06-1-17-extensionNamedProperty** (O, PASSING) — Named getter/setter extension access follows the selected method contract. The getter preserves RUN020; the extension setter on an ordinary array receiver (`values.Head = 9`, `alias.Tail = ...`) now lowers and writes through the shared receiver storage, observed through a second view (ticket 980c).
- [x] **06-1-18-staticExtensionProperty** (O, PASSING) — Static named accessor use preserves static-call semantics. Addition preserving SEM028.
- [ ] **06-1-19-fluentThisReturn** (O) — this-returning calls preserve the static derived receiver's shape through a fluent chain.
- [ ] **06-1-20-thisReturnSourceProof** (E) — A local alias of this does not meet the documented syntactic receiver-preserving return rule.
- [ ] **06-1-21-thisReturnPlacement** (E) — Reject composed this types and receiverless/static/interface/callable-newtype result uses.
- [ ] **06-1-22-boundThisReturnReference** (O) — A bound method reference resolves its result from the actual receiver; an unbound surface retains the effective ABI receiver type.
- [ ] **06-1-23-classTypeInstanceRebinding** (O) — classtype parameters/results rebind to the statically known instance receiver class.
- [ ] **06-1-24-classTypeStaticRebinding** (O) — A static call through a derived type rebinds classtype to that named owner.
- [ ] **06-1-25-sealedClassTypeExactness** (O) — In a sealed class classtype denotes exactly the enclosing class.
- [ ] **06-1-26-classTypeStorageRejected** (E) — Reject classtype fields/globals/aliases and non-class declaration positions.
- [ ] **06-1-27-classTypeVirtualInputsRejected** (E) — Virtual signatures permit classtype only in direct result/out positions, not inputs or nested callable shapes.
- [ ] **06-1-28-classTypeWidening** (O) — A classtype value widens to the enclosing class; source this is the documented safe producer.
- [ ] **06-1-29-classTypeNarrowingRejected** (E) — Arbitrary enclosing-class values do not implicitly become classtype.
- [ ] **06-1-30-classTypeNameDefault** (O, held pending ticket 526b's call-site subclass selection; the method-call-argument typenameof crash it was first held for no longer reproduces, see 13-1-35) — typenameof(classtype) in a supported default passes the statically selected call-owner name.

### 06-2. Extension declaration validity

- [x] **06-2-01-extensionDeclarationPlacement** (E, PASSING) — One source reports both an invalid out-of-scope instance field and a fixed-array receiver parameter with distinct messages and precise owner/type spans. Addition preserving SYM002,SEM041.

## 07. Named properties, index-aware calls, and ranges — `07-properties/`

Sources: [S14] — Property Accessor Binding, Property Assignment, Index-Aware/Range-Aware Parameters; [S04] — Parameter Equality and Selector Shape.

### 07-1. Core contracts

- [ ] **07-1-01-namedPropertyReadWrite** (O) — Getter/setter sugar has the same observable behavior as explicit method calls.
- [ ] **07-1-02-fieldPrecedesAccessor** (O) — A real selected field/member is not replaced by an accessor rewrite.
- [x] **07-1-03-indexedNamedProperty** (O, PASSING) — Leading index arguments and final ordinary setter value retain their source roles. Addition preserving SEM012.
- [ ] **07-1-04-expandedSetterValue** (O) — An array/delegate assigned value remains one source value despite trailing ABI components.
- [ ] **07-1-05-setterExpressionResult** (O) — Expression-form assignment returns the assigned value after invoking the setter.
- [x] **07-1-06-setterEvaluationOnce** (O, PASSING) — Receiver, indexes, and value side effects each occur once in written order. Proved with a plain-variable receiver and with a call-expression receiver (`pick(box).Item[index()] = supply()`, order 1 2 3), with getter-skip (ticket e471).
- [x] **07-1-07-setterLateSelector** (O, PASSING) — Indexed/range arguments are expanded before a late value selector is matched. Addition preserving SEM049.
- [ ] **07-1-08-setterConcreteOverload** (O) — Concrete accessor names accept target-typed values that cannot select a family.
- [x] **07-1-09-invalidAccessorShape** (E, PASSING) — A void getter or incompatible setter fails the source accessor contract. Addition preserving SEM052.
- [ ] **07-1-10-accessorContractForwarding** (O) — A named accessor forwards relevant within/out/thrown slots through the normal callable rules.
- [x] **07-1-11-indexFromEnd** (O, PASSING) — @index lowers ^n using the receiver length and passes the resulting index. Addition preserving RUN025,RUN029.
- [ ] **07-1-12-indexLengthSources** (O, PARTIAL) — Fixed length, length field, and getLength method each supply the documented length surface. The length field and getLength method surfaces are proved, and the fixed length of a local fixed array, a fixed-array field and a fixed array viewed as `int[]` now supplies from-end indexing (ticket a428). An `@index`-annotated fixed-array receiver variant is not exercised, so the entry stays partial.
- [ ] **07-1-13-indexMissingLength** (E) — From-end use without accessible length is diagnosed at the source syntax.
- [x] **07-1-14-indexAnnotationType** (E, PASSING) — @index is rejected on a non-integral parameter. Addition preserving SEM054.
- [x] **07-1-15-rangeOmittedBounds** (O, PASSING) — Missing start/end and ^ endpoints produce the intended start/count. Addition preserving LOW027,RUN026.
- [x] **07-1-16-rangeClamping** (O, PASSING) — Boundaries clamp to [0,length] before count computation. Addition preserving LOW027,RUN025,RUN029.
- [x] **07-1-17-reversedRangeIsEmpty** (O, PASSING) — End-before-start produces zero count instead of unsigned wraparound. Addition preserving RUN025.
- [ ] **07-1-18-rangePairIsNotBoundary** (O) — Direct index,count arguments remain distinct from boundary-range syntax.
- [x] **07-1-19-rangeDefaultCount** (O, PASSING) — The paired count's from-end default is applied relative to the same receiver length. Addition preserving SEM033. Also proves (ticket 38ab) that omitting the count on an ordinary call (`slice(2)`, `slice()`, a `^1` default) applies the from-end default against the receiver length, equal to the open-ended range.
- [ ] **07-1-20-rangeDeclarationRejected** (E) — Reject missing/non-integral count partners and unsupported from-end defaults.
- [ ] **07-1-21-rangeArgumentRejected** (E) — Range syntax cannot target an ordinary unannotated parameter.
- [ ] **07-1-22-genericRangeNeedsStride** (E) — @range/@index do not supply sizeof(T) for erased element addressing.
- [x] **07-1-23-setterOnlyProperty** (O, PASSING) — A setter with no same-name getter is a valid property surface: plain, indexed, and extension-form assignment each call the setter. Added for ticket 4bf1; previously a getter had to be added to bind the setter.

## 08. Prepared results — `08-prep/`

Sources: [S14] — all Caller-Prepared Array Results subsections; [S03] — Prepared Result Conversion Boundary; [S04] — Overload/Prep Compatibility; [S06] — Generic Prepared Arrays; [S07] — Prep-Bearing Invocation; [S09] — Prepared Dispatch; [S12] — Prepared Result Emission.

### 08-1. Core contracts

- [x] **08-1-01-prepContextualGrammar** (C, PASSING) — prep is a modifier only with a complete following type/name; other uses remain ordinary identifiers.
- [x] **08-1-02-prepReturnSpelling** (O, PASSING) — Return-position prep and explicit prep parameter spelling expose equivalent buffer/length behavior. `prep T[] name(...)` desugars to a scalar length return plus a synthesized `prep T[] buffer = default` parameter placed before compiler-supplied slots; the golden compares both spellings for omitted-buffer and explicit `buffer: default` calls (ticket 96d7). Return-position prep on a non-array type keeps its earlier signature-only handling.
- [ ] **08-1-03-unused** (available for reuse) — Formerly `08-1-03-prepReturnBufferCollision (a parameter named `buffer` on a return-position prep declaration, `SEMANTIC_PREP_BUFFER_NAME_COLLISION`; the bootstrap rejects the same declaration and `08-1-29` uses the valid single-spelling form)`. Merged into `08-1-04-prepInvalidShape`; this ID has no golden and can take a new one.
- [ ] **08-1-04-prepInvalidShape** (E, PARTIAL) — Reject a prep buffer that is not a mutable array: a non-array return-position prep type or parameter reports `SEMANTIC_PREP_TYPE_NOT_ARRAY` and a const array return or parameter reports `SEMANTIC_PREP_ARRAY_NOT_MUTABLE` (ticket bd5b), and a return-position prep whose synthesized buffer collides with a parameter named `buffer` reports `SEMANTIC_PREP_BUFFER_NAME_COLLISION` (formerly `08-1-03`). Every failing declaration reports its own diagnostic. The bootstrap rejects each cause but reports only the name collision when they share a file. Not covered: non-copyable element slots and return/length-type mismatch.
- [ ] **08-1-05-prepDuplicateModifier** (E) — Reject duplicate prep slots and incompatible parameter modifiers.
- [ ] **08-1-06-prepFollowingRequiredSlot** (E) — A required ordinary/out parameter or selector cannot follow prep.
- [ ] **08-1-07-prepOnceRejected** (E) — A once signature cannot promise a potentially repeated prep invocation.
- [ ] **08-1-08-prepExplicitBuffer** (O) — Positional/named explicit buffers produce a full scalar call without implicit allocation.
- [x] **08-1-09-prepWrittenDefaultIsFull** (O, PASSING) — Written default supplies the prep slot; omission alone selects transformed mode. Addition preserving LOW012.
- [ ] **08-1-10-prepLaterNamedOption** (O) — Supplying a later option by name leaves prep omitted and produces the array result.
- [x] **08-1-11-prepDeclaredDefaultOmission** (O, PASSING) — Omission transforms even when the declared prep slot has an ordinary default. Addition preserving RUN013,RUN034.
- [ ] **08-1-12-prepAutoArrayType** (O) — auto receives the substituted mutable array and preserves elements/length.
- [ ] **08-1-13-prepTargetConversions** (O, PARTIAL) — Array-to-const-view/string/fixed target conversions occur after mode selection and preserve logical length/termination. The active golden proves the array-to-const-view part (ticket 8640): a mutable local, a parameter and a prep-transformed result each convert to a const view of the same element type and keep the logical length. The string and fixed target conversions remain uncovered. Ticket 6220: element reads through a const-element array view are covered for both a const-view local and a const-view parameter.
- [x] **08-1-14-prepCaptureOnce** (O, PASSING) — Receiver, selector, written arguments, and capability/allocator expressions are captured once for the protocol. Addition preserving LOW012.
- [ ] **08-1-15-prepShortAndZeroBuffers** (O) — A contract-correct fixture writes only the fitting prefix and reports required length for empty/short buffers.
- [x] **08-1-16-prepMeasureLength** (O, PASSING) — Immediate length yields the required size without asserting an optimizer-specific write-call count. Chaining `.length` directly onto the transformed call (`render(9).length`) now binds and lowers, alongside the bind-first form (ticket d942); a call-then-member chain with a second call (`f().g()`) keeps its prior path.
- [ ] **08-1-17-prepExplicitMeasureCall** (O) — Explicit buffer: default is one ordinary sizing invocation.
- [ ] **08-1-18-prepIndirectInvocation** (O, PARTIAL) — fn/delegate/newtype calls preserve the declared prep slot and transform at invocation. Ticket 6b59: callable types carry the prep slot, so omitting it through an `fn` value yields the prepared array (written arguments evaluated once), an explicit positional or `default` prep argument makes one length-returning call, `fn prep char[](int)` declares the same surface, and a bound method keeps its prep slot through a delegate (explicit call). PARTIAL: omitting the slot through a delegate (works in beta; bootstrap BUG-218), a plain function as a prep delegate (works in beta; bootstrap BUG-219), callable newtypes (beta does not bind callable newtype declarations yet) and a callee produced by a call (bootstrap BUG-220) are not covered; the slot is named in callable types because the bootstrap does not parse an unnamed prep slot (BUG-217).
- [ ] **08-1-19-prepDynamicDispatch** (O) — Interface/virtual sizing and writing use the same dynamic implementation and captured receiver.
- [ ] **08-1-20-prepNonPrepView** (O) — Calling through an ordinary-array view stays an ordinary call even when its implementation promises prep.
- [ ] **08-1-21-prepCompatibilityDirection** (E) — Ordinary array contract cannot implicitly satisfy prep; stronger prep-to-ordinary compatibility remains allowed.
- [ ] **08-1-22-prepOverloadBeforeTransform** (O) — Independent selector chooses the entry before result targets/prep omission are considered.
- [ ] **08-1-23-prepErrorForwarding** (O) — An explicit catch/propagated error slot remains effective across prepared invocation; no write follows sizing failure.
- [ ] **08-1-24-prepMissingOtherSlot** (E) — Transformation cannot invent a required non-prep argument or allocator.
- [ ] **08-1-25-prepAllocatedOwner** (O) — (new) uses the chosen allocator, exposes the full result, and frees it through the matching path.
- [ ] **08-1-26-prepOwnerLosingChain** (E) — Reject (new) on an appended member/index/slice/method chain or a non-transformed operand.
- [ ] **08-1-27-prepScopedEscape** (E) — A scoped prepared result cannot escape by return, retained field, conditional join, or loop-carried storage.
- [ ] **08-1-28-prepArithmeticOverflow** (R; DEFERRED) — Required length, element-size multiplication, and terminator addition fail before allocation/write.
- [x] **08-1-29-prepPropertyRejected** (E, PASSING) — A named property-like prep accessor requires explicit method-call syntax. Addition preserving SEM013.
- [ ] **08-1-30-prepImportedContract** (P/O) — A downstream consumer retains prep behavior through the serialized declaration without a synthetic overload.

## 09. Interpolated text — `09-interpolation/`

Sources: [S14] — every Interpolated Strings subsection; [S05] — Prepared/Expression Lifetimes; [S10] — stackalloc/allocation.

### 09-1. Core contracts

- [x] **09-1-01-interpolationLexicalBoundaries** (T, PASSING) — Adjacent dollar/quote, escapes, doubled braces, and balanced nested hole tokens preserve segment boundaries.
- [x] **09-1-02-interpolationMalformedHole** (E, PASSING) — Empty/trivia-only holes, unmatched braces, unterminated forms, and physical newlines are rejected.
- [ ] **09-1-03-interpolationNoFormatSuffix** (E) — C#-style format/alignment suffixes do not gain undocumented syntax.
- [ ] **09-1-04-constantTextInterpolation** (O) — Text/character/inline-string holes fold to literal-equivalent text and target behavior.
- [ ] **09-1-05-numericHoleNotConstantText** (E) — An inline text initializer cannot execute a runtime numeric/user formatter during constant evaluation.
- [ ] **09-1-06-runtimeInterpolationTargets** (O) — String has a terminator; counted text has required length; auto selects string.
- [ ] **09-1-07-fixedInterpolationPrefix** (O) — Fixed storage is zero-filled, truncates safely, and never writes a terminator beyond capacity.
- [ ] **09-1-08-interpolationTargetRejected** (E) — Unsupported result targets and formatter-delegate targets are rejected.
- [ ] **09-1-09-interpolationBareFormatter** (O) — A bare non-text value selects its unique eligible prepared toString.
- [ ] **09-1-10-interpolationExplicitFormatter** (O) — Explicit prepared calls with options or alternate names produce their chosen text.
- [ ] **09-1-11-interpolationDirectTextHole** (O) — Ordinary non-prep expressions returning supported text/characters are embedded directly.
- [ ] **09-1-12-ordinaryToStringNotImplicit** (E) — A non-prep toString is not silently selected for a bare non-text hole.
- [ ] **09-1-13-formatterLookupDispatch** (O) — Extension/inherited/interface/virtual formatter selection preserves ordinary dispatch.
- [ ] **09-1-14-formatterMissingOrAmbiguous** (E) — Missing and competing eligible formatters report the hole and candidates.
- [ ] **09-1-15-formatterShapeRejected** (E) — Wrong buffer/result/thrown/callable shape cannot participate in prepared formatting.
- [ ] **09-1-16-formatterReceiverRejected** (E) — Incompatible receiver constness/lifetime is diagnosed at the hole.
- [ ] **09-1-17-interpolationHoleOrder** (O) — Dynamic holes and explicit formatting arguments evaluate once, left to right.
- [ ] **09-1-18-interpolationHoleError** (O) — An error from an earlier hole prevents evaluation of later holes and result production.
- [ ] **09-1-19-formatterDirectDestination** (O) — Bare and explicit prepared holes write into the final destination; sentinel/allocator observations detect unnecessary owning intermediate storage where observable.
- [ ] **09-1-20-emptyFormatterContribution** (O) — A zero-length formatter contributes no content and does not corrupt adjacent segments.
- [ ] **09-1-21-allocatedInterpolation** (O) — new interpolation uses the selected allocator and matching deletion.
- [ ] **09-1-22-interpolationAllocationRejected** (E) — Reject missing explicit allocation context and new applied to a fixed target.
- [ ] **09-1-23-interpolationScopedEscape** (E) — Implicit scoped or explicit stackalloc interpolation cannot escape its storage lifetime.
- [ ] **09-1-24-interpolationOverflow** (R; DEFERRED) — Runtime size accumulation fails before allocation or writing; known unrepresentable totals belong in an E counterpart.
- [ ] **09-1-25-interpolationOverloadType** (O) — Interpolation selects according to its concrete result type, not a formatter callable shape.
- [ ] **09-1-26-textConcatenationRejected** (E) — Textual plus and plus-assignment are rejected while ordinary numeric addition remains valid.

### 09-2. Interpolation syntax

- [x] **09-2-01-interpolationSyntaxSegments** (C, PASSING) — Preserve literal segments and embedded expressions as distinct interpolation syntax children. Addition preserving SYN008.

## 10. Conversion categories and raw fences — `10-conversions/`

Sources: [S03] in full; [S12] — Conversion Policy Tables. Each entry tests the classifier's required source action, not merely whether some cast eventually compiles. Accepted unsafe/fenced examples use valid backing objects and compatible actual functions; never execute a deliberately invalid reinterpretation.

### 10-1. Categories and compound boundaries

- [x] **10-1-01-implicitConversion** (O, PASSING) — An ordinary permitted assignment/call conversion preserves the value without a cast.
- [x] **10-1-02-explicitConversionRequired** (E, PASSING) — A documented explicit-only conversion is rejected when the cast is omitted. Ticket 93c2: `long` to `int` narrowing without a cast reports `SEMANTIC_INVALID_CONVERSION` in a declaration, an assignment, a return, an expression body and an argument, and a representation generic `T: nint` needs a cast from `T` to `int` at a return and an argument and from `int` to `T` at a return; the errors in non-entry functions are reported (they were dropped). The bootstrap reports the same eight conversions. An expression body (`int narrowExpression(long wide) => wide;`) is checked against the result type like a return (beta used to skip it).
- [x] **10-1-03-explicitConversionAccepted** (O, PASSING) — The matching ordinary cast crosses that boundary correctly.
- [ ] **10-1-04-unsafeConversionRequired** (E) — A directly related protected-contract change cannot use only an ordinary cast.
- [ ] **10-1-05-unsafeConversionAccepted** (O) — Explicit unsafe syntax permits the documented related conversion on valid storage.
- [ ] **10-1-06-rawFenceRequired** (E) — An unrelated pointer-family conversion is rejected even with a direct unsafe cast where a fence is required.
- [ ] **10-1-07-rawFenceRecovery** (O) — Matching-depth raw erasure and recovery permit the documented reinterpretation.
- [ ] **10-1-08-reconstructionRequired** (E) — A whole-value cast cannot change a multi-component shape.
- [ ] **10-1-09-expandedReconstruction** (O) — Explicitly rebuilding the documented components preserves target and context/payload.
- [ ] **10-1-10-forbiddenTargetConversion** (E) — Neither unsafe syntax nor an inadequate raw fence bypasses a target-forbidden conversion.
- [x] **10-1-11-conversionNoTypeRewrite** (E, PASSING) — A direct carrier conversion does not tunnel through arrays, optionals, callable parameters, or constructed generic arguments, and an integer carrier does not convert to or from its carried type behind a pointer, array or generic argument. Activated for BETA-016 Phase 1; its callable-mismatch hints still describe the trailing-`out` rule and are re-blessed in Phase 3.
- [ ] **10-1-12-unnecessaryUnsafeWarning** (W) — An accepted ordinary explicit conversion retains the documented unnecessary-unsafe warning where applicable.
- [x] **10-1-13-integerCarrierConversionView** (O, PASSING) — A top-level carrier converts, selects overloads and receives methods as the `V` it carries (conversion view, proposal 025 §7), widens and narrows as `V`, and converts as its stored integer under an explicit cast, including a pointer cast to `long*`. Addition for BETA-016 Phase 1; no existing golden covers carriers in the conversion view.

### 10-2. Carrier-specific contracts

- [ ] **10-2-01-voidFenceKeepsDepth** (O) — A same-depth data pointer round trip through void preserves the intended address.
- [ ] **10-2-02-voidFenceKeepsQualifiers** (E) — A void fence does not implicitly remove const/volatile.
- [ ] **10-2-03-voidFenceDepthChange** (E) — Recovery to a different physical depth requires the documented unsafe step.
- [ ] **10-2-04-voidIsNotFunctionFence** (E) — A data pointer fence is not a portable function-pointer carrier.
- [ ] **10-2-05-fnFenceErasesSignature** (O) — fn* erases and recovers concrete signature/newtype/callspec facts; invoke only a correctly recovered actual signature.
- [ ] **10-2-06-rawFnNotCallable** (E) — fn* cannot be invoked until recovered to a concrete fn type.
- [ ] **10-2-07-fnFenceKeepsDomain** (E) — Signature erasure does not bypass target-defined function-pointer domain restrictions.
- [ ] **10-2-08-naturalPointerRoundTrip** (O) — Explicit nint/nuint erasure and recovery preserve data-pointer bits on the selected target.
- [ ] **10-2-09-naturalCarrierErasesQualifiers** (O) — Recovery uses written qualifiers/lifetime after scalar erasure without an extra unsafe marker solely for them.
- [ ] **10-2-10-functionNaturalCarrierRejected** (E) — Function pointers do not gain portable nint/nuint conversion.
- [ ] **10-2-11-untypedScalarRecovery** (O) — Representable scalar/data/function carriers recover explicitly from untyped.
- [ ] **10-2-12-untypedErasesShapeFacts** (O) — Recovery does not demand a second unsafe marker solely for erased depth/domain/qualifier/signature facts.
- [ ] **10-2-13-untypedPointerIsNotFence** (E) — untyped* remains a pointer to untyped storage and cannot substitute for the universal scalar fence.
- [ ] **10-2-14-qualifierAddition** (O) — Adding const/volatile is permitted when the remaining conversion is valid.
- [ ] **10-2-15-typedQualifierRemoval** (E) — Removing const/volatile from typed or void/fn-based recovery requires unsafe.
- [ ] **10-2-16-physicalPointerDepth** (E) — Direct one-level/two-level pointer conversion cannot silently change depth.
- [ ] **10-2-17-withinPointerFamilyCast** (O) — Documented primitive/newtype and struct pointer-family casts obey ordinary explicit rules.
- [ ] **10-2-18-crossPointerFamilyFence** (E) — Moving between unrelated data-pointer families requires the matching raw fence.

### 10-3. Hierarchy, interface, callable, and lifetime casts

- [ ] **10-3-01-classUpcast** (O) — Exact constructed derived-to-base conversion is implicit and preserves object behavior.
- [ ] **10-3-02-classDowncastUnsafe** (O) — A related unsafe downcast/common-base cast preserves a valid actual derived object.
- [x] **10-3-03-unrelatedClassFence** (E, PASSING) — Unrelated class types do not gain a direct hierarchy conversion. Ticket f01d: a declaration initializer and an assignment that move a `Dog*` into a `Cat*` each report `SEMANTIC_INCOMPATIBLE_POINTERS` naming both classes, while the declared upcast `Puppy*` to `Dog*` in the same body is accepted; the bootstrap rejects the same two lines (`Declaration initializer cannot convert 'Dog*' to 'Cat*'`, `Assignment cannot convert ...`). Only class pointers get the cause-specific diagnostic; other pointer conversions still report `semantic analysis failed`.
- [ ] **10-3-04-constructedClassInvariant** (E) — Value convertibility of type arguments does not rewrite constructed class identity.
- [x] **10-3-05-classToInterfaceCarrier** (O, PASSING) — Direct class-to-interface conversion and conversion of an empty subclass select the correct base-owned method and produce its result; a derived class with its own field keeps inherited (base-owned) and own instance fields in independent storage, reached through a base view and an interface. Phase 20H corrected inherited interface recognition, inherited method lookup, and zero-size WIR emission for empty classes. Ticket 17fc: `camp-semantics` class layout now places inherited base fields first (matching the bootstrap's flattened derived layout) and `camp-lowering` appends them to the derived aggregate, so a derived class with a non-empty base no longer traps on construction and a derived field no longer overlaps base storage. Ticket 5a56: the expression binder now searches the base-class chain for a method not declared on the receiver, so `derived.baseMethod(...)` (void, value-returning, with arguments) binds and passes the receiver as the base pointer; the golden exercises it on both an empty and a field-adding subclass.
- [x] **10-3-06-structToInterfaceAddress** (O, PASSING) — Lvalue and pointer conversions reference original struct storage rather than the pointer variable or a copied temporary. Ticket cc39: the struct method accumulates with `this.value += amount`, so the original storage observes 10, 15 and 22 through compound assignment on the interface path (it works since the Phase 20C fix).
- [ ] **10-3-07-constInterfaceSourceRejected** (E) — Const class/struct sources and struct rvalues do not implicitly produce a v1 interface pointer.
- [ ] **10-3-08-interfaceWidening** (O) — Exact base-interface widening preserves the inherited contract.
- [ ] **10-3-09-interfacePhysicalDepth** (E) — Raw interface casts account for the built-in slot indirection rather than textual star count alone.
- [ ] **10-3-10-interfaceSideCastPolicy** (E) — Narrowing/unrelated interfaces obey the documented unsafe/fence rule rather than an invented checked cast.
- [ ] **10-3-11-callableSignatureCast** (E) — Concrete callable casts cannot silently change kind, signature, callspec, target spec, or hidden context shape.
- [ ] **10-3-12-delegateWholeRawCast** (E) — A delegate/once pair cannot be cast wholesale to fn*, an integer, or untyped.
- [ ] **10-3-13-dataLifetimeCast** (O) — A documented explicit lifetime assertion changes analysis facts without a runtime value conversion.
- [ ] **10-3-14-callableLifetimeCast** (E) — Changing concrete callable lifetime relationships needs unsafe or a sufficient raw function fence.

## 11. Dependent constness and signature compatibility — `11-constness/`

Sources: [S04] in full, excluding deferred lambda target typing; [S07] — Shape Expansion/Newtypes; [S09] — slot contracts.

### 11-1. Core contracts

- [ ] **11-1-01-constOfAnchorBinding** (O) — Parameter and receiver anchors resolve to the intended signature slots.
- [ ] **11-1-02-constOfInvalidAnchor** (E) — Reject unresolved anchors and this anchors on receiverless declarations.
- [ ] **11-1-03-constOfInputEquality** (O) — Matching mutable/mutable and const/const actual pairs are accepted.
- [ ] **11-1-04-constOfInputMismatch** (E) — Both mismatched directions fail equality before ordinary widening can hide the mismatch.
- [ ] **11-1-05-constOfCalleeView** (E) — A callee cannot treat a dependent-const slot as unconditionally mutable.
- [ ] **11-1-06-constOfSafeStorageEdges** (O) — Mutable-to-dependent and dependent-to-ordinary-const storage preserve safe widening.
- [ ] **11-1-07-constOfUnsafeStorageEdges** (E) — Ordinary-const-to-dependent and dependent-to-mutable storage do not implicitly narrow.
- [ ] **11-1-08-constOfAnchorIdentity** (E) — Different bound anchors cannot be interchanged solely because their source types match.
- [ ] **11-1-09-constOfCommonType** (E) — A conditional joining dependent and ordinary const infers the safe const result and rejects mutation.
- [ ] **11-1-10-constOfReturnSubstitution** (O) — Mutable and const callers receive the correspondingly substituted return type.
- [ ] **11-1-11-constOfExplicitOut** (E) — A const-produced out result cannot write into a mutable target; safe widening remains accepted.
- [ ] **11-1-12-constOfOmittedOut** (E) — Omitted-out inference preserves substituted constness instead of an unresolved or mutable result.
- [ ] **11-1-13-callableOutputCovariance** (O) — A permitted more precise dependent result satisfies a wider const result contract.
- [ ] **11-1-14-callableInputContravariance** (O) — A candidate accepting ordinary const satisfies a target's narrower dependent-input relation.
- [ ] **11-1-15-callableVarianceReverseRejected** (E) — Reverse input/output directions are rejected.
- [ ] **11-1-16-positionalAnchorCorrespondence** (O) — Renaming corresponding callable parameters does not change their anchor relationship.
- [ ] **11-1-17-thrownNotVariantOut** (E) — A thrown slot cannot use ordinary output covariance rules.
- [ ] **11-1-18-interfaceConstOfAscription** (O) — Interface implementation and default targets use the permitted callable compatibility relation.
- [ ] **11-1-19-virtualConstOfExactness** (E) — Virtual overrides cannot widen/narrow const versus constof even where ordinary callable variance would allow it.
- [ ] **11-1-20-boundCallableConstOfThis** (O) — Bound receiver constness determines a callable-this dependent result.
- [ ] **11-1-21-overloadShapeCompatibility** (E) — Ascription/conformance/override cannot relocate or rename the selector or alter pre-selector shape.

## 12. Lifetimes and retained state — `12-lifetimes/`

Sources: [S05] in full; [S03] — lifetime erasure; [S06] — Generic Boundaries; [S10] — Allocator Lifetime.

### 12-1. Core contracts

- [ ] **12-1-01-localSlotEscapedValue** (O) — A local containing an escaped literal/function pointer does not lose the value's escaped fact solely because its slot is local.
- [ ] **12-1-02-scopedGlobalAssignment** (E) — A local pointer/view cannot enter global or static escaped storage.
- [ ] **12-1-03-lifetimeNullDefault** (O) — Null/default members do not introduce spurious scoped retention.
- [ ] **12-1-04-unknownNotEscaped** (E) — An unproven pointer-bearing result cannot satisfy escaped storage.
- [ ] **12-1-05-parameterLifetimeDefault** (E) — Unannotated pointer-bearing parameters retain their scoped input relationship.
- [ ] **12-1-06-receiverReturnLifetime** (E) — An ordinary pointer-bearing method result remains tied to its receiver.
- [ ] **12-1-07-lifetimeAnchorSubstitution** (O) — A result explicitly tied to an argument remains usable for that argument's valid lifetime.
- [ ] **12-1-08-invalidLifetimeAnchor** (E) — Missing/circular/ineligible within or thrown anchors fail at the annotation.
- [ ] **12-1-09-fieldLifetimeAnnotations** (E) — Reject non-escaped field lifetime annotations and invalid annotations on non-pointer-bearing fields.
- [ ] **12-1-10-escapedClassFieldRetention** (E) — Escaped-class fields cannot retain scoped data even without explicit escaped on each field.
- [ ] **12-1-11-scopedStructLocalCopy** (O) — A pointer-bearing struct can be copied within the safe local lifetime.
- [ ] **12-1-12-constructorRetainedAnchors** (E) — Constructor/initializer retention combines anchors and cannot turn a local pointer into a safe heap-retained field.
- [ ] **12-1-13-sliceLifetimePropagation** (E) — Indexing/slicing/member access preserves the backing storage lifetime.
- [ ] **12-1-14-addressOfInLifetime** (E) — Taking an in parameter's address does not make the referred storage escaped.
- [ ] **12-1-15-stackallocDerivedEscape** (E) — Slices, casts, and locals derived from stackalloc preserve its restricted origin.
- [ ] **12-1-16-allocationLifetimeContract** (E) — A new result whose allocator return lifetime is unsafe/unknown cannot be assumed escaped.
- [ ] **12-1-17-outLifetimeWrite** (E) — A callee's produced out relation must fit the caller's destination storage.
- [ ] **12-1-18-structInterfaceTemporaryEscape** (E) — A scoped indirect interface carrier cannot escape merely because its vtable is static.
- [ ] **12-1-19-classInterfaceReceiverLifetime** (E) — Stored class interface slots remain bounded by the class receiver's lifetime.
- [ ] **12-1-20-boundMethodContextEscape** (E) — A bound method reference cannot retain a receiver beyond its valid lifetime.
- [ ] **12-1-21-erasedValueLifetime** (E) — Void-represented erasure does not bypass pointer-bearing return/retention rules.
- [ ] **12-1-22-deleteLifetimeCompatibility** (E) — Deletion cannot pass a scoped value to an incompatible escaped free surface.
- [ ] **12-1-23-allocatorRetentionLifetime** (E) — An allocator needed by later cleanup must outlive its retained owner.

## 13. Generics, capabilities, and materialized results — `13-generics/`

Sources: [S06] in full; [S02] — Generic Expanded Forms; [S05] — Generic Boundaries; [S09] — vtableof; [S10] — Generic Construction. Disputed by-value/name-field details are explicitly held in §25.

### 13-1. Core contracts

- [x] **13-1-01-genericExplicitAndInferredCalls** (O, PASSING) — Explicit and inferred type arguments produce the same documented source behavior. Addition preserving SEM050 (trailing generic inference over an explicit-selector overload family).
- [ ] **13-1-02-genericScopeOwnership** (E) — Containing type parameters are visible to members, while unrelated function parameters do not leak into other declarations.
- [x] **13-1-03-representationCarrierGeneric** (O, PASSING) — A representation-known integral/pointer constraint permits only its documented carrier operations. Addition preserving LOW007, SEM060, SEM065. Ticket 93c2: an explicit cast passes a `T: nint` value as an `int` argument; 10-1-02 rejects the uncast flows. A cast from `int` to `T` is not covered: the bootstrap rejects it as an invalid cast while beta does not validate casts.
- [x] **13-1-04-voidBorrowTransport** (O, PASSING) — Ensures a void-represented parameter passes through a pointer without a value copy, with no capability declared. Addition preserving SEM025.
- [x] **13-1-05-voidCopyNeedsSize** (E, PASSING) — A void-represented value is not copied, assigned or returned without a sizeof(T) capability, even when every concrete caller happens to be copyable; the same operations with sizeof(T) declared are accepted.
- [x] **13-1-06-voidDefaultFillNeedsSize** (E, PASSING) — A void-represented type parameter implies neither default fill nor arbitrary layout: a `default` result or a default store through a pointer is rejected without a sizeof(T) capability and accepted with it.
- [x] **13-1-07-voidWithoutSizeDeclaration** (O, PASSING) — A void-represented parameter is valid with no capability when the body performs no size-requiring operation: a function counts an array, forwards it, and passes a pointer through without a sizeof(T) capability, for scalar and struct arguments.
- [x] **13-1-08-voidNeedsStride** (E, PASSING) — Rejects erased uses that need a concrete size or storage without a declared sizeof(T) capability: array indexing, a stackalloc local, and a local without stackalloc, whether typed explicitly or inferred.
- [x] **13-1-09-sizeGrantsCopy** (E, PASSING) — sizeof(T) grants a void-represented parameter copy through pointers: the same copy is rejected when the callable declares no sizeof(T) capability and accepted when it does.
- [x] **13-1-10-sizeArgumentEligibility** (E, PASSING) — A sizeof(T) slot is a checked copy obligation on its argument, enforced at the call or construction even when the slot is unused: a direct class, fixed struct or fixed-array argument is rejected, while a pointer to each and a plain struct remain eligible.
- [x] **13-1-11-erasedByValueParameterRejected** (E, PASSING) — A void-represented T cannot be an ordinary by-value parameter, with or without a sizeof or vtableof capability. Adding a capability does not legalize that signature. Each error points at the offending T and suggests reference or pointer transport even when size is available. Addition preserving SEM053.
- [x] **13-1-12-voidDirectFieldRejected** (E, PASSING) — A void-represented type parameter is storage of unspecified size, so a direct `T` instance field is rejected in a struct and in a class; pointer, span and integer-represented fields of the same parameter are accepted.
- [x] **13-1-13-erasedStackLocalCopy** (O, PASSING) — Explicit stackalloc T plus required size permits a local copy/assignment. Addition preserving SEM068.
- [x] **13-1-14-inParameterCopyability** (E, PASSING) — Rejects `in` on a non-copyable parameter type: a class and a fixed struct (also const); `in` on an integer-represented generic parameter, on a void-represented one that declares sizeof(T) (with or without a vtableof witness), and on pointers to non-copyable types is accepted.
- [x] **13-1-15-genericArrayAddressStride** (O, PASSING) — Index and element-address calculations use runtime stride for a multi-byte element type. Addition preserving SEM071. Both the index-read form and the explicit `&values[i]` element-address form use the supplied runtime stride: the addresses of elements 0 and 2 differ by 2*sizeof(T) for `int` and `short`, and adjacent element addresses are distinct. Ticket 1aaa: `&container[index]` lowers to the element address (cd1e's ADDRESS_OF(ELEMENT_ACCESS) lowering). Ticket b5f1: dereferencing an erased `T*` as a copy source and destination (`*destination = *source`) copies the runtime size, proven for `long` and `short`. A by-value `T` return and a cast from an erased value to a concrete type are rejected by lowering rather than miscompiled.
- [ ] **13-1-16-genericArraySliceStride** (O) — Slicing adjusts both pointer and length using the same stride.
- [ ] **13-1-17-genericArrayConstMutation** (E) — A const T[] cannot be mutated even with a sizeof capability.
- [ ] **13-1-18-genericArrayAllocationFill** (O) — Permitted allocation/default-fill/copy uses the supplied element size without overwriting adjacent storage.
- [x] **13-1-19-genericArrayForeachStorage** (O, PASSING) — Iterating a generic array with a loop produces successive values through correctly sized stackalloc T storage: each element is copied into one local sized by sizeof(T), the callback sees the distinct values in order for elements of several sizes, and the storage does not accumulate across iterations. A foreach statement is not yet lowered, so the iteration is an indexed while loop.
- [x] **13-1-20-sizeArgumentForwarding** (O, PASSING) — Implicit concrete sizeof and explicit forwarded sizeof give the same behavior through nested generic calls. Addition preserving LOW008, SEM001's size fact.
- [x] **13-1-21-storedSizeCapability** (O, PASSING) — An instance method performs size-dependent work after the constructor's supplied size context has returned.
- [x] **13-1-22-concreteVtableCapability** (O, PASSING) — A vtableof witness of a valid concrete implementer dispatches through the intended interface: each witness reaches its own implementation, for a struct and a class.
- [x] **13-1-23-genericVtableCapability** (O, PASSING) — A constrained generic call forwards the correct vtable through another helper. Extended with an ordinary `int[]` array parameter alongside the `vtableof(T: Counter)` capability parameter, proving the array's own pointer/length expansion survives alongside capability-parameter expansion; retires EXP011 (its `sizeof`/`typenameof`/`vtableof` facts were already independently covered by `13-1-20`/`13-1-35`/this golden; its `04-1-17-groupedParamsTransport` mapping was a mismatch — that ID is reserved for real `params`-declared grouped values, which EXP011 never used). The receiver is dispatched directly on `T*` (`value.read()`); a `T*` is never converted to an interface pointer. Also guards nested body dependency binding against exhausting the default Windows native stack.
- [x] **13-1-24-storedVtableCapability** (O, PASSING) — An instance method dispatches after construction using the retained capability. The stored capability dispatches directly on `T*`.
- [x] **13-1-25-invalidVtableRequest** (E, PASSING) — Rejects an invalid vtableof request: a target that is not an interface, a witness on an integer-represented parameter, and a concrete type that does not implement the interface.
- [x] **13-1-26-vtableDoesNotSupplyStride** (E, PASSING) — Interface dispatch capability cannot substitute for sizeof during array addressing: indexing a void-represented array element is rejected when the callable declares only a vtableof witness, and accepted when it also declares sizeof(T).
- [x] **13-1-27-genericInterfaceLifecycle** (O, PASSING) — Generic construction/destruction uses explicit interface lifecycle capabilities and the matching allocator path. Addition preserving EXP002,EXP016. Interface constructors and destructors declare `within allocator`; the allocator path (`within (allocator) new T()` and the matching delete) is covered, and the value is dispatched directly on `T*`, not through an interface pointer.
- [x] **13-1-28-missingGenericLifecycle** (E, PASSING) — No assumed constructor/destructor/default-fill behavior is invented for an erased type: `new T(arguments)` needs a lifecycle witness whose interface declares a constructor taking those arguments, so a missing witness, a witness without a constructor, a constructor with other arguments and a generic class that retained no witness are rejected, while a matching witness is accepted. Activated for BETA-017 Phase 3. Incomplete: `new T()` with no arguments is not rejected, as in the bootstrap compiler; delete without a witness is accepted by the bootstrap compiler too.
- [x] **13-1-29-erasedGenericResult** (O, PASSING) — An erased generic returns `T` through caller storage: scalar, struct, array and optional arguments, a bool lookup with a trailing `out T` whose failure path assigns the default (scalar, struct, array and `int?` arguments), a declared trailing `out void<V>` (struct and `int?`) lowered the same way, and `in`/`out` ordinary optional parameters (struct and array payloads) that read and write both components of the caller's optional. Addition preserving RUN031; renamed from materializedGenericReturn for BETA-015 Phase 4. The `T?` result and the `in`/`out void<V>?` parameters were replaced for BETA-016 Phase 4. A beta fix: `default` stored through an erased `out T` or `T*` now zeroes the pointee.
- [x] **13-1-30-genericReturnSlotOrdering** (O, PASSING) — Result storage, ordinary arguments, within, size and type-name slots arrive at their own parameters: a `T` result beside an allocator used by the callee, and a bool lookup with a trailing `out T` beside size and type-name capabilities. Phase 6 adds an erased `T` result with an array argument, an ordinary `T[]` result and generic forwarding through the enclosing allocator. BUG-267/268/276 are fixed. The `T?` result was replaced by the bool and `out T` form for BETA-016 Phase 4.
- [ ] **13-1-31-genericStaticLookup** (O) — Constructed owner/type arguments determine the intended static member.
- [ ] **13-1-32-genericStaticInferenceFailure** (E) — Out-of-scope static access cannot borrow unrelated ambient type parameters.
- [x] **13-1-33-genericCallableSubstitution** (O, PASSING) — Ensures a callable type formed from a generic declaration erases each argument by its representation (void<A> for a void-represented parameter, C<A> for an integer representation), in parameters, results and nested callable slots, while a direct call still reads the concrete types. Addition for BETA-016 Phase 3 (callable erasure). Incomplete: a method reference of a copyable generic owner is not covered (a copyable field is invalid).
- [x] **13-1-34-genericCallableNominality** (E, PASSING) — Instantiations of one generic callable newtype (`Equals<int>`, `Equals<long>`) are distinct nominal types: neither converts to the other in a declaration or a call result, while an instantiation converts to itself. Addition for BETA-016 Phase 3 (generic callable newtypes). A crossing between two distinct generic callable newtypes of equal shape (`Equals<int>` and `Matches<int>`) is rejected in both directions (bootstrap fix for BUG-287). Incomplete: the bootstrap rejects ascribing a function to an instantiation (`: Equals<int>`) that beta accepts, so that form is not in the golden.
- [x] **13-1-35-typeNameTypeOperand** (O, PASSING) — Supported concrete/composed/alias type operands produce source type names independent of symbol overrides (an alias is not a type, so its operand yields the name of the type it resolves to); a declared typenameof(T) capability parameter forwards through a generic call and persists as a class field. Addition preserving LOW009,SEM001,EXP013,EXP014. Ticket 34d0: a `typenameof(...)` operand is also an ordinary argument to a class instance method (between other arguments, with the receiver's state observed afterwards). BETA-016 Phase 6: annotated forms name their payload (`void<int>`/`long<Color>` name `Int`/`Color`, `void<int[]>` names `IntArray`, `void<Point>*` names `Point`).
- [x] **13-1-36-typeNameValueOperandRejected** (E, PASSING) — Variables, fields, methods, enum values, and component expressions are not type operands.
- [x] **13-1-37-typeNameNotOtherCapability** (E, PASSING) — Rejects bodies that rely on a typenameof(T) capability to supply the concrete size: array indexing, a stackalloc local and a copy through pointers still report the missing sizeof(T) capability.
- [ ] **13-1-38-typeNameExactExpression** (E, held for composed erased-operand capability-naming semantics; DEFERRED) — Freeze missing-name-capability expectations for composed erased type expressions (e.g. T[]) once their capability-naming rule is specified.
- [x] **13-1-39-typeNameNotVtableCapability** (E, PASSING) — A typenameof(T) capability does not supply an interface dispatch table: calling an interface method through a void-represented `T` without a vtableof(T: Counter) witness is rejected in every call form.
- [x] **13-1-40-erasedReferenceTiming** (O, PASSING) — Erased `in`/`out` storage exposes writes immediately, while ordinary expandable arguments use a snapshot and copy back at return. Covers generic references, ordinary `in`/`out` optional parameters (reached directly), locals, fields, dereferences, array elements and an array beside an out argument. Delegate copies through erased out and stackalloc storage retain both function and receiver context. Addition for BETA-015 reference timing; BUG-278 is fixed. Incomplete: a call result or cast passed to `in int?` and erased `void<int?>` storage passed to `out int?` are accepted by the bootstrap but not lowered by beta. The `in`/`out void<int>?` parameters were replaced for BETA-016 Phase 4.
- [x] **13-1-41-erasedResultInference** (O, PASSING) — Inferring through an erased result gives `V` for a top-level `void<V>` and keeps `void<V>` inside arrays, in a golden-local generic container (`Item` accessor, `getItem`, an erased slice and a `tryGetItem` lookup with a trailing `out T` that separates a missing index from a stored optional that is itself unspecified), and nested generic calls read `V` at each level. Addition for BETA-015 Phase 4 (generic inference); the `T?` results were replaced for BETA-016 Phase 4.
- [x] **13-1-42-expandableRepresentationArgument** (E, PASSING) — Rejects an expandable argument to a representation generic at the type argument and suggests omitting the representation for void storage. Addition for BETA-015 Phase 6 diagnostics.
- [x] **13-1-43-writtenResultSlotOrdering** (O, PASSING) — A written `void<V>` result sits after the authored arguments and before the `within` and `sizeof` slots, as an erased generic result does (struct and array payloads beside an allocator). Addition for BETA-016 Phase 2; 13-1-30 carries the generic-result slot facts.
- [x] **13-1-44-voidDirectInputRejected** (E, PASSING) — A void-represented type parameter is storage of unspecified size, so a plain `T` parameter is rejected even with sizeof(T) and a vtableof witness; behind `T*`, `const T*`, `T[]` and `out T*` it is valid, and so is a direct `T` result declaration that declares sizeof(T). 13-1-47 covers `in` and `out` without sizeof(T) and 13-1-45 covers the local forms. Addition for BETA-016 Phase 5.
- [x] **13-1-45-voidLocalRules** (E, PASSING) — An exact void-represented local needs both `stackalloc T` and a sizeof(T) capability: a plain `T` local is rejected even with sizeof(T), and a `stackalloc T` local is rejected without it; the pointer forms and a sized `stackalloc T` local copy remain valid. The signature forms are covered by 13-1-44 and 13-1-47. Addition for BETA-016 Phase 5.
- [x] **13-1-46-vtablePointerBoundary** (O, PASSING) — A void-represented type parameter that requests a vtableof witness is used only behind a pointer, and each permitted form works for a struct and a class: T* dispatches through the vtableof capability, const T* compares addresses, T[] reports its length, and out T* returns one of the pointers it was given. The by-value forms are rejected in 13-1-44 and 13-1-45. Addition for BETA-016 Phase 5.
- [x] **13-1-47-voidReferenceRequiresSize** (E, PASSING) — An `in` or `out` parameter of a void-represented type parameter needs a checked sizeof(T) in the callable's own signature, or retained by a constructor of the class that owns an instance member; without one it is rejected for a function, an `out` parameter, a class member and an interface method. Addition for BETA-017 Phase 1 (new ID, flagged for owner review).
- [x] **13-1-48-representationAlias** (O, PASSING) — A generic parameter's representation may be spelled through an alias, which resolves to its integer representation before the parameter is checked: an alias of a representation integer works on a struct, a class and a function parameter, and an alias of an alias resolves to the same representation. A parameter with no representation stays void-represented beside them. Addition for BETA-017 Phase 1 (new ID, flagged for owner review).
- [x] **13-1-49-removedRepresentationForms** (E, PASSING) — The removed generic constraints any, copyable and implements, an explicit void representation, and every other spelling that is neither omission nor one of the nine integer representations (a signed byte, a pointer, bool, float and a nominal type) are rejected on a struct, a class, a function and a callable newtype, with diagnostics that name only the accepted forms. Addition for BETA-017 Phase 1 (new ID, flagged for owner review).
- [x] **13-1-50-vtableNonImplementerRejected** (E, PASSING) — A vtableof witness argument must be a type that implements the requested interface: a struct and a class that do not implement it are rejected at the call, while an implementing struct is accepted. Addition for BETA-017 Phase 1 (new ID, flagged for owner review).
- [x] **13-1-51-explicitCapabilitySupply** (O, PASSING) — sizeof, typenameof and vtableof evidence written at a call fills the slot for its exact operand: fully written, omitted, partly written and reordered evidence agree, the caller's own evidence forwards by expression or by its generated name, swapped type parameters swap their evidence, and a class takes an explicit witness. Addition for BETA-017 Phase 3 (new ID, flagged for owner review). Incomplete: forwarding swapped evidence by its generated name between a caller and a callee that name their parameters alike is not covered; the bootstrap compiler rejects it (BUG-297), the beta compiler accepts it.
- [x] **13-1-52-retainedCapabilityState** (O, PASSING) — A generic class retains the size, name and witness its constructor requested and every later call uses them, in either request order, while a method-owned witness for another type parameter stays distinct; a generic function keeps nothing between calls and takes what each call supplies for a struct, and a fixed struct is witness-only. Addition for BETA-017 Phase 3 (new ID, flagged for owner review). Beta fix: the capability fields of one constructor shared a symbol, so a second retained capability read the first one's field.
- [x] **13-1-53-capabilityEvidenceRejected** (E, PASSING) — Rejects capability evidence that is not for the exact substituted operand of its slot, even when the callee never reads the slot: a wrong size operand, a plain number, a plain string, a raw zero witness, a witness for another interface or operand, forwarding without caller evidence, a size for a noncopyable class or fixed struct, and a pointer as a witness operand; distinct operands, a method-owned witness beside a retained one and forwarding with evidence are accepted. Addition for BETA-017 Phase 3 (new ID, flagged for owner review). Incomplete: a witness for a derived interface supplying a request for its base interface is not covered; the beta compiler has no interface inheritance yet. A plain number, string or zero witness is reported as no applicable call rather than as an operand mismatch.
- [x] **13-1-54-duplicateWitnessRejected** (E, PASSING) — Rejects a second vtableof witness for one bound parameter, for the same interface or another, and a method witness for the owner parameter whose witness the class constructor already retains; distinct parameters, a method-owned parameter and the retained witness itself are accepted. Addition for BETA-017 Phase 3 (new ID, flagged for owner review).
- [x] **13-1-55-witnessLifecycleAllocators** (O, PASSING) — Lifecycle slots of a witness run for a class and a struct with the right allocator: a construction and its delete inside a generic function use the explicit within context, a delete of an escaped parameter releases through its own context, and a class that kept its source allocator constructs and drops through it, each result and receiver being the implementer's own object. Addition for BETA-017 Phase 3 (new ID, flagged for owner review). Incomplete: constructor and destroy slots inherited from a base interface are not covered; the beta compiler has no interface inheritance yet.

### 13-2. Generic storage and recursion

- [x] **13-2-01-genericCarrierFields** (O, PASSING) — Construct carrier-constrained generic aggregates and preserve field values across independent instances and cleanup. Addition preserving LOW002,LOW006,RUN005. `Slot<T: integer>` corrected to `Slot<T: int>`: `integer` was an undocumented, invalid constraint the beta binder wrongly accepted as an alias (removed from `camp_type_bind.camp`/`camp_signature_bind.camp`); `int` is the only concrete type this golden ever instantiates it with.
- [x] **13-2-02-genericRecursiveCalls** (O, PASSING) — Recursive generic calls preserve borrowed arguments, termination, and returned values without specialization assumptions. Addition preserving LOW036.

## 14. Callable values and explicit ascription — `14-callables/`

Sources: [S07] — Callable Shape, Direct Functions, Delegates, Once, Callable Newtypes, Method References, Defaults/Thunks; [S04] — Compatibility; [S02] — delegate expansion.

### 14-1. Core contracts

- [x] **14-1-01-directFunctionValue** (O, PASSING) — A fn reference invokes the selected function without hidden context. Addition preserving SEM029,RUN015. Ticket ac31: a void fn value is called as a statement, directly and after being passed (the function address takes the `fn` type of its target instead of the function's result type).
- [x] **14-1-02-delegateTargetAndContext** (O, PASSING) — Copying/passing/returning a delegate preserves both target and context. Addition preserving RUN023,LOW030 (delegate-target part). Ticket ac31: a void delegate is called as a statement, directly, after a copy and after being passed.
- [x] **14-1-03-boundReceiverReference** (O, PASSING) — A bound method reference uses its captured receiver, not a later receiver expression. Addition preserving SEM046,RUN019,RUN022,LOW030 (bound-extension-delegate part). Also proves (ticket 687b) that a method named like a property accessor (`getAmount`) binds by its declared name as an ordinary bound method reference, while the property syntax `box.Amount` and the direct call still evaluate eagerly. Ticket ac31: a void method bound to a class receiver is called as a statement and reads the captured receiver after the variable is rebound.
- [x] **14-1-04-expandedReceiverReference** (O, PASSING) — Binding a method to an optional, array or delegate-like receiver preserves every materialized receiver component; the optional and array methods observe both components. Addition preserving SEM031. Ticket ac31: a void method bound to an optional receiver is called as a statement.
- [ ] **14-1-05-expandedReceiverEscapeRejected** (E) — Escaped delegate targets cannot receive implicit stack materialization of an expanded receiver.
- [ ] **14-1-06-explicitCallableThis** (O) — A callable this contract governs constness and receiver invocation correctly.
- [ ] **14-1-07-callableThisMismatch** (E; PARTIAL) — A method that requires a mutable receiver cannot be called or bound through a const receiver. The golden verifies (ticket bd03) a cause-specific `SEMANTIC_CONST_RECEIVER_MISMATCH` at the member name for both an ordinary call and a bound reference through a `const` receiver into a method whose explicit `this` is mutable. Getter-named methods keep their implicit const receiver and are accepted. Ordinary members with an implicit `this` are checked against a const receiver by 06-1-11 (ticket 63c0), and the escaped/lifetime dimension remains unverified, so the entry stays partial. The golden also keeps its original rejection of a bound receiver becoming a context-free `fn` (preserving SEM032); that is not a constness case and belongs with 14-1-12.
- [ ] **14-1-08-virtualMethodReference** (O) — A bound virtual reference preserves dynamic dispatch even when a concrete method is visible.
- [x] **14-1-09-interfaceMethodReference** (O, PASSING) — A bound interface reference invokes its selected vtable slot with the correct instance context, and a member extracted from a closed constructed interface has its substituted structural type with no unresolved owner parameter (proposal 026 §9.2, §14.2 I). Beta binds the references against explicit delegate types; the inferred `auto f = interface.member` form is ticket 1c27.
- [x] **14-1-10-freeFnAscription** (O, PASSING) — Receiverless declarations ascribed to fn newtypes retain nominal identity and accept compatible erased input shapes and written `void<V>` results (a trailing out never stands in for a result).
- [x] **14-1-11-methodDelegateAscription** (O, PASSING) — Class and explicit extension receivers ascribed to a delegate newtype retain receiver context; optional parameters/results preserve calls, promoted call/context members and raw function extraction.
- [x] **14-1-12-ascriptionReceiverMismatch** (E, PASSING) — Receiver-bearing fn ascription and receiverless delegate-like ascription are rejected at the ascription.
- [x] **14-1-13-ascriptionSignatureMismatch** (E, PASSING) — Return, parameter reference-mode and pointee-constness mismatches, and a trailing out standing in for a written `void<V>` result, fail at the ascription.
- [ ] **14-1-14-ascriptionCallingSpecs** (E) — Call/target spec mismatches cannot be hidden by nominal ascription.
- [ ] **14-1-15-ascriptionNamedDefaults** (O) — Calls through an ascribed newtype use that surface's parameter names/defaults.
- [x] **14-1-16-callableNewtypeNominalBoundary** (E, PASSING) — An ascribed declaration initializes its own nominal callable type; assignment between structurally equal distinct callable newtypes is rejected.
- [x] **14-1-22-callableNewtypeImplicitSource** (O, PASSING) — A function, raw `fn` value or raw delegate value whose signature and call specification match a callable newtype converts to it implicitly, with no ascription or cast, in declarations, assignments, arguments and returns. Crossings between distinct callable newtypes stay rejected (14-1-16).
- [x] **14-1-17-borrowedOnceContext** (O, PASSING) — Invoking an imported/borrowed once value does not arbitrarily delete its context. Addition preserving SEM030 (once part).
- [x] **14-1-18-callableExpandedParameters** (O, PASSING) — Indirect calls transport array/optional/delegate arguments in the same logical order as direct calls. The callee reads the optional argument's specified bit and payload, so the golden proves the optional's content as well as argument order and count (ticket 2da5).
- [x] **14-1-19-erasedInputCallbacks** (O, PASSING) — Ensures a named callback whose pointer parameter is `void<P>*` or `P*` fills a substituted callback type that passes the same pointer, and that non-generic `in` and `out` callbacks keep their calling shape.
- [x] **14-1-20-erasedCallbackMismatch** (E, PASSING) — A callable whose calling shape differs from the erased shape of its target is rejected at the callable rather than adapted: a plain result against a written `void<V>` result, a trailing out against a result, an expandable `in` parameter against `in void<V>`, and an integer carrier against its V (proposal 025 §4, §7). Lambda alternatives are deferred.
- [x] **14-1-21-erasedResultCallbacks** (O, PASSING) — Ensures functions and method references with written void<V> results fill callbacks whose substituted result is erased, a bool with a trailing out fills a bool callback with a trailing out, and a declaration initializer still binds a trailing out result.
- [ ] **14-1-23-constructedFnAscription** (O) — A receiverless declaration ascribed to a constructed fn newtype (concrete, enclosing-parameter and method-owned arguments; integer-represented `U: int` and void-represented `U` with a pointer input) has the complete constructed nominal type and executes with nonzero carrier values. Proposal 026 §9.4, §14.2 F.
- [ ] **14-1-24-constructedFnReceiverRejected** (E) — A receiver-bearing declaration ascribed to an ordinary receiverless fn newtype, and a static method that uses an unavailable owner parameter or capability, are rejected at the declaration rather than as a generic matching failure. Proposal 026 §9.4, §14.2 F.
- [ ] **14-1-25-constructedDelegateAscription** (O) — A class or struct method ascribed to a constructed delegate newtype (owner-dependent and method-dependent arguments) keeps its complete nominal identity and captures its receiver context with constness and lifetime. Proposal 026 §9.4, §14.2 D.
- [ ] **14-1-26-constructedDelegateReceiverRejected** (E) — A receiverless declaration ascribed to a receiver-bearing delegate newtype, and an invalid receiver escape or constness, are rejected with no fabricated context. Proposal 026 §9.4, §14.2 D.
- [ ] **14-1-27-explicitSpecializedReference** (O) — The proposal 026 §10 Box table: `box.isEmpty` is `EmptyCheck<short>`, `box.isEmpty2<byte>` is `EmptyCheck<byte>` (a reference, not an invocation, with parentheses invoking), `box.isEmpty2<W>` inside a suitable generic scope ties to W, and without the newtype markers the references have structural delegate types; each type is proven independently of permissive assignment. Reserved for BETA-017 Phase 5 and ticket 1c27 (inferred bound method references). Beta today infers `auto a = box.isEmpty` but fails the explicit specialized reference with an unsupported-lowering error. Proposal 026 §10, §14.2 U.
- [ ] **14-1-28-unresolvedReferenceRejected** (E) — A method reference with an unresolved method-owned parameter is rejected at formation, even when the parameter is unused and even under a closed target type (`EmptyCheck<byte> f = box.isEmpty2`); a bare generic postfix is a reference, not an invocation. Proposal 026 §10, §14.2 U.
- [ ] **14-1-29-instantiatedCarrierAscription** (O) — A concrete `int<short>` declaration ascribed to a short-constructed integer-representation newtype works without a raw-to-nominal loophole, against an equivalent nongeneric nominal control and a raw reference control. Proposal 026 §14.2 J.
- [ ] **14-1-30-protectedCallableShapes** (E) — Protected callable shapes stay protected at every nesting depth: whole stored expandable `in void<int?>` against distributed `in int?`, an R<A> input against plain A or R, and a void<A> result against a plain or trailing-out result in nested callable results. Proposal 026 §9.5, §14.2 C.
- [ ] **14-1-31-callableCapabilitySlots** (O) — Callable types and ascriptions carry sizeof, typenameof and vtableof slots in their declared order, and a bound receiver's retained facts justify its body without explicit slots. Proposal 026 §9.5, §14.2 C.
- [ ] **14-1-32-callableCapabilityContractRejected** (E) — Missing, extra, reordered and wrong-operand capability slots in a callable contract, and an invalid witness argument, are rejected; a plain size integer is not sizeof(T) and a raw pointer is not a witness parameter. Proposal 026 §9.5, §14.2 C.
- [ ] **14-1-33-constructedCallableNominalControls** (E) — The same constructed callable passes, assigns, returns and invokes, while distinct newtypes, raw shapes with identical ABI and different arguments do not cross except through the existing implicit structural source policy (14-1-22). Proposal 026 §9.4, §14.2 C.
- [ ] **14-1-34-representationCallableTransport** (O) — Nonzero narrow signed and unsigned values, explicit `nint` width boundaries, non-null pointers and returned values keep their carrier width and category on direct, interface, witness, fn, delegate and nested callable paths. Proposal 026 §14.2 R.

## 15. Interfaces, ascription, slot precedence, and conformance — `15-interfaces/`

Sources: [S09] in full; [S04] — Callable Compatibility; [S07] — Callable Ascription; [S10] — Interface Lifecycle.

### 15-1. Core contracts

- [x] **15-1-01-interfaceSlotSourceShape** (O, PASSING) — Source-visible vtable field access type-checks against the declared slot and executes it. Root-caused the "wrong receiver" symptom: it was a fixture bug, not a compiler defect — a raw `vtableof(T: Interface).method` slot's function-pointer type takes the concrete/erased receiver (`T*`), not the wrapped interface reference (`Interface*`); calling it with the interface reference reads unrelated memory as `this`. Confirmed by direct probe: `fn ReturnType(Interface*, ...)` gives garbage, `fn ReturnType(T*, ...)` gives correct results for both a class and a struct receiver. Retires EXP009 and RUN017 (the latter's own scenario, ordinary — not raw-slot — interface dispatch, was already fully proven by `10-3-05`).
- [ ] **15-1-02-interfaceInstanceVsTable** (E) — A vtable capability cannot be used as an instance pointer or vice versa.
- [ ] **15-1-03-explicitInterfaceAscription** (O) — A marked class method and a marked struct method satisfy and execute the intended interface slots.
- [ ] **15-1-04-missingInterfaceMarker** (E) — A same-name compatible method without the required explicit marker does not silently implement a slot.
- [ ] **15-1-05-missingRequiredSlot** (E) — An implementer missing a required slot is rejected.
- [ ] **15-1-06-ambiguousInterfaceMarker** (E) — An ambiguous implementation marker identifies the competing contracts.
- [ ] **15-1-07-interfaceReceiverMismatch** (E) — A receiver incompatible with the slot's constness or instance contract cannot implement it.
- [ ] **15-1-08-interfaceReturnMismatch** (E) — An incompatible logical return cannot satisfy the interface slot.
- [ ] **15-1-09-interfaceOutputMismatch** (E) — Missing or incompatible out/result slots cannot satisfy the interface signature.
- [x] **15-1-10-interfaceImplementationRejections** (E, PASSING) — A different thrown contract cannot silently satisfy the interface slot (formerly `15-1-10`, addition preserving SEM005); missing or incompatible within parameters cannot satisfy a requiring slot (formerly `15-1-11`: the cause-specific `SEMANTIC_INTERFACE_ALLOCATOR_MISMATCH` diagnostic from `validateSemanticInterfaceImplementations` in `camp_signature_bind.camp`, previously a generic `INVALID_SIGNATURE`, with a related-location pointer back to the interface's declared signature; retires SEM051); and a constructor-bearing interface rejects a non-sealed class implementer (formerly `15-1-28`: `UNSEALED_INTERFACE_CONSTRUCTOR`, retires SEM072). One golden holds all three because they were separate only while a compile reported a single diagnostic (ticket 9d9c); a matching sealed implementation alongside them is accepted. A changed thrown type (`thrown long` vs `thrown int`) and an override that drops the base's `thrown` parameter are also rejected (formerly the API unit tests), each with a related pointer to the declared signature that the transcript's `related` line pins, and a matching `thrown int` implementation is accepted. Only a destructor omitting `within` is tested for the allocator shape, not a constructor or an incompatible parameter.
- [x] **15-1-11-erasedInterfaceMatching** (O, PASSING) — A struct or class implements an interface slot written with `in void<P>` or `out void<P>` through `in P` or `out P`, for direct and generic dispatch (proposal 025 §4, §7). Virtual overrides retain exact inherited contracts, independently checked by 16-1-07. Also covers a slot with a written `void<V>` result implemented by a method with a written `void<V>` result, called through the interface (bootstrap fix for BUG-286).
- [ ] **15-1-12-interfaceLifetimeMismatch** (E) — Conformance cannot weaken the slot's parameter/result lifetime guarantees.
- [ ] **15-1-13-interfaceCallSpecMismatch** (E) — A target/calling-convention mismatch is rejected rather than hidden in a dispatch thunk.
- [ ] **15-1-14-interfaceOverloadAscription** (O) — Concrete overload entries implement the correct interface family slots without selector movement.
- [ ] **15-1-15-defaultSlotFunction** (O) — A free/static/out-of-scope compatible function supplies an omitted defaulted slot.
- [ ] **15-1-16-implementationBeatsDefault** (O) — A marked concrete implementation overrides the default initializer.
- [ ] **15-1-17-invalidDefaultSlotTarget** (E) — Reject incompatible/ambiguous/default targets that are bodies, lambdas, delegates, or otherwise invalid slot initializers.
- [ ] **15-1-18-optionalNullSlot** (O) — An omitted optional slot remains null and can be tested through the source method-reference surface without invoking it.
- [ ] **15-1-19-optionalConcreteSlot** (O) — A permitted concrete optional implementation is invoked when present.
- [ ] **15-1-20-optionalDerivedIntroduction** (E) — A derived class cannot introduce an optional slot omitted in its inherited class implementation.
- [ ] **15-1-21-interfaceDiamondInheritance** (O) — A shared base slot in a diamond remains a single consistent inherited contract.
- [ ] **15-1-22-interfaceInheritanceConflict** (E) — Reject non-interface bases, incompatible inherited signatures, and ordinary/overload category changes.
- [ ] **15-1-23-inheritedDefaultReceiver** (O) — A default target inherited through another interface retains its declaring receiver contract.
- [x] **15-1-24-structInterfaceMutation** (O, PASSING) — An interface thunk recovers and mutates original addressable struct storage. Ticket dba9: a void interface method called as a statement (`view.clear()`) also runs through the thunk and mutates the struct. Ticket cc39: the thunk's `add` uses `this.value += amount`, so repeated calls accumulate 7 then 16 in the original struct.
- [ ] **15-1-25-inheritedClassInterface** (O) — A derived class reuses its base-owned implementation and slot storage.
- [ ] **15-1-26-classAndVirtualInterface** (O) — A class participating in both systems dispatches through the correct independent interface and virtual contracts.
- [x] **15-1-27-interfaceConstructor** (O, PASSING) — Construction through a valid struct/sealed-class interface contract initializes the concrete value. The interface constructor declares `within allocator` (interface constructors require it); construction uses `within (allocator)`.
- [ ] **15-1-28-unused** (available for reuse) — Formerly `15-1-28-openClassConstructorInterface`. Merged into `15-1-10-interfaceImplementationRejections`; this ID has no golden and can take a new one.
- [ ] **15-1-29-interfaceDestructorContract** (E) — Parameterless and within destructor slots are exact, distinct contracts.
- [ ] **15-1-30-interfaceLifecycleInitializer** (E) — Constructors/destructors cannot use ordinary default/optional vtable initializers.
- [x] **15-1-31-interfaceDestroyRetainedOwner** (O, PASSING) — Destruction through a generic interface lifecycle capability of a retained-allocator class runs its destructor and frees the complete object with the retained allocator. Addition preserving EXP017. The generic `cycle<T>` constructs with `new T(value)` and deletes `T*` through the `vtableof(T: IRetained)` capability. Dev DEV-014/BUG-200: an interface pointer cannot be deleted (interface destructors are reachable only through a generic `vtableof` capability), so the earlier delete-through-interface-local scenario (ticket 2482) was removed from this golden. The 7460 contract it exercised no longer exists. A rejection golden for `delete` of an interface pointer is a possible follow-up.
- [x] **15-1-32-interfaceDestroyExplicitOwner** (O, PASSING) — An ordinary explicit-within lifecycle receives the caller's allocator and matches the declared interface contract, for a class and a struct implementer deleted through the `vtableof(T: IManaged)` capability, released once through the tracking allocator. Addition preserving EXP018. The `(escaped Allocator*)expected` cast satisfies the bootstrap lifetime rules and is a no-op in beta (interface-pointer lifetime-only casts lower to the operand). Dev DEV-014/BUG-200: deleting through an interface pointer is rejected, so the interface-typed-local scenario (ticket 2482) was removed. See 15-1-31.
- [ ] **15-1-33-externInterfaceBoundary** (E) — Interface participation cannot invent Camp fields/lifecycle for an extern class lacking a supporting extern surface.
- [x] **15-1-34-witnessReceiverRoleRejected** (E, PASSING) — Rejects declaring the slot of a vtableof witness with an interface-pointer receiver: the witness slot takes the erased receiver T*, which keeps it apart from an interface slot, while the same slot declared with T* works for a class and a struct. Addition for BETA-017 Phase 3 (new ID, flagged for owner review). Incomplete: calling a witness slot with an interface pointer, or an interface slot with a T*, is not rejected, because the beta compiler does not check the arguments of a call through a function value.
- [x] **15-1-35-constructedInterfaceOwner** (O, PASSING) — A class and a struct implement a constructed interface `Check<A: int>` for concrete byte, short and int arguments and for a forwarded generic owner argument whose binder name differs from the interface's; the full owner target is instantiated, so ordinary dispatch, witness calls, a generic holder forwarding its own argument and a bound interface reference keep every argument, result and sign. Proposal 026 §9.2, §14.2 I.
- [ ] **15-1-36-constructedInterfaceMarkerRejected** (E; blocked on ticket ccf0, beta does not bind interface markers) — A method marker must designate the constructed interface actually implemented: a same-named interface with a different argument is rejected, and a method-owned parameter cannot turn a nongeneric owner's fixed implementation into `Check<V>` per call. Proposal 026 §9.2, §14.2 I.
- [x] **15-1-37-genericInterfaceMethodContract** (O, PASSING) — A generic interface method is implemented through binder mapping: same and renamed binders, owner plus method parameters (the owner substitutes first), unconstrained and explicit integer representations, class and struct receivers, with nonzero runtime arguments and results. Proposal 026 §9.3, §14.2 M.
- [x] **15-1-38-genericInterfaceMethodContractRejected** (E, PASSING) — A universal generic interface slot is not weakened or adapted: extra or missing unused binders, a nongeneric specialization, a different representation (including pointer-only occurrences), a wrong owner representation and missing or extra capability slots are rejected. Five generic-parameter or capability causes report `SEMANTIC_INTERFACE_GENERIC_CONTRACT_MISMATCH` and a wrong owner representation reports `SEMANTIC_INTERFACE_CONTRACT_MISMATCH` (new cause-specific codes from `validateSemanticInterfaceMethod`, each with a related pointer to the interface member), where this used to be the fallback `SEMANTIC_INVALID`. Proposal 026 §9.3, §14.2 M.

## 16. Abstract and virtual class hierarchies — `16-hierarchies/`

Sources: [S09] — Virtual Class Dispatch, Class Conformance; [S10] — Destructors, Base Initialization, Interface/Virtual Lifecycle; [S04] — Exact Overrides; [S06] — classtype.

### 16-1. Core contracts

- [ ] **16-1-01-abstractBaseConcreteOverride** (O) — A concrete derived class supplies an abstract slot and dispatches through a base reference.
- [ ] **16-1-02-abstractInstantiationRejected** (E) — Reject instantiation of a class whose abstract contract remains unimplemented.
- [x] **16-1-03-closestVirtualImplementation** (O, PASSING) — Root/middle/leaf objects choose the closest implementation through the same base call. Uses the current `virtual class`/`override` syntax (the old LOW030 source predated it, declaring `virtual`/`override` on methods without a `virtual class` receiver). Addition preserving LOW030 (virtual-dispatch part).
- [x] **16-1-04-inheritedVirtualWithoutOverride** (O, PASSING) — A derived class inherits the existing implementation without inventing a new semantic target. Tickets 04e5, dba9: a sealed derived class that overrides nothing dispatches an inherited virtual method (including a void virtual call statement) through both the derived and the base pointer, and calls an inherited ordinary method. Ticket 900d: fields of a visible base class are read and written through the derived pointer and through `this` in a derived method (the instance-field visibility rule of the semantics docs).
- [ ] **16-1-05-overrideRequiresSlot** (E) — Override/sealed methods require an inherited virtual/abstract slot.
- [ ] **16-1-06-sealedOverrideStopsReplacement** (E) — A later derived method cannot override a sealed slot.
- [ ] **16-1-07-virtualSignatureExactness** (E; PARTIAL) — Activated for exact parameter types and reference modes through an intermediate base. Errors identify the changed parameter and retain the inherited declaration as related data. Calling specs, selector shape and constof relationships remain explicit unverified dimensions of this reserved purpose.
- [ ] **16-1-08-constructionSetsDynamicVtable** (O) — Selected construction and new initialize the correct dynamic dispatch state before documented observable use.
- [ ] **16-1-09-baseBeforeDerivedInitialization** (O) — Base state is initialized before derived construction uses it.
- [ ] **16-1-10-virtualDestructorOrder** (O) — Deleting through a base pointer invokes the derived destruction chain in the documented order.
- [ ] **16-1-11-missingRootDestructorSlot** (E) — A derived destructor cannot introduce destruction that the hierarchy root vtable cannot represent.
- [ ] **16-1-12-destructorOverrideMarker** (E) — A derived virtual destructor must use override/sealed as required.
- [ ] **16-1-13-abstractDestructorRequirement** (E) — A concrete derived class must implement the inherited abstract destructor.
- [ ] **16-1-14-nullVirtualDelete** (O) — Deleting null avoids both vtable access and destructor/free calls.
- [ ] **16-1-15-mixedExternInheritance** (E) — Ordinary/extern inheritance cannot cross the prohibited ownership/layout boundary.
- [ ] **16-1-16-baseConstructorCall** (O) — A derived constructor's `base(...)` call runs the selected base constructor before the derived body. GAP: beta rejects `base(...)` as an unresolved name; the feature is not implemented.
- [ ] **16-1-17-baseMethodCall** (O) — `base.method(...)` in an override calls the base implementation, not the override itself. GAP: beta rejects `base.method()` as an unresolved name; the feature is not implemented.

## 17. Construction, storage, deletion, and allocators — `17-lifecycle/`

Sources: [S10] in full; [S05] — Construction and Retention; [S14] — Aggregate Arguments/Trailing Initializers.

### 17-1. Core contracts

- [x] **17-1-01-constructorSelection** (O, PASSING) — Source constructor overload/default binding is preserved through expanded argument lowering.
- [ ] **17-1-02-constructorMissingArgument** (E) — Missing required arguments are diagnosed before allocation/lowering.
- [ ] **17-1-03-lifecycleDeclarationPlacement** (E) — Reject out-of-scope lifecycle declarations and unsupported ordinary callable ascription.
- [ ] **17-1-04-destructorReturnRejected** (E) — Destructors cannot return values.
- [x] **17-1-05-generatedDefaultConstruction** (O, PASSING) — Permitted default construction initializes source fields and needed interface/virtual state. A struct holding another struct by value, two levels deep, default-constructs its nested fields inline and independently per instance (ticket 6be0); nested struct fields are stored inline in the lowered aggregate.
- [ ] **17-1-06-structDefiniteAssignment** (E) — Every required struct field must be initialized before constructor completion.
- [ ] **17-1-07-fixedStructNoCopy** (E) — A fixed struct cannot gain implicit value copying or by-value transport.
- [ ] **17-1-08-copyableStructFieldRestriction** (E) — An ordinary copyable struct cannot contain a direct class/fixed-struct field.
- [ ] **17-1-09-selectedConstructionNoAllocation** (O) — Constructing into a declared/assigned destination uses that storage without allocator traffic.
- [x] **17-1-10-stackallocInstanceDelete** (O, PASSING) — Deletion runs the stack-allocated instance's destructor without freeing stack storage.
- [ ] **17-1-11-stackallocArrayStorage** (O) — Dynamic stack array accesses preserve length and neighboring sentinels.
- [x] **17-1-12-positionalInitializerOrder** (O, PASSING) — Positional entries follow declaration order and omitted fields receive their permitted defaults. Ticket bc8d: full, short and empty positional initializers in a declaration, an assignment and a return value; omitted fields read as zero (docs 18: `{ 1, 2, 3 }` is the positional initializer list). Ticket 786c: a nested positional initializer fills a struct-typed field (`{ { 7, 8 }, 6 }`), a short nested list zeroes the rest of that field, and `nested.inner = { 5 }` replaces the whole field.
- [x] **17-1-13-namedInitializerMapping** (O, PASSING) — Named entries select the intended fields regardless of declaration position. Ticket bc8d: out-of-order designated items in a declaration, an assignment and a return value; an omitted field reads as zero, and an assignment from an initializer reads the target's previous contents (`target = { .first = target.second, .second = target.first }` swaps them) because the struct is built in a hidden local first.
- [x] **17-1-14-mixedInitializerRejected** (E, PASSING) — Reject mixed named/positional or invalid duplicate/member initializer forms under the documented rules. Ticket bc8d: one initializer each that mixes named and positional items (`SEMANTIC_MIXED_INITIALIZER_ITEMS`), names a missing field (`SEMANTIC_UNKNOWN_INITIALIZER_FIELD`), sets a field twice (`SEMANTIC_DUPLICATE_INITIALIZER_FIELD`) and has too many positional items (`SEMANTIC_EXCESS_INITIALIZER_VALUE`). A value of the wrong type for its field still reports only `semantic analysis failed`.
- [ ] **17-1-15-trailingInitializerOrder** (O) — Constructor arguments run once, construction completes once, then initializer writes occur in source order.
- [ ] **17-1-16-initializerSetterCall** (O) — Property/indexed targets invoke their setter; expanded components remain part of the one constructed value.
- [ ] **17-1-17-noncopyableFinalDestination** (O) — A fixed/non-copyable object is initialized in final storage without an intermediate copy.
- [x] **17-1-18-newAllocationSequence** (O, PASSING) — A logging allocator and constructor distinguish allocation/default initialization from user construction. The object is deleted within the allocator that created it (`within (allocator) { delete item; }`).
- [ ] **17-1-19-constructorFailureRelease** (O) — A failing constructor releases only initialized/owned resources and does not return a usable object.
- [x] **17-1-20-ordinaryDeleteOrder** (O, PASSING) — Destruction precedes exactly one deallocation through the matching owner path. The object is deleted within the allocator that created it (`within (allocator) { delete item; }`).
- [ ] **17-1-21-nullDeleteNoop** (O) — Null pointer deletion calls neither destructor nor free.
- [ ] **17-1-22-arrayDeleteOwnership** (O) — Array deletion frees the backing allocation once, independently of copied borrowed views.
- [ ] **17-1-23-withinExpressionContext** (O) — An explicit within expression selects the allocator for its wrapped operation.
- [x] **17-1-24-withinBlockRestoration** (O, PASSING) — Nested within blocks restore the outer context after exit. Two allocators with distinct log codes: `new` and `delete` inside the inner block go through the inner allocator, and `new` and `delete` after the block go through the outer one again (`10 101 20 102 202 50 10 103 203 40 201 40`).
- [ ] **17-1-25-withinImplicitForwarding** (O) — A within parameter forwards through allocating helpers under the permitted policy.
- [ ] **17-1-26-explicitWithinMissing** (E) — Explicit policy does not silently insert a fallback allocator.
- [ ] **17-1-27-withinDefaultOptIn** (O) — Explicit within(default) selects default behavior despite an enclosing custom context.
- [ ] **17-1-28-withinParameterRules** (E) — Reject parameter defaults and within used as a call-argument modifier.
- [x] **17-1-29-retainedAllocatorInitialized** (O, PASSING) — this.allocator is set before the constructor body for selected, stack, and heap construction. Addition preserving EXP008. Expected output corrected to the semantics: the object and the probe each allocate (`10`, `10`), the probe is freed (`40`) before the constructor logs `101`, and the final delete frees the object (`40`). The object is deleted within the allocator that created it (`within (allocator) { delete item; }`).
- [x] **17-1-30-retainedAllocatorDelete** (O, PASSING) — A later owning delete, made within the allocator that created the object, runs the destructor and releases the object through that allocator. Addition preserving EXP008. The object is deleted within the allocator that created it (`within (allocator) { delete item; }`).
- [ ] **17-1-31-retainedDerivedAllocation** (O) — A derived class forwards the root allocator and frees the full object pointer once.
- [ ] **17-1-32-retainedAllocatorPlacement** (E) — Reject retained declarations outside one lifecycle-root class constructor, including shadow/extern/derived cases.
- [ ] **17-1-33-retainedAllocatorCollision** (E) — Existing allocator fields and duplicate retained parameters do not silently change generated storage.
- [ ] **17-1-34-retainedAllocatorAssignment** (E or W) — Source assignment to the provenance field is diagnosed; severity must follow the resolved permitted policy.
- [ ] **17-1-35-lifecycleAllocatorPairing** (E) — Retained parameterless destruction and ordinary within destruction cannot be mismatched.
- [ ] **17-1-36-externLifecycleRequired** (E) — Extern allocation/deletion requires explicit constructor/create and destructor surfaces.
- [ ] **17-1-37-externInstanceFieldsRejected** (E) — An extern class cannot gain ordinary Camp instance fields or non-extern lifecycle bodies.
- [ ] **17-1-38-legacyInitRejected** (E) — Removed init syntax receives the documented storage-choice migration diagnostic.
- [x] **17-1-39-secondAliasDelete** (O, PASSING) — Deleting a second local alias of a heap object runs its destructor and releases the allocation once. Addition resolving the Phase 18 alias-deletion finding.

### 17-2. Source helpers and allocator syntax

- [ ] **17-2-01-lifecycleSourceHelpers** (E; GAP: beta reports only the first collision, with a generic SEMANTIC_INVALID, and nothing for a static field) — Reject a member whose symbol collides with a generated lifecycle helper (`<Type>_create`, `<Type>_destroy`): a method named `create` or `destroy`, or a static field named `create`; an instance field with the same name is valid. The helpers are not callable from Camp source (`Counter_create` is not a Camp symbol; a Camp consumer uses `new`/`delete`), so the earlier output golden that called them was retired. Bootstrap BUG-198 covers the symbol collisions it does not yet diagnose. Activate once beta emits a cause-specific diagnostic at each colliding member.
- [x] **17-2-02-withinContextGrammar** (C, PASSING) — Distinguish within parameters, expression contexts, and block contexts in source syntax. Addition preserving SYN006.
- [x] **17-2-03-legacyWithinArgumentRejected** (E, PASSING) — Reject passing within as a call argument and identify the supported allocator-context form. Addition preserving ERR002.
- [x] **17-2-04-allocationNullSkipsConstructor** (O, PASSING) — A failing custom allocator prevents constructor execution and does not produce a spurious release. Addition preserving EXP008.
- [x] **17-2-05-storageModifierPlacement** (E, PASSING) — Reject storage modifiers applied to declaration kinds that do not permit them. Addition preserving SEM057.

## 18. Shadow classes — `18-shadow/`

Sources: [S15] in full. These tests exercise the shadow object model independently of ordinary class allocation. Use source-defined hooks when possible; external provider tests are P entries.

### 18-1. Core contracts

- [ ] **18-1-01-shadowBaseIdentity** (O) — A shadow pointer/upcast preserves the non-shadow base object identity.
- [ ] **18-1-02-shadowDeclarationRules** (E) — Reject missing base, sealed shadow, shadow destructor, and a visibly virtual/abstract first non-shadow base.
- [ ] **18-1-03-shadowHookSelection** (O) — Ordinary and visible out-of-scope hooks are selected through normal lookup.
- [ ] **18-1-04-shadowHookShape** (E) — Getter constness/escaped result and setter mutable receiver/single escaped argument obey the exact hook contract.
- [ ] **18-1-05-shadowHookAmbiguity** (E) — Missing or multiple usable hooks fail at the source hook/base surface.
- [ ] **18-1-06-shadowInstallBeforeBody** (O) — Base creation and zeroed shadow installation happen before the shadow constructor observes its fields.
- [ ] **18-1-07-shadowExpandedConstructorArgs** (O) — An expanded argument does not cause lowering to rediscover the wrong constructor by ABI argument count.
- [ ] **18-1-08-shadowConstructorArity** (E) — Missing/wrong source arguments are not silently forwarded to base creation.
- [ ] **18-1-09-shadowDirectStorageRejected** (E) — Selected construction and stackalloc cannot directly construct shadow objects.
- [ ] **18-1-10-shadowFieldAccess** (O) — Field read/write goes through shadow data while this remains the base object pointer.
- [ ] **18-1-11-shadowConstFieldWrite** (E) — A const receiver produces a const shadow-data view.
- [ ] **18-1-12-shadowInheritedPrefix** (O) — Base and derived shadow methods observe inherited/appended fields in one most-derived allocation.
- [ ] **18-1-13-shadowSingleAllocation** (O) — A logging allocator/hook proves derived initialization creates one base object and one shadow block, without helper replacement.
- [ ] **18-1-14-shadowInterfaceReceiver** (O) — Interface thunks recover the original base/shadow receiver from a slot in shadow data.
- [ ] **18-1-15-shadowVirtualDispatch** (O) — Shadow virtual methods use shadow vtable state independently of the non-shadow base layout.
- [ ] **18-1-16-deleteShadowOnly** (O) — delete shadow frees its data but does not destroy the base object or clear the hook automatically.
- [ ] **18-1-17-deleteShadowSelectedAllocator** (O) — Explicit stored allocator selection supplies the matching free path; no implicit retention is invented.
- [ ] **18-1-18-deleteShadowScope** (E) — Reject deletion from static/non-shadow/out-of-scope helper or nested callable contexts.
- [ ] **18-1-19-shadowFieldAfterDelete** (E) — An obvious same-body field access after delete shadow is rejected.
- [ ] **18-1-20-shadowNameCollisionWarning** (W) — A local named shadow does not change deletion meaning and receives the documented warning.
- [ ] **18-1-21-shadowCleanupMissingWarning** (W) — No reachable declaration-scope delete shadow produces a warning, not an error.
- [ ] **18-1-22-shadowAllocatorMismatchWarning** (W) — Default deletion after a custom within constructor receives the documented warning.
- [ ] **18-1-23-shadowInterfaceInvalidation** (A; EXCLUDED — owning-module evidence) — Preserve the specified invalidation contract; do not execute a dangling interface pointer as an O test or require unpromised runtime detection.
- [ ] **18-1-24-shadowExternBaseCreation** (P/O) — A native/external base create path is used without injecting Camp layout.
- [ ] **18-1-25-shadowExportedHooks** (P/O) — A downstream shadow class derives through the exported owner hook surface.
- [ ] **18-1-26-shadowApiWithoutHooks** (P/E) — An API that erases shadow because hooks are unexported cannot be used for shadow inheritance.
- [ ] **18-1-27-shadowUncheckedDowncast** (E) — A raw base pointer is not implicitly proven to be a shadow instance merely because hooks exist.

## 19. Ordinary statements and explicit error channels — `19-statements/`

Sources: [S01] — Flow Analysis; [S14] — Conditions, Discard, Labels/Goto; [S02] — Thrown Slots; [S05] — Returns. Basic statement/error rules omitted from detailed supplements are sourced explicitly to [L18] and [L09].

### 19-1. Core contracts

- [ ] **19-1-01-blockLocalScope** (O) — Nested local scopes select the intended variables and preserve outer values.
- [ ] **19-1-02-emptyAndExpressionStatements** (O) — Empty statements have no effect; expression statements retain their side effects.
- [x] **19-1-03-ifElseSelection** (O, PASSING) — True/false and nested else branches execute only the selected statements.
- [x] **19-1-04-whilePretest** (O, PASSING) — Zero iterations and repeated condition evaluation follow pre-test loop semantics.
- [ ] **19-1-05-doWhilePosttest** (O) — The body executes before the first condition, including initially false conditions.
- [ ] **19-1-06-forEvaluationOrder** (O) — Initialization, condition, body, and increment occur in the documented loop order.
- [ ] **19-1-07-forLocalScope** (E) — A loop-initializer local is not visible outside its scope.
- [ ] **19-1-08-forOmittedClauses** (O) — Grammar-permitted omitted clauses still allow termination via a source break.
- [ ] **19-1-09-foreachArrayOrder** (O) — Empty/nonempty arrays iterate in index order with explicit or inferred element type.
- [x] **19-1-10-breakNearestTarget** (O, PASSING) — Nested loop/switch breaks leave the nearest applicable construct: a `while` inside a case, a switch inside a `while` (the loop continues), and a switch inside a switch. Output matches the bootstrap (ticket 6f25). `for`, `do` and `foreach` loops are not covered because beta does not lower them yet.
- [ ] **19-1-11-continueNearestLoop** (O) — Continue inside nested control reaches the correct loop continuation, including the for increment.
- [ ] **19-1-12-invalidLoopTransfer** (E) — Break/continue outside an eligible construct are rejected.
- [x] **19-1-13-switchSelectedCase** (O, PASSING) — Integral/enum selection reaches the intended case or default: `int`, `byte`, `char`, `long`, enum and value-newtype selectors, grouped labels, a constant-expression label, no matching label without a default, an empty body, and a selector evaluated exactly once. Output matches the bootstrap (ticket 6f25). Not covered: unqualified enum labels (beta cannot infer the target type yet, see 03-3-05), and invalid selectors or labels (19-1-15).
- [x] **19-1-14-switchFallthrough** (O, PASSING) — Deliberate fallthrough and explicit break have distinguishable behavior: a section without `break` runs into the next, `default` takes part in fallthrough at the end or in the middle, and a local declared in a section is usable there. Labels inside a nested block of the switch body join the same dispatch and fallthrough (ticket 8f23). Output matches the bootstrap (ticket 6f25).
- [x] **19-1-15-invalidSwitchCase** (E, PASSING) — Invalid case labels fail: a bool or string selector, an int label on an enum selector, a label of another enum, an enum label on an int selector, and a non-constant label each report their own cause at the exact selector or label (ticket 8f23). The bootstrap reports the same six errors. Not covered: duplicate case labels (ticket dee9, owner ruling pending), and `case`, `default` or `break` outside a switch (19-1-12).
- [ ] **19-1-16-voidReturn** (O) — Early return from void suppresses subsequent work without a value.
- [x] **19-1-17-valueReturn** (O, PASSING) — The selected return value is evaluated once and propagated to the caller.
- [ ] **19-1-18-returnContractRejected** (E) — Wrong value type/void form or a missing required return path is diagnosed.
- [ ] **19-1-19-gotoForwardBackward** (O) — Visible same-function labels support forward/backward jumps with the expected visit sequence.
- [ ] **19-1-20-invalidGotoTarget** (E) — Missing/duplicate labels or unavailable function-local targets are diagnosed.
- [ ] **19-1-21-throwWritesError** (O) — Throw sets the compatible caller-provided slot and exits the throwing path.
- [ ] **19-1-22-successDefaultsError** (O) — Successful calls produce the default error value rather than leaving stale error state.
- [ ] **19-1-23-directCatchArgument** (O) — Existing and call-site-declared catch targets receive the error for ordinary source inspection.
- [ ] **19-1-24-errorPropagation** (O, GAP) — An uncaught compatible error passes through a caller's thrown channel. GAP: lowering does not support `throw` (`UNSUPPORTED_LOWERING`, "Unsupported method body syntax"), so the golden cannot observe an error passing through yet. Forwarding through the caller's own `thrown` parameter (`int propagated(int v, thrown int error) { return parse(v); }`) now lowers and runs like the bootstrap (tix 435f); the thrown slot is still passed by value, as for `catch` arguments, until `throw` lowering gives it write semantics. The accepted forms (propagated `thrown`, generic forward, `catch` argument, try/catch) stay in `camp_api_semantics_tests.camp` until then.
- [x] **19-1-25-unhandledErrorRejected** (E, PASSING) — A throwing call with no catch or compatible propagation destination is rejected. Addition preserving SEM004. A direct `throw` in a function with no thrown channel is rejected alongside the call, with its related pointer.
- [ ] **19-1-26-thrownTypeMismatch** (E) — Incompatible error types do not become ordinary covariant output conversions.
- [x] **19-1-27-statusReturnErrorForm** (O, RETIRED) — Retired per user direction; the status-write and success-default facts it restated are already the combined scope of 19-1-21-throwWritesError and 19-1-22-successDefaultsError.
- [ ] **19-1-28-implicitErrorSlotName** (O) — The documented implicit error name and explicit names bind consistently after expansion.

### 19-2. Local assignment diagnostics

- [x] **19-2-01-localDefiniteAssignment** (E, PASSING) — Reject a local read before definite assignment without substituting an unrelated semantic error. Addition preserving SEM016.

## 20. Deferred: structured error handling and cleanup control flow — `20-cleanup/`

Sources: [S10] — Cleanup, Destruction; [S14] — Goto; [L09] — try/catch, finally, expression cleanup. These tests remain deferred with the known unfinished flow-control family. Direct error-slot calls remain in §19.

### 20-1. Core contracts

- [ ] **20-1-01-trySuccessPath** (O; DEFERRED) — Successful calls continue within the try body without entering its catch.
- [ ] **20-1-02-tryErrorTransfer** (O; DEFERRED) — A failing call skips subsequent try statements and supplies its error to the handler.
- [ ] **20-1-03-catchScope** (E; DEFERRED) — A catch-local error variable is unavailable after its handler.
- [ ] **20-1-04-catchTranslation** (O; DEFERRED) — A handler can translate the received error into the caller's declared error type.
- [ ] **20-1-05-nestedErrorHandling** (O; DEFERRED) — Nested handlers and outward propagation select the intended enclosing error destination.
- [ ] **20-1-06-finallyFallthrough** (O; DEFERRED) — Normal exit runs registered cleanup exactly once.
- [ ] **20-1-07-finallyReturn** (O; DEFERRED) — Return preserves the selected result while executing required cleanup.
- [ ] **20-1-08-finallyBreak** (O; DEFERRED) — Break cleans exited scopes without destroying resources belonging to the enclosing loop owner.
- [ ] **20-1-09-finallyContinue** (O; DEFERRED) — Continue cleans iteration-local resources and still reaches the next iteration.
- [ ] **20-1-10-finallyCaughtError** (O; DEFERRED) — Transfer to a catch cleans only scopes exited by that transfer.
- [ ] **20-1-11-finallyPropagatedError** (O; DEFERRED) — Outward error propagation executes registered cleanup before leaving.
- [ ] **20-1-12-bareFinallyScope** (O; DEFERRED) — A standalone finally registration belongs to its documented enclosing scope.
- [ ] **20-1-13-cleanupRegistrationOrder** (O; DEFERRED) — Nested resources are cleaned in the documented order on exit.
- [ ] **20-1-14-finallyDeleteAcquisition** (O; DEFERRED) — Expression cleanup retains the acquired resource once rather than reevaluating acquisition.
- [ ] **20-1-15-finallyPartialInitialization** (O; DEFERRED) — Only successfully initialized resources acquire cleanup obligations.
- [ ] **20-1-16-cleanupArgumentTiming** (O; DEFERRED) — Cleanup-method arguments observe values at cleanup time where the specification requires that timing.
- [ ] **20-1-17-invalidCleanupMethod** (E; DEFERRED) — A cleanup method with an incompatible receiver or arguments is rejected.
- [ ] **20-1-18-gotoCleanupBypass** (O; DEFERRED) — Goto follows the documented cleanup-bypass rule rather than silently behaving like structured exit.

### 20-2. Syntax-only coverage

- [x] **20-2-01-cleanupStatementGrammar** (C, PASSING) — Preserve try, catch, finally, and throw syntax independently of deferred execution support. Addition preserving SYN014.

## 21. Deferred: lambdas and owned callable contexts — `21-lambdas/`

Sources: [S07] — Lambdas through Context Deletion; [S04] — lambda constof restrictions; [S05] — capture lifetimes. Ordinary functions, method references, and ascription remain in §14.

### 21-1. Core contracts

- [ ] **21-1-01-captureFreeLambda** (O; DEFERRED) — A capture-free lambda converts to its compatible function target and executes.
- [ ] **21-1-02-capturingLambdaNeedsContext** (E; DEFERRED) — A capturing lambda cannot satisfy a context-free function shape.
- [ ] **21-1-03-scopedLambdaCapture** (O; DEFERRED) — A scoped capture refers to original local storage and observes subsequent mutation.
- [ ] **21-1-04-escapedLambdaCapture** (O; DEFERRED) — An escaped capture preserves its permitted captured value after the producing scope exits.
- [ ] **21-1-05-lambdaParameterCapture** (O; DEFERRED) — A captured parameter follows the same storage and lifetime rules as the corresponding local.
- [ ] **21-1-06-lambdaReceiverCapture** (O; DEFERRED) — Captured this continues to designate the source receiver.
- [ ] **21-1-07-expandedLambdaCapture** (O; DEFERRED) — Capturing an expanded value preserves all its components through later invocation.
- [ ] **21-1-08-lambdaCaptureEscape** (E; DEFERRED) — An escaped context cannot retain a pointer whose proven lifetime is too short.
- [ ] **21-1-09-lambdaTargetInference** (E; DEFERRED) — A lambda lacking the required target shape receives a diagnostic instead of an invented signature.
- [ ] **21-1-10-lambdaConstofScope** (E; DEFERRED) — Lambda constof anchors obey their own signature restrictions rather than capturing outer anchor identities.
- [ ] **21-1-11-lambdaAllocatorRetention** (O; DEFERRED) — A logging allocator proves escaped context release uses the allocator retained at creation.
- [ ] **21-1-12-ownedDelegateDeletion** (O; DEFERRED) — Deleting an owned delegate releases its context once without invoking its target.
- [ ] **21-1-13-onceVoidCleanup** (O; DEFERRED) — An owning once callable releases its context after its void body finishes.
- [ ] **21-1-14-onceResultCleanup** (O; DEFERRED) — A result-bearing once callable preserves the result before releasing its context.
- [ ] **21-1-15-contextDeletionSyntax** (E; DEFERRED) — Unsupported context-deletion syntax is rejected rather than accepted as an ownership operation.

### 21-2. Syntax-only coverage

- [x] **21-2-01-lambdaExpressionGrammar** (C, PASSING) — Preserve expression/block lambda parameter and body syntax independently of deferred capture lowering. Addition preserving SYN015.

## 22. Deferred: async, await, resumers, and postpone — `22-async/`

Sources: [S08] — every normative section; [S07] — Async Callable Values; [S05] — suspension lifetime facts.

### 22-1. Core contracts

- [ ] **22-1-01-asyncCompletionResult** (O; DEFERRED) — Completion carries the single logical source result and preserves its expanded components.
- [ ] **22-1-02-asyncCompletionError** (O; DEFERRED) — Async error completion reaches the declared error destination without fabricating a successful result.
- [ ] **22-1-03-asyncInvalidOutputs** (E; DEFERRED) — Unsupported ordinary out parameters or multiple logical result shapes are rejected.
- [ ] **22-1-04-awaitOutsideAsync** (E; DEFERRED) — Await is rejected outside its permitted async context.
- [ ] **22-1-05-awaitedCallContinuation** (O; DEFERRED) — Code after await runs only when completion resumes the method.
- [ ] **22-1-06-inlineAsyncCompletion** (O; DEFERRED) — Inline completion sees initialized frame state and resumes exactly once.
- [ ] **22-1-07-delayedAsyncCompletion** (O; DEFERRED) — Deferred completion restores live locals and follows the correct continuation.
- [ ] **22-1-08-asyncFrameAllocator** (O; DEFERRED) — A custom allocator proves frame allocation and final release use the selected retained allocator.
- [ ] **22-1-09-asyncSuspendedLifetime** (E; DEFERRED) — Borrowed values that cannot survive suspension are rejected.
- [ ] **22-1-10-asyncPrepLifetime** (E; DEFERRED) — A prepared temporary cannot be retained across suspension beyond its permitted lifetime.
- [ ] **22-1-11-noawaitBodyRestriction** (E; DEFERRED) — A noawait async body cannot contain an await site.
- [ ] **22-1-12-noawaitPlacement** (E; DEFERRED) — The noawait marker is rejected outside its documented declaration positions.
- [ ] **22-1-13-noawaitNoResumer** (O; DEFERRED) — A noawait body does not require or invoke a resumer merely because its surface is async.
- [ ] **22-1-14-awaitwithParameter** (O; DEFERRED) — The designated ordinary parameter supplies the resumer object.
- [ ] **22-1-15-awaitwithInvalidPlacement** (E; DEFERRED) — Invalid parameter kinds and multiple designated resumer parameters are rejected.
- [ ] **22-1-16-receiverResumerDefault** (O; DEFERRED) — A supported receiver supplies the default resumer when no explicit designation overrides it.
- [ ] **22-1-17-freeAsyncResumerRequired** (E; DEFERRED) — An awaiting free function without a suitable explicit resumer is rejected.
- [ ] **22-1-18-resumeAsyncOrdinaryShape** (O; DEFERRED) — A compatible ordinary resumeAsync receives and invokes the escaped once continuation.
- [ ] **22-1-19-resumeAsyncAsyncShape** (O; DEFERRED) — The supported async-void resumer shape schedules the continuation through its documented path.
- [ ] **22-1-20-resumerSignatureRejected** (E; DEFERRED) — Incorrect result, thrown, callback, or lifetime shape fails resumer validation.
- [ ] **22-1-21-resumerAmbiguity** (E; DEFERRED) — Ambiguous applicable resumer methods produce a diagnostic.
- [ ] **22-1-22-resumerExtensionLookup** (O; DEFERRED) — An eligible extension resumer participates in the documented selection path.
- [ ] **22-1-23-manualAsyncCompletion** (O; DEFERRED) — A manual async call uses its explicit completion callback without implicit await/resumer handling.
- [ ] **22-1-24-tailAwaitResult** (O; DEFERRED) — An eligible tail-await result is delivered correctly through the caller's completion.
- [ ] **22-1-25-tailAwaitCleanup** (O; DEFERRED) — Pending cleanup or incompatible context prevents forwarding from bypassing required work.
- [ ] **22-1-26-postponeCaptureOnce** (O; DEFERRED) — Receiver and supplied arguments are evaluated when postponing, once, not when invoking.
- [ ] **22-1-27-postponeDefaultArguments** (O; DEFERRED) — Omitted defaults are bound in the documented canonical parameter order.
- [ ] **22-1-28-postponeContextRelease** (O; DEFERRED) — Invocation of the postponed once callable releases owned context after use.
- [ ] **22-1-29-postponeAwaitwithArgument** (O; DEFERRED) — An awaitwith-marked parameter remains an ordinary captured argument in the postponed call.
- [ ] **22-1-30-postponeUnsupportedNamedForm** (E; DEFERRED) — The explicitly unsupported named-argument form is diagnosed rather than silently reordered.

### 22-2. Syntax-only coverage

- [x] **22-2-01-asyncExpressionGrammar** (C, PASSING) — Preserve async type and await expression syntax independently of deferred execution support. Addition preserving SYN013,SYN015.

## 23. Deferred: iterator types, generators, and iterator foreach — `23-iterators/`

Sources: [S02] — iterator shape expansion; [S05] — generator lifetime facts; [S06] — generic stack storage and capability persistence; [S07] — iterator callable context. [L14] fills the generator/protocol surface not fully enumerated in those supplements. Conflicting generic guide examples are listed in §25.

### 23-1. Core contracts

- [ ] **23-1-01-iteratorTypeShape** (E; DEFERRED) — Reject missing/multiple yielded types, misplaced or repeated thrown slots, and in-shaped yields.
- [ ] **23-1-02-plainIteratorReturn** (O; DEFERRED) — Returning an iterator from an ordinary function does not turn that function into a generator.
- [ ] **23-1-03-generatorNeedsYield** (E; DEFERRED) — A generator requires a yield or yield break statement.
- [ ] **23-1-04-generatorReturnRejected** (E; DEFERRED) — A generator cannot use ordinary return to terminate or yield a value.
- [ ] **23-1-05-generatorParameterKinds** (E; DEFERRED) — Retained generator parameters cannot be in, out, or trailing thrown parameters.
- [ ] **23-1-06-generatorLazyBody** (O; DEFERRED) — Creating generator state captures arguments and defaults without executing its body.
- [ ] **23-1-07-generatorYieldSequence** (O; DEFERRED) — Successive advances resume after each yield and produce the intended values.
- [ ] **23-1-08-generatorYieldBreak** (O; DEFERRED) — Yield break terminates without producing another value.
- [ ] **23-1-09-generatorYieldType** (E; DEFERRED) — A yielded expression must match its declared logical yielded type.
- [ ] **23-1-10-generatorCallerView** (O; DEFERRED) — A yielded view tied to permitted caller storage remains valid during consumption.
- [ ] **23-1-11-generatorLocalViewRejected** (E; DEFERRED) — A yielded span into unpromised generator-local storage is rejected.
- [ ] **23-1-12-generatorRetainedReceiver** (O; DEFERRED) — Instance generator this remains the original receiver across yields.
- [ ] **23-1-13-structIteratorLifetime** (E; DEFERRED) — Caller-owned state cannot outlive the scoped values it retains.
- [ ] **23-1-14-classIteratorLifetime** (E; DEFERRED) — Heap-state generators reject scoped retained parameters or receivers.
- [ ] **23-1-15-structIteratorStorage** (O; DEFERRED) — Caller-owned generated state supports manual next and in-place cleanup without heap allocation.
- [ ] **23-1-16-classIteratorAllocation** (O; DEFERRED) — A custom allocator observes allocation and destruction of opaque generator state.
- [ ] **23-1-17-iteratorCurrentStorage** (O; DEFERRED) — Manual next writes the caller's current slot and returns whether it produced a value.
- [ ] **23-1-18-iteratorCallableCleanup** (O; DEFERRED) — Calling the iterator value with a null current slot follows the low-level cleanup path.
- [ ] **23-1-19-iteratorForeachContinue** (O; DEFERRED) — Continue advances once without repeating the previous item.
- [ ] **23-1-20-iteratorNormalCleanup** (O; DEFERRED) — Exhausting an iterator runs its registered cleanup once.
- [ ] **23-1-21-iteratorBreakCleanup** (O; DEFERRED) — Early break performs iterator cleanup without consuming remaining elements.
- [ ] **23-1-22-iteratorReturnCleanup** (O; DEFERRED) — Returning from a consuming function performs its required iterator cleanup.
- [ ] **23-1-23-iteratorFailureCleanup** (O; DEFERRED) — Failure during advance propagates through the thrown slot and cleans state once.
- [ ] **23-1-24-iteratorLocalCatch** (O; DEFERRED) — A local handler receives an advance-time error rather than a fabricated construction-time error.
- [ ] **23-1-25-iteratorExpandedYield** (O; DEFERRED) — Array or another permitted expanded yield preserves all current-value components.
- [ ] **23-1-26-iteratorNominalContract** (O; DEFERRED) — A named iterator callable contract invokes and cleans its compatible implementation.
- [ ] **23-1-27-rawFunctionNotIterator** (E; DEFERRED) — A similar raw function shape does not implicitly acquire iterator protocol semantics.
- [ ] **23-1-28-genericIteratorStackStorage** (O; DEFERRED) — Void-represented current values use explicit sized stack storage where required.
- [ ] **23-1-29-genericIteratorMissingStorage** (E; DEFERRED) — A generic local requiring explicit storage cannot rely on an ordinary implicit-size declaration.
- [ ] **23-1-30-genericIteratorCapabilities** (O; DEFERRED) — Saved sizeof/vtableof capabilities still drive copy/dispatch correctly after suspension.
- [ ] **23-1-31-genericIteratorReinitialization** (E; DEFERRED) — Stack-backed erased storage invalidated by suspension is not reused before required reinitialization.

### 23-2. Generated declarations and syntax

- [x] **23-2-01-iteratorGeneratedCollision** (E, PASSING) — An authored declaration colliding with a source-visible generated iterator helper is diagnosed. Addition preserving EXP006.
- [ ] **23-2-02-iteratorGeneratedSourceCalls** (O; DEFERRED; iterators/generators are an explicitly out-of-scope language feature for BETA-013 — EXP003 retired without replacement, see BETA-013 progress) — Source-visible iterator state/next helpers support the documented direct and sugared calls.
- [ ] **23-2-03-iteratorGeneratedAvailability** (O; DEFERRED; iterators/generators are an explicitly out-of-scope language feature for BETA-013 — EXP004 retired without replacement, see BETA-013 progress) — Generated iterator declarations inherit source availability for direct calls.
- [x] **23-2-04-iteratorDeclarationGrammar** (C, PASSING) — Preserve iterator type flavors and yield/yield-break syntax independently of deferred execution support. Addition preserving SYN013,SYN014.

## 24. Attributes, diagnostics, API contracts, and non-language boundaries — `24-attributes/`

Sources: [S11] — Symbol Names, Symbol Collisions, Attributes, API Headers; [S12] — C Reserved Identifiers and Symbol Emission; [L19] — attribute surface.

Sources: [S11] — API Header Model through API Versus ABI Inspection; relevant originating semantic section supplies the behavioral rule.

Sources: [S11] — Metadata View Model, Metadata IDs, Doc Comment Translation, Property Metadata, Stubs, Type/Function Object Details, Capability Parameters.

Sources: [S13] — all diagnostic sections; [S01] — collection, validation, diagnostics. Do not snapshot incidental internal IDs or machine-specific paths.

Sources: [S01] — Test Declarations, factory expansion and skip semantics; [S11] — Test Attributes; [S13] — Test And Coverage Diagnostics. These concern compiling Camp test programs, not the test implementation of an unrelated language feature.

Sources: [S12] — Target Definition Resolution through Objective-C Capability Boundary; [S01] — pipeline phase contracts. Source-language capability checks are already in §2.

### 24-1. Symbol identity and source attributes

- [ ] **24-1-01-symbolAttributePlacement** (E) — A symbol override is accepted only on its documented declaration kinds.
- [ ] **24-1-02-symbolIdentityCollision** (E) — Distinct declarations resolving to the same external symbol receive the ordinary collision diagnostic.
- [ ] **24-1-03-symbolofMetadataUse** (P/O) — A permitted metadata symbol reference resolves the intended declaration for a consumer.
- [ ] **24-1-04-symbolofRuntimeRejected** (E) — A metadata-only symbol expression cannot be used as an ordinary runtime value.
- [ ] **24-1-05-symbolofUnresolvedTarget** (E) — An unresolved symbol reference identifies its source operand in the diagnostic.
- [ ] **24-1-06-nativeSymbolSpelling** (A; EXCLUDED — owning-module evidence) — Check documented namespace/type/receiver prefixes and explicit overrides in emitted native identities.
- [ ] **24-1-07-generatedSymbolDerivation** (A; EXCLUDED — owning-module evidence) — Generated lifecycle and expansion helper identities follow their documented owning-symbol rules.
- [ ] **24-1-08-nativeReservedNames** (A; EXCLUDED — owning-module evidence) — Reserved C identifiers are handled by the documented native naming policy without semantic collisions.
- [ ] **24-1-09-attributeArgumentValidation** (E) — Attribute arguments requiring constants or specific declaration operands reject incompatible expressions.

### 24-2. Producer/consumer contracts

- [ ] **24-2-01-apiNamespaceReconstruction** (P/O) — Imported public declarations reconstruct qualified source lookup without inheriting producer using directives.
- [x] **24-2-02-apiGenericCapabilities** (P/O, PASSING) — An imported generic declaration retains carrier and capability obligations through a concrete call: `sizeof(T)` and `typenameof(T)` arguments are supplied by the consumer, a `long<Tone>` instantiation names its payload and keeps its integer width, and a written `void<Pair>` result of a generic arrives in consumer storage. An imported struct implementing an imported interface supplies its `vtableof` witness to an imported generic (`readThrough<Stored>`) and converts to the imported interface (bootstrap fix for BUG-294); output `8, 80, 84, 8, 1, 87, 15, 25`. Addition for BETA-016 Phase 6.
- [ ] **24-2-03-apiCallableContracts** (P/O) — Imported callable defaults, lifetime anchors, and constof relationships preserve source-call behavior.
- [ ] **24-2-04-apiInterfaceDispatch** (P/O) — Consumer interface dispatch uses producer slot declarations, inheritance, and defaults correctly.
- [ ] **24-2-05-apiRetainedAllocator** (P/O) — A consumer destroys a producer-created retaining class without supplying or accessing its private allocator.
- [ ] **24-2-06-apiInlineConstants** (P/O) — Imported constants participate in source constant evaluation rather than requiring a runtime definition.
- [ ] **24-2-07-apiEnumIdentity** (P/O) — Imported enums retain their values, underlying type, and nominal source identity.
- [ ] **24-2-08-apiAsyncSurface** (P/O, deferred; DEFERRED) — Consumers see the async source signature while callable completion behavior matches its expanded ABI.
- [ ] **24-2-09-apiGeneratedVisibility** (P/E) — Hidden helpers and generated bookkeeping do not become unintended callable public source declarations.

### 24-3. Metadata and documentation artifacts

- [ ] **24-3-01-metadataViewFiltering** (A; EXCLUDED — owning-module evidence) — Export/public/all views include documented declarations and required referenced-type stubs.
- [ ] **24-3-02-metadataSourceAbiSeparation** (A; EXCLUDED — owning-module evidence) — Source signatures and physical ABI expansion remain distinguishable and internally linked.
- [ ] **24-3-03-metadataStableIdentity** (A; EXCLUDED — owning-module evidence) — Semantic IDs and origin links survive the documented serialization/consumption boundary.
- [ ] **24-3-04-metadataRequirements** (A; EXCLUDED — owning-module evidence) — Availability predicates and inherited requirements survive metadata export without changing meaning.
- [ ] **24-3-05-metadataPropertyFamily** (A; EXCLUDED — owning-module evidence) — Concrete property overloads and accessor relationships are represented without synthetic prep overloads.
- [ ] **24-3-06-metadataTypeDetails** (A; EXCLUDED — owning-module evidence) — Type records retain base/interface, member, generic, visibility, and source-shape facts required by consumers.
- [ ] **24-3-07-metadataCallableDetails** (A; EXCLUDED — owning-module evidence) — Function records preserve modifiers, defaults, result/output shape, and capability parameter identities.
- [ ] **24-3-08-docCommentTranslation** (A; EXCLUDED — owning-module evidence) — Supported documentation constructs and parameter/return links translate to the documented metadata fields.
- [ ] **24-3-09-docCategoryInheritance** (A; EXCLUDED — owning-module evidence) — File/type/member category and extension documentation rules retain their specified precedence.
- [ ] **24-3-10-docOverloadWarnings** (W; EXCLUDED — owning-module evidence) — Ambiguous or misplaced overload documentation yields the documented warning without changing program meaning.

### 24-4. Diagnostic precision and recovery

- [x] **24-4-01-unknownNameRange** (E, PASSING) — An unknown reference identifies the relevant source name with the documented diagnostic family. Wired the already-computed `SemanticBodyDiagnosticCode.UNRESOLVED_NAME` (previously dropped by the service's body-diagnostic dispatch loop, falling back to a whole-function generic SEMANTIC_INVALID) through to a new cause-specific `SEMANTIC_UNRESOLVED_NAME` diagnostic naming the precise identifier span. Retires ERR005.
- [ ] **24-4-02-invalidMemberRange** (E) — A missing member or selected overload identifies the member/call surface rather than an unrelated enclosing declaration.
- [x] **24-4-03-missingTokenRecovery** (E, PASSING) — A missing delimiter reports its insertion boundary and preserves useful following diagnostics.
- [x] **24-4-04-malformedDeclarationRecovery** (E, PASSING) — Recovery reaches an independent subsequent declaration without cascading fabricated errors.
- [ ] **24-4-05-primaryErrorSuppression** (E) — A failed binding does not produce misleading downstream conversion or lowering errors.
- [ ] **24-4-06-expandedSourceRange** (E) — A failure in generated expansion points back to the authored declaration or expression.
- [ ] **24-4-07-warningDoesNotFailProgram** (W) — A documented warning is emitted while the valid executable retains its normal behavior.
- [ ] **24-4-08-diagnosticStableFields** (A; EXCLUDED — owning-module evidence) — Severity, code, primary range, and related locations retain their documented API representation.
- [ ] **24-4-09-lspDiagnosticMapping** (A; EXCLUDED — owning-module evidence) — Editor diagnostic coordinates and severity map correctly from compiler diagnostics.

### 24-5. Test attributes and test-build semantics

- [ ] **24-5-01-testAttributePlacement** (E) — Test-only markers reject unsupported declaration placement.
- [ ] **24-5-02-testFunctionNotCallable** (E) — A test declaration cannot be called or captured as an ordinary source function.
- [ ] **24-5-03-testonlyProductionIsolation** (P/E) — Production code cannot depend on declarations omitted from production by test-only rules.
- [ ] **24-5-04-testModuleOwnership** (A; EXCLUDED — owning-module evidence) — Test discovery assigns imported and local test declarations to the correct owning module.
- [ ] **24-5-05-factoryChildNames** (A; EXCLUDED — owning-module evidence) — Factory-generated children use their testname values and retain independent identities.
- [ ] **24-5-06-factoryDeclarationPlacement** (E) — A factory marker on a member, local function, or other unsupported declaration is rejected; signature validity remains a runner concern.
- [ ] **24-5-07-skipBodySuppression** (A; EXCLUDED — owning-module evidence) — Skip retains required factory/argument processing while suppressing the skipped test body.
- [ ] **24-5-08-factoryParentRules** (A; EXCLUDED — owning-module evidence) — Parent/factory nesting and result-reporting follow the documented parent-child contract.
- [ ] **24-5-09-testnameParameterRules** (E) — testname rejects unsupported parameter types/positions and duplicate designated parameters.
- [ ] **24-5-10-factoryIndirectInvocation** (A; EXCLUDED — owning-module evidence) — A test-mode factory call through an ordinary callable retains child reporting and runtime parent rules.
- [ ] **24-5-11-factoryFailedChildContinuation** (A; EXCLUDED — owning-module evidence) — A failed child marks its parent failed but does not prevent later child calls or parent cleanup.
- [ ] **24-5-12-testRunnerSignatureDiagnostic** (A; EXCLUDED — owning-module evidence) — Runner-only signature constraints remain runner diagnostics rather than invented ordinary compiler restrictions.

### 24-6. Target and backend infrastructure

- [ ] **24-6-01-targetDefinitionResolution** (A; EXCLUDED — owning-module evidence) — Base and variant definitions merge through the documented chain and reject invalid/ambiguous selection.
- [ ] **24-6-02-targetConfigurationIsolation** (A; EXCLUDED — owning-module evidence) — Target/configuration choices do not mutate another compilation's capability environment.
- [ ] **24-6-03-invalidProgramNoEmission** (A; EXCLUDED — owning-module evidence) — Emission does not proceed with an invalid semantic model or publish partial successful output.
- [ ] **24-6-04-nativeExpandedAbi** (A; EXCLUDED — owning-module evidence) — The native backend emits the specified physical parameter/return/field shapes without changing source semantics.
- [ ] **24-6-05-nativeHeadersAndLinkage** (A; EXCLUDED — owning-module evidence) — Headers and shared/static/executable linkage expose only their documented symbols and dependency requirements.
- [ ] **24-6-06-nativePrimitiveSpelling** (A; EXCLUDED — owning-module evidence) — Natural-width types and supported primitive spellings agree with the selected native target.
- [ ] **24-6-07-instrumentationPreservesMeaning** (A; EXCLUDED — owning-module evidence) — Optional instrumentation preserves evaluation and control-flow semantics; no coverage execution is requested by this audit.

### 24-7. Executable and intrinsic language contracts

- [ ] **24-7-01-executableEntryMissing** (E; SKIPPED — no artifact-mode selection in beta yet) — An executable project with no valid entry receives an entry diagnostic; a library does not require main. ERR003 retired with no replacement: the beta compiler cannot yet select executable vs. library output mode at all, so this cannot be exercised target-neutrally; not ready to test until that capability exists.
- [ ] **24-7-02-executableEntrySignature** (E; SKIPPED — no artifact-mode selection in beta yet) — An exported executable entry with a void result is rejected without depending on a beta status enum. Changed from active (artifact-gap-annotated) to skip, and ERR006 retired with no replacement: the beta compiler cannot yet select executable vs. library output mode at all, so this cannot be exercised target-neutrally; not ready to test until that capability exists.
- [x] **24-7-03-logRecordOrdering** (O, PASSING) — Distinct intrinsic log records preserve call order before an observable nonzero result. Addition preserving RUN002.
- [x] **24-7-04-logScalarRendering** (O, PASSING) — Declared boolean, signed, unsigned, and hexadecimal intrinsics render representative values canonically. Addition preserving SEM038,LOW023,LOW025.
- [x] **24-7-05-logTextRendering** (O, PASSING) — String and counted UTF-8 intrinsic calls render their respective inputs and preserve record boundaries. Addition preserving RUN003,LOW022,LOW024,LOW029. Covers a `string`-typed variable through both intrinsics and a mutable `char[]` array through the counted intrinsic. The fixture supplies `getLength(overload string this)` because the suite has no standard library.
- [x] **24-7-06-logDeclarationRejected** (E, PASSING) — An extern matching a reserved log symbol but declaring an invalid signature is rejected. Addition preserving SEM039.
- [x] **24-7-07-logSymbolMatching** (O, PASSING) — Explicit symbol aliases bind intrinsics while nonmatching symbols remain ordinary functions. Addition preserving SEM040,SEM063.
- [ ] **24-7-08-externWrapperCall** (O) — A generic wrapper calls a named native function with correct argument/result transport; use real explicit provider inputs. RUN006 retired with no replacement: generics are erased in Camp, so calling an extern through one is no different from any other call site — not a distinct test surface. RUN006 itself was also invalid as written: `T: integer` is not a real constraint (the beta self-hosted binder accepts it as an undocumented, spec-disagreeing alias — see the new outstanding finding), and it implicitly converted the erased `T` argument to `int` without a cast, which the reference compiler correctly rejects.
- [ ] **24-7-09-unexportedEntrySignature** (E; SKIPPED — no artifact-mode selection in beta yet) — An unexported executable entry with a void result is rejected in its own golden. Changed from active (artifact-gap-annotated) to skip, and ERR004 retired with no replacement: the beta compiler cannot yet select executable vs. library output mode at all, so this cannot be exercised target-neutrally; not ready to test until that capability exists.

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

[L04]: ../../../../../dev/docs/language/04-everyday-types-values-text-arrays-and-optionals.md
[L06]: ../../../../../dev/docs/language/06-functions-methods-and-callables.md
[L09]: ../../../../../dev/docs/language/09-errors-cleanup-and-ownership-flow.md
[L10]: ../../../../../dev/docs/language/10-names-imports-visibility-and-symbols.md
[L11]: ../../../../../dev/docs/language/11-enums-newtypes-and-inline-constants.md
[L14]: ../../../../../dev/docs/language/14-iterators-foreach-and-generated-sequences.md
[L18]: ../../../../../dev/docs/language/18-expressions-statements-and-operators-reference.md
[L19]: ../../../../../dev/docs/language/19-attributes-documentation-comments-and-metadata-hints.md
[S01]: ../../../../../dev/docs/semantics/01-binding-analysis-and-lowering-pipeline.md
[S02]: ../../../../../dev/docs/semantics/02-expanded-forms-and-abi-shapes.md
[S03]: ../../../../../dev/docs/semantics/03-conversions-raw-carriers-and-fence-casts.md
[S04]: ../../../../../dev/docs/semantics/04-constof-and-signature-compatibility.md
[S05]: ../../../../../dev/docs/semantics/05-lifetime-analysis-and-flow-facts.md
[S06]: ../../../../../dev/docs/semantics/06-generics-erasure-and-capabilities.md
[S07]: ../../../../../dev/docs/semantics/07-callable-lowering-and-context-ownership.md
[S08]: ../../../../../dev/docs/semantics/08-async-resumption-lowering.md
[S09]: ../../../../../dev/docs/semantics/09-interface-vtables-and-dynamic-dispatch.md
[S10]: ../../../../../dev/docs/semantics/10-construction-destruction-and-allocation.md
[S11]: ../../../../../dev/docs/semantics/11-metadata-api-surface-and-symbols.md
[S12]: ../../../../../dev/docs/semantics/12-target-capabilities-and-c-emission.md
[S13]: ../../../../../dev/docs/semantics/13-diagnostics-source-ranges-and-error-quality.md
[S14]: ../../../../../dev/docs/semantics/14-core-expression-statement-and-access-semantics.md
[S15]: ../../../../../dev/docs/semantics/15-shadow-classes-and-foreign-extension.md
