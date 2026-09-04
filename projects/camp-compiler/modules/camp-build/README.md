# Camp Build Model

`camp-build` parses caller-supplied `.campbuild` documents into a deterministic,
acyclic beta module graph. It depends on `camp-core` for compact identities and
the beta-owned `ext-argparser` package for directive option parsing.

The model accepts a closed, caller-provided source universe rooted at beta. It
does not search the host filesystem or resolve packages, so every source and
direct project reference is validated against that universe before graph
construction. Syntax, target resolution, and package loading remain later-stage
responsibilities.
