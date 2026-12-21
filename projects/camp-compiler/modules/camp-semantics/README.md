# camp-semantics

`camp-semantics` owns bound Camp types, callable signatures, overload selection,
source conversion classification, property validation, target-materialized
aggregate layouts, independently requested body analysis, inline constants,
and symbolic availability proof. The module keeps source identity separate from
physical layout: aliases canonicalize through active target facts, while scalar
layout, type specs, call specs, and target-owned conversion policy come only
from the narrow `camp-target` façade.

`bindSemanticTypes()` consumes parsed module documents together with their
declaration index. It binds nominal identity, generic parameters, field types,
interface relations, alias candidates, declaration storage modifiers, and
nested `requires` guards without retaining either syntax trees or source text.
Binding diagnostics carry the originating document and exact source span.
Signature binding retains declared parameter order, defaults and source-capture
forms, generic capabilities, attributes, async/iterator contracts, overload
identity, and property metadata.

Checked errors are part of those callable contracts: callers must catch or
propagate a declared `thrown` type, and implementations preserve interface and
override error channels. Public and exported APIs are checked for constructor,
parameter, prepared-result, and external-ABI shapes that would be unsafe or
surprising for callers. Invalid source remains a diagnostic result rather than
an exception from the compiler-facing API.

`bindSemanticBody()` binds one callable and the source bodies it directly
demands, retaining compact expression, flow, lifetime, diagnostic, and trace
results in `SemanticBodyAnalysis`. `bindSemanticConstants()` evaluates inline
constant dependencies; a value that depends on the target stays a residual expression, and a constant is checked against every catalog data layout.
`analyzeSemanticAvailability()` symbolically proves declaration requirements
and configured-flow guards over the supplied flag vocabulary, including source
alternatives that are inactive in the selected build. The module requirement
(`setModuleRequirement()` on `SemanticAvailabilityAnalysis` and
`SemanticBodyAnalysis`, the written `--requires` conditions joined as `(A) && (B)`) is assumed around every use in
every source, as if each file began with `requires (...);`; a flag's value never proves a use. The same requirement narrows
bound types in a body, supplies the cases a value-returning body must cover with `configured(...)` branches, and
joins a specifier's context (`SemanticTypeSystem.setModuleRequirement()`).
With `setImplicitMode(true)` an unproven use is accepted and `SemanticRequirementContribution` records `!(C) || (R)` for the use's
proof context C and the declaration's requirement R (just R when C is empty), once per distinct text, at its first position;
a use whose requirement names `TEST_MODULE` stays an error. The text is the proof pipeline's own; the Camp compiler publishes the simplified
form (BUG-638 rule 9, see `camp-syntax`).

Concrete Waystone types and callbacks are deliberately not exposed here.

Expanded leaf queries describe the complete physical shape of arrays, nested
optionals, callable carriers and distributive pointers. Written erased storage
retains its annotation and one-object identity. Callable newtype ascriptions
retain nominal identity while the shared comparison checks compatible reference
and trailing-out forms. Overrides preserve exact inherited parameter contracts.
Reference snapshots and copy-back intent are explicit executable-body facts;
lowering consumes them without reinterpreting source syntax.

A brace list takes its role from the target type: the `{ ? }` marker (uninitialized
array storage), direct array storage, an aggregate initializer, an array view
built from `{ .elements, .length }`, or an indexed fixed-field target such as
`.cells[i] = value`. Bracket array literals are removed. The executable model
carries the extent, the listed items and the no-fill flag for each allocation, so
lowering never re-reads the syntax.

Direct static references: `camp-core`, `camp-syntax`, `camp-symbols`, and
`camp-target`. The module never owns a target catalog and takes no resolved target; callers supply the catalog
only for sweeps over every target (layout checks, spec proofs, conversion rules).

## Switch labels

A `case` label must be a constant (`SEMANTIC_NONCONSTANT_SWITCH_LABEL`) whose type converts to the selector's. Two labels of one
switch whose values fold to the same number at build are `SEMANTIC_DUPLICATE_SWITCH_LABEL`, reported at the later label's value
(`validateSemanticSwitch`). A value that a target settles (a constant over a target fact) does not fold, so it is never compared.
Lowering gives each label a position in the switch body and dispatches to the first label that matches, so of two labels that
become equal only on a target, the first one wins and the later one is ignored, with no diagnostic. This differs on purpose from the
bootstrap, which rejects such labels as well (dev BUG-611, semantics 14), and it is the behavior AOT compilation will have when beta
gets it (owner ruling of 2026-11-22, Q-42; ticket 91ea).
