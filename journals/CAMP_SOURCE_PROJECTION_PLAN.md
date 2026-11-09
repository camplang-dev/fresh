# Camp Source Projection: Assessment and Implementation Plan

Status: accepted, 2026-11-08. The intent below is the owner's, and decisions
D1–D13 are approved (Section 9). Implementation is under way; Section 13
records the progress. Read Section 12 before starting a phase. Removal trigger: fold the accepted decisions into
the canonical plans, the semantics documents and the golden standard, then delete
this file when the last phase closes.

## 1. Intent

A metadata serializer prints a module's `camp.api` metadata as Camp source:
declarations only, no code. Its purpose is to test the **metadata**: that it is
accurate and complete. It does not test expansion or lowering.

Owner decisions on the projection (2026-11-08):

- **One form only: the Camp form.** No lowered or expanded output mode.
- **No compiler-generated declarations.** Generated symbols do not appear.
- **Expandable constructs stay in Camp form.** Iterators and async functions
  print as they are written (`struct iter`, `async`). Arrays, optionals,
  callable values and `thrown` print as source types.
- **Visibility is the only option:** exported declarations only, or exported
  and public declarations.
- **Class layout is not exposed** at either level.
- **Declarations print in source order. Modifiers and attributes print in one
  canonical order** (Section 7.3).
- **Spec-defined generated symbols are tested by use.** When we need to know a
  generated symbol exists, an ordinary `output` golden accesses it.
- **Golden rules change only slightly** (Section 6).
- **D1–D13 are accepted as recommended,** except D3, which the folding decision
  below replaces, and D8, which is amended because Camp has no `alignof`.

Owner decision on constant values (2026-11-08):

- **Fold every constant value at build time, wherever it can be evaluated:** in
  metadata and throughout the build.
  - This covers inline constants, enum values, parameter defaults, attribute
    arguments, and every constant subexpression in a body.
  - A value that depends on runtime, or on AOT or materialization facts
    (configuration flags, layout, architecture), keeps its expression form.
  - Every part of that expression that can be evaluated at build time is still
    folded.
- **Enum members always carry their value in the metadata,** including members
  whose value is implicit.
- **Build-wide constant folding is a prerequisite** of this plan.

Further owner rulings (2026-11-08, after the first assessment):

- **`@awaitwith` and `@noawait` are not caller information.** They are
  implementation-only instructions to the compiler. The projection omits both
  from the extern declarations it prints (semantics 08 already says API headers
  omit them; the resumer stays an ordinary parameter). The metadata may keep
  them as source attributes, and the conformance self-check ignores them
  (Section 7.6).
- **P4 is approved:** edit the bootstrap semantics documents (semantics 11, 12
  and 14) in Phase 0. No bootstrap parity work follows from it unless the
  bootstrap's API output must match the new folding rule (D13).
- **BUG-537, BUG-538 and BUG-539 will be fixed in the bootstrap before
  implementation starts.** BUG-538 is the form G11(c) takes today.
- **The implementer always uses the Release bootstrap `dev/bin/campc`.** If a
  newer Release build is needed, the implementer may build it before Phase 1
  without asking.
- **G10 is handled as it falls out.** It depends on tickets `72ed` and `3290`
  (Section 5).
- **The new printer's file names are the implementer's call,** within the
  collision note in 7.4.

## 2. Summary

- **The projection meets the testing requirements.** Expected files are Camp
  declarations, readable without knowing the schema. Because the output is
  valid Camp, it can check itself. It must re-analyze, project again to the same
  text, and conform to the original image (Section 7.6).
- **Constant folding is the first piece of work** (Section 4), and it is
  substantial. Beta has two separate evaluators, and neither is used to emit
  folded code. Lowering emits arithmetic on constants as written. The
  inline-constant evaluator bakes the selected target's `sizeof` into a value,
  which breaks both the folding rule and B7.23's portable-WIR criterion.
  Defaults and attribute arguments are stored only as source text. The
  semantics documents currently say lowering emits constant expressions "as
  written", so they need amending.
- **The printer is straightforward. The rest of the work is completing the
  metadata.** Besides values, the image has no documentation, no constant or
  global types, no type-level generic constraints, and empty member visibility
  for exported types (Section 5).
- **It supports the open B7.23 gate.** That gate requires compiled-package
  consumers to see what source consumers see, and portable WIR with no
  selected-target facts. Folding with residual target-dependent expressions,
  plus complete `camp.api` values, serves both.

## 3. What exists today

This was checked against beta `9870eead` and a Debug `campc` on macOS (built
before the last three commits; the metadata findings were re-run on it on
2026-11-08 and still held). The probe inputs are in `beta/tmp/p115/` (ignored).
Probe with a freshly built beta `campc`. Beta itself is always built with the
Release bootstrap `dev/bin/campc`.

- **Commands.** `campc metadata emit INPUT --output FILE`, `campc metadata json
  INPUT` and `campc api compare A B` exist. The input is a single `.camp` file
  or a metadata `.wir` image. A `.campbuild` is not accepted.
- **Schema.** `camp.api` 1.3 has 19 tables. Several already have value columns:
  - `value.source_value` (STRING32) and `value.evaluated_bits` (U64);
  - `parameter.default_value` (STRING32);
  - `attribute.value` (STRING32).
- **Views.** Each declaration row has participation bits. The SOURCE bit marks
  authored declarations, and the PUBLIC bit marks both `public` and `export`
  declarations. Generated declarations carry the GENERATED flag. The visibility
  column separates `export` from `public`.
- **Reader, JSON projection and conformance.**
  - `readCampMetadata` gives per-table accessors over the mapped image.
  - `writeCampMetadataJson`'s sink, options and result shape is the template for
    the new writer.
  - `api compare` matches declarations by stable key and reports differences.
- **Harness.** Four modes: `tokens`, `cst`, `output` and `errors`. A project
  golden compiles in process through `CompilerService.compileRequest`.
- **Bootstrap.** It writes an `_api.camp` with `export extern` forms. It is a
  spelling reference only and not an oracle.

## 4. Prerequisite: build-wide constant folding

### 4.1 What beta does today

| ID | Finding | Evidence |
|---|---|---|
| F1 | There are two evaluators. They overlap, and neither is general. | The inline-constant and enum evaluator (`camp-semantics/src/camp_constant_bind.camp`) re-parses initializer source text with its own small parser. It handles integer, boolean, null and text kinds, casts, `sizeof` and references to other constants. The body fold (`camp_constant_fold.camp`) walks syntax trees, but its results feed only literal typing and overflow diagnostics. It does not fold `float` or `double`. |
| F2 | Lowering does not fold. | WIR code entries: `return 14;` has 2. `return 2 + 3 * 4;` has 6. `int x = 2 + 3 * 4;` has 9. `A + 3 * 4` with `inline int A = 2;` has 6. `(int)E.R + 8` has 5. |
| F3 | Named constants and enum values are folded within their own definitions, then inlined. Implicit enum values are computed (`evaluateImplicitEnumValue`). Neither reaches the metadata. | `inline int B = 3 * 4;` arrives as 12, and `R = Q + 5` as 6. The metadata VALUE table holds fields only (G2, G3). |
| F4 | `sizeof` inside an inline constant is evaluated against the selected target and stored as a literal. | `inline nuint PB = sizeof(nuint) * 8;` gives the same WIR as the literal `64` (3 entries). The body form `(int)(sizeof(nuint) * 8)` keeps the `sizeof` (5 entries). The evaluator's own doc says "Target-dependent sizeof values are materialized through the selected target façade." |
| F5 | Parameter defaults and attribute arguments are kept only as source text. | `parameter.default_value` is `'3'` for `int b = 3`, with no evaluated form. `attribute.value` holds raw argument text. |
| F6 | The specification says the opposite of the new rule. | `dev/docs/semantics/14` "Lowering": "Lowering emits the expression as written; … C evaluates the emitted expression". `dev/docs/semantics/12`: native emission folds `configured(...)` only at C emission, and an emitter should "consume the analyzer's computed constant value". `dev/docs/semantics/11` "Inline Constants": "The constant evaluator should remain intentionally small". |

### 4.2 Target design

- **One evaluator.** It works over bound expression trees and replaces the
  text-based evaluator (F1). It computes a value for every expression node it
  can:
  - **Fully folded:** kind, type and value. Integer, boolean, character, null,
    text, and `float` or `double` with IEEE-754 semantics and a single rounding
    at each conversion, as semantics 14 already specifies.
  - **Residual:** the expression, with every foldable subexpression replaced by
    its value.
- **What is foldable:**
  - literals and named inline constants;
  - enum members, explicit and implicit;
  - unary, binary and conditional operators on foldable operands;
  - short-circuit operators with a folded left operand;
  - casts between types whose width is the same on every target;
  - constant text and interpolation of constant text, where semantics 14
    already allows it.
- **What stays residual:**
  - `sizeof` and layout facts of a type whose size depends on the target (D8);
  - arithmetic and casts involving `nint`, `nuint` or pointer widths;
  - `configured(...)` and configuration flags;
  - anything evaluated at run time.

  A residual expression keeps its folded parts, so `sizeof(nuint) * (4 + 4)`
  becomes `sizeof(nuint) * 8`.
- **Diagnostics.** Overflow and shift errors are reported from the same
  evaluator, as now. For a residual expression whose overflow depends on the
  target, D9 decides between checking against every target in the catalog at
  build time and deferring the check to materialization.
- **Lowering.**
  - A fully folded expression is emitted as one constant.
  - A residual expression is emitted with its folded parts as constants and the
    rest as instructions, or as a WIR constant expression, which Waystone
    already supports (CONST_EXPR with a SIZEOF kind). Its target-dependent
    value is then settled at materialization.
  - The WIR stays target-agnostic. This fixes F4.
- **Metadata.**
  - Enum members get VALUE rows, all of them, with the evaluated value.
  - Inline constants get VALUE rows with their type and either the folded value
    or the residual expression.
  - Static fields and globals get VALUE rows with their type.
  - Parameter defaults and attribute arguments store the folded text.
  - The representation is decided by D10.
- **Specification.** Semantics 14 "Lowering", semantics 12 (emission folding)
  and semantics 11 (constant evaluator scope) must be amended to the new rule
  (P4).

### 4.3 Evidence

- **`api` goldens show the folded values directly:**
  - every enum member's value;
  - a constant written as an expression, such as `B = 3 * 4`, printed as `12`;
  - a residual such as `sizeof(nuint) * 8`;
  - a default that refers to a constant, printed as its value;
  - an attribute argument that is a constant expression.
- **`output` goldens** keep checking that folded and unfolded paths compute the
  same results. The existing value, overflow and conversion goldens in groups
  03 and 10 must keep passing unchanged.
- **Lowering shape is not visible to a golden.** Owner-module `@test` tests in
  `camp-lowering` assert it, per the standard's rule for facts no fixture
  observes:
  - a folded expression emits one constant;
  - a residual keeps exactly its target-dependent part;
  - no selected-target value appears in portable WIR.

## 5. Metadata gaps the projection would expose

| ID | Finding | Evidence | Severity |
|---|---|---|---|
| G1 | Documentation is never emitted. Doc comments are lexer trivia only. | `///` on `Point` and `sum` gave 0 documentation rows. | High. It is a feature of its own. |
| G2 | Enum members have no values in metadata. | `GREEN = 5` and `AB = A \| B` are lost. Closed by Section 4. | High |
| G3 | Inline constants, static fields and globals have no type and no value. | `export inline int LIMIT = 40;` has neither. Closed by Section 4. | High |
| G4 | Parameter attributes are recorded on the callable, with no parameter reference. | `@awaitwith` has `owner_parameter = null`. | Medium |
| G5 | Declaration-level attributes are not emitted. | Attribute rows come only from `signatures.getAttribute`. | Medium |
| G6 | A static class looks like an ordinary class (no static flag; reads PUBLIC). | `static class Util` has kind 5, flags 0 and visibility 2. | Medium |
| G7 | Type-level generic parameters have no GENERIC rows. | `struct Box<T>` has none; `pick<T>` has one. | Medium |
| G8 | A constructor's declaration row is named `public`. | `public Box(int side)` gives declaration name `public`. | Low; a symbol-naming bug. |
| G9 | Members of an exported type are FILE_PRIVATE and outside the PUBLIC view. | `Point.x`, `Point.y` and `Shape.area` have visibility 0 and participation 17. | High; D2 rules that struct fields print at the struct's level. |
| G10 | Export projections are never emitted. | The PROJECTION table has 0 rows. Beta accepts only `export Std::X`; every other projection form fails analysis. Tickets `72ed` (implement projections) and `3290` (validation coverage) are open. | Medium. Blocked on `72ed`: close the metadata and printer side only after beta can analyze the form. |
| G11 | Robustness bugs (a)–(c), below this table. | Exit 139; bare status 10. | Medium for tooling. (a) and (b) closed in Phase 2. |
| G12 | The metadata commands do not accept `.campbuild` input. | `openCampCliMetadataInput` handles only `.camp` and `.wir`. | Medium. Closed in Phase 2. |
| G13 | Declaration rows are ordered by key hash. | Rows interleave owners. | None; the printer orders by source position. |
| G14 | Top-level functions are recorded with callable kind METHOD. | `count`, `later` and `main` have kind 2. | Low |

