# Beta Tools

Repository tools are portable shell and PowerShell entry points. They must keep
generated data within ignored `bin/`, `pub/`, `cache/`, or `tmp/` directories,
avoid machine-specific configuration, and produce stable diagnostics suitable
for automation.

`build.sh`/`build.ps1`, `test.sh`/`test.ps1`, and
`validate.sh`/`validate.ps1` provide the repository entry points. The bootstrap
wrappers require `CAMP_BOOTSTRAP_TOOL`; they never discover or modify alpha
implicitly. Structure, source, style, seeded-world, and plan validators remain
individually callable so failures can be isolated without running a build.

`validate-structure.sh` also enforces module isolation: dependencies recorded in
`docs/module-graph.tsv` must be static references to their `.campbuild` files,
and a module may not compile source from another module directly.

The baseline orchestrator currently covers the bootstrap modules established
in B1. B2's complete WIR and metadata suites are module tests under
`projects/wstn-waystone/modules/` and are recorded in the B2 evidence. Later
segments extend the root suite only when their product graph is ready.
