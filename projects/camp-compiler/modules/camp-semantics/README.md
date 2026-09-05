# camp-semantics

`camp-semantics` owns bound Camp types and target-materialized aggregate
layouts. The module keeps source type identity separate from physical layout:
aliases canonicalize through the active target facts, while scalar target facts
and type-specifier validation come only from the narrow `camp-target` façade.

`bindSemanticTypes()` consumes parsed module documents together with their
declaration index. It binds nominal identity, generic parameters, field types,
interface relations, alias candidates, declaration storage modifiers, and
nested `requires` guards without retaining either syntax trees or source text.
Binding diagnostics carry the originating document and exact source span.

Later semantic stages add signatures, bodies, flow, and lifetime analysis on
top of this type system. Concrete Waystone types and callbacks are deliberately
not exposed here.