The G11 robustness bugs:

- (a) `metadata emit` and `metadata json` crash on a source with semantic
  errors.
- (b) `campc analyze` prints only "status 10", with no diagnostic text, for
  some errors.
- (c) An `extern async` declaration with `@awaitwith` gives the same bare
  status 10 failure. This is now bootstrap BUG-538 (the generated API of an
  exported async function with a resumer parameter is rejected by its own
  consumers), to be fixed before implementation. The projection does not print
  `@awaitwith`, so it does not depend on the fix.

Related observation, not in scope: a package WIR from `campc build` carries no
`camp.api` set. B7.23 and B6.9 need that; this plan projects from analysis or
metadata-only images.

Plan-status note: B6.8 is checked, but its emission of complete docs and values
is not met in current output. The fixes go under B7.23 (D7).

## 6. Rule and specification changes

| ID | Rule today | Where | Amendment |
|---|---|---|---|
| P1 | The golden standard bans metadata and API golden modes, among others. | `journals/standards/factorytest-golden-testing.md` | Allow one more mode, `api`: the Camp source projection of a module's export or public declarations, with the self-checks in 7.6. All other bans stay, including lowered-Camp. |
| P2 | "No … metadata or WIR snapshots"; 24-3 rows are EXCLUDED. | `camp-testsuite/CHECKLIST.md` contract | Add evidence code `M`: a Camp source projection, not a snapshot. Reclassify the Camp-visible 24-3 rows (7.7). 24-3-02 and 24-3-03 stay excluded. |
| P3 | No textual Camp projection is named. | Architecture plan §10.5 | Name the Camp source projection beside Camp JSON, as a requested projection that is never a dependency input. |
| P4 | Lowering emits constant expressions as written, emission folds `configured(...)`, and the constant evaluator stays small. | `dev/docs/semantics/14` "Lowering"; `semantics/12` "Requirement-Aware Native Emission" and inline constants; `semantics/11` "Inline Constants" | State the new rule: fold everything foldable at build time, with residual expressions for target, configuration and runtime facts. These are bootstrap repository documents. The edit is approved (D13): make it in Phase 0. |

## 7. Projection design

### 7.1 What is printed

- **Declarations.** A declaration prints when it is authored (SOURCE
  participation and no GENERATED flag) and visible at the chosen level.
  - At `export`: `export` declarations and the members they expose.
  - At `public`: `public` and `export` declarations and the members they
    expose.
- **Members of a visible type.**
  - Fields of a by-value struct: printed at the struct's level (D2).
  - Interface methods and enum members: always printed.
  - Class instance fields: never printed. A class is printed as an `extern`
    class with its visible methods, constructors, destructor, properties and
    static members.
  - Static class: printed as a container only when it holds a visible member,
    with no visibility of its own.
- **Values** are printed from the metadata's folded values (Section 4):
  - every enum member as `NAME = value`, implicit members included;
  - inline constants as their value, or their residual expression;
  - parameter defaults and attribute arguments as their folded value or
    residual expression.
- **Types** are spelled as source spells them, with the visibility projection
  semantics 11 requires: a hidden `V` in `void<V>` or `C<V>` prints as `void*`
  or `C`.
- **Never printed:**
  - compiler-generated declarations, including the hidden callable generated
    for a lambda (it has no metadata row), the async completion parameter and
    async frames, and the state types of iterators;
  - class layout;
  - native or ABI names, except an authored `@symbol`;
  - `internal` and file-private declarations;
  - bodies.

### 7.2 Output style

- **Header.** No module identity, version, path or fingerprint.
- **Namespaces.** One namespace prints as a file-level `namespace X;`. Several
  print as namespace blocks with qualified cross-namespace references.
- **Order.** Declarations and members print in source order.
- **Layout.** Tabs and Allman braces, per `camp-coding-style.md`. One blank line
  between top-level declarations and between members that have doc comments.
- **Bodies and `extern`.** No bodies. Callables, constructors, destructors and
  classes print with `extern`, so the text re-parses (D1). Structs, interfaces
  and enums print in full.
- **Resumer parameters.** `@awaitwith` and `@noawait` are not printed on an
  `extern async` declaration (D4). They are implementation-only, and the
  language rejects `@awaitwith` on an extern declaration. The resumer prints as
  an ordinary parameter.
- **Availability.** `requires (EXPR)` on its own line above the declaration,
  printed from the normalized condition DAG. Each declaration prints its own
  effective condition. The spelling of the DAG's XOR node must be confirmed
  against the configuration-expression grammar.
- **Literals** (D11):
  - integers: decimal, with a leading `-` when negative and no suffix where the
    declared type fixes the type;
  - `true`, `false` and `null`;
  - characters and text: Camp literals with canonical escapes;
  - floating: shortest round-trip form, with `f` for `float`.

  Inside a residual expression, a literal keeps the suffix it needs to keep its
  natural type.
- **Documentation.** `///` lines above the declaration, before any `requires`.
  Records print in a fixed order: summary, remarks, type parameters, parameters,
  returns, exceptions, examples, then the remaining kinds in schema order.

### 7.3 Canonical modifier and attribute order

No style guide fixes a modifier order. Beta's parser accepts most orders but
enforces three:

- a parameter mode before its lifetime or `const` (`out escaped`, `in const`);
- `extern` before a result type's `escaped`;
- `requires` before attributes.

The order below follows those constraints and the dominant usage in beta
sources: `public static` (139), `public inline` (195), `public override` (24),
`sealed escaped` (9 to 5) and `extern escaped` (218).

**Declarations**, top to bottom and left to right:

1. `///` documentation lines.
2. `requires (EXPR)`, on its own line.
3. Attributes, one per line, sorted by name.
4. Visibility: `export` or `public`.
5. `extern`.
6. `static`.
7. Inheritance: `abstract`, `virtual`, `override` or `sealed`.
8. `shadow`.
9. `inline`.
10. The kind:
    - For a type: storage (`fixed`, then `escaped`), then the keyword.
    - For a callable: `async` if present, then the result type (step 12). A
      generator's result is `struct iter T` or `class iter T`.
11. Name, generic parameter list, base list and implementation marker.
12. Type qualifiers, wherever a type is spelled: lifetime (`escaped`, `scoped`
    or `unscoped`), then `const` or `constof(...)`, then `volatile`, then the
    type.

**Parameters**, left to right:

1. Attributes, sorted by name.
2. One mode: `in`, `out`, `thrown`, `overload` or `prep`.
3. Type qualifiers, as declaration step 12.
4. Type, name, then `= default`.

The receiver comes first. A trailing `within allocator` comes last. Parameters
otherwise keep their source order, which is part of the signature.

Example, after Section 4 and G9 are done: the `public` projection of a variant
of the `m1.camp` probe.

```camp
namespace Demo;

/// A point.
export struct Point
{
	int x;
	int y;

	/// Sums the fields.
	public extern int sum();
}

export enum Color: ushort
{
	RED = 0,
	GREEN = 5,
	BLUE = 6,
}

export inline int LIMIT = 40;

export inline nuint POINTER_BITS = sizeof(nuint) * 8;

export interface Shape
{
	int area();
}

export extern class Box: Shape
{
	public extern Box(int side, int scale = 40);

	public extern int area(): Shape;
}

export extern class Loop
{
	public extern void resumeAsync(escaped once void() continuation);
}

export extern struct iter int count(int n);

export extern async int later(int value, Loop* loop);

requires (DEBUG)
@symbol("demo_debug")
export extern void debugOnly();
```

Here `BLUE = 6` is an implicit value made explicit. `POINTER_BITS` stays
residual because `sizeof(nuint)` depends on the target, though a source `(4 + 4)`
would print as `8`. If the source wrote `int scale = LIMIT`, the default prints
as `40`.

### 7.4 Components and APIs

   **Name collision:** `camp-metadata/src/camp_metadata_source_project.camp`
   already exists. It is the emitter, from bound source semantics to a metadata
   image (`emitCampSourceMetadataWir`), the opposite direction from this plan.
   Do not extend it, and do not give the new files names that read as
   variants of it ("source_project", "source_projection"). The names below are
   the default; the implementer may change them.
1. **Text writer.** New: `camp-metadata/src/camp_source_text_writer.camp`. It
   takes token-level calls and owns the rules in 7.2 and 7.3. Keep it
   `internal`. When a code serializer starts, move it to the lowest module both
   can reference.
2. **Metadata walker.** New: `camp_metadata_camp_printer.camp`. It selects
   declarations by 7.1 and builds the owner tree in source order. It spells
   types through one recursive type printer, prints conditions from the DAG,
   and prints values from the folded value representation (D10).
3. **Public API.**
   ```camp
   public CampMetadataSourceResult writeCampMetadataSource(
       const byte[] imageBytes, CampMetadataTextSink* sink, CampMetadataSourceOptions options)
   ```
   - The options hold the visibility level, a documentation switch, and the
     byte and declaration bounds.
   - The sink generalizes the JSON sink rather than adding a second interface
     with the same methods.
4. **Service.**
   - Add `CompilerMetadataArtifact.copyCampSource(...)`, mirroring `copyJson`.
   - Add metadata emission for a project's root module, so goldens and the CLI
     project a module the way a build sees it.
5. **CLI.**
   ```text
   campc metadata camp INPUT [--visibility export|public] [--no-docs] [--output FILE]
   ```
   - It writes to stdout unless `--output` is given.
   - INPUT can be `.camp`, `.wir` or `.campbuild` (G12).
   - The default visibility is `public`.
6. **Error handling.** The metadata commands report diagnostics and fail
   cleanly on a source with errors (G11).

### 7.5 Harness mode

- **Directive.** `//!expected api` or `//!expected api export`, in a single-file
  golden or after `# ` in a project root. The default level is `public`.
- **What is projected.**
  - A single-file golden projects its own module.
  - A project golden projects its root module, so a producer whose surface is
    under test is the root of its own `api` golden.
- **Expected file.** `<stem>.expected.txt`.
- **Lifecycle.** Expected and actual handling follows the standard, unchanged.

### 7.6 Self-checks

These run on every `api` golden. A failed check fails the golden with its own
message.

1. **Re-analysis.** The projected text, analyzed as a standalone module with the
   same module identity, has no diagnostics.
2. **Idempotence.** Projecting the re-analyzed module at the same level gives
   the same text.
3. **Conformance.** `api compare` between the original image and the
   re-analyzed image reports no differences for the printed declarations. Value
   comparison must include folded values, so a wrong or missing value fails
   here (Phase 1 extends conformance to cover values). The comparison ignores
   `@awaitwith` and `@noawait` attribute rows, which the projection omits by
   design (D4), and nothing else.

### 7.7 Golden program and completeness

- **One concern per golden,** with `// Purpose:` and a `// Covers:` line naming
  the Camp facts shown.
- **Coverage lint.** A tracked script compares the union of `Covers:` lines
  against a list kept beside the printer, of every declaration kind, type form,
  modifier, parameter mode, attribute and value kind (folded and residual). It
  fails on any entry no golden covers.
- **Checklist mapping** (existing IDs, after P2):

| ID | Concern | Blocked by |
|---|---|---|
| 24-3-01 metadataViewFiltering | `export` versus `public` levels, member visibility, referenced types | G9 |
| 24-3-02, 24-3-03 | Stay excluded; owner-module unit tests | n/a |
| 24-3-04 metadataRequirements | `requires` on declarations and members, file-wide and enclosing combination | None |
| 24-3-05 metadataPropertyFamily | Getter, setter and overload families as written | None |
| 24-3-06 metadataTypeDetails | Bases, interfaces, members, generics, enum values and underlying type | Section 4, G6, G7, G9 |
| 24-3-07 metadataCallableDetails | Modifiers, folded defaults, results, `out`, `thrown`, `async`, `iter`, capabilities | Section 4, G4 |
| 24-3-08..10 | Documentation | G1 |

  New `api` goldens are needed for inline constants (folded and residual),
  globals, declaration attributes with constant arguments, and export
  projections. Ask for each ID (D6).
- **Generated symbols** are covered by `output` goldens that use them, never by
  `api` goldens.
- **No bootstrap oracle** for `api` goldens. Each header says so.

## 8. Phases

Each phase ends with targeted macOS runs only. Windows and Linux sweeps are the
owner's call.

