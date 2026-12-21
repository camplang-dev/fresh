# Camp scenarios — checklist

Every scenario ID is permanent and listed once, in its group file, with the first sentence of its purpose. A group file is `CHECKLIST.md` in the group folder. Add a line when you add a scenario; update the line when its header changes (`TESTING.md` sections 5 and 8). Scenarios are unchecked only if they are known to fail or are skipped, with a `GAP:` note.

## Groups

- [Semantic command-line queries](cli/01-queries/CHECKLIST.md) — 1 scenario
- [References: project references, compiled `.wir` references, modules run apart](cli/03-references/CHECKLIST.md) — 9 scenarios, including imported retained-owner direct and finally cleanup (hq#916)
- [The standard library as a module](cli/04-standard-library/CHECKLIST.md) — 3 scenarios
- [Build files and configuration](cli/05-build-files/CHECKLIST.md) — 10 scenarios
- [Packages: pack, publish, restore and consume](cli/06-packages/CHECKLIST.md) — 3 scenarios
- [Natural integer widths](targets/01-natural-width/CHECKLIST.md) — 1 scenarios
- [Aliases selected by a target fact](targets/02-aliases/CHECKLIST.md) — 1 scenarios
- [Native symbols selected by a target fact](targets/03-symbols/CHECKLIST.md) — 1 scenarios
- [Editor queries](editor/01-queries/CHECKLIST.md) — 5 scenarios
- [Language-server protocol](../camp-lsp/editor/02-protocol/CHECKLIST.md) — 8 scenarios in camp-lsp
- [Language-server features](../camp-lsp/editor/03-features/CHECKLIST.md) — 4 scenarios in camp-lsp
- [Language-server packages](../camp-lsp/editor/04-packages/CHECKLIST.md) — 2 scenarios in camp-lsp
