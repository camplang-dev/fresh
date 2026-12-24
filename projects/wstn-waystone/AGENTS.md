# Instructions for coding agents: Waystone

These add to the `AGENTS.md` at the repository root.

- Keep source in `modules/wstn-*/`, in the `Wstn` namespace.
- `wstn-tool`, `wstn-aot-cli` and `wstn-c99-cli` only wrap the libraries as programs. Put new behavior in a library
  module.
- Waystone never depends on a `camp-*` module, and its version is independent of Camp's.
- Declare every direct dependency as a `.campbuild` project reference; `tools/validate-structure.sh` at the repository
  root reads the module graph from those.
- `wstn-c99` is frozen at the subset that `docs/c99/support.md` describes. Change it only to fix a defect that one of
  its users hits; do not grow it into a compiler with a syntax tree and a second pass.
- Documentation in `docs/` is organized by topic. Format decisions are in `docs/decisions/`.
