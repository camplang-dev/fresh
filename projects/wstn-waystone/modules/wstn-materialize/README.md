# wstn-materialize

`wstn-materialize` evaluates portable WIR conditions against an immutable
`wstn-target` context, freezes reachability roots, prunes inactive graph
records, and records deterministic binding manifests. It depends on
`wstn-core`, `wstn-read`, `wstn-write`, `wstn-verify`, and `wstn-target`.

Portable package preservation and nonportable host materialization are separate
artifact roles. A package retains every conditional metadata declaration;
debug, release, and AOT profiles materialize only the selected target graph.
