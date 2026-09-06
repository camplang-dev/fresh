# Camp Build Model

`camp-build` parses caller-supplied `.campbuild` documents into a deterministic,
acyclic beta module graph. It depends on `camp-core` for compact identities and
the beta-owned `ext-argparser` package for directive option parsing.

The model accepts a closed, caller-provided source universe rooted at beta. It
does not search the host filesystem or resolve packages, so every source and
direct project reference is validated against that universe before graph
construction. Syntax, target resolution, and package loading remain separate
responsibilities. Source-set directives for native inputs are preserved, while
the graph's source descriptors identify only Camp documents for frontend work.

The same `ext-argparser`-backed directive parser recognizes command arguments,
`.campbuild` lines, and source-directive adapters. `-d` declares a symbolic
module flag/default; `-c` configures an already declared flag. The resolver
retains formulas, scope, documentation, and provenance without mutating
imported Waystone facts.

`--project-reference PATH:static` contributes a direct source-module edge.
`--use PACKAGE@VERSION` is preserved as a package request for the read-only
package resolver; the build model does not restore or mutate package state.
