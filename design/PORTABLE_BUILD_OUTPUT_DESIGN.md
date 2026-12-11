# Portable build output — B9.4 design note

Status: proposed, not accepted. Written for stage B9.4 of the B9 plan
(`plans/B9-day-to-day-beta.md` in `camp/hq`) at beta `ee63de67`. No lowering,
emission, analysis, binder, materializer or interpreter change is made for B9.4
until a steering file accepts this note. Owner decision 1 and rule 1 apply: every
`.wir` is portable; no build-path command selects or resolves a target.

This note names every place the compiler asks a target a question and the Waystone
mechanism that replaces it, lists the places that seem to need an answer at build
time (each is a queue entry; only the owner grants an exception), separates
diagnostics from output, fixes the encoding of project-flag formulas and PC-1's
allow-list, and costs the stage.

Documents checked: dev semantics 12 ("Type Specs And Call Specs", "Requirement-Aware
Native Emission") and 14 ("Named Constants"); plan 2 section 8; plan 3 sections 10.4
and 17.6; the WIR specification sections 14.2, 14.6, 16.6, 45.2, 52.1;
`docs/wir/conditions-v1.md`; `design/MODULE_LOADING_CONTRACT.md`; the audit
`handoffs/B9-B10-planning/waystone-usage-audit.md`.

## 1. What the compiler does today

- `compilationSelectTarget` (`camp-service/src/camp_service_compilation.camp`) resolves
  one target before analysis. `ResolvedTarget` appears 329 times in 57 source files and
  19 test files, almost all as a parameter passed down.
- 90 lines ask the target a question (listed in section 3). They fall into seven kinds.
- Layouts, strides, offsets, pointer widths, `configured(...)` results, `requires`
  availability and the numeric keys of type specs and call specs are settled for that
  target, and the other alternatives never reach the WIR.

## 2. The seven kinds of question and their replacements

| Kind | Asks | Replacement |
|---|---|---|
| **W** pointer width | `getPointerByteSize` and `getPointerByteAlignment`: the width of `nint`, `nuint`, a pointer | The WIR native-integer types (`nativeSigned`, `nativeUnsigned`, `void*`) the emitter already has; widths stay symbolic. Section 4.1. |
| **L** layout | `getDataLayout` and layout structs: sizes, alignments, offsets, strides of aggregates, carriers, vtables | Real WIR field and element types; Waystone computes the layout. `sizeof`/`alignof`/`offsetof` in source become bound constants (`LOAD.BC`). Section 4.2. |
| **C** constants | Constant evaluation against one layout | Keep the existing portable residual form; check against every target in the catalog, for diagnostics only. Section 4.3. |
| **F** facts | `isFactEnabled`, `configurationValues`, `requires`, `configured(...)`, symbol-name selection, project flags | Predicates (the `PREDICATES` section) attached to entities of every kind, blocks and edges for `configured(...)`, `BR.BOUND`. Section 4.4. |
| **T** type specs | `queryTypeSpec`: is a spec valid, and its representation key | Validity is checked by predicate implication against the requirement context (dev semantics 12); the spec's name is kept in the WIR; Waystone binds it. Section 4.5. |
| **S** call specs | `queryCallSpec`: validity and `runtimePlanKey` | As **T**. The WIR already carries the call-spec name (`addNativeLibraryImportWithCallSpec`). |
| **V** conversions | `queryConversion` between typed pointers; representation-preserving moves | Section 4.5 and queue entry Q-03. |
| **P** plumbing | Selecting, resolving, carrying and recording a target | Deleted from the build path. The host target is used only by `run`/`test` after the WIR exists, and only to hand it to Waystone. Section 5. |

## 3. Every site, by file

`beta/tmp/BETA-024/b94/sites.txt` has the 90 lines. Line numbers are at `ee63de67`.
"Q" means the site seems to need a build-time answer (section 6).

| File | Lines | Kind | Replaced by |
|---|---|---|---|
| `camp-semantics/camp_type_layout.camp` | 12, 43 (`getDataLayout`); 145, 152, 158, 165, 301 (pointer size) | L, W | The numeric layout (`getSemanticTypeLayout`, `getSemanticFieldLayout`) is deleted from the build path. What analysis still needs is *sizedness* (void, interface and generic parameter are unsized; recursion), which needs no number. A diagnostic that needs a number uses section 4.3. |
| `camp-semantics/camp_type_system.camp` | 2375–2377 (`semanticCarrierWidth`) | W | A carrier's width is symbolic: "native width"; diagnostics use section 4.3. |
| | 17, 166, 170, 183, 193, 195, 207, 208, 214 (`configurationValues` table, `requirementEnabled`); 2615 (`isFactEnabled` in the requirement parser) | F | The table holds no values: it holds the declared flag formulas. `requirementEnabled` becomes `requirementProves(context, requirement)`, section 4.4. |
| | 431, 516, 684 (`queryTypeSpec`); 523 (`queryCallSpec`) | T, S | Section 4.5. |
| `camp-semantics/camp_spec_bind.camp` | 106, 107, 525, 526 | T, S | Section 4.5. |
| `camp-semantics/camp_signature_bind.camp` | 723 | S | Section 4.5. |
| `camp-semantics/camp_conversion.camp` | 730 (`queryConversion`) | V | Q-03. |
| `camp-semantics/camp_executable_bind.camp` | 34, 146, 160, 220 (`configurationValues`) | F | `requirementProves` against the path condition. Section 4.4. |
| `camp-semantics/camp_executable_values.camp` | 1098 (selected `configured(...)` arm) | F | Both arms kept, each under its predicate. Section 4.4. |
| `camp-expansion/camp_expansion_iterators.camp` | 515, 534 | F | As above; the symbol index answers "available under this context", not "enabled". |
| `camp-lowering/camp_scalar_layout.camp` | 27–29 (aggregate size, alignment); 277–280, 313–316, 398–400 (`nint`/`nuint` bits); 291 (`queryTypeSpec` for a scalar's representation key) | L, W, T | Aggregates are emitted from their fields; native-width scalars stay native-width; the representation key becomes the spec's name. Sections 4.1, 4.2, 4.5. |
| `camp-lowering/camp_scalar_fold.camp` | 42–45 (fold width of `nint`) | W, C | A native-width operation is not folded; section 4.3. |
| `camp-lowering/camp_scalar_arrays.camp` | 206 (`nuint` index width) | W | Native-width index type. |
| `camp-lowering/camp_scalar_fields.camp` | 60 (slot offset = `(slot + 1) * pointer size`) | L | Field access by slot identity; where a byte offset is unavoidable, `OFFSETOF` of the field. |
| `camp-lowering/camp_scalar_virtual.camp` | 240, 244, 377, 479 (vtable bytes = pointer size × slots) | L | A vtable is an array of `void*` of `slots` elements: a type, not a byte count. |
| `camp-lowering/camp_scalar_interfaces.camp` | 12–16 (`scalarInterfaceMemberSelected`); 162–163, 463 (fat pointer size, slot offsets) | F, L | Slots under `requires` become conditioned fields of the interface table (condition kind FIELD); fat pointers are structs of `void*` fields. |
| `camp-lowering/camp_scalar_callables.camp` | 25–27 (delegate/once size); 737 (call-spec plan key) | L, S | Delegate and callable carriers are structs of pointer-typed fields; the plan key becomes the call-spec name. |
| `camp-lowering/camp_scalar_erased.camp` | 21, 148, 149 | L, W | Erased storage as pointer-typed fields; no numeric size. |
| `camp-lowering/camp_scalar_lambdas.camp` | 60, 156 | L | As callables. |
| `camp-lowering/camp_scalar_arguments.camp` | 1500 (`@symbol` selection by configuration) | F | Native-symbol alternatives, each with a condition (kind NATIVE_SYMBOL). |
| `camp-lowering/camp_scalar_lowering.camp` | 20, 205, 227, 281, 302, 617 (`configurationValues` carried through lowering); 894 (`HAS_INT64`) | F | The values are removed; lowering carries the context predicate. 894 is Q-04. |
| `camp-wir/camp_wir_execution.camp` | 17 (fact values for the host) | P | Moves into `wstn-runtime`: Waystone evaluates the WIR's predicates against the host target it is given. |
| `camp-metadata/camp_metadata_condition.camp` | 102 (`target.isFactEnabled`) | F | The evaluator takes an explicit fact-value input (a view for tools), never a target. Section 5. |
| `camp-service/camp_service_compilation.camp` | 2173 (availability values from the target); 2757, 2765, 2789 (carried values) | F, P | Availability values are removed; section 5. |
| `camp-service/camp_service.camp` | 586 | F, P | Section 5. |
| `camp-service/camp_conditional_service.camp` | 44 | F, P | Section 5. |
| `camp-cli/camp_cli_compile.camp` | 483 | F, P | Section 5. |
| `camp-cli/camp_cli_build.camp` | 1024 | F, P | Section 5. |
| `camp-cli/camp_cli_artifact.camp` | 86 | F, P | Section 5. |

The 329 pass-through occurrences of `ResolvedTarget` need no mapping of their own: each
disappears when the logic beneath it goes (section 7, order of work). A pass-through
parameter that survives is a PC-1 failure.

## 4. Mechanisms

### 4.1 Pointer width

`nint`, `nuint`, pointers and native-width index values are WIR native-width types.
Lowering's scalar type gains a "native width" kind in place of a bit count; a bit count
appears only for fixed-width types. Nothing in analysis, expansion, lowering, emission or
metadata knows 16, 32 or 64.

### 4.2 Layout

- Every aggregate is emitted from its fields' real types. A by-value struct or
  fixed-array field is a field of that struct or array type, not a byte array and not a
  trailing padding field (`camp_wir_emit.camp`, about lines 3305–3335 today).
- A lowering aggregate no longer has a byte size, a byte alignment or field offsets
  (`LoweringAggregate` and its validation, `camp_lowering_validate.camp`).
- `sizeof(T)`, `alignof(T)` and `offsetof(T, f)` become `SIZEOF`/`ALIGNOF`/`OFFSETOF`
  bound constants. Array element strides are not numbers: indexing names the element
  type; where an instruction wants a byte stride it is `SIZEOF(element)`.
- Fields under a false `requires` take no space (Waystone work, section 4.6).
- `sizeof` passed as a capability argument to a constructor is a `LOAD.BC` at run time.

### 4.3 Constants and diagnostics

Constant evaluation already keeps a portable residual form for target-dependent values
(`camp_constant_types.camp`). B9.4 makes the residual the only form handed to lowering
and emission. A value is *concrete* (the same on every target) or a *residual*
expression. Operations on residuals produce residuals while the expression fits the
bound-constant grammar. The grammar is the full constant-expression grammar (Q-02, answered
by steering 04): there is no runtime-only fallback for anything it covers.

Diagnostics may use numbers. They check a residual against every target in the catalog,
for diagnostics only, and report a failure on any of them, as dev semantics 14 requires
for overflow. The output never depends on that check. The catalog supplies the data
layouts the check needs (today 2-, 4- and 8-byte pointers) as a plain list of numbers
(`DiagnosticLayout[]`), passed to the constant evaluator for diagnostics only. They are
never passed to lowering or emission, and no `ResolvedTarget` is passed anywhere in
analysis. `DiagnosticLayout`, and any value derived from it, stays in diagnostics: it does
not appear in `camp-lowering`, WIR emission, `camp-metadata` or the metadata writers, and
PC-1 fails when it does (section 5). A fold whose result would be written into output is not done for a residual.

Positive-extent checks (`fixed byte[N]` with a residual `N`) emit
`addPositiveConstraint` with the source location; the build also checks every target in
the catalog, for diagnostics only.

**Constants in the interface** (`MODULE_LOADING_CONTRACT.md`, sections 4 and 8). An inline
constant whose value is the same on every target is folded into the metadata. A constant
that depends on `sizeof`, an alignment, an offset or a pointer width is carried
symbolically: its metadata record holds the residual expression in the bound-constant
grammar (literal, `SIZEOF`, `ALIGNOF`, `OFFSETOF`, add, subtract, multiply, with type and
field references by declaration identity), and the consumer binds it at startup like any
other bound constant. A constant that depends on a target fact or a project flag is carried
as alternatives, each under its predicate (condition kind CONSTANT), as in the WIR. Anything
outside the full constant-expression grammar is not a constant expression. No
target-dependent value is folded into metadata.

### 4.4 Facts, `requires`, `configured(...)`, flags

- **Context, not values.** Analysis and lowering carry a *requirement context*: a
  predicate that is the conjunction of the enclosing declarations' `requires` and the
  enclosing `configured(...)` arms. Nothing evaluates a fact.
- **`requirementProves(context, requirement)`** replaces `requirementEnabled`. Dev
  semantics 12 says analysis checks "whether the current requirement context proves
  availability"; this is that check, by implication over the atoms the two predicates
  mention (a truth table up to 16 atoms; beyond that a diagnostic that names the requirement asks
  the author to simplify). The 16-atom limit is a new limit users can hit: it is recorded
  beside Camp's other implementation limits in `tools/README.md` (`probe-limits`) with a
  `probe-limits.sh` case, and the owner confirmed it (steering 07), so it is no longer provisional. A use of an entity whose availability the context does not prove is the
  existing "unavailable" diagnostic, now meaning *unavailable on some catalog target*.
- **Alternatives are kept.** Every declaration under `requires` is analyzed and lowered
  once and emitted with a condition: type and field (kind 1, 2), constant, data,
  global, initializer, function, native symbol, import, export. Two declarations that
  differ only in mutually exclusive `requires` are legal (dev semantics 12); duplicate
  detection compares them under the conjunction of their contexts and reports a
  duplicate only when the conjunction is satisfiable.
- **`configured(...)`.** Both arms are lowered, each into blocks that carry the arm's
  predicate (block and edge conditions); the branch is a `BR.BOUND` naming it. The reason
  for conditioned blocks, not `BR.BOUND` alone: an arm may name an entity that exists only
  under the predicate, and the reference rule (`conditions-v1.md`) requires the
  referencing block's predicate to imply the entity's. An inactive arm then contributes
  no binding, layout, import or reachability obligation, so it need not verify on a
  target where it is inactive.
- **Project flags (`--declare`, `--configure`).** *Proposed change (camp/hq#774, not yet accepted):*
  `OPEN_FLAGS_DESIGN.md` stops this substitution and keeps flags as atoms of the image. A flag is a *formula over target
  atoms and other flags*. The producer substitutes each flag's formula (or its default
  constant) into every predicate that mentions it, so the `PREDICATES` section holds
  target atoms only and no format change is needed. The module also records each flag in
  a `camp.flags` metadata table: name, default, formula text, the declaring and
  configuring module. The loader checks duplicates from that table. This replaces
  contract section 7 item 7's "the loader evaluates the formulas": the loader evaluates
  predicates against the host; the flag formulas are already inside them. The
  contract's `DUPLICATE_FACT` check stays, reading the table.
- **Dependency facts inside the WIR.** The WIR already names the facts its predicates
  use (the in-process path reads them with `getConditionFact`); S1 makes the call
  dependencies and conditions Waystone needs derivable from the WIR sections themselves,
  closing Waystone open item row 1. The host gives values for exactly those names. Camp no
  longer builds a call-dependency graph beside the WIR for the in-process path. Whether
  the fact list needs a new section or the existing ones suffice is settled in S1 and
  reported in the stage's Outcome.

### 4.5 Type specs, call specs, conversions

- **Validity** of a type spec or call spec is `requirementProves(context, spec
  availability)` against the catalog's declared specs, including other targets (dev
  semantics 12). No target is selected. Unknown versus known-but-unavailable stay
  separate diagnostics.
- **Carrying.** The spec's *name* is kept in the WIR: call specs already are
  (`WIR_IMPORT_FLAG_CALLSPEC`); type specs travel as a pointer or integer facet that names the
  spec (WIR specification section 11, extension facets). The numeric
  `representationKey` and `runtimePlanKey` are not carried; the lowering fields
  `targetRepresentationKey` and `targetPlanKey` (`camp_lowering_types.camp`) are replaced by
  the name. Waystone resolves the name when it materializes.
- **Conversions** between values with different type specs are the one place the
  classification itself comes from target rules. Answered (Q-03, steering 04): classify
  the conversion against every catalog target on which both specs are available under the
  requirement context, for diagnostics only, and emit the symbolic conversion. Where those
  targets disagree, use the strictest classification, and say in the diagnostic that the
  conversion is target-sensitive and on which targets it differs.

### 4.6 Waystone work this needs (second half of the stage)

1. The binder and materializer select every condition kind Camp emits: type, field,
   constant, data, global, initializer, function, block, edge, import, export, native
   symbol, constraint (today only imports and functions).
2. Inactive fields take no space; the layout the binder computes uses active fields.
3. `BR.BOUND` in the interpreter (the verifier already range-checks the opcode).
4. The facts a WIR needs are read from the WIR (open item row 1).
5. The full constant-expression grammar of WIR specification section 14.4 (`SDIV`, `UDIV`,
   `SREM`, `UREM`, `AND`, `OR`, `XOR`, `NOT`, `SHL`, `SHR_S`, `SHR_U`, `NEG`, the comparisons,
   `LAND`, `LOR`, `LNOT`, `SELECT`, `CONVERT`), with its evaluation errors (division by zero,
   invalid shift, overflow, unrepresentable conversion). A static initializer that is not a constant
   expression is rejected: there is no start-up initializer function (hq#718).
6. `run` and `test` load `.wir` and materialize it for the host the same way whether it
   came from this build or from disk (stage work item 4).

### 4.7 Bound-width integer types (Q-11, owner ruling in steering 10)

`alias time_t = configured(SYSABI_GLIBC && ARCH_X86): int, nint;` selects a different scalar on
different targets. The owner's ruling: one WIR type whose width and signedness the target chooses at
start-up, for chains whose arms are all integer scalars; a diagnostic for every other chain that names a
target fact; build-time selection, unchanged, for chains whose conditions name no target fact. This is
how `nint` already works (4.1), extended from "the pointer width" to "the arm the chain selects".

**Which chains.** After the producer substitutes each flag's formula or default (section 4.4), the arms
of an alias chain carry predicates over target atoms and constants. Arms whose predicate is constant
false are dropped; a constant-true arm ends the chain (a later arm is unreachable). If no target atom is
left, the first true arm is picked at build time and the alias is an ordinary alias (golden `02-1-14`).
Otherwise the chain is a *bound-width integer* when every remaining arm canonicalizes to one of `sbyte`,
`byte`, `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `nint`, `nuint`; an arm that is itself a
target-dependent chain is flattened (its arms follow, each under the conjunction of the outer arm's
predicate and its own). Any other arm (a character type, `bool`, a float, a pointer, a struct, a type
that carries a spec) gets `SEMANTIC_ALIAS_TARGET_CHAIN_UNSUPPORTED`, which names the alias and says such
chains are not supported yet. Specifier aliases (`alias _api = configured(...): ...`) are a different
declaration and keep their rules (dev language 03). Aliases are transparent: two aliases with the same
ordered (predicate, arm) list are the same type, and an alias of a bound alias is that type.

**The WIR record.** Two new type kinds in the `TYPES` section, `WirTypeKind.BOUND_INT = 6` and
`BOUND_ARM = 7`. A `BOUND_INT` record is the type everything else names (a field, register, parameter,
return or array element type). Its `relatedType` slot is the id of the first `BOUND_ARM`; its other
slots are zero. A `BOUND_ARM` record carries one integer primitive in its `primitive` slot, the id of the
next arm in `relatedType` (zero for the last), and a type condition (kind 1, owner 0) holding the arm's
predicate over target atoms, as the source states it. The list keeps the source order, and the arm the
target binds is the first whose condition is active; the last arm (the alias's fallback) carries no
condition, so it is active on every target. No selector, new section or new constant kind is needed.
Records are canonical: an arm is emitted only in a chain, and a chain of one arm is not emitted (the arm
is the type).

**How the binder settles it.** `loadTypes` already skips inactive type records. For each `BOUND_INT`
head, binding walks the arm list in the image, takes the first arm that is active, and binds the head as
a `PRIMITIVE` of that arm's primitive: `byteSize`, `alignment` and `executionClass` come from
`wirTargetPrimitive*` as for any primitive. No active arm is `BOUND_TYPE_NO_ARM` (a producer that omits
the unconditioned last arm), a bind error that names the head. After binding,
nothing downstream (layout, constants, runtime, materialize, the C emitter) sees a bound type, so
`sizeof`, `alignof`, `offsetof` over a struct holding one, arithmetic wrap-around, `LOG` rendering and
native calls need no code of their own. The inactive arms are never bound and so contribute no
obligation.

**The verifier** (target-free) checks structure only: a `BOUND_ARM` names an integer primitive (not
`NONE`, `B1`, `VOID`, `F32`, `F64`); an arm list is acyclic, at most 16 long, and each arm belongs to
exactly one head; a head is not an arm and an arm is never named by a register, field, parameter, return
or array element (only by the list); every arm but the last carries a condition. Where an instruction needs a class
(`LOG` of kind signed, unsigned or hex, the atomic value types), a head has the class its arms agree on;
an arm list that mixes signed and unsigned arms is accepted for hex, bool and the signedness-neutral
instructions (move, load, store, add, sub, mul, and, or, xor, shl, neg, equality) and rejected for the
others. The reference rule (`conditions-v1.md`) does not apply to the list link: a head never needs its
arms active.

**Analysis.** One semantic type, `SemanticTypeKind.BOUND_INTEGER`, holds the ordered arms (predicate
and arm type) and is created by `canonicalType` for such a chain; the declaration is analyzed once and
nothing is copied per arm. Arithmetic and conversions on it are *typed against every arm, for
diagnostics, and emitted once*:

- **Operators** `+ - * & | ^ << ==  !=`, unary `- ~`, assignment and copy: the operation is typed once
  per arm with the bound type replaced by the arm. When every arm gives one result type, that is the
  result type; when each arm's result is the arm's own type, the result is the bound type; any other
  case is `SEMANTIC_BOUND_INTEGER_RESULT_DEPENDS`, which lists the arms and asks for a cast.
- **Sign-dependent operations** (`/ % >> < <= > >=`, a widening conversion, a conversion to a floating
  type): allowed only when every arm has the same signedness; otherwise
  `SEMANTIC_BOUND_INTEGER_SIGN_DEPENDENT` names the alias and the arms. Chains in the library today
  that mix them (`dev_t`: `int`/`ulong`, `clockid_t`: `uint`/`int`) are used only to store, pass and
  compare for equality.
- **Conversions** to and from a bound type are classified against every arm (arm against the other
  side, or against every arm of the other side); the strictest classification wins, and when arms
  disagree the diagnostic says the conversion is target-sensitive and on which arms it differs (Q-03,
  dev semantics 12, "Conversion Policy Tables"). A constant converted to or from a bound type is
  range-checked against every arm. `sizeof(T)` of the bound type is the bound constant `SIZEOF(head)`;
  `alignof` and a struct's `offsetof` likewise.
- **Lowering** has one scalar kind, *bound integer*, which names the head. It chooses instructions the
  way a native-width scalar does (4.1): the ordering of a bound integer against a fixed width uses the
  smallest and largest width any arm can have (`semanticPrimitiveMinimumBits` and
  `semanticPrimitiveMaximumBits` over the arms), so a conversion that is a widening on every arm is
  one and every other is the narrowing form.

**What PC-1 to PC-4 cover.** PC-1: `canonicalType`, `resolveSpecAlias` and the alias code take no
target; the new diagnostics and the arm walk are in modules PC-1 already scans, so a target fact read
there fails the scan. PC-2: one `.wir` holding a field, a parameter, a local and a `sizeof` of a chain
(taken from the library: `time_t`) is materialized for a 4-byte and an 8-byte pointer target on glibc
and on Darwin; each case checks the chosen arm (size, offset of the next field, wrap-around of an
addition at the bound width) and `BOUND_TYPE_NO_ARM` for a list whose last arm has a condition that is false. PC-3: the
library's `.wir` holds the seven chains (`time_t`, `off_t`, `mode_t`, `ino_t`, `dev_t`, `blkcnt_t`,
`clockid_t`) as `BOUND_INT` records, and the test lists them. PC-4: the PC-2 program runs from disk and
in memory with the same output and status.

**Waystone work, the same round as Q-08's records:** the WIR specification (`9.2` and the type-record
description), `wir_semantics.camp` (kinds, diagnostics), the emitter API (`addBoundIntType`,
`addBoundArmType`), verifier, binder, `.wirs` read and write (a `bound { ... }` form), and tests for
each; runtime and materializer are exercised by tests only. Cost: about 6-9 hours Waystone plus 8-12
hours Camp (semantics 4, lowering 2, emission 1, service tests and library 3); S4 closes after it.

### 4.8 Natural-width range (Q-15, owner rulings in steering 16)

The rules are the owner's and live in `nint-width-and-carrier-rules.md` at the workspace root ("the
rules document"); this section only says how the build carries them. Every compilation *assumes* that
plain `nint`/`nuint` is between a minimum and a maximum width, 4 and 8 bytes by default. The assumption
changes diagnostics only. It is never a build-time choice of layout, and nothing else in the output
depends on it.

**Options.** `--natural-min <2|4|8>` and `--natural-max <2|4|8>` (bytes), on the command line and as lines
of a `.campbuild`; min must not exceed max, and any other value or order is a usage diagnostic. They are
compiler options, not `-d` flags: `requires` and `configured(...)` cannot name them. They are carried in
`BuildRequest` and `CompilationOptions`, set once on the type system (`SemanticNaturalRange`), and read
only by semantics diagnostics and the two records below.

**Where the range is read (diagnostics only).**

- Conversions (rules 1.2): `semanticPrimitiveMinimumBits` and `semanticPrimitiveMaximumBits` take the
  range in place of today's fixed 32 and 64.
- Constants of plain `nint`/`nuint` (1.3) are checked against the minimum. This replaces S4t's check
  against every catalog data layout for the default domain; constants whose value is a residual
  (`sizeof`, offsets) keep the catalog check, which already is diagnostic-only.
- Integer carriers (1.4, 1.5): the payload's largest size must fit the carrier's smallest. Today's
  `semanticCarrierPayloadFits` takes `nint` at its widest on both sides; it becomes the range rule,
  including the Q-11 bound-width aliases (their arms give the payload's largest size). A data pointer
  payload of the default domain stays exempt; one with a non-default spec is not (2.3).
- Spec'd forms (2.4): a spec has a fixed width per catalog target. Through a specifier alias on target
  facts its width range is the union over the alias's arms; a `_targettype` arm contributes the assumed
  range. Conversions, constants and carriers use the same min/max rules. Between two natural domains
  with different specs a conversion takes the stricter of two results: the range rule
  (`classifyPrimitiveSemanticConversionBetween`, source maximum against destination minimum) and the
  catalog's pointer conversion table (`sweepConversion`). So `nint` to `nint _far` needs a cast under
  the default range although it never narrows on a catalog target, `int` to `nint _near` needs one
  because the 16-bit targets give `_near` 2 bytes, and `_near` to `_far` is implicit where the table says so.
  The owner's wider question is open and is decided after B9 (tix d0d9): whether a target may declare
  conversions between natural-integer specifiers apart from its pointer conversions, and what the default
  domain converts to. Until then no golden checks a conversion between two differently specified natural
  integers. Conversions between a natural integer with a spec and a fixed-width integer, and the carrier
  fit, use the spec's width range and compare per target.
- Errors for a spec on an erased carrier or on a generic parameter (2.5), and `typenameof` without the
  spec.

**Beta's catalog.** `_near`, `_far` and `_huge` are pointer-only today and `nint _far` is rejected,
against language 08 and 17 and the rules document, 2.1. A ticket (`beta, camp, waystone`) covers it; it
is fixed first because the spec'd-form checks need it.

**What the image carries.** Two kinds of record, both ordinary *bound constraints* of the kind S2 already
emits (`addPositiveConstraint` with the source location), so Waystone needs no Camp-specific logic:

1. The range: `SIZEOF(nint) >= min`, `SIZEOF(nint) <= max`, and `SIZEOF(nint) >= SIZEOF(void*)` (the
   default natural integer holds a default data pointer; rules 1.6, both bounds checked).
2. The spec widths the image assumed: for each spec'd natural integer, spec'd data pointer or spec alias
   the build checked against a width range, one constraint per bound it relied on (rules 2.4).

Record 2 needs one new late-constant kind, `SPECWIDTH` (const-expr kind 38: the width in bytes the bound target gives
the type specifier named by an image string, the natural width when the target lists none; `WirTarget` carries the
widths it lists). The build records, for each specifier a check asked the width range of (`specWidthRange`, the one
place conversions, constants and carriers read it), the minimum and maximum it used; a specifier no check asked about
records nothing. The binder refuses a target on which any constraint is false and names the constraint's location. Each
image is checked on its own (1.7). The range is also written to the module's metadata
(two columns appended to the `camp.api` module row in schema 1.5, `natural_minimum_bytes` and
`natural_maximum_bytes`; `CampMetadataReader.getNaturalRange` reads them, and zero in both means none was
recorded), which B9.5 reads to report an incompatible library at compile time; reporting is B9.5's.

**Specifier aliases on target facts (steering 17, section 2).** S4v's fallback half is wrong for an alias
whose conditions name target facts, because the choice is then the target's (owner decision 1, rules
2.4). Until arms are carried, such an alias that the requirement context does not prove an arm of
reports `SEMANTIC_SPEC_ALIAS_TARGET_UNSUPPORTED`, naming the alias, in place of taking the fallback. A
chain that names only flags, or whose arm the context proves, is unchanged. Carrying the arms (their
conditions and spec names in the WIR, chosen by the binder as 4.7 does for bound-width integers; a type
spec alias diagnosed by its width range, a call spec alias classified against every arm with the
strictest winning, 4.5) is estimated at 10-14 hours (semantics 4, lowering 2, emission and WIR 3,
Waystone 4, tests 2) and is queued as a complexity entry (Q-19); the diagnostic stays until it is
accepted. The plan, by arm:

| Arm | Work | Hours |
|---|---|---|
| Semantics | An unresolved alias keeps its ordered arms (condition formula, spec name) instead of one chosen spec; a type spec alias gets the union width range of its arms (already how N4 sees a default-width arm); a call spec alias is classified against every arm and the strictest classification wins; an arm no catalog target can reach is reported | 4 |
| Lowering | The carried arms become part of the lowered type or call (like Q-11's bound-width arms) so no later pass re-derives them | 2 |
| Emission and WIR | WIR encoding of the arm list for types and calls; metadata for libraries; round trip and portability of the `.wir` | 3 |
| Waystone | The binder evaluates the arms against the target's declared facts at startup and picks the first that holds, for data layout, conversion and call lowering; a target that satisfies no arm and has no fallback is refused naming the alias | 4 |
| Tests | Module tests per arm, one golden extending an existing spec-alias purpose, output comparison | 2 |

`setSpecContext` no longer truncates a requirement text silently (`REQUIREMENT_TOO_LONG` reports any
text over 256 characters, and `RESOURCE_LIMIT` an overflowing name table), and the 64-target cap is a
stated catalog limit in `tools/README.md`: loading a catalog of more targets is refused with
`RESOURCE_LIMIT`, so `contextProves` and `semanticLayoutApplies` can never see more than 64.

**Slices and hours.**

| Slice | Work | Hours |
|---|---|---|
| N1 | Options in the build file, CLI and service; the range on the type system; usage diagnostics; README and help text | 3 |
| N2 | Conversion table and `nint`/`nuint` constants against the range; S4t's default-domain layout check removed | 3 |
| N3 | Carrier size rule including Q-11 alias payloads; pointer exemption for the default domain only | 3 |
| N4 | Catalog accepts specs on natural integers (ticket); spec widths per target; width ranges of spec'd forms and of spec aliases; spec on erased carrier or generic parameter; `typenameof` | 7 |
| N5 | S4v: not-supported diagnostic for a target-fact spec alias; unbounded requirement text; stated 64-target limit | 3 |
| N6 | Image constraints; Waystone binder startup check (declared fact values); module tests | 5 |
| N7 | `camp.naturalRange` metadata record and its reader; metadata tests | 2 |
| N8 | Goldens (expanded first), output comparison per slice, documents | 4 |

About 30 hours. B9.4's estimate of 37-54 hours becomes 67-84; the added work is B9.4's, since it
settles what the build decides. Carrying spec alias arms (10-14 hours) is not in the figure.

### 4.9 Target-fact inline constants (Q-22, owner ruling in steering 22: option 2)

`inline int O_CREAT = configured(SYSABI_DARWIN) ? 0x200 : 0x40;` is a constant whose value the target
decides. A build selects no target, so the constant evaluator must not read the fact as false (S5 did, and
the standard library then opened files with the glibc flag values on macOS). The owner's ruling: the
constant stays a constant, is settled when the image is bound, never folds at build, and works in every
context. No language restriction is added.

**What is symbolic.** A `configured(...)` formula is *symbolic* when any atom in it is a target fact or a
flag whose formula names one (`SemanticTypeSystem.isSymbolic`, set by the service for 4.7). A formula over
no symbolic atom folds at build as before. One over a symbolic atom makes the constant evaluator's
value a *residual boolean*, and any `?:`, `!`, `&&`, `||`, `==` or arithmetic over it is residual too, by
the rules residual values already follow for `sizeof`.

**The residual program.** `SemanticConstantStepKind.FACT` is a new step: it pushes the boolean value of one
`configured(...)` formula. Its `value` holds the snapshot-local formula the symbol index interns from the
formula text (`SymbolIndex.internConfiguredFormulaText`, new: the evaluator works from text, and bodies
reach the same formula table through `importConfiguredFormula`). The existing `TERNARY` step then selects
between the two arm programs; both arms are always evaluated (they are pure).

**How each context uses it.**

| Context | Treatment |
|---|---|
| A use in a body | `semanticExecutableAppendResidual` binds a `FACT` step as the executable value kind `CONFIGURED` carrying the formula, exactly what a written `configured(F)` in a body already is, so lowering and the bound branch (`BR.BOUND`, 4.4) need no new code. No WIR format change. |
| Another inline constant's initializer | The residual program composes: the reading constant's program embeds the read constant's steps. Metadata records the residual with `CAMP_METADATA_VALUE_RESIDUAL` and its text, so a consumer of the interface sees the same program. |
| A global's initializer, a field default | Not code: a static initial value is data laid out at build, and the language has no startup code for it. A value a target settles (a target fact, `sizeof(nint)`, `sizeof` of any struct, an inline constant over any of them) has no bits at build. S10e rejected it for want of a place to put it; **slice B (done in B9.4, owner ruling 2026-11-21) stores it as a late constant**: the semantic constant keeps its residual program as the field's initial value, lowering turns the program into typed postfix steps (`LoweringStaticInitKind.RESIDUAL`, `LoweringConstStep`), and `camp-wir` builds a const-expression tree from them (`PREDICATE` for a fact, `SIZEOF` for a size, `SELECT`, typed `ADD`/`SUB`/`MUL` and the late-constant operations of 14.4) that an `INIT_STORE` of the global's initializer chain puts at the field's bound offset. The binder computes the value when it binds the image, so one image holds each target's value. A program that cannot be typed (two literals meet, the operand types differ) is still rejected with the "not a compile-time constant expression" diagnostic. |
| A `case` label | The label is bound where the program runs, like a body use: the switch compares the selector with each bound label in order. Only beta accepts two equal labels (the first wins): the bootstrap's emitted C fails in clang with `duplicate case value`. No distinctness check exists in beta for any label, so none is added for residual labels: a duplicate under some fact takes the first, on that target only. Whether duplicate labels are an error is the owner's open question, ticket 91ea; beta's behavior is not changed until it is answered. A check would be a truth table over the facts the labels name. |
| An array length or `fixed` size | **Slice D (done in B9.4, owner ruling 2026-11-21).** The type's element count is a *late constant* (`count_kind = late_constant`, specification 9.5). A `fixed` field, global or local whose length is `sizeof(nint)`, `sizeof` of a struct that holds a pointer, a target fact or an inline constant over them is `FIXED_ARRAY` with `elementCount` 0, a `storedExtent` text and a `lateExtent` entry (`SemanticLateExtent`: the residual steps and their value type). The length takes part in type identity by the canonical residual text (two lengths with the same program are one type; generic substitution keeps it with `fixedArrayLike`). The size and the offsets after the array are bound constants: lowering describes the storage with typed `LoweringConstStep`s (`lateStart`/`lateCount`), and `.length` of the array and of a view of it is a `RESIDUAL` operand; in a body `.length` expands to ordinary executable values. `camp-wir` writes the count as a late constant and adds a POSITIVE constraint (a count of zero or less fails the bind). `new` and `stackalloc` with listed items over such an extent are accepted: a hidden requirement type (a late `byte` array of `extent - items + 1`) makes the bind fail on a target where the items do not fit. Metadata keeps the length's canonical residual text in the type-spec column of the array type (the existing column, no `camp.api` schema change), and the projection prints that text as the length (`fixed byte[sizeof(nint)] bytes;`). A static brace list into such an array is rejected as not constant. |

**The WIR record (the one format change).** One new constant-expression kind, `PREDICATE` (const-expr
kind 39): its data field holds a nonzero predicate ID of the image's `PREDICATES` pool (predicates-v1.md);
its value is 1 when the predicate holds on the bound target, else 0, typed `b1`. It combines with the
existing `SELECT` (kind 32: condition in the data record, true value in `left`, false value in `right`) and
the other late-constant operations, so `configured(F) ? a : b` is `SELECT(PREDICATE(p), a, b)`. The binder
evaluates it from the same fact assignment attachments use; a fact the target does not declare is
`PREDICATE_UNKNOWN_FACT`, never false (conditions-v1). The verifier rejects a zero or out-of-range predicate
ID. It is language-neutral, additive, and images that never use it are unchanged. The specification draft
(14.4 and the `.wirs` assembler and disassembler) names it.

**Metadata.** A residual constant is recorded as `CAMP_METADATA_VALUE_RESIDUAL` with the canonical residual
text; the text names a fact atom by its catalog name, so no target value is recorded (PC-1).

**Slices and hours.**

| Slice | Work | Hours |
|---|---|---|
| A | Evaluator: symbolic formula gives a residual boolean with `FACT` steps; formula text interning; residual binder `FACT` to `CONFIGURED`; composition through other constants; metadata text; the Q-22 probe returns 11; library suite 30 of 30 | 10 |
| B | **Done in B9.4.** `PREDICATE` kind in `wstn-core`, `wstn-verify`, `wstn-bind`, `wstn-emit`, the `.wirs` disassembler (a predicate pool makes the text lossless, so no semantic assembler form is needed) and the specification; semantics, lowering and `camp-wir` store a global's or static field's residual initial value as a late constant (`INIT_STORE`) | 7 |
| C | `case` labels: they work with no new code (S10a); no distinctness check exists for any label, so none is added | 0 |
| D | **Done in B9.4.** Array length and `fixed` size from a late constant: semantic type identity, lowering and WIR `late_constant` counts, bound `.length`, `sizeof`, listed items against such an extent | 12 |
| E | Module tests in each module, one golden extension (an inline constant over a target fact used in a body and in a constant context), output comparison | 4 |

About 38 hours as first costed; A, B and D are done, C is not needed, and A with Q-24 fixed the library suite. A comes first. The path is the owner's; the hours
are queued as a complexity entry (Q-23) because they pass the 20 the steering allows before one.

### 4.10 A conditional `@symbol` over a target fact (Q-24)

`@symbol(configured(SYSABI_DARWIN && ARCH_X64) ? "stat$INODE64" : "stat")` names the native function by the
target, which a build does not select. Lowering used to evaluate the formula over the build's values, where
every target fact is false, and bound `stat` only; on x86-64 macOS that function has another structure layout.

`semanticSymbolArms` lists the alternatives of one attribute. A flag the build declares is decided there
(a false arm is dropped, a true one ends the list); a target fact stays in the arm's condition, an
availability formula. A call whose `@symbol` has more than one alternative is lowered as a bound branch
(the shape `scalarLowerConfigured` builds): the arguments are lowered first, each alternative's condition is
tested in turn, and each arm calls the function under its own name in a block that carries the arm's
condition (the alternative's own condition and the negation of those before it, under the condition of the
statement), so each arm's import has that condition (S8). A result goes through a local that the join
block loads. No WIR format change. Binding a native function by a conditional `@symbol` anywhere else (a
function pointer, a wrapper) reports an unsupported operation until it is needed.

## 5. Plumbing, the host target, and PC-1's allow-list

**Removed from the build path:** `compilationSelectTarget`, the selected target in
`Compilation`, `targetValues` building in `camp-cli` (`camp_cli_compile.camp:483`,
`camp_cli_build.camp:1024`, `camp_cli_artifact.camp:86`), `camp-service`
(`camp_service.camp:586`, `camp_conditional_service.camp:44`,
`camp_service_compilation.camp:2173`), the analysis cache's target key, `--target` on
build-path commands (already rejected at B9.2).

**Kept, outside the build path:**

- `run` and `test`: after the WIR exists, the CLI resolves the host target and gives it,
  with the WIR bytes, to `wstn-runtime`. Camp code does not read a fact from it.
- `waystone materialize --target` is Waystone's and unchanged.
- Tools that display which alternatives are active (a language server greying inactive
  code) pass an explicit `FactValues` input to `camp-metadata`; they do not pass a target.

**PC-1 allow-list** (the only modules that may mention `ResolvedTarget`,
`TargetDataLayout`, `getDataLayout`, `isFactEnabled` or `getPointerByteSize`):

| Module | Why |
|---|---|
| `camp-target`, `camp-target-waystone` | The catalog and its adapter. |
| `camp-cli`, in the `run`, `test` and `materialize` paths only | Resolves the host and hands it to Waystone. |
| `camp-wir` execution (`camp_wir_execution.camp`) | Hands the host to `wstn-runtime`; reads no fact. |
| `camp-service`, the execution file or files only (`camp_service_execution.camp`: session creation, the run and test entry points, the unlowered-extern check) | Owner ruling of 2026-11-21 (steering 17, Q-17). After the WIR exists, the service resolves the host (`TargetCatalog.resolveHostTarget`) and hands it to Waystone, as the CLI's `run` and `test` do, so a language server or the shared library can run a program without naming a target. An explicit target is an optional override for tests. The rest of `camp-service` stays scanned, and `Compilation` holds no target. |

PC-1 scans `camp-syntax`, `camp-symbols`, `camp-expansion`, `camp-semantics`,
`camp-lowering`, `camp-wir` (emission), `camp-metadata`, `camp-service` and `camp-build`
for those names and for `getFirstField`-style byte offsets; any hit outside the list
fails. `camp-cli`'s build, analyze, metadata and `build`-path files are scanned and may
not contain a hit. Reviewing a new allow-list entry is the owner's.

**The name list is by what a name asks, not only by the six above.** A query that survives
under a new name is the regression PC-1 exists to catch, so the script lists every query
that section 3 replaces, each with a one-line reason in the script: `configurationValues`
(the selected configuration's values), `getPointerByteAlignment` (a pointer alignment),
`queryTypeSpec`, `queryCallSpec` and `queryConversion` (target specs and conversion rules),
`requirementEnabled` (a fact's value; replaced by `requirementProves`), and the
`targetRepresentationKey` and `targetPlanKey` fields (keys derived from the selected
target), together with the six names of the allow-list table. A new query of the same kind
is added to the list in the commit that introduces it.

**`DiagnosticLayout` stays in diagnostics** (section 4.3). PC-1 also fails when
`DiagnosticLayout`, or any value derived from it, appears in `camp-lowering`, `camp-wir`
emission, `camp-metadata` or the metadata writers.

## 6. Sites that seem to need an answer at build time

No site needs a *chosen target*. Three needed an answer the WIR could not yet express or
the build could not yet reach without one. Steering 04 answered each.

1. **Q-02, constant arithmetic.** The WIR bound-constant grammar is literal, `SIZEOF`,
   `ALIGNOF`, `OFFSETOF`, add, subtract, multiply. Source constants can divide, shift,
   mask, compare and convert. In a function body that is fine (`LOAD.BC` then ordinary
   instructions). In an array extent, a static initializer, an enum value or a `case`
   label there is nowhere to run code. **Answered, option 1:** Waystone implements the full
   constant-expression grammar its specification (section 14.4) already requires, in S1.
2. **Q-03, type-spec conversions.** The classification of a conversion between two type
   specs, and the representation-preserving move that follows, come from target rules.
   **Answered, option 1** (section 4.5).
3. **Q-04, capability-gated operations.** `camp_scalar_lowering.camp:894` rejects a
   64-bit operation when the selected target lacks `HAS_INT64`. **Answered, option 2:**
   Waystone refuses to bind a function that needs 64-bit integers on a target without them,
   naming the function and its source location (WIR specification section 14). Nothing is
   decided at build time.

## 7. Order of work and cost

Each sub-step is committed with its tests; none carries `Beta-Stage: B9.4` until the
last. The tree builds and the module tests of the touched modules pass at each commit.
Estimates are focused working hours for one agent and include module tests; they are an
estimate, and S4 is the one most likely to run over.

| Step | Work | Hours |
|---|---|---|
| S1 | Waystone: select every condition kind; inactive fields take no space; `BR.BOUND` in the interpreter; facts read from the WIR; bound-constant grammar per Q-02; loader limits stay for B9.6. Waystone tests and `.wirs` fixtures. | 5–7 |
| S2 | `camp-wir` emission: conditions on every kind, block and edge conditions, `BR.BOUND`, `ALIGNOF`/`OFFSETOF`/arithmetic bound constants, constraints with locations, real field types in place of byte arrays, spec names, `camp.flags` table. | 5–7 |
| S3 | `camp-lowering`: drop sizes, offsets and plan keys; aggregates from fields; vtables and carriers as typed structs; native-width scalars; conditioned blocks for `configured(...)`; requirement context carried. | 6–8 |
| S4 | `camp-semantics` and `camp-expansion`: `requirementProves`, alternatives kept, duplicate detection under conditions, spec validity by proof, residual-only constants with diagnostics checked against every catalog target, layout code removed. | 8–12 |
| S5 | `camp-service`, `camp-cli`, `camp-metadata`: remove target selection from the build path; `FactValues` for tools; one run path (`run`/`test` load `.wir` and materialize for the host); remove every pass-through `ResolvedTarget`. | 4–6 |
| S6 | Standard library builds to one portable `.wir`; install script installs it. | 2–3 |
| S7 | PC-1 to PC-4; rewrite the goldens whose Purpose or Checklist says the build decides (the search found `02-1-17`, `02-1-19`, `02-1-26`, `02-1-28`, `01-1-25`, `05-2-03`, `05-2-08`, `10-2-08`, `13-1-40` and `CHECKLIST.md`; each is read before it is called affected); documents (camp-cli README and the others). | 4–6 |
| S8 | `tools/compare-outputs.sh` summarized by cause; module tests of every touched module; one full macOS golden suite; library suite through the portable `.wir`. | 3–5 |

Total about 37–54 hours. The order puts Waystone first because Camp's emission needs
the selection to be testable end to end, and analysis last among the compiler modules
because the lowering and emission changes can be tested earlier with the old analysis
feeding them symbolic layouts.

## 8. Risks

1. **Analysis under conditions (S4)** is new behavior, not a refactor: `requirementProves`,
   duplicate detection, overload resolution over alternatives that exist only on some
   targets. A defect here shows as a wrong diagnostic, not a crash. Mitigation: golden
   groups 02 (availability), 01 (structure) and 13 (generics) run after each S4 commit.
2. **Output differs nearly everywhere.** `compare-outputs` will differ for almost every
   input; the summary groups differences by cause (byte arrays to real types, conditions
   on new kinds, spec names).
3. **Verification of the inactive arm.** An arm that names a type present only on some
   targets must verify without that type; this depends on S1's reference rule
   implementation.
4. **Run time.** Binding conditions and layouts at load adds start-up work; the B9.7
   timings measure it against the pre-stage baseline (Hello World, `run` 0.7 s).

## 9. Contract and document changes on acceptance

- `MODULE_LOADING_CONTRACT.md` section 7 item 7: flag formulas are substituted into
  predicates and recorded in `camp.flags`; the loader evaluates predicates, not flags.
- Section 10 (PC table): PC-1's allow-list as in section 5.
- WIR specification section 9.2 and the type-record description, and `wstn-waystone` docs: the
  bound-width integer kinds (section 4.7).
- `camp-cli/README.md` and the B9 plan's B9.4 "Outcome".