| Phase | Work | Exit criteria | Size |
|---|---|---|---|
| 0 | Amendments P1–P4, including the bootstrap semantics edit. Tickets per gap (D7), including the G10 dependency on `72ed`. | Planning commit with the amendments. Tickets created with approval. Approved golden IDs recorded. | S |
| 1 | **Constant folding (prerequisite).** One tree-based evaluator replacing the text evaluator. Residual expressions for target, configuration and runtime facts. Lowering emits folded constants and target-agnostic residuals, which fixes F4. Metadata VALUE rows for enum members (all), inline constants, static fields and globals. Folded defaults and attribute arguments. Conformance compares values. | Owner-module lowering and metadata tests from 4.3 pass. Existing group 03 and 10 goldens pass unchanged. No selected-target value in portable WIR. | L |
| 2 | Text writer with the 7.2 and 7.3 rules; metadata walker, type and value printer; both visibility levels; `campc metadata camp` with `.campbuild` input (G12); clean failure on bad source (G11). | The probes print text that analyzes. Owner-module unit tests for ordering, spacing, type and value spelling. | M |
| 3 | Harness `api` mode with the three self-checks; pilot goldens 24-3-04 and 24-3-05. | The pilots pass. A deliberately broken printer fails a self-check. | M |
| 4 | Close G4–G10, each with an `api` golden; value goldens for Phase 1. | 24-3-01, 24-3-06, 24-3-07 and the approved value goldens pass. | L |
| 5 | Doc-comment pipeline (G1). | 24-3-08..10 reclassified and passing. | L |
| 6 | Coverage lint; checklist, standard, semantics docs and README sync. | The lint passes. Checklist rows and documents match. | S |

Before implementation starts, the bootstrap fixes for BUG-537, BUG-538 and
BUG-539 must have landed. If the Release `dev/bin/campc` then predates them or
any other fix the work needs, rebuild it before Phase 1; this is authorized.

Phase 2 does not depend on Phase 1 and can run alongside it. Phase 3's value
goldens, and every value-bearing golden after it, wait for Phase 1. Phase 5 can
run alongside Phase 4.

## 9. Decisions

Accepted (2026-11-08):

| ID | Decision |
|---|---|
| D1 | Print `extern` forms that re-parse. |
| D2 | Fields of a by-value struct print at the struct's level; class instance fields never print. |
| D3 | Replaced by the folding decision: values are folded wherever they can be evaluated at build time, and enum members always carry their value. |
| D4 | `@awaitwith` is omitted from an `extern async` declaration. |
| D5 | Attributes are sorted by name. |
| D6 | Reuse 24-3 IDs as mapped; ask per new ID. |
| D7 | One tix ticket per gap, under B7.23; creating them needs approval. |

Accepted (2026-11-08, second pass):

| ID | Decision |
|---|---|
| D8 | Only `sizeof` operands whose size is the same on every target fold at build time: fixed-width primitives and structs made only of them, if the layout rules are target-independent. Everything else stays residual. Camp has no `alignof`. |
| D9 | Overflow in a residual expression whose result width depends on the target is checked at build time against every target in the catalog, so errors stay at the source and portable WIR never fails to materialize. |
| D10 | Reuse `value.source_value`, `parameter.default_value` and `attribute.value` to hold canonical value text: a literal when folded, a residual expression otherwise. Use `value.evaluated_bits` for folded scalars, and a value flag for "folded" versus "residual". Bump `camp.api` to 1.4 and record the column meaning in the compatibility rule. |
| D11 | Decimal integers, shortest round-trip floats, canonical escapes, with suffixes only where a residual expression needs them (7.2). |
| D12 | Fold `float` and `double` with IEEE-754 semantics and the single rounding semantics 14 specifies, so build-time and run-time results are bit-identical. |
| D13 | The semantics edits (P4) are approved. File a bootstrap bug only if its API output must match the new folding rule; its C path already lets the C compiler fold. |

No decisions are open.

## 10. Risks

- **Folding changes code everywhere.** Phase 1 touches every lowering of a
  constant expression. Run the full macOS goldens once at the end of Phase 1,
  then only targeted groups afterwards.
- **Float folding.** It must match interpreter and target results bit for bit.
  Fold only where the rules of D12 hold.
- **Moving target.** Early `api` goldens will show missing information. Do not
  bless an expected file that omits a known fact.
- **Style churn.** Freeze 7.2 and 7.3 in Phase 2, before more than the pilots
  exist.
- **Single-file versus project analysis.** Project through the path the build
  uses (7.4 item 4).

## 11. Probe reference

- Probe directory (ignored): `beta/tmp/p115/`.
  - `m1.camp` and `m4.camp`: metadata coverage.
  - `f_*.camp`: folding. These are `lit`, `expr`, `const`, `constexpr`, `local`,
    `enum`, `szconst`, `szlit` and `szexpr`; compare the code entry count of
    section 19 in their `.wirs` disassembly.
  - `dump.py`: prints rows from `waystone metadata-json` output.
- Commands, run from `beta/tmp/p115/` (the `_DEBUG` paths are whichever
  freshly built beta `campc` and `waystone` you use; rebuild first):
  ```sh
  ../../projects/camp-compiler/bin/clang-macos-x64_DEBUG/campc metadata emit m1.camp --output m1.wir
  ../../projects/wstn-waystone/bin/clang-macos-x64_DEBUG/waystone metadata-json m1.wir > m1.raw.json
  python3 dump.py m1.raw.json
  ../../projects/camp-compiler/bin/clang-macos-x64_DEBUG/campc build f_szconst.campbuild -o f_szconst.wir
  ../../projects/wstn-waystone/bin/clang-macos-x64_DEBUG/waystone disassemble f_szconst.wir -o -
  ```

## 12. Notes for the implementer

Facts found while preparing the plan that are recorded nowhere else.

- **Order of work.** Phase 0 first. Phases 1 and 2 are independent and can
  overlap. Before Phase 1, confirm the bootstrap fixes for BUG-537, BUG-538
  and BUG-539 have landed, and rebuild the Release `dev/bin/campc` if it
  predates them (authorized; ask about nothing else in the bootstrap).
- **Tickets and approvals.** Creating tickets (D7) and adding new golden IDs
  (D6) still need approval; the decisions above do not authorize them.
  Tickets `72ed` and `3290` already cover G10; link them instead of creating
  new ones.
- **Row selection.** In the probe, authored declarations have an odd
  `participation` value and generated ones an even value, which matches the
  SOURCE bit being the low bit. Generated rows seen in the probe include
  `create`, `destroy`, `op_initnew`, `op_delete`, the interface thunk and
  vtable members, `getShape`, and every member of an iterator's state type.
  The hidden callable of a lambda has no row at all.
- **Async.** The metadata of an async function lists only its written
  parameters; the generated completion parameter is not in the PARAMETER table.
  The callable flags carry an async bit. Beta's `24-2-02` and `24-2-08`
  goldens already test exported API surfaces through a consuming project in
  `output` mode. The `api` goldens complement them and do not replace them.
  Semantics 08 ("Metadata And API") states that API headers omit `@awaitwith`
  and `@noawait` and that the resumer stays an ordinary parameter.
- **Probe state.** On the Debug build of 2026-11-07 the findings G8, G9 and
  G14 were reproduced unchanged, and no metadata change from B7.12 or B7.14
  alters the plan's claims. `campc metadata emit` still crashes on a source
  with errors (G11(a)); guard it in Phase 2 before the printer relies on it.
- **Golden rules.** `api` goldens are platform-independent and have no
  bootstrap oracle (7.7). Do not bless an expected file that omits a known fact
  (Section 10).
- **Verification.** Use targeted macOS runs while iterating. Full-suite and
  Windows or Linux sweeps are the owner's call, except the single full macOS
  golden run at the end of Phase 1 (Section 10).

## 13. Progress

### Phase 0 — amendments (2026-11-08)

Done:

- **P1** `journals/standards/factorytest-golden-testing.md`: fifth mode `api`, the
  new "Api mode" section with the three self-checks, the table row and the
  directive lists.
- **P2** `camp-testsuite/CHECKLIST.md`: evidence code `M`; 24-3-01, 04, 05, 06 and 07
  reclassified from excluded to M, with skipped placeholders created for them
  (existing reserved IDs, so no new-ID approval was needed). 24-3-02 and 24-3-03
  stay excluded; 24-3-08..10 stay excluded until Phase 5 (G1). The header
  counts changed from 736/30 to 741/25.
- **P3** architecture plan 10.5 names the Camp source projection beside Camp
  JSON.
- **P4** dev repository commit `98289342`: semantics 11 (inline constants,
  enum values, the evaluator), 12 (emission folding, numeric emission, inline
  constants) and 14 (Lowering) state the build-time folding rule. The bootstrap
  C emitter keeps writing expressions as written (D13); the text permits that.
- The Release `dev/bin/campc` was rebuilt on 2026-11-08 after the fixes for
  BUG-537, 538 and 539 (the binary was dated before them).

Deferred, awaiting approval:

- Tickets per gap (D7), linking `72ed` and `3290` for G10. None created.
- New `api` golden IDs for inline constants, globals, declaration attributes and
  export projections (D6). None added.

### Phase 1 — constant folding, in sub-stages

Phase 1 is split so that each part is verified and committed alone:

| Sub-stage | Work | State |
|---|---|---|
| 1a | Metadata value rows from the existing evaluator: every enum member, inline constant and constant static or namespace variable gets a `value` row with its type, folded text and bits. Schema 1.4. Reader view `CampMetadataValueView`. | Done 2026-11-08 |
| 1b | One value-class evaluator replacing the text-based parser's `long` arithmetic: bool, char, null, `float`/`double` (D12), `ulong` above `long` maximum, target-independent `sizeof` folds (D8), target-dependent facts kept as residual expressions. Declaration, enum and static-field initializers only. | Done 2026-11-08 |
| 1c | Parameter defaults stored as folded text; call sites lower a constant-expression default as its folded constant. Attribute arguments need no folding (see notes). | Done 2026-11-08 |
| 1d | Lowering folds literal-only expressions to one constant and keeps target-dependent sizes and residual constants unbound in portable WIR; owner-module tests; one full macOS golden run. | Done 2026-11-08 |
| 1e | Conformance compares values. | Done 2026-11-08 |

#### 1a — decisions and findings

- **Where the values come from.** `SemanticConstantDescriptor` gained `evaluated` and
  `enumValue`. `semanticFormatConstantText` writes the canonical text (decimal, `-` for
  negative, unsigned types read as unsigned, `true`/`false`). `emitCampSourceMetadataWir`
  takes an optional `SemanticConstantSet*`; the service's semantic analysis binds
  constants and keeps the set. A constant that does not evaluate gets no row, because the
  build owns constant diagnostics.
- **Row meaning.** Kinds `ENUM_VALUE` (owner type = the enum), `INLINE_CONSTANT` and
  `STATIC_FIELD` (new in practice: static fields and namespace variables were `FIELD`)
  carry `CAMP_METADATA_VALUE_FOLDED` in `flags`. `CAMP_METADATA_VALUE_RESIDUAL` is defined
  and unused until 1b. `evaluated_bits` is the value sign- or zero-extended to 64 bits.
  A namespace variable's row now links to its declaration through its own symbol.
- **Known shortfalls, all 1b work.** An inline constant that uses `sizeof`, a `ulong`
  literal above `long` maximum (`0xffffffffffffffff`), or any `float`/`double`, `char`,
  `null` or text initializer still gets no row, because the old evaluator rejects it or
  needs a selected target. The single-file analysis path binds constants without a target.
- **Tests.** `metadataConstantValues` (camp-metadata) covers implicit and explicit enum
  values, a negative enum, expression and boolean constants and a static field. The
  semantics, metadata, packages, service and cli suites pass, as do golden groups 03 and 24
  and the permanent-ID check.
- **Pending test change.** The fold test `assertConstantTargetValues` still expects `sizeof` of a
  target-dependent alias to fold to a number; 1b changes that expectation with the rule.

#### 1b–1e — findings and design, recorded before the work starts

Reading the two evaluators for 1b gave these facts and decisions. They refine Section 4.2 and
change no accepted decision.

- **The declaration evaluator ignores operand types.** `camp_constant_bind.camp` parses source
  text and computes on `long`, then range-checks the result against the declared type. Names are
  resolved by text: a sibling enum value first, then any inline constant by name, with no
  scope. A qualified name such as `Color.RED` works only in a namespace variable of enum type.
  The body fold (`camp_constant_fold.camp`) is typed and implements the literal-shape rules,
  but needs a body state to resolve names and casts.
- **Inline `float` and `double` constants were rejected** (`UNSUPPORTED_CONSTANT_TYPE`).
  **Owner ruling 2026-11-08: they become valid.** 1b implements it; see the 1b notes.
- **Residual expressions need a tree.** A residual keeps its folded subexpressions, so the
  evaluator must know each node's folded-ness; the text parser cannot print one. So 1b is a
  tree-based evaluator over syntax for declarations, defaults and attribute arguments, with
  name resolution kept from the old evaluator and cast types resolved through
  `expressionExplicitType`. Residual composition: a node is residual when any operand is, and
  prints as its folded operands joined by the operator, with minimal parentheses by
  precedence. A named constant that is residual substitutes its residual text.
