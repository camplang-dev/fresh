# Open items

Only concrete unresolved work belongs here. Remove a row when it is resolved.

| Owner | Current limitation | Revisit trigger |
|---|---|---|
| Camp compiler | Representative compilation-time and memory baselines do not yet exist. | B6 medium-project workload is available. |
| Tooling | Several repository validators still have shell implementations, and some PowerShell entry points call them. | The self-hosted compiler can host portable repository tooling; no later than release qualification. |
| Waystone materializer | Complete dependency graphs are still supplied beside WIR rather than derived entirely from compiler-emitted WIR sections. | B6 emits all entity and dependency domains. |
| Waystone emitter/materializer | Some result workspaces retain fixed bounded arrays rather than measured segmented or spill storage. | B9 medium-project and legacy-host measurements define real capacity requirements. |
| Waystone CLI | One invocation accepts at most one external target extension even though the catalog builder supports multiple extensions. | A command workflow needs multiple extensions in one process. |
| WIRS | Assembly and disassembly retain whole-file text rather than streaming it. | A measured supported workload exceeds the approved memory profile. |
