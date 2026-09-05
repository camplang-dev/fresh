# camp-semantics

`camp-semantics` owns bound Camp types, callable signatures, overload selection,
source conversion classification, property validation, and target-materialized
aggregate layouts. The module keeps source identity separate from physical
layout: aliases canonicalize through active target facts, while scalar layout,
type specs, call specs, and target-owned conversion policy come only from the
narrow `camp-target` façade.

`bindSemanticTypes()` consumes parsed module documents together with their
declaration index. It binds nominal identity, generic parameters, field types,
interface relations, alias candidates, declaration storage modifiers, and
nested `requires` guards without retaining either syntax trees or source text.
Binding diagnostics carry the originating document and exact source span.
Signature binding retains declared parameter order, defaults and source-capture
forms, generic capabilities, attributes, async/iterator contracts, overload
identity, and property metadata.

Later semantic stages add bodies, flow, and lifetime analysis on top of this
declaration model. Concrete Waystone types and callbacks are deliberately not
exposed here.
