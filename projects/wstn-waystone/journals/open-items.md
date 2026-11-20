# Waystone open items

Only concrete unresolved work belongs here. Remove a row when it is resolved.

| Owner | Current limitation | Revisit trigger |
|---|---|---|
| Materializer | Complete dependency graphs are still supplied beside WIR rather than derived entirely from compiler-emitted WIR sections. | B9.4 (portable build output) carries the complete dependency facts inside the WIR. |
| Emitter/materializer | Some result workspaces retain fixed bounded arrays rather than measured segmented or spill storage. | B9 medium-project and legacy-host measurements define real capacity requirements. The loader's limits (8 modules, 64 edges, 64 facts, 256 startup values, 64-character names) are replaced by input-sized tables in B9.6; the requirements are in `journals/MODULE_LOADING_CONTRACT.md`, section 11. |
| CLI | One invocation accepts at most one external target extension even though the catalog builder supports multiple extensions. | A command workflow needs multiple extensions in one process. |
| WIRS | Assembly and disassembly retain whole-file text rather than streaming it. | A measured supported workload exceeds the approved memory profile. |
