# Waystone open items

Only concrete unresolved work belongs here. Remove a row when it is resolved.

| Owner | Current limitation | Revisit trigger |
|---|---|---|
| Emitter/materializer | Some result workspaces retain fixed bounded arrays rather than measured segmented or spill storage. B9.10 measured the medium-project size from the standard library and the native compiler's function count, because the beta compiler cannot yet build its own modules ("These operands have no common type"; ticket e24a) (the standard library is 1,007 functions; the compiler is about 6,000, from 6,075 native functions in `bin/campc`) against the capacity of 16,384 functions and call edges: a medium project fits with about 2.7x headroom. | A real image over 16,384 functions or call edges, or a legacy-host measurement that needs more than the loader's input-sized tables (`journals/MODULE_LOADING_CONTRACT.md`, section 11). |
| CLI | One invocation accepts at most one external target extension even though the catalog builder supports multiple extensions. | A command workflow needs multiple extensions in one process. |
| WIRS | Assembly and disassembly retain whole-file text rather than streaming it. | A measured supported workload exceeds the approved memory profile. |
