# B4 WIRS debt register

Reviewed at the B4.10 gate for architecture, usability, memory use, and
refactoring. No unresolved item blocks B4.

| Item | State | Decision |
|---|---|---|
| Semantic versus complete-image selection | Closed | One automatic policy in `WirsDisassembler` prevents callers from accidentally losing records. |
| Opcode coverage drift | Closed | The released-opcode matrix enumerates `isWirOpcodeDefined`; future opcodes must add spelling, test, and documentation together. |
| Output corruption on failure | Closed | Named CLI outputs use exclusive temporary files and an atomic no-clobber rename; pipe output is explicitly caller-owned. |
| Whole-file CLI buffering | Accepted, non-blocking | WIRS remains bounded by available address space and is measured by the large-file gate. Streaming assembly may be revisited when measured legacy-host workloads require it. |
| Semantic spelling for condition/debug/metadata records | Accepted, non-blocking | Complete-image records are readable, memory-mappable, exact, and intentionally low-level. Add concise forms only when they improve hand authoring without creating a second schema. |
| Multi-module CLI linker | Accepted, non-blocking | Linking is currently a callable runtime API. The examples assemble each module and the runtime-loader suite proves transactional linking. |
