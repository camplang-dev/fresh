# Open items

Only concrete unresolved work belongs here. Remove a row when it is resolved.

| Owner | Current limitation | Revisit trigger |
|---|---|---|
| Camp compiler | Representative compilation-time and memory baselines do not yet exist. | B6 medium-project workload is available. |
| Camp compiler | `camp-symbols` keeps the 10,000-declaration `@test` in `camp-symbols-stress.campbuild` only because alpha BUG-132 breaks an `@test` nested in a configured `requires` scope. Move it into the ordinary `camp-symbols` test project behind its scalability configuration once the repaired bootstrap compiler is available. | BUG-132 is fixed and the bootstrap tool is updated. |
| Tooling | Several repository validators still have shell implementations, and some PowerShell entry points call them. | The self-hosted compiler can host portable repository tooling; no later than release qualification. |
