# camp-semantics

`camp-semantics` owns bound Camp types and target-materialized aggregate
layouts. The module keeps source type identity separate from physical layout:
aliases canonicalize through the active target facts, while scalar target facts
and type-specifier validation come only from the narrow `camp-target` façade.

Later semantic stages add signatures, bodies, flow, and lifetime analysis on
top of this type system. Concrete Waystone types and callbacks are deliberately
not exposed here.