- **Until 1d, bodies keep the target-materialized value.** A residual constant also keeps the
  value computed for the selected target, so existing body binding and lowering are unchanged
  until 1d makes lowering emit the residual. This keeps groups 03 and 10 stable in 1b.
- **Two front-ends, one arithmetic core.** Lowering sees bound executable trees, not syntax.
  1d adds a fold over bound trees. To keep one evaluator in substance, the typed operations
  (binary, unary, conditional, cast, shifts, overflow) move into one value module shared by
  the syntax front-end (declarations, defaults, attribute arguments) and the bound-tree
  front-end (code). Unifying the two front-ends further is possible later and not required.
- **D9 in 1b.** Residual overflow is checked by evaluating the residual against every target in
  the catalog; the `sizeof(NativeWord)` test of `camp_constant_semantics_tests.camp` is
  replaced by a residual-text assertion.
- **Existing test to change in 1b.** `assertConstantTargetValues` expects a target-dependent
  `sizeof` to fold to a number; it must expect `RESIDUAL` text and the materialized value.

#### 1b — decisions and findings

Done 2026-11-08. The semantics (41), metadata (20), service (66), packages (6), cli (30), lowering
(37) and workspace (21) suites pass, as do golden groups 03, 04, 10 and 24 and the permanent-ID check.

