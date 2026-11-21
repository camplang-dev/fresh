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
alternatives that are inactive in the selected build.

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