- **Owner ruling.** `inline float` and `inline double` are valid constants (and so are `float` and
  `double` static fields with constant initializers). Golden 03-3-02 no longer expects the
  unsupported-type error, and 03-3-01 gained `double`, `float` and `char` constants used in a body
  (an existing golden's purpose was expanded; no new ID). `UNSUPPORTED_CONSTANT_TYPE` stays defined
  and unused; its message no longer says floats are unsupported.
- **Design change from the 1b–1e notes above.** The evaluator stays a recursive-descent parser over
  the initializer text, but it now returns a `ConstantValue` (kind, bits, `wide` flag for `ulong`
  above `long` maximum, `double`, residual text and precedence) instead of a `long`. A parser knows
  precedence while it parses, so it can print a residual with minimal parentheses; the earlier claim
  that only a syntax tree could do this was wrong. A tree-based front-end is still needed for 1d
  (lowering sees bound trees). Files: `camp_constant_eval.camp` (values and operators),
  `camp_constant_format.camp` (canonical text), `camp_constant_bind.camp` (record handling).
- **Typing is by value class, not by C type.** Integer arithmetic is on `long` with a `wide` flag for
  unsigned 64-bit values above `long` maximum; the result is range-checked once against the declared
  type, as before. A `float` result needs both operands single; a mixed operation is `double`.
  An infinity or NaN result is reported as `CONSTANT_OVERFLOW`, and `%` on floating operands is
  rejected, because neither has a literal. Intermediate `int` overflow is not modeled (it was not
  before).
- **D8 as built.** `sizeof` of a built-in primitive of fixed width folds. `sizeof` of `nint`,
  `nuint`, an alias, a struct or any other type is residual (`sizeof(NativeWord)`), keeps the
  selected-target value in `integerValue` and sets `residual`. A cast to `nint` or `nuint` is
  residual too. A residual constant referenced from another substitutes its text, so
  `POINTER_BYTES * 2` prints as `sizeof(NativeWord) * 2`.
- **No target.** With no selected target (the single-file analysis path) a residual has no value:
  `evaluated` is false, `residual` is true, and the metadata row carries the expression with bits 0.
  `sizeof` of a named type no longer fails there.
- **D9 deferred.** Overflow of a residual is checked against the selected target only. Checking
  every catalog target needs the catalog in `bindSemanticConstants`; each target build still checks
  its own target. Revisit with 1d, which has the same need.
- **Canonical text.** Integers in decimal (unsigned types as unsigned); booleans `true`/`false`;
  `null`; characters `'a'` for printable ASCII and otherwise the decimal scalar; floating values the
  shortest decimal that parses back to the same bits, written with a digit on each side of the point
  and an `f` suffix for `float`. Camp floating literals have no exponent, so a very large or small
  value needs many digits and gets no text when more than 192 characters.
- **Metadata.** Residual rows carry `CAMP_METADATA_VALUE_RESIDUAL` and no bits; floating rows carry
  the IEEE-754 bits (32 for `float`, 64 for `double`). The row text slot grew from 24 to 200
  characters. Lowering of a static field's float initializer and the binder's constant-to-literal
  step handle `FLOATING` and `CHARACTER` constants.
- **Descriptor.** `SemanticConstantKind` gained `FLOATING` and `CHARACTER`; the descriptor gained
  `floatingBits`, `residual`, `residualPrecedence` and the residual text.
- **Not done.**
  - Text (string) constants: still `INVALID_CONSTANT`; no row.
  - The implicit enum value after a residual one is folded from the materialized value rather than
    kept residual.
  - Target-dependent arithmetic is detected only through `sizeof` and casts to `nint`/`nuint`,
    because values carry no C type; `nuint` operands from a literal are not tracked.
  - The test `semanticsConstantFoldsEveryValueKind` (semantics) and an extended
    `metadataConstantValues` (metadata) cover the new kinds; `assertConstantTargetValues` now
    asserts the residual text.
- **Gotcha recorded.** A mistaken `open(p, 'w').write(f(p))` Python edit truncated two new source
  files mid-session; they were rewritten from context. Read first, then write.

#### 1c — decisions and findings

Done 2026-11-08. The semantics (41), metadata (21), service (66), packages (6), cli (30), lowering (37)
and workspace (21) suites pass, as do golden groups 03, 04, 05, 10 and 24 and the permanent-ID check.

- **One entry point.** `camp_constant_expression.camp` (camp-semantics) folds standalone expression text
  with the 1b evaluator: `foldConstantExpression` (value), `foldTypedConstant` (value converted and
  range-checked against a primitive type), and the public `semanticFoldExpressionText`. It evaluates
  against a scratch record, so it reports nothing and changes no constant. Names resolve like an inline
  constant initializer (unqualified inline constants; no scope).
- **Metadata.** `parameter.default_value` carries the folded text when the default is a constant
  expression of a primitive type: `LIMIT` is `40`, `1 + 2` is `3`, `3` for a `double` is `3.0`,
  `sizeof(nuint) * 2` stays a residual expression. An enum member (`Mode.SLOW`), a string, `null`,
  `default`, a source capture and a literal keep the text as written. The emitter allocates one text slot
  per parameter that has a default.
- **Call sites.** Beta lowered only literal defaults, so `int b = LIMIT` and `int c = 1 + 2` reported
  "Unsupported method body syntax" at the call. The bootstrap accepts them, so this was a beta gap.
  `semanticExecutableAppendDefaultValue` now tries the literal paths first and, when they decline, folds
  the default and lowers the constant. The consumer of a compiled package gets the same values from the
  folded metadata text. Golden 05-1-02 gained four default shapes and seven calls (bootstrap checked first:
  10409, 10403, 20506, 9, 2, 1, 0); no new ID. The bootstrap's own `inline double` is still rejected, so the
  golden uses an `int` constant.
- **Attribute arguments are not folded, by decision.** The attribute argument is the contents of a string
  literal today (`@category("Value")`), and the language documents literal values, named arguments, arrays
  and `symbolof(...)`, not constant expressions. Folding would be wrong: `@category("LIMIT")` would print
  `40`. The plan's "attribute argument that is a constant expression" example does not exist yet; revisit
  with G5 if the language admits expression arguments. A test asserts that a string argument naming a
  constant stays as written.
- **G4/G5 interplay.** Parameter attributes (G4) and declaration attributes (G5) are not emitted yet. When
  Phase 4 emits them, a non-string argument can go through `semanticFoldExpressionText` with no expected type
  (the helper already supports that).
- **Deferred.** An imported default that is a residual (for example `sizeof(NativeWord) * 2`) cannot be
  re-lowered by a consumer, because the consumer has no constant set and the residual names a producer
  type; `int x = sizeof(nuint) * 2` has no consumer case today. Intermediate `int` overflow in a default
  such as `LIMIT * 1000000000` is not modeled (the bootstrap wraps in C `int`, beta folds in `long`); the
  same limit as 1b.
- **Bootstrap gotcha (BUG-540).** A receiver-style call returning a struct, followed by a `scoped(this)` method returning a slice and a read of `length` in one expression (`a.f(b.g()).h().length`), emits C that treats the call as a member access (`a->f(&b->g())`). Filed in the bootstrap as BUG-540; store the struct or the slice in a local first.

#### 1d — decisions and findings

Done 2026-11-08. The semantics (41), metadata (21), service (66), packages (6), cli (30), lowering (39),
wir (17) and workspace (21) suites pass. One full macOS golden run: 872 passed, 1 failed, 68 skipped;
the failure (04-1-35) was fixed and group 04 rerun (59 passed). Groups 03, 05, 10 and 24 and the
permanent-ID check pass unchanged. No Windows or Linux sweep was run.

- **What "portable" means here.** Lowering has two modes. With a selected target (every `campc build`
  today, which defaults to the host) native-width types, pointers and `sizeof` get the target's widths in
  the WIR. With no target, native-width types are explicit (`nativeWidth`) and the WIR is portable.
  Only the portable mode can keep a size unbound, and only owner-module tests reach it, because the CLI has
  no portable mode yet (B7.23 owns that). 1d makes the constants half of that gate true.
- **Folding (`camp_scalar_fold.camp`, camp-lowering).** `scalarFoldConstant` folds unary, binary,
  comparison, logical, conversion and conditional values whose leaves are integer or boolean literals, and
  the scalar lowering emits one CONSTANT. It uses the run-time rules: an operation that would overflow,
  divide by zero or shift out of range does not fold and keeps its run-time form; a narrowing conversion
  wraps. Folded values are signed immediates, like written literals (an unsigned immediate above `long`
  maximum is not encodable). Not folded: floating point (bit-exactness against the interpreter and the C
  targets is unproven), characters (width), and any type whose width a target decides when none is
  selected. With a selected target, `nint`/`nuint` and `sizeof` of a laid-out type fold too, so
  `PB = sizeof(nuint) * 8` is still one constant in a target build, as before.
- **Bound sizes.** New operand kind `LoweringOperandKind.BOUND_SIZEOF` (immediate 1 `nint`, 2 `nuint`, 3 a
  data pointer). Without a target, `sizeof` of those types lowers to it, and `camp_wir_emit` emits
  `LOAD.BC` of a `SIZEOF` constant expression over the WIR native types, which Waystone binds per target.
  The structural size of other types still comes from the selected layout (struct and class layouts are not
  portable yet; recorded as the remaining B7.23 work). The operand validator accepts the new kind.
- **Residual constants.** The evaluator now keeps, beside the text, a postfix program for each residual
  value (`SemanticConstantStep`: literal, boolean, sizeof, unary, binary, conversion; up to 16 steps). A
  conditional, a floating or null operand, or a longer expression marks the program unusable and a body then
  takes the selected-target value, as in 1b. A body that names a residual constant (and a residual default)
  binds the program as ordinary executable values, so `WORD` lowers exactly like `sizeof(nuint) * 3`. A
  literal takes the type of the operand it combines with; operands of different types decline.
- **Tests.** Camp-lowering: `loweringFoldsConstantExpressions` (one constant for `2 + 3 * 4`, a folded part
  plus one operation for `value + (2 + 3 * 4)`, logical and shift and cast and conditional cases),
  `loweringKeepsTargetSizesBound` (a bound `nuint` or pointer size and only its target-dependent part
  remain; a residual constant emits the same operations as the written expression; a plain constant is one
  literal). Camp-wir: `wirPortableSizeBinding` emits a portable module and runs it, and the bound sizes come
  out as the host's native size. Three existing tests changed because they relied on unfolded operations:
  the log-intrinsic test (`!false` is now a constant; it uses a parameter), the WIR register-capacity test
  (it now needs a run-time operand to overflow), and the dispatch test (the object size may arrive folded,
  signed or unsigned).
- **Findings.** `isLoweringOperandKind` bounds the valid operand kinds numerically, so a new kind must extend
  it. A native-width scalar classification exists only without a target, which is what keeps the bound size
  from firing in a target build. The interpreter evaluates a bound size for the host regardless of the
  `target` argument it is given, so a test cannot show two targets disagree; the WIR itself holds no size.
- **D9 still deferred.** Residual overflow is checked against the selected target only. The residual
  program makes the all-targets check possible later (evaluate the steps against each catalog target), but it
  needs the catalog in `bindSemanticConstants`; not done.
- **Remaining for Phase 1.** Nothing for the sub-stages; 1e is done below. The static-field global initializer of a
  residual constant still carries the selected-target value (data, not code); a `LOAD.BC`-style initializer
  needs a constant-expression initializer for globals, which `addLiteralExpr` at the global emission site
  would have to become.

#### 1e — decisions and findings

Done 2026-11-08. The metadata (22), service (66) and cli (30) suites pass. No golden changed, so no golden run.

- **Values were already half-compared.** `signatureFingerprint` hashed the raw VALUE rows of a declaration, so a
  changed constant already surfaced as `CHANGED_SIGNATURE`, but it hashed the row ordinal (a position in the
  whole image: field count plus constant index) and the owner-type row identifier. Both shift when an
  unrelated declaration is added or hidden, which the re-analysis self-check will do when the printed
  level omits members. Parameter defaults are still compared as part of the signature.
- **New difference kind.** `CampApiDifferenceKind.CHANGED_VALUE`, appended last so existing numeric kinds
  stay stable (the CLI prints the number). `valueFingerprint` hashes, per value row owned by the declaration:
  the value type row, the kind, the flags, the name, the canonical value text, the bits of a folded value and
  the availability condition. A residual value is its expression, because its bits belong to one target
  (they are zero today). The ordinal and the owner-type row are left out. VALUE rows are no longer part of
  `signatureFingerprint`, so one change reports once.
- **Public view only.** Like every comparison here, only declarations that participate in the public view are
  joined, so a non-public constant is not compared. The test declares its constants public.
- **Test.** `metadataConformanceComparesValues` compares source-projected images: an explicit enum value that
  moves the implicit one after it (two differences), a changed inline constant, a changed residual
  expression, a changed static field (one each), and the same values written another way (none).
- **Left for Phase 3.** The type row identifier of the value, like the identifiers in the type and
  parameter rows, is still compared raw, so a re-analysis that numbers type rows differently reports a
  difference. The `api` mode self-check compares the original image with the re-analyzed one, and the printed
  level may omit declarations; making the fingerprints independent of image-wide row numbering belongs
  to the Phase 3 harness, with `api compare` restricted to printed declarations.

### Phase 2 — text writer, walker and CLI (2026-11-08)

Done 2026-11-08 (commit 3bb1ef2e, local). The metadata (27), service (67) and cli (32) suites pass, as do the packages suite and the
golden groups 03, 22 and 24. No golden changed. The probes `m1.camp` and `a1.camp` print text that analyzes
and prints itself again unchanged; `a2.camp` does too apart from the gaps below.

Where it lives: `camp_source_text_writer.camp` (layout), `camp_metadata_camp_spelling.camp` (types,
conditions, attributes, parameters), `camp_metadata_camp_printer.camp` (public API, indexes, walk). The public
function is `writeCampMetadataSource(imageBytes, sink, options, within allocator)`; the service has
`CompilerMetadataArtifact.copyCampSource`; the CLI has `campc metadata camp`.

#### Decisions

- **One text sink.** `CampMetadataJsonSink` became `CampMetadataTextSink`: the JSON writer and the Camp
  source writer share the transaction (begin, write, commit, abort), as 7.4 asks.
- **Options.** `CampMetadataSourceLevel` is `PUBLIC` (the default, value 0) or `EXPORT`. The `documentation`
  switch is stored and unused until Phase 5.
- **No allocation in the printer's output path, some in its index.** The printer reads the image through the
  reader and builds zeroed `uint` arrays: declarations sorted by (owner, file, source position), the children
  of each owner, and the callable, type, value and parameter rows of each declaration. This is why the
  public function takes `within allocator`; it frees everything before it returns.
- **Selection.**
  - A declaration prints when it is authored (the SOURCE bit, not GENERATED, not a test) and, at the top
    level, at least as visible as the level.
  - Members of a printed type follow 7.1: struct fields always (D2, with their own `public` when they have
    it), class instance fields never, interface methods and enum members always, anything else when it is
    `public` or `export`.
  - A namespace prints only when something under it prints. One printed namespace is a file-level
    `namespace X;`; several are namespace blocks. A type of another namespace is written `Ns::Name`.
- **Layout (frozen, 7.2).** Tabs; Allman braces; one blank line between top-level declarations; inside a
  type the callables are separated from each other and from the fields by one blank line, and fields and
  enum members stay together; no blank line after an opening brace; enum members end in a comma.
- **Modifiers (frozen, 7.3).** Visibility, `extern`, `static`, `abstract`, `virtual`, `override`, `sealed`,
  then the kind. Every callable and class prints `extern` except an interface method and an abstract method;
  structs, interfaces, enums, newtypes, aliases and constants print in full. A constructor and a destructor
  take the owner's name (G8 is worked around, not fixed). A top-level function with a receiver prints the
  receiver as an ordinary first parameter, `Buf* this`.
- **Values are printed as the metadata holds them.** The canonical text of a folded value or the
  expression of a residual one; an enum always prints its underlying type and every member's value. Nothing
  recomputes or reformats a value.
- **Unspelled facts are loud.** A type, condition or attribute the printer cannot spell writes a comment
  marker, and `CampMetadataSourceResult.getUnspelled()` counts them, so a re-analysis fails instead of
  silently dropping a fact. The CLI exits `3` when the count is not zero.
- **Implemented interface marker.** The metadata does not record which interface slot a class method
  implements (`IMPLEMENTED_SLOT` rows are not emitted), so the projection writes `: Interface` when a method
  of the class has the name and parameter count of a method of an interface the class has. This is a
  heuristic until the metadata carries the slot (G15).
- **`.campbuild` input (G12).**
  - `CompilationOptions.metadataOnly` stops a project compilation after declaration binding and expansion,
    so a library without `main` can be analyzed; `Compilation.emitMetadata` emits the metadata of the
    root module.
  - The emitter takes `moduleDocuments` and keeps a symbol out of the image when its document is not one
    of them. Namespaces stay, because modules share them, and the printer skips empty ones.
- **Clean failure (G11).**
  - `ServiceDiagnostic` carries the type or signature binding diagnostic code behind an `INVALID_SOURCE`
    failure, and its location. `analyze` and every metadata command report the status, the code and the byte
    offset, and exit `1`. The text of a diagnostic stays with `campc build`.
  - `metadata json`, `emit` and `api compare` crashed on such a source because the CLI registered
    `finally delete` on a null artifact. That is bootstrap BUG-541 (filed, dev `afaf8758`); the CLI now
    deletes only a non-null artifact.

#### Findings: metadata the projection cannot yet spell

These extend the table in section 5. Each is Phase 4 work, with the gaps already listed there.

| ID | Finding | Effect on the projection |
|---|---|---|
| G15 | No `BASE_TYPE` or `IMPLEMENTED_SLOT` relationship rows are emitted; only interface relations. | A derived class prints without its base class, so an `override` fails to re-analyze. The interface marker is a heuristic. |
| G16 | A type's `abstract`, `sealed` and `extern` are not recorded; only a callable's flags carry them (G6 is the static case). | `abstract class` and `sealed class` print as plain `extern class`. |
| G17 | A `class iter` factory looks like a `struct iter` one. | The projection always writes `struct iter`. |
| G18 | Lifetimes other than the parameter `escaped` bit (`scoped(this)`, `unscoped`, an `escaped` result) are not recorded. | They are not printed. |
| G19 | A callable type's parameter names are not recorded. | `delegate int(int)` prints without names, which is valid. |
| G20 | An alias with several configured choices, an interface slot with a default or `null`, and `iter(T, thrown E)` have no spelling yet. | An alias with more than one choice prints `/*alias*/` and counts as unspelled; the others are not printed. |
| G21 | A type from another module has no declaration row, and the printer writes its bare name. | The projected text of a module that uses another module's types does not analyze standalone; Phase 3 must decide how the self-check supplies those types. Resolved in Phase 3: the re-analysis keeps the referenced modules in the input universe. |

#### Limits recorded, not fixed

- Beta's `campc` has no implicit standard library, so a real module project such as `ext-json` does not
  analyze through `metadata camp INPUT.campbuild`; the self-contained projects that goldens use do. A module
  whose `tests/*.camp` carry `requires (TEST_MODULE);` fails for the same reason (those files are still
  analyzed). B7.23 owns portable module metadata.
- Beta tickets per gap and new `api` golden IDs are still awaiting approval; Phase 2 added none.

#### Tests

`camp-metadata`: `metadataCampSourceOrderAndSpacing` (both levels), `metadataCampSourceSpellsTypesAndConditions`,
`metadataCampSourceIsIdempotent`, `metadataCampSourceBounds`, `metadataCampSourceNamespaceBlocks`.
`camp-service`: `serviceMetadataCampSource`. `camp-cli`: `cliMetadataCampSource` (source, export level, output
file, rejected level, `.campbuild`) and `cliMetadataReportsInvalidSource`.

### Phase 3 — `api` harness mode and self-checks (2026-11-08)

Done 2026-11-08 (commit 78cdb56e, local). Pilots 24-3-04 and 24-3-05 pass; their expected files were read before
they were accepted. The metadata (31), service (68), cli (33) and packages (6) suites pass, as do the golden
groups 03, 22 and 24 and the harness tests. No golden other than the two pilots changed. A broken
projection fails each self-check in `testsuiteApiSelfChecksCatchABrokenProjection`, as the exit criterion asks.

Where it lives: `camp_testsuite_api.camp` (the self-checks and the capture), with the directive modes in
`camp_testsuite_directive.camp` and `camp_testsuite_project.camp`. The conformance changes are in
`camp_metadata_conformance.camp`; the printer records which declarations it prints.

#### Decisions

- **Directive.** `//!expected api` and `//!expected api export` (single file), `# //!expected api` and
  `# //!expected api export` (project root), as 7.5 says. They are two more `TestsuiteGoldenMode` values,
  `API` and `API_EXPORT`; the expected file is `<stem>.expected.txt`.
- **What is analyzed.** The module is compiled with `metadataOnly`, so it needs no `main`. A single file
  projects itself. A project projects its root module; the self-checks replace the first `.camp` its root
  names with the projection and empty the others, and every other input stays, so the modules it
  references still resolve (G21: a type of another module is written by its bare name and found in the
  same referenced module). Both analyses use the module identity `golden-<stem>`, so declaration keys match.
- **Self-checks (7.6).** Re-analysis, then idempotence, then conformance, stopping at the first failure. A
  fact the printer cannot spell fails the golden before them. Failure messages are short, because the test
  runner cuts a message at about three hundred characters: re-analysis shows the diagnostics, idempotence
  the first differing line, conformance the kind and key of each difference.
- **Conformance for a projection.** `compareCampMetadataApis` takes `sourceProjection` and `sourceLevel`.
  It compares only the declarations the projection prints at that level on each side (the printer records
  the rows it prints), ignores the `extern` bit of declarations and callables, which the printed form
  always has, and ignores `@awaitwith` and `@noawait` (D4). Conditions are compared; documentation is not,
  until Phase 5.
- **Fingerprints hold no row identifiers.** Every fingerprint used one: a callable's result type and a
  parameter's type, a declaration's owner, the children of a condition, a relationship's ordinal, and the
  source position of a parameter. Types are now hashed by structure and, for a type that names a
  declaration, by its key; declarations by key; attributes as a set; conditions by structure and atoms.
  This also fixes `api compare` of two builds of one module whose unrelated declarations differ, which
  reported every later signature as changed. Parameter attributes and the generics of types, which no
  fingerprint covered, are now covered.
- **Not compared.** The availability of a relationship (such as an interface implementation) was compared
  only by row identifier, which meant not at all across images; it is now not compared, and the projection
  does not print it.
- **Service surface.** The harness links `camp-service` as a shared library, so what it calls is `export`:
  `Compilation.emitMetadata`, `CompilerMetadataArtifact.copyCampSource` and its destructor, the result
  accessors, `CompilerService.compareMetadata` and `openMetadata`. `ProjectCompilationRequest` gained
  `metadataOnly`, and `CompilerApiConformanceOptions` gained `sourceProjection` and `sourceExportOnly`.
- **CLI.** `--identity NAME` for the metadata commands and `api compare`, and `api compare --conditions
  --source-projection [--visibility ...]`. They are how an author reproduces a self-check by hand.

#### Findings: defects the self-checks found in earlier work

The pilots passed Phase 2's own tests and failed the self-checks, which is what they are for.

| ID | Finding | Fix |
|---|---|---|
| G22 | An attribute written on a parameter (`@index`, `@range`, `@awaitwith`) was emitted as an attribute of the callable. | The emitter attaches it to the parameter row (`owner_kind` `PARAMETER`); the printer already printed parameter attributes inline. A getter or setter with `@index` re-analyzed as a misleading property name. |
| G23 | A declaration of kind `OVERLOAD` was never printed, so an overload family vanished. | Printed as a member or a top-level callable like any other. |
| G24 | A `prep` result printed as its expansion (`nuint f(int, prep char[] buffer = default)`). | Printed as written, `prep char[] f(int)`, from the callable's `PREP_RESULT` flag, dropping the generated final parameter. |
| G25 | A member prints the condition its type already has, so the analyzer requires it twice. | A member prints only what it adds to its type's condition, and none when it adds nothing. |
| G26 | Conformance fingerprints depended on the numbering of the image. | See the decision above. |

Also found: a `const this` receiver was printed as `this` (now `const this`).

#### Bootstrap bugs found

- BUG-542 (dev `ec10c28c`): a direct `return other(args);` of a call to a function with a `thrown` parameter
  and an array result passes its arguments in the wrong order and without the result length. The harness
  assigns the call to a local first.
- BUG-543 (dev `dce19aa6`): `List<char>.addRange` with a `string` argument omits the array length. The
  harness copies the string to a `const char[]`.
- A `stackalloc` sink stored by a brace initializer into an interface-typed field keeps the class pointer
  without the interface table, and the first call through it jumps to null. Convert it to the interface
  pointer first (`CampMetadataTextSink* sink = discard;`). Not filed: it follows the explicit conversion
  rule of BUG-539.

#### Limits recorded, not fixed

- Only the two pilots are `api` goldens. The export level, inline constants, globals, declaration
  attributes with arguments and the remaining 24-3 IDs wait for Phase 4 and for owner approval of new IDs.
- The projection still cannot carry the gaps G15–G21 (bases, abstract and sealed classes, static classes,
  `class iter`, lifetimes beyond `escaped`, callable-type parameter names, multi-choice aliases).
- Conformance does not compare the availability of a relationship.
- Windows and Linux were not run, and neither was the full golden suite.

#### Tests

`camp-testsuite`: `testsuiteApiDirectiveModes`, `testsuiteApiStandaloneCapture`, `testsuiteApiProjectCapture`,
`testsuiteApiForeignTypes`, `testsuiteApiSelfChecksCatchABrokenProjection` (unparsable text, respaced text,
a retyped, a dropped and an added declaration). `camp-metadata`: `metadataCampSourcePrintsWrittenShapes`,
`metadataConformanceToProjection` (both levels), `metadataConformanceIgnoresRowNumbering`,
`metadataParameterAttributesBelongToTheParameter`. `camp-service`: `serviceConformanceOfPrintedDeclarations`
(an unprinted declaration that owns shared rows, the extern form, a retyped parameter). `camp-cli`:
`cliApiCompareSourceProjection`. Goldens: 24-3-04 and 24-3-05.

### Phase 4 — closing the metadata gaps (2026-11-08)

Committed locally as `aac1c650`; nothing is pushed.

The Release bootstrap was rebuilt first (BUG-541 to BUG-543 are fixed); no workaround of those bugs was
removed in this phase. Gap by gap, with the golden that shows it:

| Gap | Result | Shown by |
|---|---|---|
| G4 parameter attributes | Closed in Phase 3 (G22). | 24-3-05 |
| G5 declaration attributes | Closed: a type, alias, enum member, field or constant owns its attributes (`owner_kind` `DECLARATION`); the printer writes them in name order, enum members included. | 24-3-06 |
| G6 static class | Closed: `STATIC` on a class declaration marks the container; it prints as `static class Name` with no visibility, only when it holds a member visible at the level. | 24-3-01, 24-3-06 |
| G7 type generics | Closed (the printer writes them from the `GENERIC_PARAMETER` declarations; a constrained `T: int` too). | 24-3-06 |
| G8 constructor name | Not fixed; see section 14. The projection names a constructor after its type, so nothing depends on it. | — |
| G9 member visibility | Closed as a printer rule, not a metadata change: an unmodified member is file-private by the language, so the question was which members the projection shows (decision P4-1). | 24-3-01, 24-3-06 |
| G10 export projections | Not closed: beta cannot analyze the form (tickets `72ed`, `3290`). | — |
| G15 bases and slots | Closed: `BASE_TYPE` rows for a base class and a base interface, `IMPLEMENTED_SLOT` rows for a method written with an `: Interface` marker (the printer no longer guesses the interface from names and parameter counts), `: Interface.slot` when the names differ. | 24-3-06 |
| G16 class flags | Closed: `SEALED`, `ABSTRACT`, `VIRTUAL`, `SHADOW` and `EXTERN` from the semantic type, which gained `virtualStorage`. | 24-3-06 |
| G17 `class iter` | Closed: callable flag `CLASS_ITERATOR` (65536). | 24-3-07 |
| G18 lifetimes | Not closed; needs a ruling (section 14). | — |
| G19 callable type parameter names | Left: the printed form without names is valid. | — |
| G20 alias choices, slot defaults, thrown iterators | Closed: a configured alias choice keeps its requirement as an `ATOM` condition and prints `configured(...)`; `OPTIONAL_SLOT` prints ` = null`, `DEFAULTED_SLOT` ` = function` through a `SOURCE_REFERENCE` row; `iter(T, thrown E)` keeps E in a `SOURCE_REFERENCE` row. `= default` and `= null` cannot be told apart and print `= null`. | 24-3-06, 24-3-07 |

#### Decisions

- **P4-1: a member prints when its own visibility reaches the level.** At `export` only `export` members
  print; a `public` member of an exported type no longer does, because it is not on the external boundary
  (a struct's fields still print as its layout, with the visibility written). This reverses what the
  Phase 2 test `metadataCampSourceOrderAndSpacing` expected at the `export` level (it listed `public` members);
  the test was changed. The owner may overrule it.
- **P4-2: goldens.** The three reserved placeholders were activated, no new ID was added. 24-3-01 is an
  `api export` golden, 24-3-06 and 24-3-07 are `api`. Attributes with an argument, inline constants inside
  types and the alias with a configured choice went into 24-3-06 as coherent expansion.
- **P4-3: schema.** Everything stays in `camp.api` 1.4 (unreleased): new uses of existing relationship kinds
  and a new callable flag. The validator accepts callable flags up to 17 bits.
- **P4-4: nothing is dropped silently.** A visible authored member with neither a callable nor a value row
  counts as unspelled, so an `api` golden fails and names the loss.

#### Findings (G27 to G31)

| ID | Finding | Fix |
|---|---|---|
| G27 | A `virtual class` was not recorded, so a class derived from it printed without the modifier the analyzer requires. | `virtualStorage` on the semantic type; `VIRTUAL` on the declaration row. |
| G28 | A capability parameter printed as its bare type (`widthOf<T>(T)`). | `sizeof(T)`, `typenameof(T)`, `vtableof(T: Interface)`. |
| G29 | A member written `inline` has a field row and an inline-constant row for one declaration; the printer took the field row, so the constant lost `inline` and its value, and a static class dropped it. | The printer prefers the constant row. The duplicate is left in the metadata (section 14). |
| G30 | An authored member without a callable or value row vanished from the projection without a trace (an inline text constant). | Counted as unspelled (P4-4). |
| G31 | Interface-to-interface bases were not recorded. | `BASE_TYPE` rows. |

#### Limits recorded, not fixed

- Text inline constants have no metadata value (Phase 1 "not done"); an `api` golden that has one fails as
  unspelled.
- Only the `export`, `public` and `internal` levels exist; the value goldens the plan lists (residual
  constants, globals, static fields) wait for owner approval of new IDs (D6). A probe shows they print:
  `export inline nuint WORD_BITS = sizeof(nuint) * 8;`, `export int counter = 5;`, a folded `MASK = 19`.
- Windows and Linux were not run, and neither was the full golden suite.

#### Tests

`camp-metadata`: `metadataCampSourceOrderAndSpacing` (export level changed). Goldens 24-3-01, 24-3-06 and
24-3-07 (each runs the three self-checks).

### Phase 5a — documentation records and `///` printing (2026-11-08)

Phase 5 is committed in stages. 5a translates doc comments and prints them (golden 24-3-08); 5b is the
category rules (24-3-09) and 5c the overload and category warnings (24-3-10). Nothing of 5b or 5c is done.

#### Decisions

- **P5-1: the translator lives in `camp-semantics`.** `camp_documentation_bind.camp` runs after the
  declaration attributes bind. Only the semantic layer holds the syntax trees and the lexer trivia, and the
  metadata emitter has neither source text nor trees. It keeps `SemanticDocumentationDescriptor` records, their
  links and one growable text pool in `SemanticSignatureSet`; most sources have few comments, so nothing is
  reserved up front.
- **P5-2: attachment follows the bootstrap.** A run of `///` lines, or one `/** */` comment (the lexer splits it
  into one trivia per line), documents the declaration that starts at the next token. An ordinary comment
  between them detaches it. A comment above `requires (...)` documents the declaration after the requirement;
  the file-wide `requires (...);` and the block form introduce no declaration, so a comment above them
  documents nothing. A comment above no declaration is ignored, as in the bootstrap.
- **P5-3: rows, not attributes.** The semantics document says doc comments "lower to metadata attributes", but
  `camp.api` has a `documentation` table with the kinds the translation needs, a canonical order is easier to
  keep in rows, and the attribute text is capped at 96 characters. The rows follow
  `docs/metadata/camp-metadata-v1.md` "Documentation rows". A parameter or generic parameter child is a
  `PARAMETER` or `TYPE_PARAMETER` row of the owner with the child's name; a member or enum value child is an
  ordinary row owned by that member. `[Name]` becomes `%s` plus a `SYMBOL_LINK` row; `PLACEHOLDER` is not used.
- **P5-4: canonical order.** The emitter writes an owner's rows in one order (summary, remarks, generic
  parameters, parameters, returns, examples, category, overload, deprecation, see), so the printed order does
  not depend on the order the author wrote, and re-analysis gives the same rows.
- **P5-5: three errors, shown by golden 24-3-11.** `SEMANTIC_UNKNOWN_DOC_ATTRIBUTE`,
  `SEMANTIC_UNRESOLVED_DOC_TARGET` and `SEMANTIC_UNRESOLVED_DOC_LINK` are errors at the comment, retained like the
  marker diagnostics (they do not block the later validations), and the rest of the comment still binds. Golden
  24-3-11-docCommentRejections (`E`, ID approved 2026-11-08) shows an unknown command, two children that name
  nothing and a link to nothing, beside a valid comment. The bootstrap reports the same four errors at the same
  lines; beta's range spans the whole comment, the bootstrap's is its first column.
- **P5-6: the `api` harness checks documentation.** It prints with documentation and compares it. The
  documentation fingerprint now hashes the kind, ordinal, flags, name, text and the stable key of a link's
  target, never a row identifier (the old fingerprint hashed whole rows, which differ between two images).
- **P5-7: direct attributes are not translated in 5a.** `@summary("...")` and the like stay `attribute` rows and
  print as attributes. `@category` and `@overload` written in a doc comment become documentation rows. 5b translates
  the direct spellings (P5-8).

#### Findings

| ID | Finding | Result |
|---|---|---|
| G32 | The lexer splits a `/** */` comment into one trivia per line. | The binder groups consecutive block segments and strips the opener, closer and leading `*` per segment. |
| G33 | A fence opened on a command line (`@example ```camp`) is not tracked as a fence by the reader, so the line that closes it reads as an opener and a later `@command` is read as text. This is the bootstrap's rule too. | The printer writes a fenced block that starts a command on the line after the command. |
| G34 | The old documentation fingerprint hashed whole rows, so any two images differed. | Replaced (P5-6). |

#### Not done

- Direct documentation attributes are not translated (done in 5b); a direct attribute's text is capped at 96
  characters (section 14, X12).
- A fence that follows prose on the same line of text (`Example: ```camp`) does not round-trip; no golden has one.
- Phases 5b and 5c are done below.

Committed locally as `b48fb19e`; nothing is pushed.

#### Tests

Golden 24-3-08 (`api`, three self-checks, documentation compared). `camp-metadata`, `camp-service`, `camp-cli`,
`camp-packages`, `camp-semantics` and `camp-symbols` suites and goldens groups 03, 15, 16, 22, 23 and 24 pass on macOS.
Windows, Linux and the full golden suite were not run.

#### Phase 5b and 5c design (shown to the owner 2026-11-08; 5b and 5c done)

**5b, golden 24-3-09 (category).**

- **One representation.** `@category` and `@overload` become `CATEGORY` and `OVERLOAD` documentation rows
  whichever way they are written: `/// @category X` (already so since 5a) or `@category("X")` before a declaration.
  The semantics document (11) says the serializer emits them as ordinary attributes; rows give one canonical order,
  one printing, and no 96-character cap (X12) for an overload summary. Alternative: keep attributes, and make the
  comment spelling an attribute too, which follows the document literally and undoes P5-3 for these two.
- **File default.** A standalone `@category("X");` (parsed today as `FILE_METADATA_ATTRIBUTE`, unused) sets the
  category of every top-level declaration of its file that has none. Exactly one string argument; at most one per
  file; before aliases and ordinary declarations (the last is a parser rule that exists). The standard library uses
  it in 23 files, so `Std` gains category rows at once.
- **Effective category.** Each top-level declaration gets one `CATEGORY` row: its own, else (for a `this`
  extension method or an out-of-scope static extension member) the extended type's effective category, else the
  file default. A nested declaration never inherits. The row carries no flag; the printer writes it as
  `/// @category X` on every such declaration, so re-analysis of the projection gives the same rows.
- **Direct documentation attributes.** The same step can translate all eight (`@summary`, `@remarks`, `@returns`,
  `@example`, `@see`, `@deprecated`, `@overload`, `@category`) by tombstoning the attribute and adding a record.
  Recommended, since two spellings that map differently are the thing 5b removes. Text takes `%` to `%%`.
- **Golden changes.** 24-3-09 becomes an active `api` golden (it is `EXCLUDED` now): file default and override, a
  type with its own category with a `this` extension method inheriting it, an extension of a type with none falling
  back to the file default, and both spellings printing the same. 24-3-06 uses `@category` on a field and an enum
  value as a plain attribute example, so it needs another attribute name (the purpose is unchanged).
- **Errors.** A file default with no or several arguments, or a second file default, may need new diagnostics and an
  `E` golden unless the bootstrap's existing ones are reused (to check first).

**5c, golden 24-3-10 (warnings).**

- Warn on each `@overload` when more than one declaration of an overload group has one, and on `@category` attached
  to a nested declaration (member, field, parameter, enum value). Both spellings. The row is kept as written.
- **Warning channel.** Signature binding has no severity: every recorded failure is an error and blocks. It needs a
  severity per code (or per record), warnings that do not block, a service mapping with `severity: WARNING` (the body
  warnings such as `SEMANTIC_UNNECESSARY_UNSAFE_CAST` already do that), and a check that a successful compile carries
  its warnings. Two new codes. Golden 24-3-10 becomes a `W` golden (it is `EXCLUDED` now).
- Risk: `std_console.camp` has two `@overload` uses (lines 62 and 108); check they are in separate groups before the
  warning is switched on, or the standard library warns.

### Phase 5b — category rules and direct documentation attributes (2026-11-08)

The owner approved the 5b design and new value `api` golden IDs on 2026-11-08. 5b is done; 5c (the warnings of
24-3-10) is done after it.

#### Decisions

- **P5-8: direct documentation attributes are the same fact as the comment line.** All eight (`@summary`,
  `@remarks`, `@returns`, `@example`, `@see`, `@deprecated`, `@overload`, `@category`) written on a declaration or
  a callable are bound as if the text had been the doc comment line `@name text`, so links, `%` escaping and
  canonical order come from one path. The attribute descriptor keeps its name and gains a `translated` flag; the
  metadata emitter skips a translated attribute and renumbers the ordinals of the rest. An attribute with no
  argument is translated only for `@deprecated`. An attribute written on a parameter stays an `attribute` row
  (a parameter has no documentation owner of its own; a comment documents it through `- name:`).
- **P5-9: one effective category row per top-level declaration.** After the comments and attributes are bound,
  each top-level authored declaration (a type, alias, function, variable or overload family whose owner is a
  namespace; a `static class` is one, its members are not) that states no category of its own gets a `CATEGORY`
  row: for a `this` extension function or an out-of-scope static member the extended type's own category, else
  the default of the file that declares the type; else the default of its own file. A primitive or generic
  receiver has no declaration, so the extension takes its own file's default. A declaration that states several
  categories keeps them all as written; the first is its own for inheritance. The row shares the text of its source
  and carries no flag.
- **P5-10: the file default is read from the syntax.** The node `FILE_METADATA_ATTRIBUTE` holds a standalone
  `@category("name");`; the first one with a string argument is the file's default. An attribute with no string
  argument is not a default. The file default is validated (P5-13).
- **P5-11: a plain attribute in a test must not be a documentation name.** `24-3-06` and three unit tests used
  `@category` as an example of an attribute that must survive; they now use `@tag` (same purpose).
- **P5-13: the file default is validated (X15, owner-approved 2026-11-08).** Three retained errors, like the doc
  errors: `SEMANTIC_FILE_DEFAULT_ARGUMENT` (the attribute is not written `@category("name")` with exactly one string
  literal), `SEMANTIC_FILE_DEFAULT_DUPLICATE` (every `@category` after the first) and `SEMANTIC_FILE_DEFAULT_PLACEMENT`
  (file metadata after the first declaration; imports, exports, namespace statements and the file-wide
  `requires (...);` do not count). They are reported by the file default reader at the attribute and do not block
  the later validations. The bootstrap reports the first two as written here; for the third it stops at a parse
  error. The cases are in golden 24-3-11 (the owner's ruling covered the fix, so no new golden ID was taken).
- **P5-12: the printer writes the owner of an out-of-scope static member.** Found while writing 24-3-09: a static
  callable with an `EXTENSION_TARGET` relationship and no owner declaration printed as `static int unit();`, which
  does not re-analyze to the same callable. It now prints `static int Gadget.unit();`.

#### Findings

| ID | Finding | Result |
|---|---|---|
| G35 | The bootstrap reports three errors for a file default: `File metadata attribute @category requires one string argument.` (no argument, two arguments or a non-string), `File already has a default category.` (a second one) and `File metadata attributes must appear before declarations.` Beta reports none of them. | Fixed after 5b (P5-13, X15). |
| G36 | The bootstrap's category rule is: the declaration's own `@category`, else (for `this` extensions and out-of-scope static members) the extended type's own, else the extended type's file default, else the declaring file's default. It writes it for top-level definitions only. | P5-9 follows it, except that the extended type's file default comes before the declaring file's, as the bootstrap does. |
| G37 | The standard library uses a file default in 23 files, so every top-level `Std` declaration of those files now carries a `CATEGORY` row. | None needed: rows for symbols outside the projected image are not emitted. |

#### Not done

- A documentation attribute on a parameter stays an attribute.
- The 96 character cap on an attribute argument (X12, ticket `366c`) still applies to a direct documentation attribute.
- A `@category` on a nested declaration is kept as written and prints; 5c warns about it.

#### Tests

Golden 24-3-09 (`api`, three self-checks) is new; 24-3-06 was edited (P5-11). `camp-metadata`, `camp-service`, `camp-cli`,
`camp-packages`, `camp-semantics` and `camp-symbols` suites and goldens groups 01, 03, 15, 16, 22, 23 and 24 pass on macOS.
Windows, Linux and the full golden suite were not run. Committed locally as `deaf9af3`; nothing is pushed.

### Phase 5c — overload and category warnings (2026-11-08)

The owner authorized 5c and golden 24-3-10 on 2026-11-08, after fixing X15 (P5-13).

#### Decisions

- **P5-14: a warning channel in the signature set.** `SemanticSignatureSet` keeps a second, growable list of
  warnings (`appendWarning`, `getWarningCount`, `getWarning`). A warning is never in the failure list, so no
  `getDiagnosticCount() == 0` test that decides success sees it, and binding still succeeds. The service reports
  them right after signature binding, before any failure is mapped, with `severity: WARNING`, so an erroring
  compilation lists them too. Two codes: `DUPLICATE_OVERLOAD_DOC` and `CATEGORY_NOT_TOP_LEVEL`.
- **P5-15: what warns, as in the bootstrap.** Every `OVERLOAD` row (comment or attribute) whose callable shares an
  owner and name with another callable that also has one warns, each at its own comment or attribute; an
  out-of-scope static member groups with the others of the same extended type only. Every own `CATEGORY` row on a
  declaration that is not top-level warns, as does a `@category` attribute on a parameter (which stays an
  attribute). The effective rows of 5b are top-level, so they never warn. The rows are kept as written.
- **P5-16: 24-3-10 is an `output` golden**, as the other W goldens are: the warnings precede the `OUTPUT` line.

#### Findings

| ID | Finding | Result |
|---|---|---|
| G38 | The bootstrap places the warning for a `@category` comment on a member at the declaration, and for an attribute at the attribute. Beta places both at the comment or attribute. | Ranges differ; the set of warnings is identical (six in 24-3-10). |
| G39 | The bootstrap's `public` field rule rejects an `export struct` with a field, so the golden uses a file-private struct. | None needed. |

#### Not done

- A doc comment child line (`- name:`) that carries `@category` or `@overload` is not checked.

#### Tests

Golden 24-3-10 (`output`, six warnings) is new. See the Phase 5b test list for the suites run; they pass on macOS.
Windows, Linux and the full golden suite were not run. Committed locally as `485bf427`; nothing is pushed.

### Phase 6 — coverage lint and documentation sync (2026-11-08)

#### Decisions

- **P6-1: the list is `camp-metadata/projection-coverage.txt`**, beside the printer, one entry per line:
  `id | pattern | what it is | deferred reason`. The pattern is a case-insensitive extended regular expression
  matched against the joined `// Covers:` lines of every golden whose first line is `//!expected api` (with or
  without a level). The 94 entries are grouped as declaration kinds, requirements, visibility, modifiers,
  parameter modes and slots, type forms, attributes, values and documentation.
- **P6-2: `tools/validate-projection-coverage.sh`**, run by `tools/validate.sh`. It fails for an entry that no
  golden covers, for an `api` golden without a `Covers:` line, and for a malformed entry. An entry with a
  deferred reason is printed and does not fail; the script fails once a deferred entry becomes covered, so a
  reason cannot go stale. Bash 3.2 compatible.
- **P6-3: the match is on prose.** A Covers line is free text, so a pattern can match by accident or miss a
  rewording. The lint finds a whole concern that no golden mentions; it does not prove the golden's source
  shows it. Authors keep the Covers line honest.

#### Findings

The first run found three misses, of which two were wording. Six entries are deferred, each with its reason.

| ID | Finding | Result |
|---|---|---|
| G40 | 24-3-06 uses `@symbol` and `@tag` but its Covers line did not say so. | Covers line and checklist row now say it. |
| G41 | No `api` golden has a `namespace` statement or block, though the printer writes both. | Closed in Phase 6b: golden 24-3-12, and it found G43. |
| G42 | No `api` golden shows a hidden `V` of `void<V>` or `C<V>` printed as `void*` or `C` (the 7.1 rule). | Closed in Phase 6b: golden 24-3-13; the printer did not apply the rule at all (G44). |

The other deferred entries are static fields and globals (value goldens), residual values, `export` projections
(tix `72ed`). Phase 6b below closed G41 and G42.

#### Documentation sync

- The checklist rows for 24-3-01 through 24-3-11 match the goldens (24-3-06 gained the attributes).
- The camp-testsuite README and the camp-metadata README describe the list and the script.
- `camp-metadata-v1.md` was synced in 5a to 5c. The bootstrap semantics document (11) and the language document
  (19) already state the file-default and warning rules, so they needed no change. The file-default rule of
  P5-13 is written there as "exactly one string literal argument" and "at most one"; the placement rule is only
  implied by "must appear before aliases and ordinary declarations".

#### Not done

- Goldens for static fields, globals and residual values wait for the open Phase 4 decisions.
- The plan itself stays until those close: its removal trigger (fold the decisions into the canonical plans,
  the semantics documents and the golden standard) has not been carried out; it needs the owner's call.

#### Tests

`tools/validate.sh` passes (plan, structure, seeded world and the new lint: 94 entries, 6 deferred, 7 `api`
goldens). Group 24 passes on macOS (19 passed, 26 skipped) after the Covers line edit. Windows, Linux and the
full golden suite were not run. Committed locally as `48d6a702`; nothing is pushed.

### Phase 6b — namespace and hidden-annotation goldens (2026-11-08)

The owner approved a golden for each deferred coverage entry on 2026-11-08: 24-3-12 (namespaces) and 24-3-13
(hidden annotations). Both are `api` goldens, and each found a printer defect that the golden's self-checks
reported before the expected file was read.

#### Decisions

- **P6-4: a namespace block is always printed under its full name, and blocks never nest.** The language rejects
  a block inside a block, and a block name after `namespace X;` is absolute. A namespace prints its own members in
  one block, then each namespace inside it as another block (`namespace Shop::Deep::Down`). A namespace with only
  namespaces inside it has no block of its own. A declaration name qualified by an owner namespace also prints the
  owner's full path.
- **P6-5: the 7.1 hidden-annotation rule is applied by the printer.** `void<V>` prints as `void` and `C<V>` as the
  plain carrier `C` when `V` is declared in this module with a visibility below the level (`public` or
  unmodified at `export`, unmodified at `public`). A type from elsewhere counts as visible. Related and component
  types are tested the same way, as `projectCampMetadataType` does for a view.
- **P6-6: the conformance hash projects the same way.** With a source projection, `typeStructureHash` takes the
  level; a hidden `void<V>` hashes as `void`, a hidden `C<V>` as the primitive `C`, and `void`, primitives and
  structural names are compared by structure, so a module and its own projection compare equal.

#### Findings

| ID | Finding | Result |
|---|---|---|
| G43 | The printer nested namespace blocks, and named a block relative to the file namespace. Neither analyzes: "A namespace block cannot be nested inside another namespace block", and `namespace Inner` after `namespace Shop;` is the global `Inner`. | Fixed (P6-4). |
| G44 | The printer ignored the visibility of `V` in `void<V>` and `C<V>`, so a hidden annotation leaked its name. | Fixed (P6-5). |
| G45 | `void<V>[]` with a hidden `V` has no source spelling: `void[]` is not a type. | Fixed (P6-7): `void[]` is now a valid type in the bootstrap (BUG-544) and in beta; the printer writes it. See `VOID_ARRAY_PLAN.md`. |
| G46 | Hidden annotations in the types of fields, values and relationships are not projected by the conformance hash (only signature and parameter types are). | No golden shows it. Thread the level through when one does. |

#### Tests

Goldens 24-3-12 and 24-3-13 are new and pass. After the change: camp-metadata 31/31, camp-service 68/68, camp-cli 33/33,
camp-packages 6/6, groups 03 (49 passed), 22 (49 passed) and 24 (21 passed, 26 skipped) on macOS. The coverage
lint passes with four deferred entries. Windows, Linux and the full golden suite were not run.
Committed locally as `3d0f1a85`; nothing is pushed.

### Phase 6c — `void[]` and the hidden-array spelling (2026-11-09)

The owner ruled on 2026-11-08 that `void[]` is a valid type: a pointer and a count with no element size.
The bootstrap implemented it as BUG-544 (`dev/`, commit `2abba938`), and beta was conformed to the bootstrap as
the oracle. The design and probes are in `VOID_ARRAY_PLAN.md`.

#### Decisions

- **P6-7: a hidden `void<V>[]` prints as `void[]`.** The printer's array special case (G45) is deleted. An array of
  a hidden erased element prints its element as `void`, so `void<Local>[]` becomes `void[]` and `void<Shown>[]` stays.
  The conformance hash already compared a hidden erased element with `void`, so the self-checks pass unchanged.
- **P6-8: beta's `void[]` follows the bootstrap.** Any `T[]` converts implicitly (`const` is only added); a cast from
  `void[]` reinterprets the pointer and count; indexing, slicing, `new`, `stackalloc`, fixed storage, a positional
  initializer and `foreach` are errors, each with its own diagnostic (`SEMANTIC_OPAQUE_ARRAY_INDEX`, `_SLICE`,
  `_ALLOCATION`, `_INITIALIZER`, `_ENUMERATION`). The element of `const void[]` is the one place a qualifier may sit
  on `void`. Lowering needed no change: an array was already a pointer and a count.

#### Findings

| ID | Finding | Result |
|---|---|---|
| G47 | `const void*` as a parameter is rejected by beta (signature diagnostic `INVALID_PARAMETER`), though the bootstrap accepts it and a `const void*` local works. | Not fixed; ticket c0a0 (X16). `const void[]` is supported through its own rule (P6-8). |
| G48 | Beta accepts `void[]` as an explicit or inferred generic argument (`takes<void[]>(&view)`); the bootstrap rejects it ("Opaque void[] is not a generic type argument"). | Fixed in beta 2026-11-09: owner ruled `void[]` a valid generic argument, so the beta rejection was removed. Bootstrap BUG-546 (`dev/` `ad3dd0c1`) and tix 88f7 (the golden) follow. |
| G49 | Dropping `const` in a `void[]` cast reports `SEMANTIC_CAST_REQUIRES_RECONSTRUCTION`, whose text describes reshaping a multi-component value, not the `const` that was dropped. | Fixed 2026-11-09: `SEMANTIC_OPAQUE_ARRAY_QUALIFIER` ("A conversion of a void[] cannot remove const or volatile from its element view."), reported by golden 04-1-45. |

#### Tests

Goldens 04-1-44-opaqueVoidArray (output; the bootstrap prints the same 16 values) and
04-1-45-opaqueVoidArrayRejected (errors; the bootstrap rejects the same lines) were approved and added 2026-11-09.
The error golden reports `SEMANTIC_OPAQUE_ARRAY_QUALIFIER` for the two casts that drop `const`. Golden 24-3-13 gained `many(void<Local>[])` and
`some(void<Shown>[])` and passes all three self-checks (`void[]` re-analyzes). Checks on macOS:
camp-metadata 31/31, camp-service 68/68, camp-cli 33/33, camp-packages 6/6, groups 03 (49), 22 (49), 24 (21 passed,
26 skipped), 10 (50), 11 (20), 13 (60), 23 (43), 01 (46) and 04 (61) with no failures. Windows, Linux and the full
suite were not run.

## 14. Beta defects outside this plan

Defects and gaps this work found that the phases do not fix and no existing ticket covers, kept so the
owner can rule on a `tix` ticket for each. Each has a repro. Existing tickets are named where they apply.

| ID | Defect | Repro | Effect | Suggested ruling |
|---|---|---|---|---|
| X1 | `campc analyze` and `campc metadata` report a failed analysis as a bare code, such as `signature diagnostic 145 at offset 280 length 6` or `type diagnostic 40 at offset 121 length 1`, with no message. `campc build` prints text. | `campc analyze` on `export struct Box<T> { T value; }` (code 40). | An author of a probe or an `api` golden maps codes to meanings by reading the enums. | Ticket: print the diagnostic message and line in `analyze` and `metadata`. **Ruled 2026-11-08: ticket `9f55`.** |
| X2 | A constructor or destructor declared with a visibility modifier gets that modifier as its declaration name (`public`, `export`). | `export struct Box<T> { T* item; public Box(T* v) { } }`, then `campc metadata json`: a declaration named `public`. | The name is in declaration keys and in `camp.api`. The projection names the constructor after its type, so it is not affected. | Ticket (G8): `symbolNodeDirectName` falls back to the first identifier, which is the modifier. Check what lowering and keys depend on before changing it. **Ruled 2026-11-08: ticket `9ce5`.** |
| X3 | `camp.api` records no lifetime other than a parameter's `escaped` bit: not an `escaped` result, `scoped(...)`/`unscoped(...)` on a result or parameter, nor their anchors. | `export escaped int[] keep(escaped int[] values) => values;` projects as `int[] keep(escaped int[] values)`. | A consumer of a module's API cannot check these lifetimes, and the projection loses them. | Ruling (G18): where to store them (callable flag bits and parameter flags, or a row). A schema decision. **Ruled 2026-11-08: ticket `4748` (it still needs the G18 storage ruling).** |
| X4 | An `inline` text constant has no type and no value in `camp.api`, though its declaration exists. | `export inline const char[] TITLE = "camp";` | A consumer cannot use the constant; the projection reports it unspelled. | Ticket: fold string literals (Phase 1 left it undone) and record the value. |
| X5 | A member written `inline` is recorded twice, as a field row and as an inline-constant row. | `export struct S { int a; public inline int K = 3; }`. | Readers must pick the constant row; the printer does. | Ticket: emit only the constant row. **Ruled 2026-11-08: ticket `b969`.** |
| X6 | Export projections cannot be analyzed (`export X as Y`, member blocks), so the metadata has no projection rows to print. | Tickets `72ed` and `3290`. | G10 stays open. | Existing tickets. **Ruled 2026-11-08: nothing to do; `72ed` and `3290` stay as they are.** |
| X7 | An interface method written `= default` and one written `= null` are the same optional slot in the semantic model. | `int f() = default;` projects as `= null`. | Harmless: both mean the slot may be omitted. | None unless the distinction matters. **Ruled 2026-11-08: fine as is.** |
| X8 | A callable type's parameter names, and the names inside `iter(int value, thrown Fault error)`, are not recorded. | `export extern struct iter(int, thrown Fault) failing(int limit);` | The projection prints without names, which is valid. | None. **Ruled 2026-11-08: ticket `5006`.** |
| X9 | Top-level functions have callable kind `METHOD` (G14). | `export int top() { }`. | Consumers must tell a function from a method by its owner. | Low; rule when `camp.api` is next revised. |
| X10 | Beta's `campc` has no implicit standard library, so a real module project such as `ext-json` cannot be projected. | `campc metadata camp ext-json.campbuild`. | The projection is proven only on self-contained projects. | B7.23. |
| X11 | Conformance (`compareCampMetadataApis`) does not compare the availability of a relationship. | Change the condition of an alias choice. | A changed alias requirement is not reported. | Decide whether `api compare` should report it. |
| X12 | The text of an attribute argument is capped at 96 characters, and a longer one fails binding with a resource-limit error. | `@summary("` followed by 100 characters and `")` on a declaration. | A documentation attribute written directly cannot hold a long summary; doc comments have no such cap. | Ticket: lift the cap (a text pool, as documentation uses), or translate direct documentation attributes (5b). **Ruled 2026-11-08: ticket `366c`.** |
| X13 | An `export` declaration with a `requires` condition (own, group or file-wide) fails project analysis with the bare `SEMANTIC_INVALID`, at the declaration name; `public` in its place and `export` without `requires` pass. | `requires (TEST_TRUE)` newline `export int gated(int value) { return value; }` in an `api` golden. | Cause: the service does not map `INVALID_CONDITIONAL_EXPORT`. Beta also rejects a requirement the build defines as true; the bootstrap accepts it. | **Ruled 2026-11-08: diagnose, then ticket; ticket `7770`.** |
| X15 | (Fixed 2026-11-08, P5-13.) A standalone `@category` (the file default) was not validated: no argument, a non-string argument, two arguments, a second default in a file and a default written after a declaration were all accepted. | `@category;` newline `export int main() { return 0; }`, `campc analyze`. | A malformed default was ignored silently. | Done: three diagnostics, cases added to golden 24-3-11. |
| X16 | `const void*` written as a parameter type is rejected: the qualifier cannot sit on `void` in a signature, though a `const void*` local analyzes. | `void f(const void* p) { }` gives `signature diagnostic 2`; `void f(int x) { const void* p = null; }` is accepted; the bootstrap accepts both. | A native-style read-only raw pointer parameter cannot be written. | Ticket c0a0: bind a pointer to `void` with the qualifier on the pointer, as locals do. |
| X17 | `void[]` is accepted as a generic argument. | `void takes<T>(T* value, sizeof(T)) { }` then `void f(void[] v) { takes<void[]>(&v); }`; the bootstrap reports "Opaque void[] is not a generic type argument". | The plan (VOID_ARRAY_PLAN) says it is not one; beta silently erases it as `void<void[]>`. | Resolved: owner ruled it valid (2026-11-09). Beta accepts it; bootstrap BUG-546 and tix 88f7 remain. |
| X18 | A cast that drops `const` from a `void[]` (or reshapes any array) reports the generic "A cast cannot change the shape of a multi-component value" message. | `const void[] c = ints; int[] t = (int[])c;` | The message does not mention `const` or the `void[]` exception. | Fixed: `SEMANTIC_OPAQUE_ARRAY_QUALIFIER` for a cast between `void[]` and a typed array that drops `const`; a typed-array reshape keeps the generic message. |

Notes on the section 14 rulings of 2026-11-08:

- **X13 diagnosis.** `proveAvailabilityDeclarations` (camp-semantics) reports `INVALID_CONDITIONAL_EXPORT` for every
  `export` symbol whose requirements are not a tautology. camp-service names no code for it, so the harness prints
  `semantic analysis failed [SEMANTIC_INVALID]` at the name. `campc analyze` does not run the proof on a lone
  file, which is why it said nothing. The bootstrap compiles the same source with `-d TEST_TRUE=true` and with
  `-d TEST_TRUE=false`, and no language document states the rule. Ticket `7770` carries both the unmapped code and the
  question of the rule. Until it is ruled, a golden of this plan keeps `requires` off `export` (Phase 5a used `public`).
- **X4 correction.** The repro written for X4 (`export inline const char[] TITLE`) is not valid Camp. The valid
  spelling of the same gap is `export inline string TITLE = "camp";`, which beta accepts, and the projection omits
  the constant and counts one unspelled fact. Owner ruling 2026-11-08: X4 (corrected) is ticket `0f2b`.
- **X14 (ticket `d5d9`, filed 2026-11-08 after the owner confirmed).** Inline constants may only be scalar, enum, newtype,
  pointer-null, `fn`-null or string-like. Beta accepts an `inline` constant of an array, optional or `delegate`
  type with no diagnostic, at namespace scope and as a member (`inline int[] A = default;`, `inline int? O = 3;`,
  `inline delegate int(int) D = null;`). The bootstrap rejects each with `Inline constant type 'T' is not supported.
  Inline constants may only use scalar, enum, scalar/pointer newtype, pointer-null, fn-null, or string-like types.`
  Language chapter 11 says the same in prose. A fix belongs in golden `03-3-02-inlineConstantRejections`.
- **X11 (ticket `5879`; the owner ruled 2026-11-08 that it is a changed condition).** `hashRelationshipRows` in `camp_metadata_conformance.camp`
  hashes a relationship's kind, visibility and flags and its type and target, but not its `availability` column. The
  condition of an alias choice (`configured(FACT): nuint`) can change, or the printer can misspell it, and neither
  `api compare` nor `api` self-check 3 reports it. The fix is one hashed `conditionFingerprint`, reported as
  `CHANGED_CONDITION`.
